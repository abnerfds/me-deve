"""Duas requisições ao mesmo tempo — o que o rollback por transação não consegue simular.

Os outros testes de API compartilham uma transação para ficarem rápidos e isolados. Estes aqui
precisam do contrário: **duas conexões de verdade**, commitando de fato, porque o que está sob
teste é o que o Postgres faz quando as duas chegam juntas. Cada teste limpa o que criou.
"""

from __future__ import annotations

import asyncio
import uuid
from collections.abc import AsyncIterator
from datetime import date

import pytest
from sqlalchemy import delete, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncEngine, AsyncSession, async_sessionmaker
from testcontainers.community.postgres import PostgresContainer

from app.configuracoes import Configuracoes
from app.dominio.erros import ErroDeRegra, NaoEncontrado
from app.dominio.relogio import Relogio
from app.esquemas import autenticacao as esquemas_auth
from app.esquemas import devedores as esquemas
from app.esquemas.teo import PedidoDeMensagem
from app.infra import repositorio, seguranca, tabelas
from app.servicos import autenticacao
from app.servicos import devedores as servico
from app.servicos import teo as servico_teo
from tests.api.conftest import SEGREDO_DE_TESTE
from tests.dominio import cenario
from tests.teo.roteiro import ProvedorRoteirizado, falar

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


_SENHA = "senha-boa"


async def _usuario(sessao: AsyncSession, relogio: Relogio, email: str | None = None) -> uuid.UUID:
    """Devolve só o id: depois de um rollback, o objeto ORM expira e tocar num campo dele fora
    do contexto assíncrono do SQLAlchemy levanta `MissingGreenlet`."""
    usuario = tabelas.Usuario(
        id=uuid.uuid4(),
        nome="Marina",
        email=email or f"concorrencia-{uuid.uuid4().hex}@medeve.app",
        senha_hash=seguranca.gerar_hash_de_senha(_SENHA),
        criado_em=relogio.agora(),
    )
    sessao.add(usuario)
    await sessao.commit()
    return usuario.id


async def _limpar(sessao: AsyncSession, usuario_id: uuid.UUID) -> None:
    await sessao.execute(delete(tabelas.Usuario).where(tabelas.Usuario.id == usuario_id))
    await sessao.commit()


async def test_dois_pagamentos_simultaneos_nao_ultrapassam_a_divida(
    duas_sessoes: tuple[AsyncSession, AsyncSession], relogio: Relogio, configuracoes: Configuracoes
) -> None:
    """RN-041 — sem a trava, os dois liam o mesmo saldo e o devedor ficava ilegível para sempre."""
    primeira, segunda = duas_sessoes
    usuario_id = await _usuario(primeira, relogio)
    try:
        criada = await servico.criar_divida(
            primeira,
            usuario_id,
            esquemas.PedidoDeDivida(
                nome="Carlos Silva", valor_centavos=10000, emprestado_em=date(2026, 6, 2)
            ),
            relogio,
        )
        await primeira.commit()
        devedor_id = uuid.UUID(criada.detalhe.id)

        async def pagar(sessao: AsyncSession) -> str:
            try:
                await servico.quitar(sessao, usuario_id, devedor_id, None, relogio, configuracoes)
                await sessao.commit()
                return "ok"
            except ErroDeRegra as erro:
                await sessao.rollback()
                return erro.regra

        resultados = await asyncio.gather(pagar(primeira), pagar(segunda))

        # Uma passa e a outra encontra a dívida já quitada — nunca as duas gravando o valor cheio.
        assert sorted(resultados) == ["RN-055", "ok"]

        devedor = await repositorio.carregar_devedor(primeira, usuario_id, devedor_id)
        assert devedor.total_pago == 10000
        assert devedor.total_aberto == 0
    finally:
        await _limpar(primeira, usuario_id)


async def test_editar_o_valor_enquanto_um_pagamento_entra_nao_quebra_a_divida(
    duas_sessoes: tuple[AsyncSession, AsyncSession], relogio: Relogio, configuracoes: Configuracoes
) -> None:
    """RN-041 — baixar o valor decide a partir do que já foi pago.

    Sem a trava do devedor, a edição e o pagamento leem o mesmo saldo, cada um grava o seu, e a
    soma dos pagamentos passa do valor da dívida. O invariante é conferido na **leitura**: o
    devedor ficaria com 422 em toda tela, sem caminho de conserto pelo app.
    """
    primeira, segunda = duas_sessoes
    usuario_id = await _usuario(primeira, relogio)
    try:
        criada = await servico.criar_divida(
            primeira,
            usuario_id,
            esquemas.PedidoDeDivida(
                nome="Carlos Silva", valor_centavos=10000, emprestado_em=date(2026, 6, 2)
            ),
            relogio,
        )
        await primeira.commit()
        devedor_id = uuid.UUID(criada.detalhe.id)
        divida_id = uuid.UUID(criada.detalhe.dividas[0].id)

        async def pagar(sessao: AsyncSession) -> str:
            try:
                await servico.registrar_pagamento(
                    sessao,
                    usuario_id,
                    devedor_id,
                    esquemas.PedidoDePagamento(valor_centavos=8000, pago_em=date(2026, 8, 27)),
                    relogio,
                    configuracoes,
                )
                await sessao.commit()
                return "pagou"
            except ErroDeRegra as erro:
                await sessao.rollback()
                return erro.regra

        async def encolher(sessao: AsyncSession) -> str:
            try:
                await servico.editar_divida(
                    sessao,
                    usuario_id,
                    divida_id,
                    esquemas.PedidoDeEdicaoDeDivida(valor_centavos=5000),
                    relogio,
                    configuracoes,
                )
                await sessao.commit()
                return "editou"
            except ErroDeRegra as erro:
                await sessao.rollback()
                return erro.regra

        resultados = await asyncio.gather(pagar(primeira), encolher(segunda))

        # A trava serializa: quem chega depois vê o que a outra fez. Ou o pagamento de R$ 80
        # entra e o valor não pode mais cair para R$ 50 (RN-110), ou o valor cai primeiro e os
        # R$ 80 não cabem mais na dívida (RN-084). As duas passarem é que seria o desastre.
        assert sorted(resultados) in (["RN-110", "pagou"], ["RN-084", "editou"]), resultados

        devedor = await repositorio.carregar_devedor(primeira, usuario_id, devedor_id)
        assert devedor.total_pago <= devedor.total_emprestado
    finally:
        await _limpar(primeira, usuario_id)


async def test_dois_comandos_simultaneos_gastam_dois_do_teo(
    duas_sessoes: tuple[AsyncSession, AsyncSession], relogio: Relogio, configuracoes: Configuracoes
) -> None:
    """RN-144 — ler, comparar e gravar em passos separados deixava dois comandos custarem um."""
    primeira, segunda = duas_sessoes
    usuario_id = await _usuario(primeira, relogio)
    try:

        async def consumir(sessao: AsyncSession) -> int | None:
            """Uma mensagem inteira, pela porta da frente: é `responder` que gasta o comando."""
            usuario_local = await sessao.get(tabelas.Usuario, usuario_id)
            assert usuario_local is not None
            resposta = await servico_teo.responder(
                sessao,
                usuario_local,
                PedidoDeMensagem(texto="oi"),
                relogio,
                configuracoes,
                ProvedorRoteirizado(falar("Oi!")),
            )
            await sessao.commit()
            return resposta.comandos_gratis_restantes

        sobrando = await asyncio.gather(consumir(primeira), consumir(segunda))

        # Cada um consumiu o seu: sobram 1, não 2.
        assert sorted(x or 0 for x in sobrando) == [1, 2]
        usuario_final = await primeira.get(tabelas.Usuario, usuario_id)
        assert usuario_final is not None
        assert await servico_teo.restantes(primeira, usuario_final, relogio, configuracoes) == 1
    finally:
        await _limpar(primeira, usuario_id)


async def test_a_mesma_proposta_confirmada_duas_vezes_cria_uma_divida_so(
    duas_sessoes: tuple[AsyncSession, AsyncSession], relogio: Relogio, configuracoes: Configuracoes
) -> None:
    """RN-171 — dois toques rápidos no card de `4b` não podem virar duas dívidas."""
    primeira, segunda = duas_sessoes
    usuario_id = await _usuario(primeira, relogio)
    try:
        proposta_id = uuid.uuid4()
        primeira.add(
            tabelas.PropostaDoTeo(
                id=proposta_id,
                usuario_id=usuario_id,
                tipo="criar_divida",
                payload={
                    "nome": "Bianca Ramos",
                    "valor_centavos": 8000,
                    "emprestado_em": "2026-08-26",
                    "vence_em": None,
                    "descricao": None,
                },
                criada_em=relogio.agora(),
            )
        )
        await primeira.commit()

        async def confirmar(sessao: AsyncSession) -> str:
            usuario_local = await sessao.get(tabelas.Usuario, usuario_id)
            assert usuario_local is not None
            try:
                await servico_teo.confirmar(
                    sessao, usuario_local, proposta_id, relogio, configuracoes
                )
                await sessao.commit()
                return "criou"
            except NaoEncontrado:
                await sessao.rollback()
                return "recusou"

        resultados = await asyncio.gather(confirmar(primeira), confirmar(segunda))
        assert sorted(resultados) == ["criou", "recusou"]

        devedores = await repositorio.carregar_devedores(primeira, usuario_id)
        assert len(devedores) == 1
        assert len(devedores[0].dividas) == 1
    finally:
        await _limpar(primeira, usuario_id)


async def test_o_mesmo_token_de_renovacao_nao_abre_duas_sessoes(
    duas_sessoes: tuple[AsyncSession, AsyncSession], relogio: Relogio, configuracoes: Configuracoes
) -> None:
    """RN-102 — a renovação rotaciona: o token usado morre e o reuso não abre outra sessão.

    RN-164 diz o que a resposta de erro não pode conter, e não é o que está em jogo aqui.
    """

    primeira, segunda = duas_sessoes
    email = f"renovacao-{uuid.uuid4().hex}@medeve.app"
    usuario_id = await _usuario(primeira, relogio, email)
    try:
        # Pela porta da frente: quem abre sessão é o login (`8c`), e é o par de tokens dele que
        # a corrida tenta usar duas vezes.
        entrada = (
            await autenticacao.entrar(
                primeira,
                esquemas_auth.PedidoDeLogin(email=email, senha=_SENHA),
                relogio,
                configuracoes,
            )
        ).sessao
        await primeira.commit()

        async def renovar(sessao: AsyncSession) -> str:
            try:
                await autenticacao.renovar(
                    sessao, entrada.token_de_renovacao, relogio, configuracoes
                )
                await sessao.commit()
                return "ok"
            except ErroDeRegra as erro:
                await sessao.rollback()
                return erro.regra

        resultados = await asyncio.gather(renovar(primeira), renovar(segunda))
        assert sorted(resultados) == ["RN-101", "ok"]

        vivas = await primeira.scalar(
            text(
                "select count(*) from medeve.sessoes "
                "where usuario_id = :dono and revogada_em is null"
            ),
            {"dono": usuario_id},
        )
        assert vivas == 1
    finally:
        await _limpar(primeira, usuario_id)


async def test_mesma_pessoa_criada_duas_vezes_ao_mesmo_tempo_vira_uma_so(
    duas_sessoes: tuple[AsyncSession, AsyncSession], relogio: Relogio
) -> None:
    """RN-011 — o índice único decide, e quem chega depois anexa em vez de estourar 500."""
    primeira, segunda = duas_sessoes
    usuario_id = await _usuario(primeira, relogio)
    try:
        pedido = esquemas.PedidoDeDivida(
            nome="Bianca Ramos", valor_centavos=8000, emprestado_em=date(2026, 8, 26)
        )

        async def criar(sessao: AsyncSession) -> None:
            await servico.criar_divida(sessao, usuario_id, pedido, relogio)
            await sessao.commit()

        await asyncio.gather(criar(primeira), criar(segunda))

        devedores = await repositorio.carregar_devedores(primeira, usuario_id)
        assert len(devedores) == 1
        assert len(devedores[0].dividas) == 2
    finally:
        await _limpar(primeira, usuario_id)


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
