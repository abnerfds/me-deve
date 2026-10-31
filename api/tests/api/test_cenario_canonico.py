"""O retrato do design, montado pela API de verdade.

Se algum número desta tela divergir do desenho, este arquivo fica vermelho. É a ponte entre
`design/Me Deve.dc.html` e o que a API devolve: emprestado R$ 2.000 · recebido R$ 760 ·
em aberto R$ 1.240 · 38% recebido · R$ 320 em agosto, agosto sendo o melhor mês.
"""

from __future__ import annotations

from typing import Any

from httpx import AsyncClient

from tests.api.conftest import Conta

#: Cada pessoa do retrato: nome, valor emprestado, data, vencimento, observação e pagamentos.
RETRATO: list[dict[str, Any]] = [
    {
        "nome": "Rafael Costa",
        "valor_centavos": 20000,
        "emprestado_em": "2026-05-20",
        "vence_em": None,
        "descricao": "Ingresso do show",
        "pagamentos": [(9000, "2026-06-15"), (11000, "2026-08-20")],
    },
    {
        "nome": "Carlos Silva",
        "valor_centavos": 60000,
        "emprestado_em": "2026-06-02",
        "vence_em": "2026-08-15",
        "descricao": "Conserto do carro",
        "pagamentos": [(5000, "2026-06-20"), (10000, "2026-07-10")],
    },
    {
        "nome": "Ana Beatriz",
        "valor_centavos": 40000,
        "emprestado_em": "2026-07-14",
        "vence_em": None,
        "descricao": "Pix da viagem",
        "pagamentos": [(2000, "2026-08-03")],
    },
    {
        "nome": "João Pedro",
        "valor_centavos": 50000,
        "emprestado_em": "2026-07-20",
        "vence_em": None,
        "descricao": "Parcela do celular",
        "pagamentos": [(20000, "2026-07-28"), (5000, "2026-08-10")],
    },
    {
        "nome": "Mariana Lopes",
        "valor_centavos": 30000,
        "emprestado_em": "2026-08-10",
        "vence_em": None,
        "descricao": "Mercado do mês",
        "pagamentos": [(14000, "2026-08-18")],
    },
]


async def montar_retrato(cliente: AsyncClient, dono: Conta) -> dict[str, str]:
    """Cria as cinco pessoas do retrato canônico. Devolve nome -> id do devedor."""
    identificadores: dict[str, str] = {}
    for pessoa in RETRATO:
        resposta = await cliente.post(
            "/dividas",
            json={
                "nome": pessoa["nome"],
                "valor_centavos": pessoa["valor_centavos"],
                "emprestado_em": pessoa["emprestado_em"],
                "vence_em": pessoa["vence_em"],
                "descricao": pessoa["descricao"],
            },
            headers=dono.cabecalho,
        )
        assert resposta.status_code == 201, resposta.text
        devedor_id = resposta.json()["id"]
        identificadores[pessoa["nome"]] = devedor_id

        for valor, quando in pessoa["pagamentos"]:
            pago = await cliente.post(
                f"/devedores/{devedor_id}/pagamentos",
                json={"valor_centavos": valor, "pago_em": quando},
                headers=dono.cabecalho,
            )
            assert pago.status_code == 201, pago.text
    return identificadores


async def test_topo_do_inicio_bate_com_5a(cliente: AsyncClient, marina: Conta) -> None:
    """`5a` — "Ainda tenho a receber R$ 1.240,00" (RN-045)."""
    await montar_retrato(cliente, marina)
    pagina = (await cliente.get("/devedores", headers=marina.cabecalho)).json()

    assert pagina["total_aberto_formatado"] == "R$ 1.240,00"
    assert pagina["total_recebido_formatado"] == "R$ 760,00"
    assert pagina["quantidade_quitados"] == 1


async def test_ordem_e_cards_da_lista_batem_com_5a(cliente: AsyncClient, marina: Conta) -> None:
    """`5a` e `5b` — ordem, valores, percentuais e atraso, exatamente como desenhados."""
    await montar_retrato(cliente, marina)
    pagina = (await cliente.get("/devedores", headers=marina.cabecalho)).json()
    cards = pagina["devedores"]

    assert [c["nome"] for c in cards] == [
        "Carlos Silva",
        "Ana Beatriz",
        "João Pedro",
        "Mariana Lopes",
    ]

    carlos, ana, joao, mariana = cards

    assert carlos["saldo_formatado"] == "R$ 450,00"
    assert carlos["total_pago_formatado"] == "R$ 150,00"
    assert carlos["percentual_pago"] == 25
    assert carlos["status"] == "atrasada"
    assert carlos["dias_de_atraso"] == 12
    assert carlos["descricao"] == "Conserto do carro"

    assert (ana["saldo_formatado"], ana["percentual_pago"], ana["status"]) == (
        "R$ 380,00",
        5,
        "em_dia",
    )
    assert (joao["saldo_formatado"], joao["percentual_pago"]) == ("R$ 250,00", 50)
    assert (mariana["saldo_formatado"], mariana["percentual_pago"]) == ("R$ 160,00", 47)


async def test_quitados_traz_o_rafael_ja_quitado(cliente: AsyncClient, marina: Conta) -> None:
    """`27e` e `5b` — quitado ganha ✓ no avatar e a data de quitação."""
    await montar_retrato(cliente, marina)
    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()

    assert len(quitados["devedores"]) == 1
    rafael = quitados["devedores"][0]
    assert rafael["nome"] == "Rafael Costa"
    # O avatar de quem está quitado vira ✓ na tela, mas a API manda a letra: o glifo é
    # decisão de desenho, e a Figtree do app não o tem.
    assert rafael["inicial"] == "R"
    assert rafael["status"] == "quitada"
    assert rafael["percentual_pago"] == 100
    assert rafael["data_de_referencia"] == "2026-08-20"
    # `27e` — "Ingresso do show · 2 pagamentos · quitado em 20/08".
    assert rafael["quantidade_de_pagamentos"] == 2


async def test_o_topo_dos_quitados_resume_o_que_ja_voltou(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-183 — o total do topo de `27e`, com centavo e somado sobre a lista inteira."""
    await montar_retrato(cliente, marina)
    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()

    # O Rafael acertou os R$ 200,00 do ingresso, e é o único quitado do retrato.
    assert quitados["total_pago_centavos"] == 20000
    assert quitados["total_pago_formatado"] == "R$ 200,00"
    assert quitados["quantidade_de_dividas"] == 1
    assert quitados["desde"] == "2026-08-20"


async def test_sem_ninguem_quitado_o_topo_nao_inventa_data(
    cliente: AsyncClient, marina: Conta
) -> None:
    """Lista vazia: zero somado e `desde` nulo — o app não escreve "desde" nenhum."""
    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()

    assert quitados["devedores"] == []
    assert quitados["total_pago_centavos"] == 0
    assert quitados["total_pago_formatado"] == "R$ 0,00"
    assert quitados["quantidade_de_dividas"] == 0
    assert quitados["desde"] is None


async def test_detalhe_do_carlos_bate_com_1h(cliente: AsyncClient, marina: Conta) -> None:
    """`1h` — "pagou R$ 150 (25%) de R$ 600", histórico e mensagem de cobrança."""
    identificadores = await montar_retrato(cliente, marina)
    detalhe = (
        await cliente.get(f"/devedores/{identificadores['Carlos Silva']}", headers=marina.cabecalho)
    ).json()

    assert detalhe["total_aberto_formatado"] == "R$ 450,00"
    assert detalhe["total_pago_formatado"] == "R$ 150,00"
    assert detalhe["total_emprestado_formatado"] == "R$ 600,00"
    assert detalhe["percentual_pago"] == 25
    assert detalhe["dias_de_atraso"] == 12

    historico = detalhe["dividas"][0]["pagamentos"]
    assert [(p["valor_formatado"], p["pago_em"]) for p in historico] == [
        ("R$ 100,00", "2026-07-10"),
        ("R$ 50,00", "2026-06-20"),
    ]
    # `27b`: "R$ 100,00 · 10/07 · sobrou R$ 450,00". Com o centavo (RN-179): compacto, o mesmo
    # campo saía "R$ 450" numa dívida e "R$ 450,50" na outra.
    assert historico[0]["saldo_apos_formatado"] == "R$ 450,00"

    assert detalhe["mensagem_de_cobranca"] == (
        "Oi Carlos! Passando pra lembrar dos R$ 450 que ficaram do dia 02/06. "
        "Consegue acertar essa semana?"
    )


async def test_resumo_bate_com_1k(cliente: AsyncClient, marina: Conta) -> None:
    """`1k` — todos os números da tela de Resumo (RN-130 a RN-134)."""
    await montar_retrato(cliente, marina)
    resumo = (await cliente.get("/resumo", headers=marina.cabecalho)).json()

    assert resumo["recebido_no_mes_formatado"] == "R$ 320"
    assert resumo["mes_corrente"] == "ago"
    assert resumo["melhor_mes"] is True
    assert resumo["devedores_ativos"] == 4
    assert resumo["devedores_atrasados"] == 1
    assert resumo["total_emprestado_formatado"] == "R$ 2.000"
    assert resumo["total_recebido_formatado"] == "R$ 760"
    assert resumo["total_aberto_formatado"] == "R$ 1.240"
    assert resumo["percentual_recebido"] == 38

    # "Quem está atrasado — R$ 450 · 36% do aberto"
    assert [a["nome"] for a in resumo["atrasados"]] == ["Carlos Silva"]
    assert resumo["atrasados"][0]["saldo_formatado"] == "R$ 450"
    assert resumo["atrasados"][0]["dias_de_atraso"] == 12
    assert resumo["percentual_atrasado_do_aberto"] == 36


async def test_grafico_do_resumo_tem_seis_meses_com_os_valores_certos(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`1k` — "Recebi por mês", com zero nos meses sem recebimento (RN-134)."""
    await montar_retrato(cliente, marina)
    resumo = (await cliente.get("/resumo", headers=marina.cabecalho)).json()

    barras = {b["rotulo"]: b["recebido_centavos"] for b in resumo["grafico"]}
    assert [b["rotulo"] for b in resumo["grafico"]] == [
        "mar",
        "abr",
        "mai",
        "jun",
        "jul",
        "ago",
    ]
    assert barras["ago"] == 32000
    assert barras["jul"] == 30000
    assert barras["jun"] == 14000
    assert barras["mai"] == 0


async def test_carlos_pede_mais_trinta_do_lanche(cliente: AsyncClient, marina: Conta) -> None:
    """`7a` e `7b` — segunda dívida na mesma pessoa; o total dele vira R$ 480 (RN-010, RN-011)."""
    identificadores = await montar_retrato(cliente, marina)

    resposta = await cliente.post(
        "/dividas",
        json={
            "nome": "carlos silva",  # RN-011: sem diferenciar maiúsculas
            "valor_centavos": 3000,
            "emprestado_em": "2026-08-27",
            "descricao": "Lanche",
        },
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 201
    assert resposta.headers["X-Devedor-Ja-Existia"] == "1"

    detalhe = resposta.json()
    assert detalhe["id"] == identificadores["Carlos Silva"]
    assert detalhe["total_aberto_formatado"] == "R$ 480,00"
    assert len(detalhe["dividas"]) == 2
    assert detalhe["mensagem_de_cobranca"] == (
        "Oi Carlos! Passando pra lembrar dos R$ 480 (conserto do carro + lanche) "
        "que ficaram do dia 02/06. Consegue acertar essa semana?"
    )


async def test_pagamento_do_carlos_abate_da_mais_antiga(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`7c` — R$ 100 abatem do conserto (02/06), não do lanche (RN-081)."""
    identificadores = await montar_retrato(cliente, marina)
    carlos = identificadores["Carlos Silva"]
    await cliente.post(
        "/dividas",
        json={
            "nome": "Carlos Silva",
            "valor_centavos": 3000,
            "emprestado_em": "2026-08-27",
            "descricao": "Lanche",
        },
        headers=marina.cabecalho,
    )

    resposta = await cliente.post(
        f"/devedores/{carlos}/pagamentos",
        json={"valor_centavos": 10000, "pago_em": "2026-08-27"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 201

    dividas = {d["descricao"]: d for d in resposta.json()["devedor"]["dividas"]}
    assert dividas["Conserto do carro"]["saldo_formatado"] == "R$ 350,00"
    assert dividas["Lanche"]["saldo_formatado"] == "R$ 30,00"
    # `3b`: "Carlos agora deve R$ 350" — com o lanche, o total dele fica R$ 380.
    assert resposta.json()["devedor"]["total_aberto_formatado"] == "R$ 380,00"


async def test_a_data_do_quitado_e_a_ultima_quitacao_dele(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`27e` — a data e a descrição do cartão saem da **mesma** dívida: a última acertada.

    Quem pegou duas vezes e acertou a mais nova primeiro via, no cartão, a quitação da dívida
    emprestada mais recentemente — enquanto a lista se ordenava pela última quitação. As duas
    datas divergiam, o rótulo do mês se repetia, e o cartão dizia um dia em que a pessoa ainda
    devia. As quitações precisam cair em **meses diferentes**, senão as duas leituras coincidem
    e o teste passa com o defeito de volta.
    """
    pessoa = (
        await cliente.post(
            "/dividas",
            json={
                "nome": "Ana Paula",
                "valor_centavos": 30000,
                "emprestado_em": "2026-03-01",
                "descricao": "Reforma",
            },
            headers=marina.cabecalho,
        )
    ).json()
    await cliente.post(
        "/dividas",
        json={
            "nome": "Ana Paula",
            "valor_centavos": 10000,
            "emprestado_em": "2026-06-10",
            "descricao": "Uber",
        },
        headers=marina.cabecalho,
    )
    detalhe = (await cliente.get(f"/devedores/{pessoa['id']}", headers=marina.cabecalho)).json()
    por_descricao = {d["descricao"]: d["id"] for d in detalhe["dividas"]}

    # O Uber, emprestado depois, é acertado em julho; a Reforma, em agosto.
    for descricao, valor, quando in (
        ("Uber", 10000, "2026-07-15"),
        ("Reforma", 30000, "2026-08-20"),
    ):
        await cliente.post(
            f"/devedores/{pessoa['id']}/pagamentos",
            json={
                "valor_centavos": valor,
                "pago_em": quando,
                "divida_id": por_descricao[descricao],
            },
            headers=marina.cabecalho,
        )

    quitados = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    ana = quitados["devedores"][0]
    # A data é a da última quitação — a mesma por onde `ordenar_quitados` ordena a lista. Com o
    # critério antigo ela também dava isto, porque a referência passou a ser a dívida acertada
    # por último: quem morde de verdade é a descrição, logo abaixo.
    assert ana["data_de_referencia"] == "2026-08-20"
    # E a descrição é a **dessa** dívida, não a da que ela pegou por último.
    assert ana["descricao"] == "Reforma"
    # O topo conta desde a primeira quitação de todas, e não desde a última de cada pessoa.
    assert quitados["desde"] == "2026-07-15"
    assert ana["quantidade_de_pagamentos"] == 2


async def test_extrato_do_resumo_bate_com_o_retrato(cliente: AsyncClient, marina: Conta) -> None:
    """`45a` — o total, a linha de atraso e o extrato mês a mês, do mais novo ao primeiro."""
    await montar_retrato(cliente, marina)
    extrato = (await cliente.get("/resumo/extrato", headers=marina.cabecalho)).json()

    assert extrato["total_aberto_formatado"] == "R$ 1.240,00"
    # Só o Carlos venceu (15/08) e ainda deve R$ 450.
    assert (extrato["devedores_atrasados"], extrato["total_atrasado_formatado"]) == (
        1,
        "R$ 450,00",
    )

    meses = extrato["meses"]
    assert [(m["ano"], m["mes"], m["rotulo"], m["nome"]) for m in meses] == [
        (2026, 8, "ago", "agosto"),
        (2026, 7, "jul", "julho"),
        (2026, 6, "jun", "junho"),
        (2026, 5, "mai", "maio"),
    ]
    agosto = meses[0]
    assert (agosto["recebido_formatado"], agosto["emprestado_formatado"]) == (
        "R$ 320,00",
        "R$ 300,00",
    )
    assert (agosto["pagamentos"], agosto["dividas_novas"]) == (4, 1)

    # O pagamento de 20/08 zerou a dívida do Rafael: "Pagou tudo".
    rafael = next(m for m in agosto["movimentos"] if m["nome"] == "Rafael Costa")
    assert (rafael["pagamento"], rafael["quitou"], rafael["valor_formatado"]) == (
        True,
        True,
        "R$ 110,00",
    )
    # A dívida do Carlos entra em junho, com o vencimento.
    carlos = next(m for m in meses[2]["movimentos"] if not m["pagamento"])
    assert (carlos["nome"], carlos["data"], carlos["vence_em"]) == (
        "Carlos Silva",
        "2026-06-02",
        "2026-08-15",
    )
