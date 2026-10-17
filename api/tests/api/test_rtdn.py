"""Os avisos do Play (RTDN) pela rota: o que cada um faz com a assinatura.

A conferência do token OIDC tem teste próprio (`tests/unidade/test_rtdn.py`); aqui ela é trocada
por uma roteirizada, e o que se prova é o efeito do aviso na conta.
"""

from __future__ import annotations

import base64
import json
import uuid
from datetime import UTC, datetime
from typing import Any

import pytest
from fastapi import FastAPI
from httpx import AsyncClient, Response
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.dependencias import obter_conferente_do_play
from app.infra import tabelas
from app.infra.play import CompraDoPlay, CompraEncerrada, CompraInvalida, PlayIndisponivel
from app.infra.rtdn import EmpurraoRecusado
from tests.api.conftest import Conta, VerificadorRoteirizado

TOKEN = "token-do-play"
PACOTE = "br.com.medeve.app"


class ConferenteRoteirizado:
    def __init__(self) -> None:
        self.falha: Exception | None = None
        self.recebidos: list[str | None] = []

    async def conferir(self, autorizacao: str | None) -> None:
        self.recebidos.append(autorizacao)
        if self.falha is not None:
            raise self.falha


@pytest.fixture
def pubsub(aplicacao: FastAPI) -> ConferenteRoteirizado:
    conferente = ConferenteRoteirizado()
    aplicacao.dependency_overrides[obter_conferente_do_play] = lambda: conferente
    return conferente


def _compra(expira: datetime = datetime(2026, 9, 27, 3, 0, tzinfo=UTC)) -> CompraDoPlay:
    return CompraDoPlay(produto="pro_mensal", expira_em=expira, em_carencia=False, cancelada=False)


async def _assinar(cliente: AsyncClient, conta: Conta, play: VerificadorRoteirizado) -> None:
    play.responder_com(_compra())
    resposta = await cliente.post(
        "/assinatura/validar",
        json={"token_de_compra": TOKEN, "produto": "pro_mensal"},
        headers=conta.cabecalho,
    )
    assert resposta.json()["pro"] is True


async def _avisar(cliente: AsyncClient, dados: Any) -> Response:
    corpo = {"message": {"data": base64.b64encode(json.dumps(dados).encode()).decode()}}
    return await cliente.post(
        "/play/notificacoes", json=corpo, headers={"Authorization": "Bearer do-pubsub"}
    )


def _de_assinatura(tipo: int, token: str = TOKEN, pacote: str = PACOTE) -> dict[str, Any]:
    return {
        "packageName": pacote,
        "subscriptionNotification": {"notificationType": tipo, "purchaseToken": token},
    }


async def _pro(cliente: AsyncClient, conta: Conta) -> bool:
    return bool((await cliente.get("/configuracoes", headers=conta.cabecalho)).json()["pro"])


async def test_reembolso_com_corte_acaba_com_o_pro_na_hora(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    pubsub: ConferenteRoteirizado,
    sessao_da_api: AsyncSession,
) -> None:
    """Sem o aviso, o reembolsado seguia Pro até o fim do mês que devolveram a ele."""
    await _assinar(cliente, marina, play)

    assert (await _avisar(cliente, _de_assinatura(12))).status_code == 204

    assert await _pro(cliente, marina) is False
    linha = await sessao_da_api.scalar(select(tabelas.Assinatura))
    assert linha is not None
    await sessao_da_api.refresh(linha)
    assert linha.encerrada is True
    # A revogação não pergunta ao Google: a consulta nunca encurta `pro_ate` (RN-141).
    assert play.consultados == [TOKEN]
    assert pubsub.recebidos == ["Bearer do-pubsub"]


async def test_compra_anulada_so_reconfere_e_nao_tira_mes_pago(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, pubsub: ConferenteRoteirizado
) -> None:
    """A anulação é por ordem: a contestação de uma cobrança antiga não corta o mês em curso.

    O Google segue dizendo que a assinatura está ativa, e o Pro fica. O corte de verdade chega
    como `SUBSCRIPTION_REVOKED`.
    """
    await _assinar(cliente, marina, play)
    anulada = {
        "packageName": PACOTE,
        "voidedPurchaseNotification": {"productType": 1, "purchaseToken": TOKEN},
    }

    assert (await _avisar(cliente, anulada)).status_code == 204
    assert await _pro(cliente, marina) is True
    assert play.consultados == [TOKEN, TOKEN]


async def test_revogar_uma_compra_antiga_nao_derruba_a_assinatura_nova(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    pubsub: ConferenteRoteirizado,
    sessao_da_api: AsyncSession,
) -> None:
    """O REVOKED da compra anterior, reentregue depois de a pessoa assinar de novo."""
    sessao_da_api.add(
        tabelas.Assinatura(
            id=uuid.uuid4(),
            usuario_id=uuid.UUID(marina.id),
            token_de_compra="token-antigo",
            produto="pro_mensal",
            inicia_em=datetime(2026, 6, 1, tzinfo=UTC),
            expira_em=datetime(2026, 7, 1, tzinfo=UTC),
            em_carencia=False,
        )
    )
    await sessao_da_api.commit()
    await _assinar(cliente, marina, play)

    assert (await _avisar(cliente, _de_assinatura(12, token="token-antigo"))).status_code == 204
    assert await _pro(cliente, marina) is True


async def test_qualquer_outro_aviso_e_a_ocasiao_de_reconferir(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, pubsub: ConferenteRoteirizado
) -> None:
    """Renovou: o servidor pergunta ao Google e grava a data nova, sem esperar o vencimento."""
    await _assinar(cliente, marina, play)
    play.responder_com(_compra(expira=datetime(2026, 10, 27, 3, 0, tzinfo=UTC)))

    assert (await _avisar(cliente, _de_assinatura(2))).status_code == 204

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["pro_ate"].startswith("2026-10-27")
    assert play.consultados == [TOKEN, TOKEN]


async def test_aviso_de_compra_encerrada_marca_a_assinatura(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    pubsub: ConferenteRoteirizado,
    sessao_da_api: AsyncSession,
) -> None:
    await _assinar(cliente, marina, play)
    play.responder_com(CompraEncerrada("expirada"))

    assert (await _avisar(cliente, _de_assinatura(13))).status_code == 204

    linha = await sessao_da_api.scalar(select(tabelas.Assinatura))
    assert linha is not None
    await sessao_da_api.refresh(linha)
    assert linha.encerrada is True


@pytest.mark.parametrize(
    "dados",
    [
        _de_assinatura(2, token="token-que-o-servidor-nao-conhece"),
        _de_assinatura(12, pacote="outro.app"),
        {"packageName": PACOTE, "testNotification": {"version": "1.0"}},
    ],
    ids=["compra-desconhecida", "outro-app", "teste-do-console"],
)
async def test_aviso_sem_o_que_fazer_e_aceito_e_nao_muda_nada(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    pubsub: ConferenteRoteirizado,
    dados: dict[str, Any],
) -> None:
    """204: o Pub/Sub reenviaria para sempre o que não recebe 2xx."""
    await _assinar(cliente, marina, play)

    assert (await _avisar(cliente, dados)).status_code == 204
    assert await _pro(cliente, marina) is True
    assert play.consultados == [TOKEN]


async def test_corpo_que_nao_e_json_e_aceito(
    cliente: AsyncClient, pubsub: ConferenteRoteirizado
) -> None:
    resposta = await cliente.post(
        "/play/notificacoes", content=b"lixo", headers={"Authorization": "Bearer x"}
    )
    assert resposta.status_code == 204


async def test_quem_nao_e_o_pubsub_nao_corta_o_pro_de_ninguem(
    cliente: AsyncClient, marina: Conta, play: VerificadorRoteirizado, pubsub: ConferenteRoteirizado
) -> None:
    """Sem a conferência, qualquer um mandaria "revogada" com o token de outra pessoa."""
    await _assinar(cliente, marina, play)
    pubsub.falha = EmpurraoRecusado("token de outro")

    assert (await _avisar(cliente, _de_assinatura(12))).status_code == 401
    assert await _pro(cliente, marina) is True


@pytest.mark.parametrize("onde", ["chaves", "consulta"])
async def test_google_fora_do_ar_pede_o_aviso_de_novo(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    pubsub: ConferenteRoteirizado,
    onde: str,
) -> None:
    """503 — o Pub/Sub reenvia, e o aviso não se perde."""
    await _assinar(cliente, marina, play)
    if onde == "chaves":
        pubsub.falha = PlayIndisponivel("chaves do Google")
    else:
        play.responder_com(PlayIndisponivel("fora do ar"))

    assert (await _avisar(cliente, _de_assinatura(2))).status_code == 503


async def test_a_rota_de_avisos_fica_fora_do_contrato(cliente: AsyncClient) -> None:
    """É do Google, não do app: no OpenAPI viraria um método que o app nunca chamaria."""
    caminhos = (await cliente.get("/openapi.json")).json()["paths"]
    assert "/play/notificacoes" not in caminhos


async def test_sem_o_rtdn_configurado_a_rota_recusa_tudo(cliente: AsyncClient) -> None:
    """A conferência de verdade, com a configuração vazia: nenhum aviso entra."""
    assert (await _avisar(cliente, _de_assinatura(12))).status_code == 401


async def test_revogacao_de_quem_ja_nao_era_pro_nao_devolve_dias(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    pubsub: ConferenteRoteirizado,
    sessao_da_api: AsyncSession,
) -> None:
    """O corte só encurta: `pro_ate` no passado continua onde estava."""
    play.responder_com(_compra(expira=datetime(2026, 8, 1, tzinfo=UTC)))
    await cliente.post(
        "/assinatura/validar",
        json={"token_de_compra": TOKEN, "produto": "pro_mensal"},
        headers=marina.cabecalho,
    )

    assert (await _avisar(cliente, _de_assinatura(12))).status_code == 204

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["pro_ate"].startswith("2026-08-01")


async def test_aviso_de_suspensao_so_registra_a_conferencia(
    cliente: AsyncClient,
    marina: Conta,
    play: VerificadorRoteirizado,
    pubsub: ConferenteRoteirizado,
    sessao_da_api: AsyncSession,
) -> None:
    """`ON_HOLD`: a compra pode voltar. Nada é encerrado, e o Pro já pago fica."""
    await _assinar(cliente, marina, play)
    play.responder_com(CompraInvalida("suspensa"))

    assert (await _avisar(cliente, _de_assinatura(5))).status_code == 204

    linha = await sessao_da_api.scalar(select(tabelas.Assinatura))
    assert linha is not None
    await sessao_da_api.refresh(linha)
    assert linha.encerrada is False
    assert await _pro(cliente, marina) is True
