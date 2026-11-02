"""A validação da compra do Play (RN-140 a RN-143), pela rota.

O verificador é roteirizado: o que se prova aqui é o que o servidor faz com a resposta da loja
— e que o cliente nunca decide nada sozinho.
"""

from __future__ import annotations

import uuid
from datetime import UTC, datetime, timedelta
from typing import Any

import pytest
from httpx import AsyncClient, Response
from sqlalchemy import func, select, text, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.infra import tabelas
from app.infra.play import CompraDoPlay, CompraEncerrada, CompraInvalida, PlayIndisponivel
from tests.api.conftest import Conta, VerificadorRoteirizado, criar_conta
from tests.dominio import cenario

TOKEN = "token-do-play"


def compra(
    *,
    expira: datetime = datetime(2026, 9, 27, 3, 0, tzinfo=UTC),
    em_carencia: bool = False,
    cancelada: bool = False,
    conta: str | None = None,
) -> CompraDoPlay:
    return CompraDoPlay(
        produto="pro_mensal",
        expira_em=expira,
        em_carencia=em_carencia,
        cancelada=cancelada,
        conta=conta,
    )


async def _validar(cliente: AsyncClient, conta: Conta, token: str = TOKEN) -> Response:
    return await cliente.post(
        "/assinatura/validar",
        json={"token_de_compra": token, "produto": "pro_mensal"},
        headers=conta.cabecalho,
    )


async def test_compra_valida_liga_o_pro(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """RN-140 e RN-141 — quem confere é o Google; `pro_ate` é o fim do período pago."""
    play.responder_com(compra())

    resposta = await _validar(cliente, marina)

    assert resposta.status_code == 200, resposta.text
    corpo = resposta.json()
    assert corpo["pro"] is True
    assert corpo["pro_ate"].startswith("2026-09-27")
    assert corpo["em_carencia"] is False
    # `12b` mostra "Assinante desde": vem da assinatura, não de uma conta para trás no `pro_ate`.
    assert corpo["assinante_desde"].startswith("2026-08-27")
    assert play.consultados == [TOKEN]

    # E o perfil de `1l` passa a dizer o mesmo.
    perfil = await cliente.get("/configuracoes", headers=marina.cabecalho)
    assert perfil.json()["pro"] is True
    assert perfil.json()["assinante_desde"].startswith("2026-08-27")


async def test_quem_nunca_assinou_nao_tem_data_de_assinatura(
    cliente: AsyncClient, marina: Conta
) -> None:
    perfil = await cliente.get("/configuracoes", headers=marina.cabecalho)

    assert perfil.json()["pro"] is False
    assert perfil.json()["assinante_desde"] is None


async def test_assinatura_vencida_nao_mostra_data(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """RN-141 — sem Pro vigente, `12b` não aparece, e a data não faz sentido nenhum."""
    play.responder_com(compra(expira=datetime(2026, 8, 1, tzinfo=UTC)))
    await _validar(cliente, marina)

    perfil = await cliente.get("/configuracoes", headers=marina.cabecalho)
    assert perfil.json()["pro"] is False
    assert perfil.json()["assinante_desde"] is None


async def test_carencia_aparece_no_perfil(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """RN-143 — a faixa âmbar de `12b` sai daqui."""
    play.responder_com(compra(em_carencia=True))

    corpo = (await _validar(cliente, marina)).json()
    assert corpo["pro"] is True
    assert corpo["em_carencia"] is True

    perfil = await cliente.get("/configuracoes", headers=marina.cabecalho)
    assert perfil.json()["em_carencia"] is True


async def test_cancelada_segue_valendo_ate_o_fim(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """RN-142 — cancelar no Play não tira nada antes da hora."""
    play.responder_com(compra(cancelada=True))

    corpo = (await _validar(cliente, marina)).json()
    assert corpo["pro"] is True
    assert corpo["pro_ate"].startswith("2026-09-27")
    # `12b` troca a "próxima cobrança" pelo fim do Pro: não há próxima.
    assert corpo["assinatura_cancelada"] is True
    perfil = await cliente.get("/configuracoes", headers=marina.cabecalho)
    assert perfil.json()["assinatura_cancelada"] is True

    # Reativou no Play: a mesma compra volta a renovar.
    play.responder_com(compra())
    assert (await _validar(cliente, marina)).json()["assinatura_cancelada"] is False


async def test_salvar_um_interruptor_nao_apaga_o_estado_da_assinatura(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """O `PATCH` devolvia o perfil sem ler a assinatura, e o app guarda o que o servidor devolve:
    o primeiro toque num interruptor de Ajustes apagava a faixa âmbar e o "assinante desde"."""
    play.responder_com(compra(em_carencia=True, cancelada=True))
    await _validar(cliente, marina)

    resposta = await cliente.patch(
        "/configuracoes", json={"lembrete_diario": True}, headers=marina.cabecalho
    )

    assert resposta.status_code == 200, resposta.text
    perfil = resposta.json()["perfil"]
    assert perfil["em_carencia"] is True
    assert perfil["assinatura_cancelada"] is True
    assert perfil["assinante_desde"] is not None


async def test_assinatura_ja_vencida_nao_liga_o_pro(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """`pro_ate` no passado é o mesmo que não ter Pro (RN-141)."""
    play.responder_com(compra(expira=datetime(2026, 8, 1, tzinfo=UTC)))

    corpo = (await _validar(cliente, marina)).json()
    assert corpo["pro"] is False
    assert corpo["em_carencia"] is False


async def test_renovacao_atualiza_a_mesma_assinatura(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """O app revalida o mesmo token a cada abertura; isso não pode virar duas assinaturas.

    A resposta sozinha não prova nada: `assinatura_atual` devolve sempre a linha mais recente,
    então inserir uma nova a cada validação — a regressão que este teste existe para pegar —
    devolveria exatamente o mesmo corpo. Quem responde é a contagem na tabela.
    """
    play.responder_com(compra(em_carencia=True))
    await _validar(cliente, marina)

    play.responder_com(compra(expira=datetime(2026, 10, 27, 3, 0, tzinfo=UTC)))
    corpo = (await _validar(cliente, marina)).json()

    assert corpo["pro_ate"].startswith("2026-10-27")
    assert corpo["em_carencia"] is False

    linhas = await sessao_da_api.scalar(
        select(func.count())
        .select_from(tabelas.Assinatura)
        .where(tabelas.Assinatura.usuario_id == marina.id)
    )
    assert linhas == 1


async def test_pro_nunca_anda_para_tras(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """RN-141 — `pro_ate` é o fim do período já pago; validar um token mais curto não o encurta.

    Com dois produtos vivos (mensal e anual, por exemplo), a ordem em que as validações chegam
    não pode decidir quanto Pro a pessoa tem — e ela pagou pelo mais longo.
    """
    play.responder_com(compra(expira=datetime(2027, 8, 27, 3, 0, tzinfo=UTC)))
    longa = (await _validar(cliente, marina)).json()
    assert longa["pro_ate"].startswith("2027-08-27")

    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC)))
    curta = (await _validar(cliente, marina)).json()

    assert curta["pro_ate"].startswith("2027-08-27")
    assert curta["pro"] is True


async def test_token_de_outra_conta_e_recusado(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """Uma assinatura, uma conta: o mesmo token em duas daria Pro dobrado."""
    play.responder_com(compra())
    await _validar(cliente, marina)

    bob = await criar_conta(cliente, "bob@gmail.com")
    resposta = await _validar(cliente, bob)

    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Essa compra já está ligada a outra conta."
    perfil = await cliente.get("/configuracoes", headers=bob.cabecalho)
    assert perfil.json()["pro"] is False
    # A recusa sai do banco, sem perguntar ao Google: a restauração de cada abertura do app de
    # Bob traria o mesmo token, e cada uma seria uma chamada ao Google para a mesma resposta.
    assert play.consultados == [TOKEN]


async def test_compra_aberta_por_outra_conta_do_me_deve_e_recusada(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """A compra leva a conta que abriu a folha; aprovada com outra pessoa logada, não vira dela.

    O cenário: Marina assina por Pix e sai; Bob entra no mesmo aparelho. O Google aprova, e o
    app de Bob recebe a compra — sem esta conferência, Bob ficava com o Pro que Marina pagou.
    """
    bob = await criar_conta(cliente, "bob@gmail.com")
    play.responder_com(compra(conta=marina.id))

    recusada = await _validar(cliente, bob)
    assert recusada.status_code == 422
    assert recusada.json()["mensagem"] == "Essa compra foi feita por outra conta do Me Deve."
    # É a conta, e não o token, que está errada: o app usa isto para não confirmar a compra.
    assert recusada.json()["campo"] == "conta"

    # E a dona continua podendo validar a própria compra.
    assert (await _validar(cliente, marina)).json()["pro"] is True


async def test_token_invalido_responde_422(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    play.responder_com(CompraInvalida("o Google recusou o token (404)"))

    resposta = await _validar(cliente, marina)

    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-140"
    assert resposta.json()["campo"] == "token_de_compra"
    perfil = await cliente.get("/configuracoes", headers=marina.cabecalho)
    assert perfil.json()["pro"] is False


async def test_play_fora_do_ar_responde_503_e_nao_revoga_nada(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """Indisponibilidade da loja não pode tirar o Pro de quem já pagou."""
    play.responder_com(compra())
    await _validar(cliente, marina)

    play.responder_com(PlayIndisponivel("o Google respondeu 500"))
    resposta = await _validar(cliente, marina)

    assert resposta.status_code == 503
    assert resposta.json()["regra"] == "RN-140"
    perfil = await cliente.get("/configuracoes", headers=marina.cabecalho)
    assert perfil.json()["pro"] is True


async def test_validar_exige_token_de_sessao(cliente: AsyncClient) -> None:
    resposta = await cliente.post(
        "/assinatura/validar", json={"token_de_compra": TOKEN, "produto": "pro_mensal"}
    )
    assert resposta.status_code == 401


async def test_corpo_vazio_e_recusado_antes_de_falar_com_a_loja(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    resposta = await cliente.post(
        "/assinatura/validar",
        json={"token_de_compra": "", "produto": "pro_mensal"},
        headers=marina.cabecalho,
    )

    assert resposta.status_code == 422
    assert play.consultados == []


# ---------------------------------------------------------------------------
# RN-141 — a reconferência. `pro_ate` sabia só do período validado na compra: o Google renovava e
# cobrava, e o servidor continuava com a data velha. No segundo mês a pessoa pagava e perdia o Pro.
# Aqui a assinatura vencida é montada direto no banco, no instante do cenário — avançar o relógio
# um mês venceria também o token de acesso, e o teste mediria o 401, não a renovação.
# ---------------------------------------------------------------------------

AGORA = cenario.RELOGIO.agora()


async def _vencida(
    sessao: AsyncSession,
    conta: Conta,
    *,
    conferida_em: datetime | None = None,
    encerrada: bool = False,
    expira: datetime | None = None,
    em_carencia: bool = False,
    token: str = TOKEN,
) -> None:
    """Uma assinatura cujo período pago acabou há um minuto — ou em `expira`, se dado."""
    venceu = expira or AGORA - timedelta(minutes=1)
    sessao.add(
        tabelas.Assinatura(
            id=uuid.uuid4(),
            usuario_id=uuid.UUID(conta.id),
            token_de_compra=token,
            produto="pro_mensal",
            inicia_em=AGORA - timedelta(days=31),
            expira_em=venceu,
            em_carencia=em_carencia,
            conferida_em=conferida_em,
            encerrada=encerrada,
        )
    )
    await sessao.execute(
        update(tabelas.Usuario)
        .where(tabelas.Usuario.id == uuid.UUID(conta.id))
        .values(pro_ate=venceu)
    )
    await sessao.commit()


async def _perfil(cliente: AsyncClient, conta: Conta) -> dict[str, Any]:
    resposta = await cliente.get("/configuracoes", headers=conta.cabecalho)
    assert resposta.status_code == 200, resposta.text
    return dict(resposta.json())


async def _linha(sessao: AsyncSession) -> tabelas.Assinatura:
    linha = await sessao.scalar(
        select(tabelas.Assinatura).where(tabelas.Assinatura.token_de_compra == TOKEN)
    )
    assert linha is not None
    await sessao.refresh(linha)
    return linha


async def test_a_renovacao_do_google_mantem_o_pro(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """O cenário que motivou a regra: o mês virou, o Google cobrou, e o Pro continua."""
    await _vencida(sessao_da_api, marina)
    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC)))

    perfil = await _perfil(cliente, marina)

    assert perfil["pro"] is True
    assert perfil["pro_ate"].startswith("2026-09-27")
    assert play.consultados == [TOKEN]
    assert (await _linha(sessao_da_api)).conferida_em == AGORA


async def test_a_renovacao_vale_para_o_que_exige_pro(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """Não é só o perfil: a exportação (RN-145) lê o mesmo `pro_ate`, já em dia."""
    await _vencida(sessao_da_api, marina)
    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC)))

    resposta = await cliente.get("/exportacoes/dados.csv", headers=marina.cabecalho)

    assert resposta.status_code == 200, resposta.text


async def test_a_conexao_nao_fica_presa_esperando_o_google(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """A pergunta ao Google acontece **fora** de transação.

    Com a transação aberta, a conexão e a trava da linha ficavam presas pelos até 30 s do
    Google — e quatro ex-assinantes abrindo o app ao mesmo tempo esgotavam o pool de todo mundo.
    """
    em_transacao: list[bool] = []
    play.ao_consultar = lambda: em_transacao.append(sessao_da_api.in_transaction())
    await _vencida(sessao_da_api, marina)
    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC)))

    await _perfil(cliente, marina)

    assert em_transacao == [False]


async def _revogar_por_fora(sessao: AsyncSession) -> None:
    """O aviso de revogação commitado por **outro** pedido, enquanto o Google responde.

    SQL cru, e não o ORM: a mudança tem de chegar ao banco sem passar pelos objetos que o pedido
    em andamento já carregou — é exatamente o que ele precisa reler.
    """
    await sessao.execute(text("UPDATE medeve.assinaturas SET encerrada = true"))
    # Data fixa, e não `now()`: o relógio do Postgres é o de verdade, e o da aplicação, no teste,
    # é o do cenário (agosto) — "ontem" pelo banco ficaria no futuro da aplicação.
    await sessao.execute(text("UPDATE medeve.usuarios SET pro_ate = '2026-08-01T00:00:00+00:00'"))


async def test_a_revogacao_durante_a_reconferencia_vence(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """RN-154 — a corrida de verdade: o Google diz "ativa" e a revogação chega no meio."""
    await _vencida(sessao_da_api, marina)
    play.responder_com(compra(expira=datetime(2026, 11, 27, 3, 0, tzinfo=UTC)))
    play.ao_consultar = lambda: _revogar_por_fora(sessao_da_api)

    assert (await _perfil(cliente, marina))["pro"] is False


async def test_a_validacao_que_perde_a_corrida_responde_a_verdade(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """E a resposta da validação diz o que o banco diz — senão o app mostrava Pro a quem perdeu."""
    play.responder_com(compra())
    await _validar(cliente, marina)
    play.responder_com(compra(expira=datetime(2026, 11, 27, 3, 0, tzinfo=UTC)))
    play.ao_consultar = lambda: _revogar_por_fora(sessao_da_api)

    resposta = (await _validar(cliente, marina)).json()

    assert resposta["pro"] is False
    assert (await _perfil(cliente, marina))["pro"] is False


async def test_a_revalidacao_corrige_o_produto(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """O produto é o que o cancelamento manda ao Google (RN-093): errado, a exclusão trava."""
    play.responder_com(compra())
    await _validar(cliente, marina)
    play.responder_com(
        CompraDoPlay(
            produto="pro_anual",
            expira_em=datetime(2026, 9, 27, 3, 0, tzinfo=UTC),
            em_carencia=False,
            cancelada=False,
        )
    )

    await _validar(cliente, marina)

    assert (await _linha(sessao_da_api)).produto == "pro_anual"


async def test_assinatura_encerrada_nao_volta_nem_pela_validacao(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """RN-154 — revogada é revogada: a validação que corria junto não devolve o Pro.

    O cenário: o app valida o token, o Google responde "ativa" e, nesse meio-tempo, chega o
    aviso de revogação. Aplicar a resposta por cima da linha encerrada devolveria o Pro a quem
    foi reembolsado. Assinar de novo é outra compra, com outro token.
    """
    await _vencida(sessao_da_api, marina, conferida_em=AGORA, encerrada=True)
    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC)))

    perfil = (await _validar(cliente, marina)).json()

    assert perfil["pro"] is False


async def test_dentro_do_periodo_ninguem_pergunta(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """Quem está com o Pro em dia, ou nunca assinou, não custa uma chamada ao Google."""
    await _perfil(cliente, marina)
    play.responder_com(compra())
    await _validar(cliente, marina)

    await _perfil(cliente, marina)

    assert play.consultados == [TOKEN]


@pytest.mark.parametrize(("minutos", "pergunta"), [(14, False), (16, True)])
async def test_a_reconferencia_tem_freio(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    sessao_da_api: AsyncSession,
    minutos: int,
    pergunta: bool,
) -> None:
    """Uma pergunta por janela de 15 minutos, e não uma por requisição — o app faz várias."""
    await _vencida(
        sessao_da_api,
        marina,
        expira=AGORA - timedelta(hours=2),
        conferida_em=AGORA - timedelta(minutes=minutos),
    )
    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC)))

    perfil = await _perfil(cliente, marina)

    assert play.consultados == ([TOKEN] if pergunta else [])
    assert perfil["pro"] is pergunta


async def test_google_fora_do_ar_nao_concede_e_espera_a_janela(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """Sem resposta não há Pro novo — e a próxima requisição não insiste na mesma hora."""
    await _vencida(sessao_da_api, marina)
    play.responder_com(PlayIndisponivel("fora do ar"))

    assert (await _perfil(cliente, marina))["pro"] is False
    await _perfil(cliente, marina)

    assert play.consultados == [TOKEN]
    linha = await _linha(sessao_da_api)
    assert linha.conferida_em == AGORA
    assert linha.encerrada is False


async def test_assinatura_encerrada_nao_e_mais_consultada(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """Expirada de vez: marcada, e nenhuma requisição dali em diante pergunta ao Google."""
    await _vencida(sessao_da_api, marina)
    play.responder_com(CompraEncerrada("expirada"))

    assert (await _perfil(cliente, marina))["pro"] is False
    assert (await _linha(sessao_da_api)).encerrada is True

    # Mesmo com a janela vencida, a encerrada fica quieta.
    await sessao_da_api.execute(
        update(tabelas.Assinatura).values(conferida_em=AGORA - timedelta(days=1))
    )
    await sessao_da_api.commit()
    await _perfil(cliente, marina)

    assert play.consultados == [TOKEN]


async def test_suspensa_continua_sendo_conferida_e_volta(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """Pagamento recusado (`ON_HOLD`) não é o fim: quando o Google cobrar, o Pro volta."""
    await _vencida(sessao_da_api, marina, conferida_em=AGORA - timedelta(hours=1))
    play.responder_com(CompraInvalida("suspensa"))
    assert (await _perfil(cliente, marina))["pro"] is False
    assert (await _linha(sessao_da_api)).encerrada is False

    await sessao_da_api.execute(
        update(tabelas.Assinatura).values(conferida_em=AGORA - timedelta(hours=1))
    )
    await sessao_da_api.commit()
    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC), em_carencia=True))

    perfil = await _perfil(cliente, marina)
    assert perfil["pro"] is True
    assert perfil["em_carencia"] is True
    assert play.consultados == [TOKEN, TOKEN]


async def test_na_virada_a_resposta_velha_nao_segura_o_pro_por_15_minutos(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """O Google renova no vencimento, mas devolve a data nova minutos depois.

    Na primeira hora depois do vencimento, a pergunta é a cada minuto: com o freio de 15, quem
    abria o app logo após a virada recebia a data velha e ficava sem o Pro que acabou de pagar.
    """
    await _vencida(sessao_da_api, marina, conferida_em=AGORA - timedelta(minutes=2))
    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC)))

    assert (await _perfil(cliente, marina))["pro"] is True
    assert play.consultados == [TOKEN]


async def test_em_carencia_a_recuperacao_apaga_a_faixa(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """RN-143 — o cartão foi acertado no 2º dia: a faixa âmbar não espera o fim da carência."""
    await _vencida(
        sessao_da_api,
        marina,
        expira=AGORA + timedelta(days=5),
        em_carencia=True,
        conferida_em=AGORA - timedelta(hours=1),
    )
    play.responder_com(compra(expira=datetime(2026, 9, 27, 3, 0, tzinfo=UTC)))

    perfil = await _perfil(cliente, marina)

    assert perfil["em_carencia"] is False
    assert play.consultados == [TOKEN]


async def test_erro_inesperado_na_reconferencia_nao_derruba_as_rotas(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    sessao_da_api: AsyncSession,
    caplog: pytest.LogCaptureFixture,
) -> None:
    """Credencial do Play colada errada: o resto do app segue, e o erro vai para o log.

    Sem isto, todo ex-assinante tomava 500 em qualquer rota — e a cada requisição, porque o freio
    não era gravado nesse caminho.
    """
    await _vencida(sessao_da_api, marina)
    play.responder_com(KeyError("private_key"))

    assert (await cliente.get("/devedores", headers=marina.cabecalho)).status_code == 200
    assert (await cliente.get("/devedores", headers=marina.cabecalho)).status_code == 200

    assert play.consultados == [TOKEN]
    assert "reconferência da assinatura" in caplog.text


# ---------------------------------------------------------------------------
# RN-093 — excluir a conta cancela a renovação. Sem isso, a página de exclusão prometia o
# cancelamento e o servidor só apagava o usuário: o Google seguia cobrando por uma conta que não
# existia mais, e não sobrava ninguém que soubesse da assinatura.
# ---------------------------------------------------------------------------


async def _excluir(cliente: AsyncClient, conta: Conta) -> Response:
    return await cliente.post(
        "/auth/conta/excluir", json={"senha": "senha-boa"}, headers=conta.cabecalho
    )


async def test_excluir_com_pro_cancela_a_renovacao_antes(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    play.responder_com(compra())
    await _validar(cliente, marina)

    assert (await _excluir(cliente, marina)).status_code == 204
    assert play.cancelados == [TOKEN]


async def test_google_fora_do_ar_nao_apaga_a_conta(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """503, e a conta fica: apagar sem cancelar deixaria a pessoa pagando por nada."""
    play.responder_com(compra())
    await _validar(cliente, marina)
    play.falha_ao_cancelar = PlayIndisponivel("fora do ar")

    assert (await _excluir(cliente, marina)).status_code == 503
    entrada = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert entrada.status_code == 200


async def test_senha_errada_nao_cancela_nada(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado
) -> None:
    """A senha é conferida primeiro: ninguém cancela a assinatura alheia com um token roubado."""
    play.responder_com(compra())
    await _validar(cliente, marina)

    resposta = await cliente.post(
        "/auth/conta/excluir", json={"senha": "senha-errada"}, headers=marina.cabecalho
    )

    assert resposta.status_code == 422
    assert play.cancelados == []


async def test_assinatura_encerrada_nao_e_cancelada(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """O Google já disse que acabou: não há cobrança para impedir — e fora do ar não trava."""
    await _vencida(sessao_da_api, marina, conferida_em=AGORA, encerrada=True)
    play.falha_ao_cancelar = PlayIndisponivel("fora do ar")

    assert (await _excluir(cliente, marina)).status_code == 204
    assert play.cancelados == []


async def test_vencida_ou_suspensa_tambem_e_cancelada(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """A data no banco não diz quem ainda vai cobrar.

    Suspensa por falta de pagamento (`ON_HOLD`), a assinatura fica com `expira_em` no passado — e
    volta a cobrar quando o cartão é acertado. Recém-vencida, pode estar sendo renovada agora.
    """
    await _vencida(sessao_da_api, marina, conferida_em=AGORA)

    assert (await _excluir(cliente, marina)).status_code == 204
    assert play.cancelados == [TOKEN]


async def test_excluir_uma_conta_nao_cancela_a_assinatura_de_outra(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """Sem o filtro do dono, excluir uma conta cancelaria a renovação de todo mundo."""
    joao = await criar_conta(cliente, "joao@gmail.com")
    await _vencida(sessao_da_api, marina, conferida_em=AGORA)
    await _vencida(sessao_da_api, joao, conferida_em=AGORA, token="token-do-joao")

    assert (await _excluir(cliente, marina)).status_code == 204
    assert play.cancelados == [TOKEN]


async def test_recusa_do_google_libera_a_renovacao_ja_desligada(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """A pessoa cancelou no Play e depois excluiu a conta: não há cobrança para impedir.

    Sem isto, a exclusão respondia 503 até o fim do período já pago — semanas.
    """
    await _vencida(sessao_da_api, marina, conferida_em=AGORA)
    play.falha_ao_cancelar = CompraInvalida("400")
    play.responder_com(compra(cancelada=True))

    assert (await _excluir(cliente, marina)).status_code == 204


async def test_erro_inesperado_ao_cancelar_nao_apaga_e_deixa_rastro(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    sessao_da_api: AsyncSession,
    caplog: pytest.LogCaptureFixture,
) -> None:
    """Credencial colada errada: 503 em vez de 500, a conta fica e o token vai para o log."""
    await _vencida(sessao_da_api, marina, conferida_em=AGORA)
    play.falha_ao_cancelar = KeyError("private_key")

    assert (await _excluir(cliente, marina)).status_code == 503
    # O começo do token, que basta para achar a compra — nunca ele inteiro (vale Pro).
    assert f"pro_mensal/{TOKEN[:12]}" in caplog.text
    assert TOKEN not in caplog.text


async def test_recusa_do_google_libera_so_a_compra_encerrada(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, sessao_da_api: AsyncSession
) -> None:
    """400 no cancelamento: o servidor pergunta se a compra acabou antes de apagar a conta."""
    await _vencida(sessao_da_api, marina, conferida_em=AGORA)
    play.falha_ao_cancelar = CompraInvalida("400")
    play.responder_com(CompraEncerrada("expirada"))

    assert (await _excluir(cliente, marina)).status_code == 204


@pytest.mark.parametrize(
    "consulta",
    [compra(), CompraInvalida("suspensa"), PlayIndisponivel("fora do ar")],
    ids=["viva", "suspensa", "sem-resposta"],
)
async def test_recusa_do_google_sem_confirmar_o_fim_nao_apaga_e_deixa_rastro(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    sessao_da_api: AsyncSession,
    caplog: pytest.LogCaptureFixture,
    consulta: CompraDoPlay | Exception,
) -> None:
    """400 com a compra de pé (pacote errado, produto errado): calar apagaria a conta cobrando.

    A conta fica, a resposta é 503, e o log leva produto e token — o que alguém precisa para
    cancelar à mão.
    """
    await _vencida(sessao_da_api, marina, conferida_em=AGORA)
    play.falha_ao_cancelar = CompraInvalida("400")
    play.responder_com(consulta)

    assert (await _excluir(cliente, marina)).status_code == 503
    # O começo do token, que basta para achar a compra — nunca ele inteiro (vale Pro).
    assert f"pro_mensal/{TOKEN[:12]}" in caplog.text
    assert TOKEN not in caplog.text
    entrada = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert entrada.status_code == 200
