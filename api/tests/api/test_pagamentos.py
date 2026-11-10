"""Pagamento, quitação e desfazer — telas `1i`, `7c`, `1t`, `12d`, `1h`, `7b`."""

from __future__ import annotations

from datetime import datetime, timedelta
from typing import Any

from fastapi import FastAPI
from httpx import AsyncClient

from app.dependencias import obter_relogio
from app.dominio.relogio import RelogioFixo
from tests.api.conftest import Conta
from tests.dominio import cenario

CONSERTO = {
    "nome": "Carlos Silva",
    "valor_centavos": 60000,
    "emprestado_em": "2026-06-02",
    "vence_em": "2026-08-15",
    "descricao": "Conserto do carro",
}
LANCHE = {
    "nome": "Carlos Silva",
    "valor_centavos": 3000,
    "emprestado_em": "2026-08-27",
    "descricao": "Lanche",
}


async def _carlos(cliente: AsyncClient, dono: Conta, com_lanche: bool = False) -> Any:
    detalhe = (await cliente.post("/dividas", json=CONSERTO, headers=dono.cabecalho)).json()
    if com_lanche:
        detalhe = (await cliente.post("/dividas", json=LANCHE, headers=dono.cabecalho)).json()
    return detalhe


# ---------------------------------------------------------------------------
# Registrar pagamento — `1i`
# ---------------------------------------------------------------------------


async def test_pagamento_abate_do_saldo(cliente: AsyncClient, marina: Conta) -> None:
    """`1i` — "Carlos pagou quanto? R$ 100,00"."""
    carlos = await _carlos(cliente, marina)
    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 201

    corpo = resposta.json()
    assert corpo["devedor"]["total_aberto_formatado"] == "R$ 500,00"
    assert corpo["quitou"] is False
    # `1t` — o que esta operação encerrou, que é o que a celebração nomeia. O app não consegue
    # derivar: o devedor devolvido já vem com o saldo novo.
    assert corpo["quitado_centavos"] == 10000
    assert corpo["quitado_formatado"] == "R$ 100,00"
    assert corpo["desfazer"]["journal_id"]


async def test_pagou_tudo_quita_e_dispara_a_celebracao(cliente: AsyncClient, marina: Conta) -> None:
    """`1t` estado QUITADO — "Dívida quitada!"."""
    carlos = await _carlos(cliente, marina)
    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 60000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    assert resposta.json()["quitou"] is True
    assert resposta.json()["devedor"]["dividas"][0]["status"] == "quitada"
    # "Carlos quitou os R$ 600 que faltavam" — o saldo encerrado, não o total emprestado.
    assert resposta.json()["quitado_formatado"] == "R$ 600,00"


async def test_pagamento_maior_que_o_aberto_traz_a_mensagem_de_12d(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`12d` — "Maior que os R$ 450 em aberto — confere o valor?" (RN-030, RN-084)."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-10"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 50000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Maior que os R$ 450 em aberto — confere o valor?"
    assert resposta.json()["campo"] == "valor"


async def test_pagamento_no_futuro_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    """RN-031."""
    carlos = await _carlos(cliente, marina)
    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 1000, "pago_em": "2026-08-28"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "A data não pode estar no futuro"


async def test_pagamento_antes_do_emprestimo_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-031 — ninguém paga antes de pegar emprestado."""
    carlos = await _carlos(cliente, marina)
    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 1000, "pago_em": "2026-06-01"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "O pagamento não pode ser anterior ao empréstimo"


async def test_valor_zero_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    """RN-021."""
    carlos = await _carlos(cliente, marina)
    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 0, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422


# ---------------------------------------------------------------------------
# Escolher de qual dívida abater — `7c`
# ---------------------------------------------------------------------------


async def test_escolher_a_divida_manda_o_valor_inteiro_para_ela(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`7c` — o usuário toca em "Lanche · R$ 30" (RN-085)."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    lanche = next(d for d in carlos["dividas"] if d["descricao"] == "Lanche")

    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 3000, "pago_em": "2026-08-27", "divida_id": lanche["id"]},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 201

    dividas = {d["descricao"]: d for d in resposta.json()["devedor"]["dividas"]}
    assert dividas["Lanche"]["status"] == "quitada"
    assert dividas["Conserto do carro"]["saldo_formatado"] == "R$ 600,00"


async def test_escolher_divida_ja_quitada_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    """RN-085 — só entra o que está em aberto."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    lanche = next(d for d in carlos["dividas"] if d["descricao"] == "Lanche")
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 3000, "pago_em": "2026-08-27", "divida_id": lanche["id"]},
        headers=marina.cabecalho,
    )

    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 100, "pago_em": "2026-08-27", "divida_id": lanche["id"]},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Essa dívida não está em aberto"


async def test_escolher_divida_acima_do_saldo_dela_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-030 — contra o saldo daquela dívida, não do devedor."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    lanche = next(d for d in carlos["dividas"] if d["descricao"] == "Lanche")

    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 3100, "pago_em": "2026-08-27", "divida_id": lanche["id"]},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Maior que os R$ 30 em aberto — confere o valor?"


async def test_pagamento_transborda_entre_as_dividas(cliente: AsyncClient, marina: Conta) -> None:
    """RN-082 — um pagamento por dívida atingida, sempre da mais antiga para a mais nova."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 61000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    dividas = {d["descricao"]: d for d in resposta.json()["devedor"]["dividas"]}
    assert dividas["Conserto do carro"]["status"] == "quitada"
    assert dividas["Lanche"]["saldo_formatado"] == "R$ 20,00"


# ---------------------------------------------------------------------------
# Marcar como quitado — `1h` e `7b`
# ---------------------------------------------------------------------------


async def test_marcar_como_quitado_encerra_com_o_que_ja_foi_pago(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-055 — o ajuste vale exatamente o saldo, e aparece no histórico."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-10"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.post(
        f"/dividas/{carlos['dividas'][0]['id']}/quitar", headers=marina.cabecalho
    )
    assert resposta.status_code == 201

    divida = resposta.json()["devedor"]["dividas"][0]
    assert divida["status"] == "quitada"
    assert divida["percentual_pago"] == 100
    assert divida["quitada_em"] == "2026-08-27"
    # O ajuste de R$ 450 fica visível no histórico, junto com o pagamento real de R$ 150.
    assert [p["valor_formatado"] for p in divida["pagamentos"]] == ["R$ 450,00", "R$ 150,00"]


async def test_quitar_uma_divida_nao_encerra_as_outras(cliente: AsyncClient, marina: Conta) -> None:
    """RN-055 — quitar o lanche não perdoa o conserto do carro."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    lanche = next(d for d in carlos["dividas"] if d["descricao"] == "Lanche")

    resposta = await cliente.post(f"/dividas/{lanche['id']}/quitar", headers=marina.cabecalho)
    assert resposta.status_code == 201

    corpo = resposta.json()
    status = {d["descricao"]: d["status"] for d in corpo["devedor"]["dividas"]}
    assert status["Lanche"] == "quitada"
    assert status["Conserto do carro"] != "quitada"
    assert corpo["quitado_centavos"] == 3000
    assert corpo["devedor"]["total_aberto_formatado"] == "R$ 600,00"


async def test_marcar_tudo_como_quitado_encerra_as_duas(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`7b` — RN-056, numa transação só."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    resposta = await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    assert resposta.status_code == 201
    assert resposta.json()["quitou"] is True
    assert all(d["status"] == "quitada" for d in resposta.json()["devedor"]["dividas"])
    # RN-056 encerra sem ninguém pagar nada: o valor da celebração é o saldo perdoado, e é o
    # único jeito de o app saber qual foi. R$ 600 do conserto mais R$ 30 do lanche.
    assert resposta.json()["quitado_centavos"] == 63000
    assert resposta.json()["quitado_formatado"] == "R$ 630,00"


async def test_quitar_quem_ja_esta_quitado_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    """RN-055 — não há nada em aberto para encerrar."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)

    resposta = await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Não há nada em aberto para quitar"


async def test_quitar_divida_ja_quitada_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    """RN-055 — pela rota de uma dívida específica."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    lanche = next(d for d in carlos["dividas"] if d["descricao"] == "Lanche")
    await cliente.post(f"/dividas/{lanche['id']}/quitar", headers=marina.cabecalho)

    resposta = await cliente.post(f"/dividas/{lanche['id']}/quitar", headers=marina.cabecalho)
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Essa dívida já está quitada"


# ---------------------------------------------------------------------------
# Desfazer — RN-120 a RN-123
# ---------------------------------------------------------------------------


async def test_desfazer_devolve_o_saldo(cliente: AsyncClient, marina: Conta) -> None:
    """RN-120 e RN-032 — o pagamento sai dos cálculos e o histórico continua auditável."""
    carlos = await _carlos(cliente, marina)
    pago = (
        await cliente.post(
            f"/devedores/{carlos['id']}/pagamentos",
            json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
            headers=marina.cabecalho,
        )
    ).json()

    desfeito = await cliente.post(
        f"/journal/{pago['desfazer']['journal_id']}/desfazer", headers=marina.cabecalho
    )
    assert desfeito.status_code == 204

    detalhe = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    assert detalhe["total_aberto_formatado"] == "R$ 600,00"
    assert detalhe["dividas"][0]["pagamentos"] == []


async def test_desfazer_reabre_a_divida_quitada(cliente: AsyncClient, marina: Conta) -> None:
    """RN-055 — desfazer o ajuste de quitação reabre a dívida."""
    carlos = await _carlos(cliente, marina)
    quitada = (
        await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    ).json()

    await cliente.post(
        f"/journal/{quitada['desfazer']['journal_id']}/desfazer", headers=marina.cabecalho
    )
    detalhe = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    assert detalhe["dividas"][0]["status"] == "atrasada"
    assert detalhe["total_aberto_formatado"] == "R$ 600,00"


async def test_desfazer_e_idempotente(cliente: AsyncClient, marina: Conta) -> None:
    """RN-122 — a segunda chamada responde 410, não desfaz duas vezes."""
    carlos = await _carlos(cliente, marina)
    pago = (
        await cliente.post(
            f"/devedores/{carlos['id']}/pagamentos",
            json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
            headers=marina.cabecalho,
        )
    ).json()
    caminho = f"/journal/{pago['desfazer']['journal_id']}/desfazer"

    assert (await cliente.post(caminho, headers=marina.cabecalho)).status_code == 204
    repetido = await cliente.post(caminho, headers=marina.cabecalho)
    assert repetido.status_code == 410
    assert repetido.json()["regra"] == "RN-121"


async def test_desfazer_expira_em_cinco_minutos(
    cliente: AsyncClient, aplicacao: FastAPI, marina: Conta
) -> None:
    """RN-121 — passados 5 minutos, responde 410 (`12f`)."""
    carlos = await _carlos(cliente, marina)
    pago = (
        await cliente.post(
            f"/devedores/{carlos['id']}/pagamentos",
            json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
            headers=marina.cabecalho,
        )
    ).json()

    tarde = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=6))
    aplicacao.dependency_overrides[obter_relogio] = lambda: tarde

    # O token de acesso vale 15 minutos, então em +6 o 401 está fora de questão: o único
    # motivo possível de recusa é a janela de desfazer ter fechado.
    resposta = await cliente.post(
        f"/journal/{pago['desfazer']['journal_id']}/desfazer", headers=marina.cabecalho
    )
    assert resposta.status_code == 410
    assert resposta.json()["regra"] == "RN-121"


# ---------------------------------------------------------------------------
# `52c` — o "Desfazer" na própria linha do pagamento
# ---------------------------------------------------------------------------


def _linhas(detalhe: Any) -> list[Any]:
    return [p for d in detalhe["dividas"] for p in d["pagamentos"]]


async def test_pagamento_recente_traz_o_desfazer_na_propria_linha(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-120 — por 5 minutos, a linha do pagamento leva o mesmo journal do toast (`52c`)."""
    carlos = await _carlos(cliente, marina)
    registro = (
        await cliente.post(
            f"/devedores/{carlos['id']}/pagamentos",
            json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
            headers=marina.cabecalho,
        )
    ).json()

    detalhe = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    (linha,) = _linhas(detalhe)
    assert linha["desfazer"]["journal_id"] == registro["desfazer"]["journal_id"]
    # O mesmo instante: lido do banco ele vem em UTC, e o do toast no fuso de São Paulo.
    assert datetime.fromisoformat(linha["desfazer"]["expira_em"]) == datetime.fromisoformat(
        registro["desfazer"]["expira_em"]
    )

    # Desfeito, a linha sai do histórico e não há mais o que desfazer.
    jid = registro["desfazer"]["journal_id"]
    await cliente.post(f"/journal/{jid}/desfazer", headers=marina.cabecalho)
    detalhe = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    assert _linhas(detalhe) == []


async def test_o_desfazer_da_linha_some_depois_de_cinco_minutos(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """RN-121 — passada a janela, a linha volta a ser só a data."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    tarde = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=6))
    aplicacao.dependency_overrides[obter_relogio] = lambda: tarde

    detalhe = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    (linha,) = _linhas(detalhe)
    assert linha["desfazer"] is None


async def test_pagamento_rateado_leva_o_mesmo_desfazer_nas_duas_linhas(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-082 e `52c` — abatido de duas dívidas, o desfazer de qualquer linha desfaz o todo."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    registro = (
        await cliente.post(
            f"/devedores/{carlos['id']}/pagamentos",
            json={"valor_centavos": 61000, "pago_em": "2026-08-27"},
            headers=marina.cabecalho,
        )
    ).json()

    detalhe = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    linhas = _linhas(detalhe)
    assert len(linhas) == 2
    assert {linha["desfazer"]["journal_id"] for linha in linhas} == {
        registro["desfazer"]["journal_id"]
    }


async def test_a_quitacao_se_desfaz_pelo_cartao_e_nao_pela_linha(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-201 — o bloco de quitação não leva desfazer; o detalhe leva um só, da ação inteira."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    quitado = (
        await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    ).json()

    detalhe = await _detalhe(cliente, marina, carlos)
    linhas = _linhas(detalhe)
    assert len(linhas) == 2
    assert all(linha["quitacao"] and linha["desfazer"] is None for linha in linhas)
    recente = detalhe["quitacao_recente"]
    assert recente["journal_id"] == quitado["desfazer"]["journal_id"]
    assert recente["valor_formatado"] == quitado["quitado_formatado"]
    assert sorted(recente["dividas"]) == sorted(d["id"] for d in detalhe["dividas"])

    await cliente.post(f"/journal/{recente['journal_id']}/desfazer", headers=marina.cabecalho)
    assert (await _detalhe(cliente, marina, carlos))["quitacao_recente"] is None


async def test_quitar_uma_divida_so_e_ela_fica_no_lugar(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-201 — o cartão diz qual dívida foi; a lista segue pela data do empréstimo."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    primeira = carlos["dividas"][0]
    await cliente.post(f"/dividas/{primeira['id']}/quitar", headers=marina.cabecalho)

    detalhe = await _detalhe(cliente, marina, carlos)
    assert detalhe["quitacao_recente"]["dividas"] == [primeira["id"]]
    assert detalhe["dividas"][0]["id"] == primeira["id"]
    # Ainda deve o Lanche: não entra em Quitados, e lá não há cartão.
    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    assert quitados["quitacoes_recentes"] == []


async def test_quitados_traz_o_cartao_de_quem_acabou_de_entrar(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """`52k` — um cartão por pessoa que a quitação pôs em Quitados, o mais novo em cima."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    quitado = (
        await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    ).json()
    # Mais três pessoas, quitadas um minuto depois uma da outra: pelo id, a ordem certa sairia
    # 1 vez em 24.
    for minuto, nome in enumerate(["Dani", "Edu", "Bia"], start=1):
        pessoa = (
            await cliente.post(
                "/dividas",
                json={"nome": nome, "valor_centavos": 5000, "emprestado_em": "2026-06-02"},
                headers=marina.cabecalho,
            )
        ).json()
        relogio = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=minuto))
        aplicacao.dependency_overrides[obter_relogio] = lambda relogio=relogio: relogio
        await cliente.post(f"/devedores/{pessoa['id']}/quitar", headers=marina.cabecalho)

    lista = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    # No mesmo dia, quem quitou por último vem primeiro (`52k`): o cartão com o desfazer fica
    # no topo do mês.
    assert [d["nome"] for d in lista["devedores"]] == ["Bia", "Edu", "Dani", "Carlos Silva"]
    por_pessoa = {c["devedor_id"]: c for c in lista["quitacoes_recentes"]}
    assert set(por_pessoa) == {d["id"] for d in lista["devedores"]}
    assert por_pessoa[carlos["id"]]["journal_id"] == quitado["desfazer"]["journal_id"]

    tarde = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=10))
    aplicacao.dependency_overrides[obter_relogio] = lambda: tarde
    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    assert quitados["quitacoes_recentes"] == []


async def test_a_quitacao_de_outra_pessoa_nao_aparece_no_detalhe(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-201 — o cartão é da pessoa cujas dívidas a quitação acertou."""
    carlos = await _carlos(cliente, marina)
    bia = (
        await cliente.post(
            "/dividas",
            json={"nome": "Bia", "valor_centavos": 5000, "emprestado_em": "2026-06-02"},
            headers=marina.cabecalho,
        )
    ).json()
    await cliente.post(f"/devedores/{bia['id']}/quitar", headers=marina.cabecalho)
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    await cliente.post(
        f"/journal/{(await _detalhe(cliente, marina, carlos))['quitacao_recente']['journal_id']}"
        "/desfazer",
        headers=marina.cabecalho,
    )

    # A de Bia é a única recente, e não é de Carlos.
    assert (await _detalhe(cliente, marina, carlos))["quitacao_recente"] is None
    assert (await _detalhe(cliente, marina, bia))["quitacao_recente"] is not None


async def test_a_quitacao_some_do_detalhe_depois_de_cinco_minutos(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """RN-121 — passada a janela, o cartão some; o bloco segue marcado como de quitação."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    tarde = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=6))
    aplicacao.dependency_overrides[obter_relogio] = lambda: tarde

    detalhe = await _detalhe(cliente, marina, carlos)
    assert detalhe["quitacao_recente"] is None
    (linha,) = _linhas(detalhe)
    assert linha["quitacao"]


async def test_o_desfazer_da_linha_de_outra_conta_nao_aparece(
    cliente: AsyncClient, marina: Conta, bob: Conta
) -> None:
    """RN-090 — o journal de Bob não pinta o "Desfazer" nas linhas de Marina, nem o contrário."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    outro = (await cliente.post("/dividas", json=CONSERTO, headers=bob.cabecalho)).json()
    await cliente.post(
        f"/devedores/{outro['id']}/pagamentos",
        json={"valor_centavos": 5000, "pago_em": "2026-08-27"},
        headers=bob.cabecalho,
    )

    detalhe = (await cliente.get(f"/devedores/{outro['id']}", headers=bob.cabecalho)).json()
    (linha,) = _linhas(detalhe)
    meu = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    (minha,) = _linhas(meu)
    assert linha["desfazer"]["journal_id"] != minha["desfazer"]["journal_id"]


async def _pagar_cem(cliente: AsyncClient, marina: Conta) -> tuple[Any, Any]:
    carlos = await _carlos(cliente, marina)
    registro = (
        await cliente.post(
            f"/devedores/{carlos['id']}/pagamentos",
            json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
            headers=marina.cabecalho,
        )
    ).json()
    return carlos, registro


async def test_editar_o_pagamento_recente_encerra_o_desfazer(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 — a edição já é a correção: a linha perde o desfazer, e o toast leva 410."""
    carlos, registro = await _pagar_cem(cliente, marina)
    (linha,) = _linhas(await _detalhe(cliente, marina, carlos))
    resposta = await cliente.patch(
        f"/pagamentos/{linha['id']}", json={"valor_centavos": 9000}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    (editada,) = _linhas(await _detalhe(cliente, marina, carlos))
    assert editada["desfazer"] is None

    jid = registro["desfazer"]["journal_id"]
    recusa = await cliente.post(f"/journal/{jid}/desfazer", headers=marina.cabecalho)
    assert recusa.status_code == 410
    (linha,) = _linhas(await _detalhe(cliente, marina, carlos))
    assert linha["valor_centavos"] == 9000


async def test_salvar_o_pagamento_sem_mudar_nada_mantem_o_desfazer(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 — só uma mudança de valor ou data encerra."""
    carlos, _ = await _pagar_cem(cliente, marina)
    (linha,) = _linhas(await _detalhe(cliente, marina, carlos))
    resposta = await cliente.patch(
        f"/pagamentos/{linha['id']}", json={"valor_centavos": 10000}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    (mantida,) = _linhas(await _detalhe(cliente, marina, carlos))
    assert mantida["desfazer"] is not None


async def test_editar_o_pagamento_junto_com_a_divida_tambem_encerra(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 — `11d` salva a dívida e a linha do pagamento num ponto só; vale igual."""
    carlos, _ = await _pagar_cem(cliente, marina)
    detalhe = await _detalhe(cliente, marina, carlos)
    divida = detalhe["dividas"][0]
    (linha,) = _linhas(detalhe)

    # Sem mudar o pagamento, o desfazer fica.
    await cliente.patch(
        f"/dividas/{divida['id']}",
        json={"descricao": "Conserto", "pagamento": {"id": linha["id"], "valor_centavos": 10000}},
        headers=marina.cabecalho,
    )
    (linha,) = _linhas(await _detalhe(cliente, marina, carlos))
    assert linha["desfazer"] is not None

    await cliente.patch(
        f"/dividas/{divida['id']}",
        json={"pagamento": {"id": linha["id"], "pago_em": "2026-08-20"}},
        headers=marina.cabecalho,
    )
    (linha,) = _linhas(await _detalhe(cliente, marina, carlos))
    assert linha["desfazer"] is None


async def test_editar_um_pagamento_rateado_encerra_as_duas_linhas(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 e RN-082 — o pagamento rateado não se desfaz pela metade."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 61000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    # A do conserto, que é de antes de 26/08 (a lista põe a quitada no fim, RN-201).
    primeira = max(
        _linhas(await _detalhe(cliente, marina, carlos)), key=lambda linha: linha["valor_centavos"]
    )
    await cliente.patch(
        f"/pagamentos/{primeira['id']}", json={"pago_em": "2026-08-26"}, headers=marina.cabecalho
    )
    assert all(
        linha["desfazer"] is None for linha in _linhas(await _detalhe(cliente, marina, carlos))
    )


async def _detalhe(cliente: AsyncClient, marina: Conta, carlos: Any) -> Any:
    return (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()


async def test_remover_o_pagamento_recente_encerra_o_desfazer(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 — sem o pagamento, o desfazer respondia 204 sem mudar nada."""
    carlos, registro = await _pagar_cem(cliente, marina)
    (linha,) = _linhas(await _detalhe(cliente, marina, carlos))
    await cliente.delete(f"/pagamentos/{linha['id']}", headers=marina.cabecalho)

    jid = registro["desfazer"]["journal_id"]
    recusa = await cliente.post(f"/journal/{jid}/desfazer", headers=marina.cabecalho)
    assert recusa.status_code == 410


async def _dividas(detalhe: Any) -> dict[str, Any]:
    return {d["descricao"]: d for d in detalhe["dividas"]}


async def test_trocar_a_divida_de_pessoa_encerra_a_quitacao(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 — levada a outra pessoa, a quitação não vira cartão nela nem reabre a de antes."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    quitado = (
        await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    ).json()
    ana = (
        await cliente.post(
            "/dividas",
            json={"nome": "Ana", "valor_centavos": 1000, "emprestado_em": "2026-06-02"},
            headers=marina.cabecalho,
        )
    ).json()
    lanche = (await _dividas(await _detalhe(cliente, marina, carlos)))["Lanche"]
    await cliente.patch(
        f"/dividas/{lanche['id']}", json={"devedor_id": ana["id"]}, headers=marina.cabecalho
    )

    assert (await _detalhe(cliente, marina, ana))["quitacao_recente"] is None
    assert (await _detalhe(cliente, marina, carlos))["quitacao_recente"] is None
    recusa = await cliente.post(
        f"/journal/{quitado['desfazer']['journal_id']}/desfazer", headers=marina.cabecalho
    )
    assert recusa.status_code == 410


async def test_o_cartao_some_se_a_divida_voltou_a_dever(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """RN-201 — desfeito um pagamento de antes da quitação, a dívida deve de novo: sem cartão."""
    carlos, registro = await _pagar_cem(cliente, marina)
    # A quitação anotada depois do pagamento, como na vida: no mesmo instante do relógio fixo,
    # quem "quitou" seria decidido pelo id.
    depois = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=1))
    aplicacao.dependency_overrides[obter_relogio] = lambda: depois
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    assert (await _detalhe(cliente, marina, carlos))["quitacao_recente"] is not None

    await cliente.post(
        f"/journal/{registro['desfazer']['journal_id']}/desfazer", headers=marina.cabecalho
    )
    assert (await _detalhe(cliente, marina, carlos))["quitacao_recente"] is None


async def test_no_mesmo_dia_o_anotado_depois_fica_por_cima(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """`52c` — o empate de data é de quem foi anotado depois, não do id (aleatório).

    Cinco pagamentos no mesmo dia: pelo id, a ordem certa sairia 1 vez em 120.
    """
    carlos = await _carlos(cliente, marina)
    for minuto in range(5):
        relogio = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=minuto))
        aplicacao.dependency_overrides[obter_relogio] = lambda relogio=relogio: relogio
        await cliente.post(
            f"/devedores/{carlos['id']}/pagamentos",
            json={"valor_centavos": 1000 * (minuto + 1), "pago_em": "2026-08-27"},
            headers=marina.cabecalho,
        )

    valores = [p["valor_centavos"] for p in _linhas(await _detalhe(cliente, marina, carlos))]
    assert valores == [5000, 4000, 3000, 2000, 1000]


async def test_apagar_a_divida_ou_a_pessoa_encerra_o_desfazer(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 — sem a dívida, o desfazer respondia 204 sem mudar nada."""
    carlos, registro = await _pagar_cem(cliente, marina)
    divida = (await _detalhe(cliente, marina, carlos))["dividas"][0]
    await cliente.delete(f"/dividas/{divida['id']}", headers=marina.cabecalho)
    recusa = await cliente.post(
        f"/journal/{registro['desfazer']['journal_id']}/desfazer", headers=marina.cabecalho
    )
    assert recusa.status_code == 410

    bia = (
        await cliente.post(
            "/dividas",
            json={"nome": "Bia", "valor_centavos": 5000, "emprestado_em": "2026-06-02"},
            headers=marina.cabecalho,
        )
    ).json()
    pago = (
        await cliente.post(
            f"/devedores/{bia['id']}/pagamentos",
            json={"valor_centavos": 1000, "pago_em": "2026-08-27"},
            headers=marina.cabecalho,
        )
    ).json()
    await cliente.delete(f"/devedores/{bia['id']}", headers=marina.cabecalho)
    recusa = await cliente.post(
        f"/journal/{pago['desfazer']['journal_id']}/desfazer", headers=marina.cabecalho
    )
    assert recusa.status_code == 410


async def test_o_pagamento_de_quitacao_editado_deixa_de_ser_quitacao(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 — editado, ele já não é o que a quitação criou."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    (linha,) = _linhas(await _detalhe(cliente, marina, carlos))
    await cliente.patch(
        f"/pagamentos/{linha['id']}", json={"valor_centavos": 20000}, headers=marina.cabecalho
    )
    (linha,) = _linhas(await _detalhe(cliente, marina, carlos))
    assert not linha["quitacao"]


async def test_o_cartao_diz_quantas_a_quitacao_deixou_em_aberto(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`52l` — o texto sai do resultado da ação: uma dívida anotada depois não muda o número."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    conserto = (await _dividas(await _detalhe(cliente, marina, carlos)))["Conserto do carro"]
    await cliente.post(f"/dividas/{conserto['id']}/quitar", headers=marina.cabecalho)
    assert (await _detalhe(cliente, marina, carlos))["quitacao_recente"]["abertas_depois"] == 1

    ana = (
        await cliente.post(
            "/dividas",
            json={"nome": "Ana", "valor_centavos": 5000, "emprestado_em": "2026-06-02"},
            headers=marina.cabecalho,
        )
    ).json()
    await cliente.post(f"/devedores/{ana['id']}/quitar", headers=marina.cabecalho)
    # Uma dívida nova para a Ana, dentro da janela: o resultado da quitação não muda.
    await cliente.post(
        "/dividas",
        json={"nome": "Ana", "valor_centavos": 1000, "emprestado_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    assert (await _detalhe(cliente, marina, ana))["quitacao_recente"]["abertas_depois"] == 0


async def test_quem_entrou_em_quitados_por_um_pagamento_nao_ganha_o_cartao(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`52k` — a quitação que deixou dívida em aberto não pôs a pessoa em Quitados."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    conserto = (await _dividas(await _detalhe(cliente, marina, carlos)))["Conserto do carro"]
    await cliente.post(f"/dividas/{conserto['id']}/quitar", headers=marina.cabecalho)
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 3000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )

    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    assert [d["nome"] for d in quitados["devedores"]] == ["Carlos Silva"]
    assert quitados["quitacoes_recentes"] == []


async def test_mexer_num_pagamento_da_quitacao_nao_tira_a_marca_dos_outros(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-201 — a entrada encerrada vale para o desfazer; a marca é de cada pagamento."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    dividas = await _dividas(await _detalhe(cliente, marina, carlos))
    (do_conserto,) = dividas["Conserto do carro"]["pagamentos"]
    await cliente.patch(
        f"/pagamentos/{do_conserto['id']}", json={"pago_em": "2026-08-26"}, headers=marina.cabecalho
    )

    dividas = await _dividas(await _detalhe(cliente, marina, carlos))
    (do_lanche,) = dividas["Lanche"]["pagamentos"]
    assert do_lanche["quitacao"]


async def test_apagar_uma_pessoa_encerra_todos_os_desfazeres_dela(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-200 — os pagamentos de entradas diferentes, todos de uma vez."""
    bia = (
        await cliente.post(
            "/dividas",
            json={"nome": "Bia", "valor_centavos": 5000, "emprestado_em": "2026-06-02"},
            headers=marina.cabecalho,
        )
    ).json()
    journais = []
    for valor in (1000, 2000):
        pago = (
            await cliente.post(
                f"/devedores/{bia['id']}/pagamentos",
                json={"valor_centavos": valor, "pago_em": "2026-08-27"},
                headers=marina.cabecalho,
            )
        ).json()
        journais.append(pago["desfazer"]["journal_id"])
    await cliente.delete(f"/devedores/{bia['id']}", headers=marina.cabecalho)

    for jid in journais:
        recusa = await cliente.post(f"/journal/{jid}/desfazer", headers=marina.cabecalho)
        assert recusa.status_code == 410


async def test_quitada_de_novo_por_pagamento_comum_nao_traz_a_quitacao_de_volta(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """RN-201 — reaberta e quitada outra vez por um pagamento, a quitação não é mais dela."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    divida = (await _detalhe(cliente, marina, carlos))["dividas"][0]
    await cliente.patch(
        f"/dividas/{divida['id']}", json={"valor_centavos": 70000}, headers=marina.cabecalho
    )
    depois = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=1))
    aplicacao.dependency_overrides[obter_relogio] = lambda: depois
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )

    detalhe = await _detalhe(cliente, marina, carlos)
    assert detalhe["quitacao_recente"] is None
    assert not any(linha["quitacao"] for linha in _linhas(detalhe))
    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    assert quitados["quitacoes_recentes"] == []


async def test_quem_sai_e_volta_por_pagamento_nao_ganha_o_desfazer_da_quitacao(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """`52k` — entrou em Quitados pelo pagamento comum, não pela quitação de antes."""
    carlos = await _carlos(cliente, marina)
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    for minuto, passo in enumerate(["divida", "pagamento"], start=1):
        relogio = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=minuto))
        aplicacao.dependency_overrides[obter_relogio] = lambda relogio=relogio: relogio
        if passo == "divida":
            await cliente.post("/dividas", json=LANCHE, headers=marina.cabecalho)
        else:
            await cliente.post(
                f"/devedores/{carlos['id']}/pagamentos",
                json={"valor_centavos": 3000, "pago_em": "2026-08-27"},
                headers=marina.cabecalho,
            )

    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    assert [d["nome"] for d in quitados["devedores"]] == ["Carlos Silva"]
    assert quitados["quitacoes_recentes"] == []


async def test_reaberta_uma_das_duas_a_quitacao_inteira_deixa_de_valer(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """RN-201 — quitação de duas dívidas: basta uma ter sido quitada de novo por outro pagamento."""
    carlos = await _carlos(cliente, marina, com_lanche=True)
    await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    lanche = (await _dividas(await _detalhe(cliente, marina, carlos)))["Lanche"]
    await cliente.patch(
        f"/dividas/{lanche['id']}", json={"valor_centavos": 5000}, headers=marina.cabecalho
    )
    depois = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=1))
    aplicacao.dependency_overrides[obter_relogio] = lambda: depois
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 2000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )

    assert (await _detalhe(cliente, marina, carlos))["quitacao_recente"] is None
    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    assert quitados["quitacoes_recentes"] == []


async def test_pagou_uma_parte_e_depois_quitou_ganha_o_desfazer_em_quitados(
    cliente: AsyncClient, marina: Conta, aplicacao: FastAPI
) -> None:
    """`52k` — o pagamento de antes não tira o cartão: a quitação veio por último."""
    carlos, _ = await _pagar_cem(cliente, marina)
    depois = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=1))
    aplicacao.dependency_overrides[obter_relogio] = lambda: depois
    quitado = (
        await cliente.post(f"/devedores/{carlos['id']}/quitar", headers=marina.cabecalho)
    ).json()

    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    (cartao,) = quitados["quitacoes_recentes"]
    assert cartao["journal_id"] == quitado["desfazer"]["journal_id"]
