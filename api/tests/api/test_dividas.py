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
    assert quitados["devedores"] == []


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


# ---------------------------------------------------------------------------
# Renomear a pessoa — `4e`, RN-112
# ---------------------------------------------------------------------------


async def test_renomear_corrige_o_nome_em_todas_as_dividas(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`4e` — "corrige o nome em todas as dívidas dela"."""
    criada = (await _criar(cliente, marina)).json()
    await _criar(cliente, marina, valor_centavos=3000, descricao="Almoço")

    resposta = await cliente.patch(
        f"/devedores/{criada['id']}",
        json={"nome": "Carlos Silva Júnior"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200

    detalhe = resposta.json()
    assert detalhe["nome"] == "Carlos Silva Júnior"
    # As duas dívidas continuam com a mesma pessoa: renomear não separa histórico.
    assert len(detalhe["dividas"]) == 2

    lista = (await cliente.get("/devedores", headers=marina.cabecalho)).json()
    assert [d["nome"] for d in lista["devedores"]] == ["Carlos Silva Júnior"]


async def test_renomear_para_o_nome_de_outra_pessoa_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-112 — fundir duas pessoas apagaria a fronteira entre duas histórias."""
    criada = (await _criar(cliente, marina)).json()
    await _criar(cliente, marina, nome="Ana Beatriz")

    resposta = await cliente.patch(
        f"/devedores/{criada['id']}", json={"nome": "ana beatriz"}, headers=marina.cabecalho
    )
    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-112"
    assert "ana beatriz" in resposta.json()["mensagem"]


async def test_renomear_so_o_acento_do_proprio_nome_passa(
    cliente: AsyncClient, marina: Conta
) -> None:
    """Corrigir "Ana" para "Ana" com acento não pode esbarrar na própria pessoa."""
    criada = (await _criar(cliente, marina, nome="Ana Beatriz")).json()

    resposta = await cliente.patch(
        f"/devedores/{criada['id']}", json={"nome": "Ana Beatriz "}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    assert resposta.json()["nome"] == "Ana Beatriz"


async def test_renomear_para_vazio_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    criada = (await _criar(cliente, marina)).json()
    resposta = await cliente.patch(
        f"/devedores/{criada['id']}", json={"nome": "   "}, headers=marina.cabecalho
    )
    assert resposta.status_code == 422


# ---------------------------------------------------------------------------
# Trocar a pessoa da dívida — `11d`, RN-111
# ---------------------------------------------------------------------------


async def test_trocar_leva_a_divida_e_os_pagamentos_para_a_outra_pessoa(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`11d` — "Trocar" move a dívida inteira."""
    carlos = (await _criar(cliente, marina)).json()
    ana = (await _criar(cliente, marina, nome="Ana Beatriz", valor_centavos=1000)).json()
    divida_id = carlos["dividas"][0]["id"]

    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-12"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.patch(
        f"/dividas/{divida_id}", json={"devedor_id": ana["id"]}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200

    # A resposta já vem pela pessoa de destino, com o pagamento junto.
    destino = resposta.json()["devedor"]
    assert destino["nome"] == "Ana Beatriz"
    movida = next(d for d in destino["dividas"] if d["id"] == divida_id)
    assert movida["pagamentos"][0]["valor_formatado"] == "R$ 150,00"

    # RN-111 — o Carlos ficou sem dívida nenhuma e foi junto: sem isso ele sumiria das duas
    # listas e não teria caminho para ser removido, porque o único jeito de apagar uma pessoa
    # é apagar a última dívida dela.
    sobrou = await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)
    assert sobrou.status_code == 404


async def test_trocar_para_a_mesma_pessoa_nao_faz_nada(cliente: AsyncClient, marina: Conta) -> None:
    carlos = (await _criar(cliente, marina)).json()
    divida_id = carlos["dividas"][0]["id"]

    resposta = await cliente.patch(
        f"/dividas/{divida_id}", json={"devedor_id": carlos["id"]}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    assert resposta.json()["devedor"]["nome"] == "Carlos Silva"


# ---------------------------------------------------------------------------
# Editar e remover pagamento — `11d`, RN-113 e RN-114
# ---------------------------------------------------------------------------


async def _com_pagamento(cliente: AsyncClient, dono: Conta) -> tuple[Any, str]:
    devedor = (await _criar(cliente, dono)).json()
    registrado = await cliente.post(
        f"/devedores/{devedor['id']}/pagamentos",
        json={"valor_centavos": 3000, "pago_em": "2026-07-12"},
        headers=dono.cabecalho,
    )
    detalhe = registrado.json()["devedor"]
    return detalhe, detalhe["dividas"][0]["pagamentos"][0]["id"]


async def test_editar_pagamento_muda_valor_e_data_na_linha(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`11d` — a linha em edição, sem abrir outra tela."""
    _, pagamento_id = await _com_pagamento(cliente, marina)

    resposta = await cliente.patch(
        f"/pagamentos/{pagamento_id}",
        json={"valor_centavos": 4000, "pago_em": "2026-07-15"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200

    linha = resposta.json()["dividas"][0]["pagamentos"][0]
    assert linha["valor_formatado"] == "R$ 40,00"
    assert linha["pago_em"] == "2026-07-15"
    assert resposta.json()["total_aberto_formatado"] == "R$ 560,00"


async def test_editar_pagamento_para_mais_do_que_a_divida_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-113 — "isso passa do total da dívida"."""
    _, pagamento_id = await _com_pagamento(cliente, marina)

    resposta = await cliente.patch(
        f"/pagamentos/{pagamento_id}", json={"valor_centavos": 70000}, headers=marina.cabecalho
    )
    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-113"


async def test_editar_pagamento_conta_os_outros_pagamentos_da_divida(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-113 — R$ 30 viram R$ 350 com outros R$ 300 já pagos: R$ 650 passa dos R$ 600."""
    detalhe, pagamento_id = await _com_pagamento(cliente, marina)
    await cliente.post(
        f"/devedores/{detalhe['id']}/pagamentos",
        json={"valor_centavos": 30000, "pago_em": "2026-07-20"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.patch(
        f"/pagamentos/{pagamento_id}", json={"valor_centavos": 35000}, headers=marina.cabecalho
    )
    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-113"


async def test_editar_pagamento_para_mais_conta_sem_ele_mesmo(
    cliente: AsyncClient, marina: Conta
) -> None:
    """O teto é medido sem o próprio pagamento: aumentar de 300 para 400 é legítimo."""
    _, pagamento_id = await _com_pagamento(cliente, marina)

    resposta = await cliente.patch(
        f"/pagamentos/{pagamento_id}", json={"valor_centavos": 60000}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    assert resposta.json()["dividas"][0]["status"] == "quitada"


async def test_editar_pagamento_para_antes_do_emprestimo_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-031 continua valendo na edição."""
    _, pagamento_id = await _com_pagamento(cliente, marina)

    resposta = await cliente.patch(
        f"/pagamentos/{pagamento_id}", json={"pago_em": "2026-01-01"}, headers=marina.cabecalho
    )
    assert resposta.status_code == 422


async def test_editar_pagamento_sem_mudar_nada_mantem_a_linha(
    cliente: AsyncClient, marina: Conta
) -> None:
    _, pagamento_id = await _com_pagamento(cliente, marina)

    resposta = await cliente.patch(f"/pagamentos/{pagamento_id}", json={}, headers=marina.cabecalho)
    assert resposta.status_code == 200
    assert resposta.json()["dividas"][0]["pagamentos"][0]["valor_formatado"] == "R$ 30,00"


async def test_remover_pagamento_devolve_o_saldo(cliente: AsyncClient, marina: Conta) -> None:
    """RN-114 — "Remover" tira a linha do histórico, e o devedor volta a dever."""
    _, pagamento_id = await _com_pagamento(cliente, marina)

    resposta = await cliente.delete(f"/pagamentos/{pagamento_id}", headers=marina.cabecalho)
    assert resposta.status_code == 200
    assert resposta.json()["total_aberto_formatado"] == "R$ 600,00"
    assert resposta.json()["dividas"][0]["pagamentos"] == []


async def test_pagamento_guarda_quem_registrou(cliente: AsyncClient, marina: Conta) -> None:
    """RN-115 — `11d` mostra "à mão" ou "pelo Téo" em cada linha."""
    detalhe, _ = await _com_pagamento(cliente, marina)
    assert detalhe["dividas"][0]["pagamentos"][0]["origem"] == "manual"


async def test_trocar_deixando_dividas_para_tras_nao_apaga_a_pessoa(
    cliente: AsyncClient, marina: Conta
) -> None:
    """Só some quem fica sem nada: quem ainda tem uma dívida continua na lista."""
    carlos = (await _criar(cliente, marina)).json()
    await _criar(cliente, marina, valor_centavos=5000, descricao="Almoço")
    ana = (await _criar(cliente, marina, nome="Ana Beatriz", valor_centavos=1000)).json()

    resposta = await cliente.patch(
        f"/dividas/{carlos['dividas'][0]['id']}",
        json={"devedor_id": ana["id"]},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200

    sobrou = await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)
    assert sobrou.status_code == 200
    assert len(sobrou.json()["dividas"]) == 1


# ---------------------------------------------------------------------------
# `11d` — a dívida e o pagamento no mesmo pedido, RN-113
# ---------------------------------------------------------------------------


async def test_subir_a_divida_e_o_pagamento_de_uma_vez_e_aceito(
    cliente: AsyncClient, marina: Conta
) -> None:
    """A tela tem um ponto de confirmação só, e o servidor julga o conjunto.

    Em duas chamadas separadas isto era sempre recusado: o pagamento novo era conferido contra
    o valor **velho** da dívida, e a dívida nova contra o pagamento velho.
    """
    detalhe, pagamento_id = await _com_pagamento(cliente, marina)
    divida_id = detalhe["dividas"][0]["id"]

    resposta = await cliente.patch(
        f"/dividas/{divida_id}",
        json={
            "valor_centavos": 120000,
            "pagamento": {"id": pagamento_id, "valor_centavos": 100000},
        },
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200

    divida = resposta.json()["devedor"]["dividas"][0]
    assert divida["valor_formatado"] == "R$ 1.200,00"
    assert divida["pagamentos"][0]["valor_formatado"] == "R$ 1.000,00"


async def test_baixar_a_divida_e_o_pagamento_de_uma_vez_tambem(
    cliente: AsyncClient, marina: Conta
) -> None:
    """O outro lado: baixar os dois juntos era recusado pela mesma razão."""
    detalhe, pagamento_id = await _com_pagamento(cliente, marina)
    divida_id = detalhe["dividas"][0]["id"]

    resposta = await cliente.patch(
        f"/dividas/{divida_id}",
        json={
            "valor_centavos": 2000,
            "pagamento": {"id": pagamento_id, "valor_centavos": 1000},
        },
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200
    assert resposta.json()["devedor"]["total_aberto_formatado"] == "R$ 10,00"


async def test_o_conjunto_que_estoura_a_divida_e_recusado_inteiro(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-113 continua valendo sobre o conjunto — e nada é gravado pela metade."""
    detalhe, pagamento_id = await _com_pagamento(cliente, marina)
    divida_id = detalhe["dividas"][0]["id"]

    resposta = await cliente.patch(
        f"/dividas/{divida_id}",
        json={
            "valor_centavos": 5000,
            "pagamento": {"id": pagamento_id, "valor_centavos": 8000},
        },
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-113"

    # A transação inteira foi desfeita: a dívida continua como estava.
    depois = (await cliente.get(f"/devedores/{detalhe['id']}", headers=marina.cabecalho)).json()
    assert depois["dividas"][0]["valor_formatado"] == "R$ 600,00"
    assert depois["dividas"][0]["pagamentos"][0]["valor_formatado"] == "R$ 30,00"


async def test_pagamento_de_outra_divida_no_pedido_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`11d` só pode mexer no que ela mostra."""
    _, pagamento_id = await _com_pagamento(cliente, marina)
    outra = (await _criar(cliente, marina, descricao="Almoço")).json()
    outra_divida = next(d for d in outra["dividas"] if d["descricao"] == "Almoço")

    resposta = await cliente.patch(
        f"/dividas/{outra_divida['id']}",
        json={"pagamento": {"id": pagamento_id, "valor_centavos": 1000}},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 404


async def test_so_a_data_do_pagamento_no_mesmo_pedido(cliente: AsyncClient, marina: Conta) -> None:
    """Corrigir só o dia, sem tocar no valor da linha nem no da dívida."""
    detalhe, pagamento_id = await _com_pagamento(cliente, marina)
    divida_id = detalhe["dividas"][0]["id"]

    resposta = await cliente.patch(
        f"/dividas/{divida_id}",
        json={"pagamento": {"id": pagamento_id, "pago_em": "2026-07-20"}},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200
    assert resposta.json()["devedor"]["dividas"][0]["pagamentos"][0]["pago_em"] == "2026-07-20"


async def test_data_do_pagamento_antes_do_emprestimo_no_mesmo_pedido_e_recusada(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-031 continua valendo quando a correção vem junto da dívida."""
    detalhe, pagamento_id = await _com_pagamento(cliente, marina)
    divida_id = detalhe["dividas"][0]["id"]

    resposta = await cliente.patch(
        f"/dividas/{divida_id}",
        json={"pagamento": {"id": pagamento_id, "pago_em": "2026-01-01"}},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422


async def test_a_lista_diz_quantos_dias_faltam_para_vencer(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`27a` — o cartão escreve "vence em N dias", e o número vem daqui.

    Sem ele o app só saberia dizer "em dia", que não é o que o desenho escreve — e derivar a
    data no aparelho exigiria a lista de dívidas dentro do card da lista.
    """
    await cliente.post(
        "/dividas",
        json={
            "nome": "Marcos Vinícius",
            "valor_centavos": 89000,
            "emprestado_em": "2026-08-20",
            "vence_em": "2026-09-08",
        },
        headers=marina.cabecalho,
    )
    await cliente.post(
        "/dividas",
        json={"nome": "Tia Joelma", "valor_centavos": 39897, "emprestado_em": "2026-08-01"},
        headers=marina.cabecalho,
    )

    lista = (await cliente.get("/devedores", headers=marina.cabecalho)).json()["devedores"]
    por_nome = {d["nome"]: d for d in lista}

    # O relógio do teste é 27/08/2026: doze dias até o combinado.
    assert por_nome["Marcos Vinícius"]["dias_para_vencer"] == 12
    # Sem data combinada não existe prazo — e o cartão diz "sem prazo", não "vence em".
    assert por_nome["Tia Joelma"]["dias_para_vencer"] is None
    # E o total emprestado vem formatado: "pagou X de Y" na linha de baixo do cartão.
    assert por_nome["Marcos Vinícius"]["total_emprestado_formatado"] == "R$ 890,00"


async def _tres_pessoas(cliente: AsyncClient, conta: Conta) -> None:
    """Um atrasado, um em dia e um sem prazo — os estados que os chips separam."""
    for nome, vence in (
        ("Construtora Horizonte", "2026-05-05"),
        ("Marcos Vinícius", "2026-09-08"),
        ("Tia Joelma", None),
    ):
        json = {"nome": nome, "valor_centavos": 50000, "emprestado_em": "2026-04-02"}
        if vence:
            json["vence_em"] = vence
        await cliente.post("/dividas", json=json, headers=conta.cabecalho)


async def test_os_chips_do_topo_filtram_a_lista(cliente: AsyncClient, marina: Conta) -> None:
    """`27a` — "19 atrasados" e "17 em dia" são filtros, e as contagens são da lista inteira.

    Contadas sobre o recorte, elas mudariam a cada toque: o chip diria "1 atrasado" depois de
    filtrar por atrasados, e a pessoa perderia a referência do que tem.
    """
    await _tres_pessoas(cliente, marina)

    tudo = (await cliente.get("/devedores", headers=marina.cabecalho)).json()
    assert len(tudo["devedores"]) == 3
    assert tudo["quantidade_atrasados"] == 1
    assert tudo["quantidade_em_dia"] == 2

    atrasados = (await cliente.get("/devedores?filtro=atrasados", headers=marina.cabecalho)).json()
    assert [d["nome"] for d in atrasados["devedores"]] == ["Construtora Horizonte"]
    # As contagens continuam as de tudo, mesmo com a lista filtrada.
    assert atrasados["quantidade_atrasados"] == 1
    assert atrasados["quantidade_em_dia"] == 2

    em_dia = (await cliente.get("/devedores?filtro=em_dia", headers=marina.cabecalho)).json()
    assert sorted(d["nome"] for d in em_dia["devedores"]) == ["Marcos Vinícius", "Tia Joelma"]


async def test_o_topo_soma_o_atraso_e_diz_o_que_vence_primeiro(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`36b` e `38c` — "Atrasado · N pessoas" com o valor, e "Vence primeiro" sem atraso.

    O valor que vence primeiro soma quem vence no mesmo dia: é a próxima coisa a acontecer, e
    não o saldo de uma pessoa. A dívida que já venceu fica de fora — ela é atraso.
    """
    await _tres_pessoas(cliente, marina)
    # Mais uma no mesmo dia do Marcos: o "vence primeiro" soma as duas.
    await cliente.post(
        "/dividas",
        json={
            "nome": "Rafa Moura",
            "valor_centavos": 12345,
            "emprestado_em": "2026-08-01",
            "vence_em": "2026-09-08",
        },
        headers=marina.cabecalho,
    )

    for caminho in ("/devedores", "/devedores?filtro=atrasados", "/devedores?busca=rafa"):
        topo = (await cliente.get(caminho, headers=marina.cabecalho)).json()
        # Da lista inteira, como as contagens: o filtro e a busca não mexem no topo.
        assert topo["total_atrasado_centavos"] == 50000, caminho
        assert topo["total_atrasado_formatado"] == "R$ 500,00", caminho
        assert topo["total_em_dia_centavos"] == 112345, caminho
        assert topo["total_em_dia_formatado"] == "R$ 1.123,45", caminho
        # O relógio do teste é 27/08/2026: 08/09 está a doze dias.
        assert topo["proximo_vencimento_dias"] == 12, caminho
        assert topo["proximo_vencimento_formatado"] == "R$ 623,45", caminho


async def test_sem_data_nenhuma_nao_ha_o_que_vence_primeiro(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`38c` — sem vencimento futuro, a célula vira "Sem prazo · N pessoas", e não um zero."""
    await cliente.post(
        "/dividas",
        json={"nome": "Tia Joelma", "valor_centavos": 39897, "emprestado_em": "2026-08-01"},
        headers=marina.cabecalho,
    )

    topo = (await cliente.get("/devedores", headers=marina.cabecalho)).json()

    assert topo["proximo_vencimento_dias"] is None
    assert topo["proximo_vencimento_formatado"] is None
    assert topo["total_atrasado_centavos"] == 0
    assert topo["total_em_dia_formatado"] == "R$ 398,97"


async def test_a_busca_do_topo_acha_por_pedaco_do_nome(cliente: AsyncClient, marina: Conta) -> None:
    """`27a` — sem acento e sem caixa: com 36 pessoas, rolar até um nome é o gesto mais caro."""
    await _tres_pessoas(cliente, marina)

    achado = (await cliente.get("/devedores?busca=joelma", headers=marina.cabecalho)).json()
    assert [d["nome"] for d in achado["devedores"]] == ["Tia Joelma"]

    # "Vinicius" sem acento acha "Vinícius"; e o pedaço do meio também serve.
    sem_acento = (await cliente.get("/devedores?busca=vinicius", headers=marina.cabecalho)).json()
    assert [d["nome"] for d in sem_acento["devedores"]] == ["Marcos Vinícius"]

    # A busca vale **dentro** do filtro: os dois se compõem, não se substituem.
    combinado = (
        await cliente.get("/devedores?filtro=atrasados&busca=marcos", headers=marina.cabecalho)
    ).json()
    assert combinado["devedores"] == []


async def test_filtro_que_nao_existe_e_recusado(cliente: AsyncClient, marina: Conta) -> None:
    """RN-182 — um filtro desconhecido devolveria a lista inteira, e a tela mentiria."""
    resposta = await cliente.get("/devedores?filtro=quitados", headers=marina.cabecalho)
    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-182"
