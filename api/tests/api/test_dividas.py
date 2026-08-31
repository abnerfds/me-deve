"""Criar, editar e apagar dívida — telas `1g`, `7a`, `11d` e o menu `4e`."""

from __future__ import annotations

from typing import Any

import pytest
from httpx import AsyncClient
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.infra import tabelas
from tests.api.conftest import Conta

BASE = {
    "nome": "Carlos Silva",
    "valor_centavos": 60000,
    "emprestado_em": "2026-06-02",
    "vence_em": "2026-08-15",
    "descricao": "Conserto do carro",
}


async def _criar(cliente: AsyncClient, dono: Conta, **mudancas: Any) -> Any:
    return await cliente.post("/dividas", json={**BASE, **mudancas}, headers=dono.cabecalho)


# ---------------------------------------------------------------------------
# Criar — `1g`
# ---------------------------------------------------------------------------


async def test_nome_novo_cria_a_pessoa(cliente: AsyncClient, marina: Conta) -> None:
    """`1g` — primeiro empréstimo para alguém."""
    resposta = await _criar(cliente, marina)
    assert resposta.status_code == 201
    assert resposta.headers["X-Devedor-Ja-Existia"] == "0"

    detalhe = resposta.json()
    assert detalhe["nome"] == "Carlos Silva"
    assert detalhe["inicial"] == "C"
    assert detalhe["total_aberto_formatado"] == "R$ 600,00"
    assert detalhe["dividas"][0]["descricao"] == "Conserto do carro"


async def test_observacao_vazia_vira_nula(cliente: AsyncClient, marina: Conta) -> None:
    """RN-024 — sem conteúdo, o campo volta a ser o link "+ Adicionar observação" de `1g`."""
    resposta = await _criar(cliente, marina, descricao="   ")
    assert resposta.json()["dividas"][0]["descricao"] is None


async def test_vencimento_e_opcional(cliente: AsyncClient, marina: Conta) -> None:
    """`1g` — "Vai pagar até (opcional)". Sem data, nunca atrasa (RN-053)."""
    resposta = await _criar(cliente, marina, vence_em=None)
    divida = resposta.json()["dividas"][0]
    assert divida["vence_em"] is None
    assert divida["status"] == "em_dia"


@pytest.mark.parametrize(
    ("mudancas", "campo", "mensagem"),
    [
        ({"nome": "  "}, "nome", "Digite o nome de quem pegou emprestado"),
        ({"valor_centavos": 0}, "valor", "Digite um valor maior que zero"),
        ({"valor_centavos": -100}, "valor", "Digite um valor maior que zero"),
        (
            {"emprestado_em": "2026-08-28", "vence_em": None},
            "emprestado_em",
            "A data não pode estar no futuro",
        ),
        (
            {"emprestado_em": "2026-08-10", "vence_em": "2026-08-09"},
            "vence_em",
            "A data de pagamento não pode ser antes do empréstimo",
        ),
        ({"descricao": "x" * 121}, "descricao", None),
    ],
)
async def test_validacoes_de_nova_divida(
    cliente: AsyncClient,
    marina: Conta,
    mudancas: dict[str, Any],
    campo: str,
    mensagem: str | None,
) -> None:
    """Seção 9 das regras — erro embaixo do campo, no envio (`11b`)."""
    resposta = await _criar(cliente, marina, **mudancas)
    assert resposta.status_code == 422
    assert resposta.json()["campo"] == campo
    if mensagem is not None:
        assert resposta.json()["mensagem"] == mensagem


async def test_valor_acima_do_teto_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    """RN-021 — teto de R$ 999.999,99."""
    resposta = await _criar(cliente, marina, valor_centavos=100_000_000)
    assert resposta.status_code == 422
    assert "999.999,99" in resposta.json()["mensagem"]


async def test_emprestimo_hoje_e_aceito(cliente: AsyncClient, marina: Conta) -> None:
    """RN-022 — "Hoje, 27/08" é o padrão da tela."""
    resposta = await _criar(cliente, marina, emprestado_em="2026-08-27", vence_em=None)
    assert resposta.status_code == 201


# ---------------------------------------------------------------------------
# Editar — `11d`
# ---------------------------------------------------------------------------


async def test_editar_valor_datas_e_observacao(cliente: AsyncClient, marina: Conta) -> None:
    """`11d` — "Quanto?", "Quando emprestei", "Observação"."""
    criada = (await _criar(cliente, marina)).json()
    divida_id = criada["dividas"][0]["id"]

    resposta = await cliente.patch(
        f"/dividas/{divida_id}",
        json={
            "valor_centavos": 70000,
            "emprestado_em": "2026-06-01",
            "descricao": "Conserto e revisão",
        },
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200

    divida = resposta.json()["devedor"]["dividas"][0]
    assert divida["valor_formatado"] == "R$ 700,00"
    assert divida["emprestado_em"] == "2026-06-01"
    assert divida["descricao"] == "Conserto e revisão"


async def test_observacao_vazia_apaga_a_que_estava_la(cliente: AsyncClient, marina: Conta) -> None:
    """`11d` — apagar o texto do campo é o jeito de tirar a observação.

    Ausente quer dizer "não mexi"; vazio quer dizer "apaga". Sem a diferença, não havia caminho
    nenhum no app para limpar uma observação já gravada.
    """
    criada = (await _criar(cliente, marina)).json()
    divida_id = criada["dividas"][0]["id"]

    resposta = await cliente.patch(
        f"/dividas/{divida_id}", json={"descricao": ""}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    assert resposta.json()["devedor"]["dividas"][0]["descricao"] is None

    # E o corpo sem o campo continua não mexendo em nada.
    intocada = await cliente.patch(
        f"/dividas/{divida_id}", json={"valor_centavos": 70000}, headers=marina.cabecalho
    )
    assert intocada.json()["devedor"]["dividas"][0]["descricao"] is None


async def test_empurrar_o_emprestimo_para_depois_do_pagamento_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-031 pelo outro lado: `11d` não pode deixar um pagamento antes do empréstimo.

    Aceito, o histórico de `1h` sairia fora de ordem e a própria data real do pagamento passaria
    a ser recusada em qualquer registro novo.
    """
    criada = (await _criar(cliente, marina)).json()
    await cliente.post(
        f"/devedores/{criada['id']}/pagamentos",
        json={"valor_centavos": 10000, "pago_em": "2026-07-10"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.patch(
        f"/dividas/{criada['dividas'][0]['id']}",
        json={"emprestado_em": "2026-08-01"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["campo"] == "emprestado_em"
    assert resposta.json()["mensagem"] == "Já há pagamento em 10/07/2026 nesta dívida"


async def test_desfazer_vencimento_que_nao_cabe_mais_recusa_em_vez_de_estourar(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-023 — entre a mudança e o "Desfazer", a data de empréstimo pode ter mudado.

    Voltar o vencimento antigo violaria o invariante do banco; o 500 derrubaria a transação e
    deixaria a ação pendurada, com o toast oferecendo um desfazer que só dá erro.
    """
    criada = (await _criar(cliente, marina)).json()
    divida_id = criada["dividas"][0]["id"]

    editada = await cliente.patch(
        f"/dividas/{divida_id}", json={"vence_em": "2026-09-20"}, headers=marina.cabecalho
    )
    journal_id = editada.json()["desfazer"]["journal_id"]

    # Agora o empréstimo passa a ser depois do vencimento que o desfazer quer devolver.
    await cliente.patch(
        f"/dividas/{divida_id}", json={"emprestado_em": "2026-08-20"}, headers=marina.cabecalho
    )

    resposta = await cliente.post(f"/journal/{journal_id}/desfazer", headers=marina.cabecalho)
    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-023"


async def test_editar_para_menos_do_que_ja_foi_pago_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-110 — a mensagem exata de `11d`."""
    criada = (await _criar(cliente, marina)).json()
    await cliente.post(
        f"/devedores/{criada['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-10"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.patch(
        f"/dividas/{criada['dividas'][0]['id']}",
        json={"valor_centavos": 14999},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Já recebeu R$ 150,00 desta dívida"


async def test_editar_para_exatamente_o_pago_quita_a_divida(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-110 — igual é aceito, e a dívida passa a quitada."""
    criada = (await _criar(cliente, marina)).json()
    await cliente.post(
        f"/devedores/{criada['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-10"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.patch(
        f"/dividas/{criada['dividas'][0]['id']}",
        json={"valor_centavos": 15000},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200
    assert resposta.json()["devedor"]["dividas"][0]["status"] == "quitada"


async def test_adiar_o_vencimento_tira_a_divida_do_atraso(
    cliente: AsyncClient, marina: Conta
) -> None:
    """Transição `atrasada` → `em_dia` da máquina de estados (seção 3)."""
    criada = (await _criar(cliente, marina)).json()
    assert criada["dividas"][0]["status"] == "atrasada"

    resposta = await cliente.patch(
        f"/dividas/{criada['dividas'][0]['id']}",
        json={"vence_em": "2026-09-15"},
        headers=marina.cabecalho,
    )
    assert resposta.json()["devedor"]["dividas"][0]["status"] == "em_dia"
    assert resposta.json()["devedor"]["dividas"][0]["dias_de_atraso"] == 0


async def test_limpar_o_vencimento(cliente: AsyncClient, marina: Conta) -> None:
    """RN-053 — sem data combinada, nunca atrasa."""
    criada = (await _criar(cliente, marina)).json()
    resposta = await cliente.patch(
        f"/dividas/{criada['dividas'][0]['id']}",
        json={"limpar_vencimento": True},
        headers=marina.cabecalho,
    )
    assert resposta.json()["devedor"]["dividas"][0]["vence_em"] is None
    assert resposta.json()["devedor"]["dividas"][0]["status"] == "em_dia"


async def test_edicao_nao_pode_deixar_a_data_incoerente(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-023 vale na edição também."""
    criada = (await _criar(cliente, marina)).json()
    resposta = await cliente.patch(
        f"/dividas/{criada['dividas'][0]['id']}",
        json={"emprestado_em": "2026-08-20"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["campo"] == "vence_em"


async def test_edicao_vazia_nao_muda_nada(cliente: AsyncClient, marina: Conta) -> None:
    """PATCH sem campos é inofensivo."""
    criada = (await _criar(cliente, marina)).json()
    resposta = await cliente.patch(
        f"/dividas/{criada['dividas'][0]['id']}", json={}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    assert resposta.json()["devedor"]["dividas"][0]["valor_formatado"] == "R$ 600,00"


# ---------------------------------------------------------------------------
# Apagar — `4c` e `4e`
# ---------------------------------------------------------------------------


async def test_apagar_divida_deixa_a_pessoa_sem_nada(cliente: AsyncClient, marina: Conta) -> None:
    """RN-123 — sem volta. A pessoa some das duas listas (RN-070)."""
    criada = (await _criar(cliente, marina)).json()

    apagada = await cliente.delete(
        f"/dividas/{criada['dividas'][0]['id']}", headers=marina.cabecalho
    )
    assert apagada.status_code == 204

    lista = (await cliente.get("/devedores", headers=marina.cabecalho)).json()
    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    assert lista["devedores"] == []
    assert quitados == []


async def test_apagar_nao_deixa_nada_para_desfazer(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession
) -> None:
    """RN-123 — apagar não é desfazível, e a prova é o journal continuar vazio.

    Editar vencimento, receber pagamento e trocar lembrete gravam a ação reversível de RN-120.
    Apagar não pode gravar: uma linha aqui viraria um "Desfazer" que o serviço não sabe reverter,
    e a pessoa acharia que a dívida volta.
    """
    criada = (await _criar(cliente, marina)).json()

    async def acoes_no_journal() -> int:
        total = await sessao_da_api.scalar(
            select(func.count())
            .select_from(tabelas.JournalAcao)
            .where(tabelas.JournalAcao.usuario_id == marina.id)
        )
        return total or 0

    assert await acoes_no_journal() == 0

    apagada = await cliente.delete(
        f"/dividas/{criada['dividas'][0]['id']}", headers=marina.cabecalho
    )
    assert apagada.status_code == 204
    assert apagada.content == b""
    assert await acoes_no_journal() == 0

    outra = (await _criar(cliente, marina)).json()
    apagado = await cliente.delete(f"/devedores/{outra['id']}", headers=marina.cabecalho)
    assert apagado.status_code == 204
    assert apagado.content == b""
    assert await acoes_no_journal() == 0


async def test_apagar_uma_das_duas_dividas_mantem_a_outra(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`4e` — apagar uma dívida não apaga a pessoa."""
    criada = (await _criar(cliente, marina)).json()
    segunda = (
        await _criar(
            cliente,
            marina,
            valor_centavos=3000,
            emprestado_em="2026-08-27",
            vence_em=None,
            descricao="Lanche",
        )
    ).json()
    assert len(segunda["dividas"]) == 2

    await cliente.delete(f"/dividas/{criada['dividas'][0]['id']}", headers=marina.cabecalho)
    detalhe = (await cliente.get(f"/devedores/{criada['id']}", headers=marina.cabecalho)).json()
    assert len(detalhe["dividas"]) == 1
    assert detalhe["total_aberto_formatado"] == "R$ 30,00"


async def test_apagar_devedor_apaga_tudo_dele(cliente: AsyncClient, marina: Conta) -> None:
    """RN-123."""
    criada = (await _criar(cliente, marina)).json()
    assert (
        await cliente.delete(f"/devedores/{criada['id']}", headers=marina.cabecalho)
    ).status_code == 204
    assert (
        await cliente.get(f"/devedores/{criada['id']}", headers=marina.cabecalho)
    ).status_code == 404


@pytest.mark.parametrize(
    ("primeiro", "segundo"),
    [
        ("Carlos Silva", "carlos silva"),
        ("Carlos  Silva", "Carlos Silva"),
        ("Carlos Silva", "  Carlos   Silva  "),
        ("Weiß", "WEISS"),
    ],
    ids=["maiusculas", "espaco-dobrado", "espacos-nas-pontas", "casefold"],
)
async def test_rn011_a_mesma_pessoa_escrita_de_outro_jeito_nao_duplica(
    cliente: AsyncClient, marina: Conta, primeiro: str, segundo: str
) -> None:
    """RN-011 — o Python e o índice do Postgres têm que concordar sobre quem é a mesma pessoa."""
    await cliente.post(
        "/dividas",
        json={"nome": primeiro, "valor_centavos": 60000, "emprestado_em": "2026-06-02"},
        headers=marina.cabecalho,
    )
    segunda = await cliente.post(
        "/dividas",
        json={"nome": segundo, "valor_centavos": 30000, "emprestado_em": "2026-07-10"},
        headers=marina.cabecalho,
    )

    assert segunda.status_code == 201, segunda.text
    lista = await cliente.get("/devedores", headers=marina.cabecalho)
    assert len(lista.json()["devedores"]) == 1
    assert len(segunda.json()["dividas"]) == 2
