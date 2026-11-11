"""Acompanhamento pelos dois lados — RN-185 a RN-199, ponta a ponta contra o Postgres.

Marina empresta e convida; na lista dela a pessoa se chama "Carlos do bar", e a conta dele no Me
Deve é "Carlos Henrique Souza". Tudo que ele vê sai de rotas próprias, só de leitura.
"""

from __future__ import annotations

import hashlib
import uuid
from datetime import timedelta
from typing import Any

import pytest
from fastapi import FastAPI
from httpx import AsyncClient
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio.relogio import Relogio
from app.infra import tabelas
from app.infra.email import CorreioSilencioso, FalhaAoEnviar
from app.infra.limite import Limitador
from tests.api.conftest import Conta

_SENHA = "senha-boa"


async def _conta(cliente: AsyncClient, nome: str, email: str) -> Conta:
    resposta = await cliente.post(
        "/auth/cadastro", json={"nome": nome, "email": email, "senha": _SENHA}
    )
    assert resposta.status_code == 201, resposta.text
    return Conta(resposta.json())


@pytest.fixture
async def marina(cliente: AsyncClient) -> Conta:
    return await _conta(cliente, "Marina Alves", "marina@gmail.com")


@pytest.fixture
async def carlos(cliente: AsyncClient) -> Conta:
    return await _conta(cliente, "Carlos Henrique Souza", "carlos.h@gmail.com")


@pytest.fixture
async def zeca(cliente: AsyncClient) -> Conta:
    """Um terceiro, que não tem nada com ninguém."""
    return await _conta(cliente, "Zeca", "zeca@gmail.com")


async def _divida(
    cliente: AsyncClient,
    conta: Conta,
    nome: str = "Carlos do bar",
    valor: int = 45000,
    vence_em: str | None = "2026-08-15",
    descricao: str | None = "Conserto do carro",
) -> dict[str, Any]:
    resposta = await cliente.post(
        "/dividas",
        json={
            "nome": nome,
            "valor_centavos": valor,
            "emprestado_em": "2026-06-02",
            "vence_em": vence_em,
            "descricao": descricao,
        },
        headers=conta.cabecalho,
    )
    assert resposta.status_code == 201, resposta.text
    return dict(resposta.json())


async def _convidar(
    cliente: AsyncClient, conta: Conta, devedor_id: str, email: str | None = None
) -> dict[str, Any]:
    corpo = {"email": email} if email is not None else {}
    resposta = await cliente.post(
        f"/devedores/{devedor_id}/convite", json=corpo, headers=conta.cabecalho
    )
    assert resposta.status_code == 201, resposta.text
    return dict(resposta.json())


def _token(link: str) -> str:
    return link.split("/convite#", 1)[1]


async def _link(cliente: AsyncClient, conta: Conta, devedor_id: str) -> str:
    return _token((await _convidar(cliente, conta, devedor_id))["link"])


async def _aceitar(cliente: AsyncClient, conta: Conta, **pedido: str) -> dict[str, Any]:
    resposta = await cliente.post("/convites/aceitar", json=pedido, headers=conta.cabecalho)
    assert resposta.status_code == 200, resposta.text
    return dict(resposta.json())


async def _vincular(
    cliente: AsyncClient, dono: Conta, quem: Conta, nome: str = "Carlos do bar"
) -> dict[str, Any]:
    devedor = await _divida(cliente, dono, nome=nome)
    await _aceitar(cliente, quem, token=await _link(cliente, dono, devedor["id"]))
    return devedor


async def _estado(cliente: AsyncClient, conta: Conta, devedor_id: str) -> dict[str, Any]:
    resposta = await cliente.get(f"/devedores/{devedor_id}/acompanhamento", headers=conta.cabecalho)
    assert resposta.status_code == 200, resposta.text
    return dict(resposta.json())


async def _eu_devo(cliente: AsyncClient, conta: Conta) -> dict[str, Any]:
    resposta = await cliente.get("/acompanhando", headers=conta.cabecalho)
    assert resposta.status_code == 200, resposta.text
    return dict(resposta.json())


async def _indisponivel(cliente: AsyncClient, conta: Conta, rota: str, **pedido: Any) -> None:
    """RN-191 — a mesma resposta para todo convite que não serve."""
    resposta = await cliente.post(rota, json=pedido, headers=conta.cabecalho)
    assert resposta.status_code == 422, resposta.text
    assert resposta.json() == {
        "mensagem": "Este convite não está mais disponível",
        "campo": "convite",
        "regra": "RN-191",
    }


async def _confirmar_email(sessao: AsyncSession, conta: Conta, relogio: Relogio) -> None:
    await sessao.execute(
        update(tabelas.Usuario)
        .where(tabelas.Usuario.email == conta.email)
        .values(email_confirmado_em=relogio.agora())
    )


# ---------------------------------------------------------------------------
# Quem emprestou convida
# ---------------------------------------------------------------------------


async def test_convite_por_link_volta_com_o_token_no_fragmento_e_o_banco_so_guarda_o_hash(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession, relogio: Relogio
) -> None:
    """RN-186 e RN-188 — o link carrega o token depois do `#`; do token, só o hash fica.

    RN-198 — nada disso pede Pro: Marina nunca assinou.
    """
    devedor = await _divida(cliente, marina)
    criado = await _convidar(cliente, marina, devedor["id"])

    assert criado["por"] == "link"
    assert criado["link"].startswith("https://medeve.atoslogos.com/convite#")
    token = _token(criado["link"])
    guardado = await sessao_da_api.scalar(select(tabelas.Convite.token_hash))
    assert guardado == hashlib.sha256(token.encode()).hexdigest()
    assert token not in str(guardado)

    estado = await _estado(cliente, marina, devedor["id"])
    assert estado["estado"] == "convidado"
    assert estado["convite_por"] == "link"
    assert estado["convite_vale_ate"].startswith(
        (relogio.agora() + timedelta(days=7)).date().isoformat()
    )


async def test_convite_por_email_responde_igual_com_conta_ou_sem(
    cliente: AsyncClient, marina: Conta, carlos: Conta, correio: CorreioSilencioso
) -> None:
    """RN-186 e RN-187 — a resposta não diz quais e-mails usam o Me Deve, e não traz link."""
    com_conta = await _divida(cliente, marina)
    sem_conta = await _divida(cliente, marina, nome="Lúcia")

    a = await _convidar(cliente, marina, com_conta["id"], email=" Carlos.H@gmail.com ")
    b = await _convidar(cliente, marina, sem_conta["id"], email="ninguem@gmail.com")

    assert a == b
    assert a["por"] == "email" and a["link"] is None
    assert [destino for destino, _ in correio.convites] == [
        "carlos.h@gmail.com",
        "ninguem@gmail.com",
    ]
    assert (await _estado(cliente, marina, com_conta["id"]))["convite_por"] == "email"


async def test_email_invalido_no_convite_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    devedor = await _divida(cliente, marina)
    resposta = await cliente.post(
        f"/devedores/{devedor['id']}/convite",
        json={"email": "nao-e-email"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Digite um e-mail válido"


async def test_convite_por_email_responde_igual_mesmo_quando_o_envio_falha(
    cliente: AsyncClient, marina: Conta, correio: CorreioSilencioso, monkeypatch: pytest.MonkeyPatch
) -> None:
    """RN-187 — a falha do fornecedor não pode virar um 500 que só aparece para alguns."""

    async def falhar(*_: object, **__: object) -> None:
        raise FalhaAoEnviar("fora do ar")

    monkeypatch.setattr(correio, "enviar_convite", falhar)
    devedor = await _divida(cliente, marina)
    criado = await _convidar(cliente, marina, devedor["id"], email="carlos.h@gmail.com")
    assert criado["por"] == "email"


async def test_teto_diario_de_convites_por_email_e_o_link_continua_livre(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession, relogio: Relogio
) -> None:
    """RN-191 — cinco por dia, reenviar conta, e o link não manda e-mail."""
    devedor = await _divida(cliente, marina)
    await _convidar(cliente, marina, devedor["id"], email="a@gmail.com")
    for _ in range(4):
        reenvio = await cliente.post(
            f"/devedores/{devedor['id']}/convite/reenviar", headers=marina.cabecalho
        )
        assert reenvio.status_code == 201, reenvio.text
    assert (await _estado(cliente, marina, devedor["id"]))["convites_por_email_esgotados"] is True

    sexto = await cliente.post(
        f"/devedores/{devedor['id']}/convite",
        json={"email": "b@gmail.com"},
        headers=marina.cabecalho,
    )
    assert sexto.status_code == 422
    assert sexto.json()["regra"] == "RN-191"
    assert sexto.json()["campo"] == "email"

    assert (await _convidar(cliente, marina, devedor["id"]))["por"] == "link"

    # Os de ontem não contam: o dia é o civil de São Paulo.
    await sessao_da_api.execute(
        update(tabelas.Convite).values(criado_em=relogio.agora() - timedelta(days=1))
    )
    assert (await _convidar(cliente, marina, devedor["id"], email="c@gmail.com"))["por"] == "email"


async def test_reenviar_gera_link_novo_com_a_mesma_validade_e_derruba_o_anterior(
    cliente: AsyncClient, marina: Conta, carlos: Conta, correio: CorreioSilencioso
) -> None:
    """RN-188 — o servidor não guarda o link; reenviar é sempre outro token."""
    devedor = await _divida(cliente, marina)
    primeiro = await _convidar(cliente, marina, devedor["id"])

    reenvio = await cliente.post(
        f"/devedores/{devedor['id']}/convite/reenviar", headers=marina.cabecalho
    )
    assert reenvio.status_code == 201
    novo = reenvio.json()
    assert novo["vale_ate"] == primeiro["vale_ate"]
    assert novo["link"] != primeiro["link"]

    await _indisponivel(cliente, carlos, "/convites/previa", token=_token(primeiro["link"]))
    previa = await cliente.post(
        "/convites/previa", json={"token": _token(novo["link"])}, headers=carlos.cabecalho
    )
    assert previa.status_code == 200

    # Por e-mail, o reenvio vai para o mesmo endereço, que a tela nunca mostrou.
    await _convidar(cliente, marina, devedor["id"], email="carlos.h@gmail.com")
    await cliente.post(f"/devedores/{devedor['id']}/convite/reenviar", headers=marina.cabecalho)
    assert [d for d, _ in correio.convites] == ["carlos.h@gmail.com", "carlos.h@gmail.com"]
    assert correio.convites[0][1] != correio.convites[1][1]


async def test_reenviar_sem_convite_pendente_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-188."""
    devedor = await _divida(cliente, marina)
    resposta = await cliente.post(
        f"/devedores/{devedor['id']}/convite/reenviar", headers=marina.cabecalho
    )
    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-188"


async def test_um_convite_aberto_por_pessoa_e_cancelar_derruba_o_link(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-188 — o novo derruba o anterior; cancelar não deixa lembrança de expiração."""
    devedor = await _divida(cliente, marina)
    antigo = await _link(cliente, marina, devedor["id"])
    atual = await _link(cliente, marina, devedor["id"])
    await _indisponivel(cliente, carlos, "/convites/previa", token=antigo)

    resposta = await cliente.delete(f"/devedores/{devedor['id']}/convite", headers=marina.cabecalho)
    assert resposta.status_code == 204
    await _indisponivel(cliente, carlos, "/convites/aceitar", token=atual)
    estado = await _estado(cliente, marina, devedor["id"])
    assert estado["estado"] == "nenhum"
    assert estado["ultimo_convite_expirou_em"] is None


async def test_convite_expirado_volta_para_nenhum_com_a_lembranca(
    cliente: AsyncClient,
    marina: Conta,
    carlos: Conta,
    sessao_da_api: AsyncSession,
    relogio: Relogio,
) -> None:
    """RN-188 e RN-193 — sete dias e acabou; `47b` lembra "O último convite expirou em…"."""
    devedor = await _divida(cliente, marina)
    token = await _link(cliente, marina, devedor["id"])
    vencido = relogio.agora() - timedelta(minutes=1)
    await sessao_da_api.execute(update(tabelas.Convite).values(expira_em=vencido))

    await _indisponivel(cliente, carlos, "/convites/aceitar", token=token)
    estado = await _estado(cliente, marina, devedor["id"])
    assert estado["estado"] == "nenhum"
    assert estado["ultimo_convite_expirou_em"] is not None


# ---------------------------------------------------------------------------
# Quem deve abre e decide
# ---------------------------------------------------------------------------


async def test_previa_so_com_login_e_sem_valor_nenhum(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-189 — quem convidou e quantas dívidas; nada de valor, e nada sem login."""
    devedor = await _divida(cliente, marina)
    await _divida(cliente, marina, valor=18000, vence_em=None, descricao=None)
    token = await _link(cliente, marina, devedor["id"])

    assert (await cliente.post("/convites/previa", json={"token": token})).status_code == 401

    resposta = await cliente.post(
        "/convites/previa", json={"token": token}, headers=carlos.cabecalho
    )
    assert resposta.status_code == 200
    previa = resposta.json()
    assert previa["quem_convidou"] == "Marina Alves"
    assert previa["quantidade_de_dividas"] == 2
    assert previa["ja_acompanha"] is False
    assert set(previa) == {"quem_convidou", "quantidade_de_dividas", "ja_acompanha", "vale_ate"}


async def test_aceitar_liga_a_conta_e_as_dividas_futuras_tambem_aparecem(
    cliente: AsyncClient, marina: Conta, carlos: Conta, relogio: Relogio
) -> None:
    """RN-185 — o vínculo é com a pessoa, inclusive com o que for anotado depois."""
    devedor = await _divida(cliente, marina)
    aceito = await _aceitar(cliente, carlos, token=await _link(cliente, marina, devedor["id"]))
    assert aceito == {"quem_emprestou_id": marina.id, "nome": "Marina Alves"}

    estado = await _estado(cliente, marina, devedor["id"])
    assert estado["estado"] == "ativo"
    assert estado["nome_da_conta"] == "Carlos Henrique Souza"
    assert estado["desde"] is not None

    await _divida(cliente, marina, valor=18000, vence_em=None, descricao="Lanche e cerveja")
    (grupo,) = (await _eu_devo(cliente, carlos))["quem_emprestou"]
    assert grupo["quantidade_de_dividas"] == 2

    # Quem já acompanha não recebe outro convite pela mesma pessoa.
    de_novo = await cliente.post(
        f"/devedores/{devedor['id']}/convite", json={}, headers=marina.cabecalho
    )
    assert de_novo.status_code == 422
    assert de_novo.json()["regra"] == "RN-185"


async def test_convite_usado_ou_do_proprio_dono_ou_sem_token_tem_a_mesma_resposta(
    cliente: AsyncClient, marina: Conta, carlos: Conta, zeca: Conta
) -> None:
    """RN-191 — usado, do próprio dono e pedido vazio: o mesmo texto, sem pista do motivo."""
    devedor = await _divida(cliente, marina)
    token = await _link(cliente, marina, devedor["id"])

    await _indisponivel(cliente, marina, "/convites/aceitar", token=token)
    await _aceitar(cliente, carlos, token=token)
    await _indisponivel(cliente, zeca, "/convites/aceitar", token=token)
    await _indisponivel(cliente, zeca, "/convites/previa", token="nao-existe")
    await _indisponivel(cliente, zeca, "/convites/previa")


async def test_convite_por_email_so_serve_a_conta_daquele_email(
    cliente: AsyncClient, marina: Conta, carlos: Conta, zeca: Conta, correio: CorreioSilencioso
) -> None:
    """RN-190 — preso ao e-mail; e aceitar pelo link do próprio e-mail já prova o endereço."""
    devedor = await _divida(cliente, marina)
    await _convidar(cliente, marina, devedor["id"], email="carlos.h@gmail.com")
    token = _token(correio.convites[-1][1])
    # RN-188 — o link do e-mail leva a marca `e.`, e a API aceita o token com ela.
    assert token.startswith("e.") and "." not in token[2:]

    await _indisponivel(cliente, zeca, "/convites/aceitar", token=token)
    await _aceitar(cliente, carlos, token=token)

    perfil = await cliente.get("/configuracoes", headers=carlos.cabecalho)
    assert perfil.json()["email_confirmado"] is True


async def test_quem_aceita_um_link_qualquer_nao_tem_o_email_provado(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-190 — o link por fora não passou pela caixa de entrada de ninguém."""
    await _vincular(cliente, marina, carlos)
    perfil = await cliente.get("/configuracoes", headers=carlos.cabecalho)
    assert perfil.json()["email_confirmado"] is False


async def test_recusar_some_so_para_quem_recusou(
    cliente: AsyncClient,
    marina: Conta,
    carlos: Conta,
    correio: CorreioSilencioso,
    sessao_da_api: AsyncSession,
    relogio: Relogio,
) -> None:
    """RN-187 — Marina segue vendo "pendente" até expirar; Carlos vê "Você recusou"."""
    await _confirmar_email(sessao_da_api, carlos, relogio)
    devedor = await _divida(cliente, marina)
    await _convidar(cliente, marina, devedor["id"], email="carlos.h@gmail.com")
    token = _token(correio.convites[-1][1])

    resposta = await cliente.post(
        "/convites/recusar", json={"token": token}, headers=carlos.cabecalho
    )
    assert resposta.status_code == 204

    assert (await _estado(cliente, marina, devedor["id"]))["estado"] == "convidado"
    (cartao,) = (await cliente.get("/notificacoes", headers=carlos.cabecalho)).json()["convites"]
    assert cartao["estado"] == "recusado"
    await _indisponivel(cliente, carlos, "/convites/aceitar", token=token)

    # Recusar o que não serve não é erro: não há o que recusar.
    de_novo = await cliente.post(
        "/convites/recusar", json={"token": token}, headers=carlos.cabecalho
    )
    assert de_novo.status_code == 204


async def test_recusar_um_link_por_fora_nao_trava_o_convite_para_outro(
    cliente: AsyncClient, marina: Conta, carlos: Conta, zeca: Conta
) -> None:
    """RN-187 — o link não é de ninguém até alguém aceitar; recusar é só sair dele."""
    devedor = await _divida(cliente, marina)
    token = await _link(cliente, marina, devedor["id"])
    recusa = await cliente.post("/convites/recusar", json={"token": token}, headers=zeca.cabecalho)
    assert recusa.status_code == 204
    await _aceitar(cliente, carlos, token=token)


# ---------------------------------------------------------------------------
# Prova do e-mail e notificações
# ---------------------------------------------------------------------------


async def test_sem_o_email_provado_as_notificacoes_nao_dizem_se_ha_convite(
    cliente: AsyncClient, marina: Conta, carlos: Conta, zeca: Conta
) -> None:
    """RN-190 — com convite ou sem, a resposta é a mesma, e o id sozinho não abre nada."""
    devedor = await _divida(cliente, marina)
    await _convidar(cliente, marina, devedor["id"], email="carlos.h@gmail.com")

    com = (await cliente.get("/notificacoes", headers=carlos.cabecalho)).json()
    sem = (await cliente.get("/notificacoes", headers=zeca.cabecalho)).json()
    assert com == sem == {"email_confirmado": False, "novas": 0, "convites": []}


async def test_codigo_certo_prova_o_email_e_o_convite_abre_pela_notificacao(
    cliente: AsyncClient, marina: Conta, carlos: Conta, correio: CorreioSilencioso
) -> None:
    """RN-190 — 6 números pelo e-mail; com eles, o convite aparece e abre pelo id."""
    devedor = await _divida(cliente, marina)
    await _convidar(cliente, marina, devedor["id"], email="carlos.h@gmail.com")

    pedido = await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)
    assert pedido.status_code == 204
    destino, codigo = correio.codigos[-1]
    assert destino == "carlos.h@gmail.com"
    assert len(codigo) == 6 and codigo.isdigit()

    confirmado = await cliente.post(
        "/conta/email/confirmar", json={"codigo": codigo}, headers=carlos.cabecalho
    )
    assert confirmado.status_code == 204

    notificacoes = (await cliente.get("/notificacoes", headers=carlos.cabecalho)).json()
    assert notificacoes["email_confirmado"] is True
    assert notificacoes["novas"] == 1
    (cartao,) = notificacoes["convites"]
    assert cartao["quem_convidou"] == "Marina Alves"
    assert cartao["estado"] == "pendente"
    assert set(cartao) == {"id", "quem_convidou", "criado_em", "vale_ate", "estado", "resolvido_em"}

    previa = await cliente.post(
        "/convites/previa", json={"convite_id": cartao["id"]}, headers=carlos.cabecalho
    )
    assert previa.status_code == 200
    await _aceitar(cliente, carlos, convite_id=cartao["id"])

    # Já provado: pedir outro código não manda nada.
    assert (await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)).status_code == 204
    assert len(correio.codigos) == 1


async def test_o_id_do_convite_nao_abre_convite_de_outro_email(
    cliente: AsyncClient,
    marina: Conta,
    zeca: Conta,
    correio: CorreioSilencioso,
    sessao_da_api: AsyncSession,
    relogio: Relogio,
) -> None:
    """RN-190 — pelo id, só o convite que foi para o e-mail provado desta conta."""
    await _confirmar_email(sessao_da_api, zeca, relogio)
    devedor = await _divida(cliente, marina)
    await _convidar(cliente, marina, devedor["id"], email="carlos.h@gmail.com")
    convite_id = await sessao_da_api.scalar(select(tabelas.Convite.id))
    await _indisponivel(cliente, zeca, "/convites/previa", convite_id=str(convite_id))


async def test_codigo_errado_conta_e_o_quinto_erro_mata_o_codigo(
    cliente: AsyncClient, carlos: Conta, correio: CorreioSilencioso
) -> None:
    """RN-190 — o quinto erro já mata o código, e nem o certo serve mais."""
    await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)
    _, codigo = correio.codigos[-1]
    errado = "000000" if codigo != "000000" else "111111"

    for _ in range(4):
        resposta = await cliente.post(
            "/conta/email/confirmar", json={"codigo": errado}, headers=carlos.cabecalho
        )
        assert resposta.status_code == 422
        assert resposta.json()["mensagem"] == "Código errado. Confira e tente de novo."
        assert resposta.json()["campo"] == "codigo"

    # `48f` — sem `campo`: o app sabe que não há o que redigitar.
    morto = {
        "mensagem": "Muitas tentativas. Peça um código novo.",
        "campo": None,
        "regra": "RN-190",
    }
    quinto = await cliente.post(
        "/conta/email/confirmar", json={"codigo": errado}, headers=carlos.cabecalho
    )
    assert quinto.json() == morto
    travado = await cliente.post(
        "/conta/email/confirmar", json={"codigo": codigo}, headers=carlos.cabecalho
    )
    assert travado.json() == morto


async def test_codigo_vencido_e_pedido_cedo_demais(
    cliente: AsyncClient,
    carlos: Conta,
    correio: CorreioSilencioso,
    sessao_da_api: AsyncSession,
    relogio: Relogio,
) -> None:
    """RN-190 — 15 minutos de vida, e um minuto entre um pedido e outro."""
    await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)
    cedo = await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)
    assert cedo.status_code == 422
    assert cedo.json()["mensagem"] == "Espere um pouco antes de pedir outro código."

    _, codigo = correio.codigos[-1]
    await sessao_da_api.execute(
        update(tabelas.CodigoDeConfirmacao).values(
            expira_em=relogio.agora() - timedelta(seconds=1),
            criado_em=relogio.agora() - timedelta(minutes=16),
        )
    )
    vencido = await cliente.post(
        "/conta/email/confirmar", json={"codigo": codigo}, headers=carlos.cabecalho
    )
    assert vencido.json()["mensagem"] == "Esse código expirou. Peça um novo."
    assert vencido.json()["campo"] is None

    # Passado o minuto, um código novo derruba o anterior.
    assert (await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)).status_code == 204
    assert len(correio.codigos) == 2


async def test_codigo_que_nao_sai_avisa_a_pessoa(
    cliente: AsyncClient,
    carlos: Conta,
    correio: CorreioSilencioso,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """RN-190 — o e-mail é da própria conta: aqui não há o que esconder."""

    async def falhar(*_: object, **__: object) -> None:
        raise FalhaAoEnviar("fora do ar")

    monkeypatch.setattr(correio, "enviar_codigo", falhar)
    resposta = await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)
    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-190"


async def test_historico_de_notificacoes_e_o_ponto_do_sino(
    cliente: AsyncClient,
    marina: Conta,
    zeca: Conta,
    carlos: Conta,
    correio: CorreioSilencioso,
    sessao_da_api: AsyncSession,
    relogio: Relogio,
) -> None:
    """RN-197 — um cartão por pessoa, com o estado de cada um; ver Notificações apaga o ponto."""
    await _confirmar_email(sessao_da_api, carlos, relogio)
    email = "carlos.h@gmail.com"
    pendente = await _divida(cliente, marina, nome="Carlos do bar")
    cancelado = await _divida(cliente, marina, nome="Carlinhos")
    expirado = await _divida(cliente, zeca, nome="Carlão")
    aceito = await _divida(cliente, zeca, nome="Carlos")

    await _convidar(cliente, marina, pendente["id"], email=email)
    # Reenviado: continua um cartão só.
    await cliente.post(f"/devedores/{pendente['id']}/convite/reenviar", headers=marina.cabecalho)
    await _convidar(cliente, marina, cancelado["id"], email=email)
    await cliente.delete(f"/devedores/{cancelado['id']}/convite", headers=marina.cabecalho)
    await _convidar(cliente, zeca, expirado["id"], email=email)
    await sessao_da_api.execute(
        update(tabelas.Convite)
        .where(tabelas.Convite.devedor_id == uuid.UUID(expirado["id"]))
        .values(expira_em=relogio.agora() - timedelta(minutes=1))
    )
    await _convidar(cliente, zeca, aceito["id"], email=email)
    await _aceitar(cliente, carlos, token=_token(correio.convites[-1][1]))
    # E o convite que Carlos mandou para o próprio e-mail não vira notificação dele.
    proprio = await _divida(cliente, carlos, nome="Eu mesmo")
    await _convidar(cliente, carlos, proprio["id"], email=email)

    lidas = (await cliente.get("/notificacoes", headers=carlos.cabecalho)).json()
    estados = [c["estado"] for c in lidas["convites"]]
    assert estados[0] == "pendente"
    assert sorted(estados) == ["aceito", "expirou", "indisponivel", "pendente"]
    assert lidas["novas"] == 1
    assert all(c["resolvido_em"] for c in lidas["convites"][1:])

    vistas = await cliente.post("/notificacoes/vistas", headers=carlos.cabecalho)
    assert vistas.status_code == 204
    assert (await cliente.get("/notificacoes", headers=carlos.cabecalho)).json()["novas"] == 0


# ---------------------------------------------------------------------------
# "Eu devo" — só leitura
# ---------------------------------------------------------------------------


async def test_quem_deve_ve_os_numeros_sem_a_observacao_nem_o_apelido(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-192 — valor, datas, status e pagamentos; nunca "Conserto do carro" nem "Carlos do bar"."""
    devedor = await _vincular(cliente, marina, carlos)
    pago = await cliente.post(
        f"/devedores/{devedor['id']}/pagamentos",
        json={"valor_centavos": 10000, "pago_em": "2026-07-12"},
        headers=marina.cabecalho,
    )
    desfeito = await cliente.post(
        f"/devedores/{devedor['id']}/pagamentos",
        json={"valor_centavos": 5000, "pago_em": "2026-08-20"},
        headers=marina.cabecalho,
    )
    await cliente.post(
        f"/journal/{desfeito.json()['desfazer']['journal_id']}/desfazer", headers=marina.cabecalho
    )

    eu_devo = await _eu_devo(cliente, carlos)
    texto = str(eu_devo)
    assert "Conserto do carro" not in texto
    assert "Carlos do bar" not in texto
    assert devedor["id"] not in texto
    assert "descricao" not in texto

    (grupo,) = eu_devo["quem_emprestou"]
    assert grupo["id"] == marina.id
    assert grupo["nome"] == "Marina Alves"
    assert grupo["inicial"] == "M"
    assert grupo["status"] == "atrasada"
    assert grupo["total_aberto_formatado"] == "R$ 350,00"
    assert grupo["dias_para_vencer"] == (-12)
    (divida,) = grupo["dividas"]
    assert divida["id"] == pago.json()["devedor"]["dividas"][0]["id"]
    # O desfeito não aparece (RN-032).
    assert [p["valor_centavos"] for p in divida["pagamentos"]] == [10000]
    assert eu_devo["avisos"] == []


async def test_quem_deve_nao_escreve_em_nada_da_divida(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-194 — para quem acompanha, as rotas do dono continuam respondendo 404."""
    devedor = await _vincular(cliente, marina, carlos)
    divida_id = devedor["dividas"][0]["id"]
    tentativas = [
        ("GET", f"/devedores/{devedor['id']}", None),
        (
            "POST",
            f"/devedores/{devedor['id']}/pagamentos",
            {"valor_centavos": 100, "pago_em": "2026-08-27"},
        ),
        ("PATCH", f"/dividas/{divida_id}", {"valor_centavos": 1}),
        ("DELETE", f"/dividas/{divida_id}", None),
        ("POST", f"/devedores/{devedor['id']}/convite", {}),
        ("GET", f"/devedores/{devedor['id']}/acompanhamento", None),
    ]
    for metodo, rota, corpo in tentativas:
        resposta = await cliente.request(metodo, rota, json=corpo, headers=carlos.cabecalho)
        assert resposta.status_code == 404, f"{metodo} {rota}"


async def test_terceiro_nao_alcanca_o_acompanhamento_de_ninguem(
    cliente: AsyncClient, marina: Conta, carlos: Conta, zeca: Conta
) -> None:
    """RN-194 — a posse das rotas de quem deve, que a varredura geral não monta."""
    devedor = await _vincular(cliente, marina, carlos)
    await cliente.delete(f"/devedores/{devedor['id']}", headers=marina.cabecalho)
    (aviso,) = (await _eu_devo(cliente, carlos))["avisos"]

    assert (await _eu_devo(cliente, zeca)) == {"quem_emprestou": [], "avisos": []}
    sair = await cliente.delete(f"/acompanhando/{marina.id}", headers=zeca.cabecalho)
    assert sair.status_code == 404
    dispensar = await cliente.delete(f"/acompanhando/avisos/{aviso['id']}", headers=zeca.cabecalho)
    assert dispensar.status_code == 404
    assert len((await _eu_devo(cliente, carlos))["avisos"]) == 1


async def test_ordem_de_eu_devo_atraso_primeiro_e_divida_sem_prazo(
    cliente: AsyncClient, marina: Conta, zeca: Conta, carlos: Conta
) -> None:
    """RN-199 — uma linha por quem emprestou, atraso primeiro."""
    em_dia = await _divida(cliente, marina, vence_em=None, descricao=None)
    await _aceitar(cliente, carlos, token=await _link(cliente, marina, em_dia["id"]))
    await _vincular(cliente, zeca, carlos)

    grupos = (await _eu_devo(cliente, carlos))["quem_emprestou"]
    assert [g["nome"] for g in grupos] == ["Zeca", "Marina Alves"]
    assert grupos[1]["dias_para_vencer"] is None
    assert grupos[1]["status"] == "em_dia"


# ---------------------------------------------------------------------------
# Duas pessoas da lista, uma conta só
# ---------------------------------------------------------------------------


async def test_duas_pessoas_da_lista_viram_uma_linha_so_para_quem_deve(
    cliente: AsyncClient, marina: Conta, carlos: Conta, zeca: Conta
) -> None:
    """RN-199 — Marina vê dois vínculos; Carlos vê uma linha "Marina Alves"."""
    bar = await _vincular(cliente, marina, carlos, nome="Carlos do bar")
    carlinhos = await _divida(cliente, marina, nome="Carlinhos", valor=12000)
    token = await _link(cliente, marina, carlinhos["id"])
    previa = await cliente.post("/convites/previa", json={"token": token}, headers=carlos.cabecalho)
    assert previa.json()["ja_acompanha"] is True
    await _aceitar(cliente, carlos, token=token)

    (grupo,) = (await _eu_devo(cliente, carlos))["quem_emprestou"]
    assert grupo["quantidade_de_dividas"] == 2
    assert (await _estado(cliente, marina, bar["id"]))["tambem_acompanha"] == ["Carlinhos"]

    # Marina para só um: a linha fica, sem faixa.
    await cliente.delete(f"/devedores/{carlinhos['id']}/acompanhamento", headers=marina.cabecalho)
    eu_devo = await _eu_devo(cliente, carlos)
    assert eu_devo["quem_emprestou"][0]["quantidade_de_dividas"] == 1
    assert eu_devo["avisos"] == []

    # Parar o último acaba com a linha, e aí sim vem a faixa.
    await cliente.delete(f"/devedores/{bar['id']}/acompanhamento", headers=marina.cabecalho)
    eu_devo = await _eu_devo(cliente, carlos)
    assert eu_devo["quem_emprestou"] == []
    assert [a["nome"] for a in eu_devo["avisos"]] == ["Marina Alves"]


async def test_quem_deve_sai_de_todos_os_vinculos_com_quem_emprestou(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-199 e RN-195 — uma linha, uma saída; nada é apagado, e Marina vê de quem era."""
    bar = await _vincular(cliente, marina, carlos, nome="Carlos do bar")
    carlinhos = await _vincular(cliente, marina, carlos, nome="Carlinhos")

    sair = await cliente.delete(f"/acompanhando/{marina.id}", headers=carlos.cabecalho)
    assert sair.status_code == 204
    assert await _eu_devo(cliente, carlos) == {"quem_emprestou": [], "avisos": []}

    for devedor in (bar, carlinhos):
        estado = await _estado(cliente, marina, devedor["id"])
        assert estado["estado"] == "nenhum"
        assert estado["encerrado_nome"] == "Carlos Henrique Souza"
        assert estado["encerrado_em"] is not None
    detalhe = await cliente.get(f"/devedores/{bar['id']}", headers=marina.cabecalho)
    assert detalhe.json()["total_emprestado_centavos"] == 45000

    # Um convite novo apaga a lembrança.
    await _convidar(cliente, marina, bar["id"])
    assert (await _estado(cliente, marina, bar["id"]))["encerrado_nome"] is None


async def test_parar_de_compartilhar_sem_vinculo_nao_e_erro(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-195 — o toque repetido não quebra nada."""
    devedor = await _divida(cliente, marina)
    resposta = await cliente.delete(
        f"/devedores/{devedor['id']}/acompanhamento", headers=marina.cabecalho
    )
    assert resposta.status_code == 204


# ---------------------------------------------------------------------------
# Quando um dos lados some
# ---------------------------------------------------------------------------


async def test_apagar_a_pessoa_avisa_quem_acompanhava_uma_vez(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-196 — a faixa de `50g` aparece até o ✕."""
    devedor = await _vincular(cliente, marina, carlos)
    await cliente.delete(f"/devedores/{devedor['id']}", headers=marina.cabecalho)

    (aviso,) = (await _eu_devo(cliente, carlos))["avisos"]
    assert aviso["nome"] == "Marina Alves"
    dispensado = await cliente.delete(
        f"/acompanhando/avisos/{aviso['id']}", headers=carlos.cabecalho
    )
    assert dispensado.status_code == 204
    assert (await _eu_devo(cliente, carlos))["avisos"] == []


async def test_quem_emprestou_exclui_a_conta_e_quem_deve_fica_sabendo(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-196 — estende RN-092: a conta sai e o outro lado ganha a faixa."""
    await _vincular(cliente, marina, carlos)
    excluir = await cliente.post(
        "/auth/conta/excluir", json={"senha": _SENHA}, headers=marina.cabecalho
    )
    assert excluir.status_code == 204

    eu_devo = await _eu_devo(cliente, carlos)
    assert eu_devo["quem_emprestou"] == []
    assert [a["nome"] for a in eu_devo["avisos"]] == ["Marina Alves"]


async def test_quem_deve_exclui_a_conta_e_as_dividas_de_quem_emprestou_ficam(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-196 — o vínculo volta a `nenhum`, com o nome guardado; nada de Marina some."""
    devedor = await _vincular(cliente, marina, carlos)
    excluir = await cliente.post(
        "/auth/conta/excluir", json={"senha": _SENHA}, headers=carlos.cabecalho
    )
    assert excluir.status_code == 204

    estado = await _estado(cliente, marina, devedor["id"])
    assert estado["estado"] == "nenhum"
    assert estado["encerrado_nome"] == "Carlos Henrique Souza"
    detalhe = await cliente.get(f"/devedores/{devedor['id']}", headers=marina.cabecalho)
    assert detalhe.status_code == 200


async def test_voltar_a_acompanhar_tira_a_faixa_daquela_pessoa(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-196 — "Marina parou de compartilhar" não convive com a linha de Marina de volta."""
    devedor = await _vincular(cliente, marina, carlos)
    await cliente.delete(f"/devedores/{devedor['id']}/acompanhamento", headers=marina.cabecalho)
    assert len((await _eu_devo(cliente, carlos))["avisos"]) == 1

    await _aceitar(cliente, carlos, token=await _link(cliente, marina, devedor["id"]))
    eu_devo = await _eu_devo(cliente, carlos)
    assert eu_devo["avisos"] == []
    assert len(eu_devo["quem_emprestou"]) == 1


async def test_levar_a_ultima_divida_para_outra_pessoa_tambem_avisa(
    cliente: AsyncClient, marina: Conta, carlos: Conta
) -> None:
    """RN-196 — "Trocar" a pessoa da última dívida apaga a de antes, e o vínculo acaba junto."""
    devedor = await _vincular(cliente, marina, carlos)
    outra = await _divida(cliente, marina, nome="Outra pessoa")
    movida = await cliente.patch(
        f"/dividas/{devedor['dividas'][0]['id']}",
        json={"devedor_id": outra["id"]},
        headers=marina.cabecalho,
    )
    assert movida.status_code == 200, movida.text

    eu_devo = await _eu_devo(cliente, carlos)
    assert eu_devo["quem_emprestou"] == []
    assert [a["nome"] for a in eu_devo["avisos"]] == ["Marina Alves"]


async def test_codigos_tem_teto_por_dia(
    cliente: AsyncClient,
    aplicacao: FastAPI,
    carlos: Conta,
    correio: CorreioSilencioso,
    sessao_da_api: AsyncSession,
    relogio: Relogio,
) -> None:
    """RN-190 — cinco por dia: uma conta com o e-mail de outra não vira disparador contra ela."""
    for _ in range(5):
        assert (
            await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)
        ).status_code == 204
        # Passa o minuto de espera entre um pedido e outro.
        await sessao_da_api.execute(
            update(tabelas.CodigoDeConfirmacao).values(
                criado_em=tabelas.CodigoDeConfirmacao.criado_em - timedelta(minutes=2)
            )
        )
    # O teto por origem (RN-165) chega antes; zerado, o que sobra é o teto da conta.
    assert (await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)).status_code == 429
    aplicacao.state.limitador = Limitador()
    sexto = await cliente.post("/conta/email/codigo", headers=carlos.cabecalho)
    assert sexto.status_code == 422
    assert sexto.json()["mensagem"] == (
        "Você já pediu códigos demais hoje. Amanhã dá pra pedir de novo."
    )
    assert len(correio.codigos) == 5
