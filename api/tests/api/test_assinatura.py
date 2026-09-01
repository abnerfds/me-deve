"""A validação da compra do Play (RN-140 a RN-143), pela rota.

O verificador é roteirizado: o que se prova aqui é o que o servidor faz com a resposta da loja
— e que o cliente nunca decide nada sozinho.
"""

from __future__ import annotations

from datetime import UTC, datetime

from httpx import AsyncClient, Response
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.infra import tabelas
from app.infra.play import CompraDoPlay, CompraInvalida, PlayIndisponivel
from tests.api.conftest import Conta, VerificadorRoteirizado, criar_conta

TOKEN = "token-do-play"


def compra(
    *,
    expira: datetime = datetime(2026, 9, 27, 3, 0, tzinfo=UTC),
    em_carencia: bool = False,
    cancelada: bool = False,
) -> CompraDoPlay:
    return CompraDoPlay(
        produto="pro_mensal",
        expira_em=expira,
        em_carencia=em_carencia,
        cancelada=cancelada,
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
