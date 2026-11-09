"""Duas requisições ao mesmo tempo — o que o rollback por transação não consegue simular.

Os outros testes de API compartilham uma transação para ficarem rápidos e isolados. Estes aqui
precisam do contrário: **duas conexões de verdade**, commitando de fato, porque o que está sob
teste é o que o Postgres faz quando as duas chegam juntas. Cada teste limpa o que criou.
"""

from __future__ import annotations

import asyncio
import uuid
from collections.abc import AsyncIterator
from datetime import UTC, date, datetime

import pytest
from httpx import ASGITransport, AsyncClient, Response
from sqlalchemy import delete, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncEngine, AsyncSession, async_sessionmaker
from testcontainers.community.postgres import PostgresContainer

from app.configuracoes import Configuracoes, obter_configuracoes
from app.dependencias import (
    obter_correio_configurado,
    obter_provedor,
    obter_relogio,
    obter_sessao,
    obter_verificador_do_play,
)
from app.dominio.erros import ForaDoPrazo
from app.dominio.relogio import Relogio
from app.esquemas import devedores as esquemas
from app.infra import repositorio, seguranca, tabelas
from app.infra.email import CorreioSilencioso
from app.infra.play import CompraDoPlay
from app.principal import criar_app
from app.servicos import devedores as servico
from app.servicos import journal
from tests.api.conftest import SEGREDO_DE_TESTE, VerificadorRoteirizado
from tests.dominio import cenario
from tests.teo.roteiro import ProvedorRoteirizado, chamar, falar

pytestmark = pytest.mark.lento


@pytest.fixture
def configuracoes(postgres: PostgresContainer) -> Configuracoes:
    return Configuracoes(
        banco_url=postgres.get_connection_url(),
        jwt_segredo=SEGREDO_DE_TESTE,
    )


@pytest.fixture
def relogio() -> Relogio:
    return cenario.RELOGIO


@pytest.fixture
async def duas_sessoes(engine: AsyncEngine) -> AsyncIterator[tuple[AsyncSession, AsyncSession]]:
    """Duas sessões em conexões distintas, cada uma com a própria transação."""
    fabrica = async_sessionmaker(bind=engine, expire_on_commit=False)
    async with fabrica() as primeira, fabrica() as segunda:
        yield primeira, segunda


@pytest.fixture
async def clientes(
    duas_sessoes: tuple[AsyncSession, AsyncSession],
    relogio: Relogio,
    configuracoes: Configuracoes,
    correio: CorreioSilencioso,
    provedor: ProvedorRoteirizado,
    play: VerificadorRoteirizado,
) -> AsyncIterator[tuple[AsyncClient, AsyncClient]]:
    """Dois clientes HTTP, cada um na sua conexão — a corrida acontece pela porta da frente.

    Chamar o serviço direto pularia o mapeamento de exceção para status e a leitura do
    `Authorization`, que é onde parte dos erros de concorrência aparece para quem usa o app.
    """

    def montar(sessao: AsyncSession) -> AsyncClient:
        app = criar_app()

        async def _sessao() -> AsyncIterator[AsyncSession]:
            yield sessao

        app.dependency_overrides[obter_sessao] = _sessao
        app.dependency_overrides[obter_relogio] = lambda: relogio
        app.dependency_overrides[obter_configuracoes] = lambda: configuracoes
        app.dependency_overrides[obter_correio_configurado] = lambda: correio
        app.dependency_overrides[obter_provedor] = lambda: provedor
        app.dependency_overrides[obter_verificador_do_play] = lambda: play
        return AsyncClient(transport=ASGITransport(app=app), base_url="http://teste")

    primeira, segunda = duas_sessoes
    async with montar(primeira) as um, montar(segunda) as outro:
        yield um, outro


async def _conta(cliente: AsyncClient) -> tuple[uuid.UUID, dict[str, str], str]:
    """Cria uma conta pela API e devolve id, cabeçalho e e-mail."""
    email = f"corrida-{uuid.uuid4().hex}@medeve.atoslogos.com"
    resposta = await cliente.post(
        "/auth/cadastro", json={"nome": "Marina", "email": email, "senha": _SENHA}
    )
    assert resposta.status_code == 201, resposta.text
    corpo = resposta.json()
    return (
        uuid.UUID(corpo["perfil"]["id"]),
        {"Authorization": f"Bearer {corpo['sessao']['token_de_acesso']}"},
        email,
    )


def _regra(resposta: Response) -> str:
    """ "ok" quando passou; o `RN-xxx` do corpo quando a API recusou."""
    if resposta.status_code < 400:
        return "ok"
    return str(resposta.json()["regra"])


_SENHA = "senha-boa"

#: A compra que o Play confirma nos dois lados da corrida.
_COMPRA = CompraDoPlay(
    produto="pro_mensal",
    expira_em=datetime(2026, 9, 27, 3, 0, tzinfo=UTC),
    em_carencia=False,
    cancelada=False,
)


async def _encerrar(sessoes: tuple[AsyncSession, AsyncSession]) -> None:
    """Fecha as transações que as duas requisições deixaram abertas.

    Pela porta da frente, quem perde a corrida recebe 4xx e a sessão fica como estava — com a
    transação aberta segurando as linhas que tocou. Sem isto, o `DELETE` da limpeza espera por
    ela até o teste estourar.
    """
    for sessao in sessoes:
        await sessao.rollback()


async def _limpar(sessoes: tuple[AsyncSession, AsyncSession], usuario_id: uuid.UUID) -> None:
    """Apaga a conta pela **mesma conexão** que a criou, e commita de verdade.

    A fixture `sessao` da suíte vive dentro da transação externa do teste: um `commit` ali solta
    um savepoint, e o rollback do fim desfaz a limpeza — enquanto as linhas, commitadas pelas
    conexões dos dois clientes, ficam no banco. Sete contas por execução, para sempre, e um
    teste que conta linhas passa a depender do que sobrou de outra execução.
    """
    primeira, _ = sessoes
    await primeira.execute(delete(tabelas.Usuario).where(tabelas.Usuario.id == usuario_id))
    await primeira.commit()


async def test_dois_pagamentos_simultaneos_nao_ultrapassam_a_divida(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
) -> None:
    """RN-041 — sem a trava, os dois liam o mesmo saldo e o devedor ficava ilegível para sempre."""
    um, outro = clientes
    usuario_id, cabecalho, _ = await _conta(um)
    try:
        criada = (
            await um.post(
                "/dividas",
                json={
                    "nome": "Carlos Silva",
                    "valor_centavos": 10000,
                    "emprestado_em": "2026-06-02",
                },
                headers=cabecalho,
            )
        ).json()
        devedor_id = criada["id"]

        respostas = await asyncio.gather(
            um.post(f"/devedores/{devedor_id}/quitar", headers=cabecalho),
            outro.post(f"/devedores/{devedor_id}/quitar", headers=cabecalho),
        )

        # Uma passa e a outra encontra a dívida já quitada — nunca as duas gravando o valor cheio.
        assert sorted(_regra(r) for r in respostas) == ["RN-055", "ok"]

        devedor = await repositorio.carregar_devedor(sessao, usuario_id, uuid.UUID(devedor_id))
        assert devedor.total_pago == 10000
        assert devedor.total_aberto == 0
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_o_desfazer_espera_a_edicao_do_mesmo_pagamento(
    clientes: tuple[AsyncClient, AsyncClient],
    duas_sessoes: tuple[AsyncSession, AsyncSession],
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> None:
    """RN-200 — sem a trava do devedor, o desfazer conferia a entrada antes de a edição commitar
    e passava depois dela: o pagamento editado saía desfeito, e o encerramento não valia nada."""
    um, _ = clientes
    usuario_id, cabecalho, _ = await _conta(um)
    primeira, segunda = duas_sessoes
    try:
        criada = (
            await um.post(
                "/dividas",
                json={
                    "nome": "Carlos Silva",
                    "valor_centavos": 10000,
                    "emprestado_em": "2026-06-02",
                },
                headers=cabecalho,
            )
        ).json()
        registro = (
            await um.post(
                f"/devedores/{criada['id']}/pagamentos",
                json={"valor_centavos": 3000, "pago_em": "2026-08-27"},
                headers=cabecalho,
            )
        ).json()
        pagamento_id = uuid.UUID(registro["devedor"]["dividas"][0]["pagamentos"][0]["id"])
        journal_id = uuid.UUID(registro["desfazer"]["journal_id"])

        # A edição entra e segura a transação aberta.
        await servico.editar_pagamento(
            primeira,
            usuario_id,
            pagamento_id,
            esquemas.PedidoDeEdicaoDePagamento(valor_centavos=2500),
            relogio,
        )
        desfazer = asyncio.create_task(
            journal.desfazer(segunda, usuario_id, journal_id, relogio.agora(), configuracoes)
        )
        await asyncio.sleep(0.5)
        assert not desfazer.done(), "o desfazer tinha de esperar a edição"

        await primeira.commit()
        with pytest.raises(ForaDoPrazo):
            await desfazer
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_dois_desfazeres_da_mesma_entrada_um_espera_e_leva_410(
    clientes: tuple[AsyncClient, AsyncClient],
    duas_sessoes: tuple[AsyncSession, AsyncSession],
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> None:
    """RN-122 — o vencimento não passa pela trava do devedor: a releitura travada da entrada é o
    que impede de desfazer duas vezes."""
    um, _ = clientes
    usuario_id, cabecalho, _ = await _conta(um)
    primeira, segunda = duas_sessoes
    try:
        criada = (
            await um.post(
                "/dividas",
                json={
                    "nome": "Carlos Silva",
                    "valor_centavos": 10000,
                    "emprestado_em": "2026-06-02",
                },
                headers=cabecalho,
            )
        ).json()
        editada = (
            await um.patch(
                f"/dividas/{criada['dividas'][0]['id']}",
                json={"vence_em": "2026-09-30"},
                headers=cabecalho,
            )
        ).json()
        journal_id = uuid.UUID(editada["desfazer"]["journal_id"])

        await journal.desfazer(primeira, usuario_id, journal_id, relogio.agora(), configuracoes)
        segundo = asyncio.create_task(
            journal.desfazer(segunda, usuario_id, journal_id, relogio.agora(), configuracoes)
        )
        await asyncio.sleep(0.5)
        assert not segundo.done(), "o segundo tinha de esperar o primeiro"

        await primeira.commit()
        with pytest.raises(ForaDoPrazo):
            await segundo
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_o_desfazer_trava_o_devedor_antes_da_entrada(
    clientes: tuple[AsyncClient, AsyncClient],
    duas_sessoes: tuple[AsyncSession, AsyncSession],
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> None:
    """RN-200 — a ordem das travas é a da edição: devedor, depois entrada.

    O salvar de `11d` grava o pagamento e depois encerra a entrada; um desfazer que travasse a
    entrada primeiro e esperasse o pagamento fecharia o ciclo, e o Postgres derrubaria um dos
    dois com deadlock (500).
    """
    um, _ = clientes
    usuario_id, cabecalho, _ = await _conta(um)
    primeira, segunda = duas_sessoes
    try:
        criada = (
            await um.post(
                "/dividas",
                json={
                    "nome": "Carlos Silva",
                    "valor_centavos": 10000,
                    "emprestado_em": "2026-06-02",
                },
                headers=cabecalho,
            )
        ).json()
        registro = (
            await um.post(
                f"/devedores/{criada['id']}/pagamentos",
                json={"valor_centavos": 3000, "pago_em": "2026-08-27"},
                headers=cabecalho,
            )
        ).json()
        journal_id = uuid.UUID(registro["desfazer"]["journal_id"])

        await repositorio.buscar_linha_do_devedor(
            primeira, usuario_id, uuid.UUID(criada["id"]), travar=True
        )
        desfazer = asyncio.create_task(
            journal.desfazer(segunda, usuario_id, journal_id, relogio.agora(), configuracoes)
        )
        await asyncio.sleep(0.5)
        assert not desfazer.done(), "o desfazer tinha de esperar o devedor"

        await primeira.commit()
        await desfazer
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_editar_o_valor_enquanto_um_pagamento_entra_nao_quebra_a_divida(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
) -> None:
    """RN-041 — baixar o valor decide a partir do que já foi pago.

    Sem a trava do devedor, a edição e o pagamento leem o mesmo saldo, cada um grava o seu, e a
    soma dos pagamentos passa do valor da dívida. O invariante é conferido na **leitura**: o
    devedor ficaria com 422 em toda tela, sem caminho de conserto pelo app.
    """
    um, outro = clientes
    usuario_id, cabecalho, _ = await _conta(um)
    try:
        criada = (
            await um.post(
                "/dividas",
                json={
                    "nome": "Carlos Silva",
                    "valor_centavos": 10000,
                    "emprestado_em": "2026-06-02",
                },
                headers=cabecalho,
            )
        ).json()
        devedor_id = criada["id"]
        divida_id = criada["dividas"][0]["id"]

        pagamento, edicao = await asyncio.gather(
            um.post(
                f"/devedores/{devedor_id}/pagamentos",
                json={"valor_centavos": 8000, "pago_em": "2026-08-27"},
                headers=cabecalho,
            ),
            outro.patch(f"/dividas/{divida_id}", json={"valor_centavos": 5000}, headers=cabecalho),
        )

        # A trava serializa: quem chega depois vê o que a outra fez. Ou o pagamento de R$ 80
        # entra e o valor não pode mais cair para R$ 50 (RN-110), ou o valor cai primeiro e os
        # R$ 80 não cabem mais na dívida (RN-084). As duas passarem é que seria o desastre.
        resultados = sorted([_regra(pagamento), _regra(edicao)])
        assert resultados in (["RN-110", "ok"], ["RN-084", "ok"]), resultados

        devedor = await repositorio.carregar_devedor(sessao, usuario_id, uuid.UUID(devedor_id))
        assert devedor.total_pago <= devedor.total_emprestado
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_dois_comandos_simultaneos_gastam_dois_do_teo(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
    provedor: ProvedorRoteirizado,
) -> None:
    """RN-144 — ler, comparar e gravar em passos separados deixava dois comandos custarem um."""
    um, outro = clientes
    usuario_id, cabecalho, _ = await _conta(um)
    provedor.responder_com(falar("Oi!"), falar("Oi!"))
    try:
        respostas = await asyncio.gather(
            um.post("/teo/mensagens", json={"texto": "oi"}, headers=cabecalho),
            outro.post("/teo/mensagens", json={"texto": "oi"}, headers=cabecalho),
        )

        # Cada um consumiu o seu: sobram 1 e 2, nunca 2 e 2.
        sobrando = sorted(r.json()["comandos_gratis_restantes"] for r in respostas)
        assert sobrando == [1, 2]

        depois = await um.get("/teo/mensagens", headers=cabecalho)
        assert depois.json()["comandos_gratis_restantes"] == 1
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_a_mesma_proposta_confirmada_duas_vezes_cria_uma_divida_so(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
    provedor: ProvedorRoteirizado,
) -> None:
    """RN-171 — dois toques rápidos no card de `4b` não podem virar duas dívidas."""
    um, outro = clientes
    usuario_id, cabecalho, _ = await _conta(um)
    provedor.responder_com(
        chamar(
            "criar_divida", nome="Bianca Ramos", valor_centavos=8000, emprestado_em="2026-08-26"
        ),
        falar("Confere?"),
    )
    try:
        # A proposta nasce da conversa, como nasce em `4b`.
        conversa = await um.post(
            "/teo/mensagens", json={"texto": "a Bianca pegou 80"}, headers=cabecalho
        )
        proposta_id = conversa.json()["blocos"][1]["proposta_id"]

        respostas = await asyncio.gather(
            um.post(f"/teo/propostas/{proposta_id}/confirmar", headers=cabecalho),
            outro.post(f"/teo/propostas/{proposta_id}/confirmar", headers=cabecalho),
        )

        # Uma cria; a outra não acha mais a proposta (404, RN-091).
        assert sorted(r.status_code for r in respostas) == [200, 404]

        devedores = await repositorio.carregar_devedores(sessao, usuario_id)
        assert len(devedores) == 1
        assert len(devedores[0].dividas) == 1
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_o_mesmo_token_de_renovacao_nao_abre_duas_sessoes(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
) -> None:
    """RN-102 — a renovação rotaciona: o token usado morre e o reuso não abre outra sessão."""
    um, outro = clientes
    email = f"renovacao-{uuid.uuid4().hex}@medeve.atoslogos.com"
    entrada = await um.post(
        "/auth/cadastro", json={"nome": "Marina", "email": email, "senha": _SENHA}
    )
    assert entrada.status_code == 201
    corpo = entrada.json()
    usuario_id = uuid.UUID(corpo["perfil"]["id"])
    renovacao = corpo["sessao"]["token_de_renovacao"]
    try:
        respostas = await asyncio.gather(
            um.post("/auth/renovar", json={"token_de_renovacao": renovacao}),
            outro.post("/auth/renovar", json={"token_de_renovacao": renovacao}),
        )

        # Uma renova; a outra bate no token já revogado e responde 401.
        assert sorted(r.status_code for r in respostas) == [200, 401]

        vivas = await sessao.scalar(
            text(
                "select count(*) from medeve.sessoes "
                "where usuario_id = :dono and revogada_em is null"
            ),
            {"dono": usuario_id},
        )
        assert vivas == 1
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_mesma_pessoa_criada_duas_vezes_ao_mesmo_tempo_vira_uma_so(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
) -> None:
    """RN-011 — o índice único decide, e quem chega depois anexa em vez de estourar 500."""
    um, outro = clientes
    usuario_id, cabecalho, _ = await _conta(um)
    corpo = {"nome": "Bianca Ramos", "valor_centavos": 8000, "emprestado_em": "2026-08-26"}
    try:
        respostas = await asyncio.gather(
            um.post("/dividas", json=corpo, headers=cabecalho),
            outro.post("/dividas", json=corpo, headers=cabecalho),
        )
        assert [r.status_code for r in respostas] == [201, 201]

        devedores = await repositorio.carregar_devedores(sessao, usuario_id)
        assert len(devedores) == 1
        assert len(devedores[0].dividas) == 2
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_conflito_sem_pessoa_na_releitura_sobe_o_erro(
    sessao: AsyncSession, relogio: Relogio
) -> None:
    """O conflito do índice só é absorvido se a releitura achar a pessoa.

    Quando ela não está lá, o erro sobe em vez de a dívida ficar presa a ninguém. O caso real é a
    conta ter sido apagada (`9c`) enquanto a requisição corria: a inserção da pessoa passa a
    violar a chave estrangeira, não o índice único, e a releitura não tem o que achar. Forçar isso
    trocando o repositório por um dublê provaria só que o dublê foi chamado.
    """
    apagado = uuid.uuid4()
    pedido = esquemas.PedidoDeDivida(
        nome="Bianca Ramos", valor_centavos=8000, emprestado_em=date(2026, 8, 26)
    )

    with pytest.raises(IntegrityError):
        await servico.criar_divida(sessao, apagado, pedido, relogio)


async def test_o_mesmo_link_de_redefinicao_nao_troca_a_senha_duas_vezes(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
    correio: CorreioSilencioso,
) -> None:
    """RN-104 — uso único vale sob concorrência, não só em fila.

    Ler `usado_em is None` e gravar depois deixava os dois pedidos passarem, e a senha da conta
    virava a do último a commitar — sem que ninguém soubesse qual das duas ficou valendo.
    """
    um, outro = clientes
    usuario_id, _, email = await _conta(um)
    try:
        assert (await um.post("/auth/esqueci-senha", json={"email": email})).status_code == 202
        _, link = correio.enviados[-1]
        token = link.split("#t=", 1)[1]

        respostas = await asyncio.gather(
            um.post("/auth/redefinir", json={"token": token, "nova_senha": "senha-do-primeiro"}),
            outro.post("/auth/redefinir", json={"token": token, "nova_senha": "senha-do-segundo"}),
        )
        assert sorted(r.status_code for r in respostas) == [204, 401]

        # E a senha que ficou é a de quem passou — a outra não vale.
        dono = await sessao.get(tabelas.Usuario, usuario_id)
        assert dono is not None
        aceitas = [
            senha
            for senha in ("senha-do-primeiro", "senha-do-segundo")
            if seguranca.conferir_senha(senha, dono.senha_hash)
        ]
        assert len(aceitas) == 1
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, usuario_id)


async def test_o_mesmo_token_de_compra_nao_da_pro_a_duas_contas(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
    play: VerificadorRoteirizado,
) -> None:
    """RN-140 — uma assinatura paga é de uma conta só, mesmo sob corrida.

    A conferência de dono acontecia antes da inserção; quem perdia a corrida do índice único
    relia a linha da **outra** conta e escrevia por cima dela. Bastava compartilhar o token e
    disparar junto para o Pro valer nas duas — e a segunda ficava com um Pro invisível para
    RN-142 e RN-143, porque `assinatura_atual` já era da primeira.
    """
    um, outro = clientes
    dono, cabecalho_do_dono, _ = await _conta(um)
    intruso, cabecalho_do_intruso, _ = await _conta(outro)
    play.responder_com(_COMPRA)
    corpo = {"token_de_compra": "token-do-play", "produto": "pro_mensal"}
    try:
        respostas = await asyncio.gather(
            um.post("/assinatura/validar", json=corpo, headers=cabecalho_do_dono),
            outro.post("/assinatura/validar", json=corpo, headers=cabecalho_do_intruso),
        )

        # Uma vira Pro; a outra ouve que a compra já é de outra conta.
        assert sorted(r.status_code for r in respostas) == [200, 422]
        assert {_regra(r) for r in respostas} == {"ok", "RN-140"}

        proativos = 0
        for usuario_id in (dono, intruso):
            conta = await sessao.get(tabelas.Usuario, usuario_id)
            assert conta is not None
            if conta.pro_ate is not None:
                proativos += 1
        assert proativos == 1
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, dono)
        await _limpar(duas_sessoes, intruso)


async def test_dois_aceites_do_mesmo_convite_ligam_uma_conta_so(
    clientes: tuple[AsyncClient, AsyncClient],
    sessao: AsyncSession,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
) -> None:
    """RN-185 e RN-188 — uso único de verdade: sem a trava, as duas contas recebiam "aceito"."""
    um, outro = clientes
    dono_id, dono, _ = await _conta(um)
    a_id, conta_a, _ = await _conta(um)
    b_id, conta_b, _ = await _conta(outro)
    try:
        devedor = (
            await um.post(
                "/dividas",
                json={"nome": "Carlos", "valor_centavos": 10000, "emprestado_em": "2026-06-02"},
                headers=dono,
            )
        ).json()
        link = (await um.post(f"/devedores/{devedor['id']}/convite", json={}, headers=dono)).json()
        token = link["link"].split("#", 1)[1]

        respostas = await asyncio.gather(
            um.post("/convites/aceitar", json={"token": token}, headers=conta_a),
            outro.post("/convites/aceitar", json={"token": token}, headers=conta_b),
        )
        assert sorted(_regra(r) for r in respostas) == ["RN-191", "ok"]

        linha = await sessao.get(tabelas.Devedor, uuid.UUID(devedor["id"]), populate_existing=True)
        assert linha is not None
        vencedora = a_id if respostas[0].status_code == 200 else b_id
        assert linha.acompanhante_id == vencedora
    finally:
        await _encerrar(duas_sessoes)
        for conta_id in (dono_id, a_id, b_id):
            await _limpar(duas_sessoes, conta_id)


async def test_convites_por_email_em_paralelo_nao_passam_do_teto(
    clientes: tuple[AsyncClient, AsyncClient],
    correio: CorreioSilencioso,
    duas_sessoes: tuple[AsyncSession, AsyncSession],
) -> None:
    """RN-191 — com quatro no dia, dois ao mesmo tempo para pessoas diferentes: só um sai."""
    um, outro = clientes
    dono_id, dono, _ = await _conta(um)
    try:
        ids = []
        for numero in range(6):
            criada = await um.post(
                "/dividas",
                json={
                    "nome": f"Pessoa {numero}",
                    "valor_centavos": 10000,
                    "emprestado_em": "2026-06-02",
                },
                headers=dono,
            )
            ids.append(criada.json()["id"])
        for devedor_id in ids[:4]:
            enviado = await um.post(
                f"/devedores/{devedor_id}/convite", json={"email": "x@gmail.com"}, headers=dono
            )
            assert enviado.status_code == 201

        respostas = await asyncio.gather(
            um.post(f"/devedores/{ids[4]}/convite", json={"email": "y@gmail.com"}, headers=dono),
            outro.post(f"/devedores/{ids[5]}/convite", json={"email": "z@gmail.com"}, headers=dono),
        )
        assert sorted(_regra(r) for r in respostas) == ["RN-191", "ok"]
        assert len(correio.convites) == 5
    finally:
        await _encerrar(duas_sessoes)
        await _limpar(duas_sessoes, dono_id)
