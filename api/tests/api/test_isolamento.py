"""A varredura que protege contra a única falha realmente catastrófica: ler a dívida de outro.

RN-090 — todo recurso pertence a exatamente um usuário pela cadeia
`pagamento → dívida → devedor → usuário`, e é essa cadeia que cada rota percorre antes de
responder.

Não confie em revisão de código para isso. A varredura é parametrizada sobre **todas** as rotas
que recebem id de recurso, e o teste de completude reprova quando alguém adiciona uma rota nova
e esquece de incluí-la aqui.

RN-091: a resposta é **404, nunca 403** — 403 confirmaria que o recurso existe.
"""

from __future__ import annotations

import re
from collections.abc import Iterable, Iterator
from typing import Any

import pytest
from fastapi import FastAPI
from fastapi.routing import APIRoute
from httpx import AsyncClient
from starlette.routing import BaseRoute

from tests.api.conftest import Conta
from tests.teo.roteiro import ProvedorRoteirizado, chamar, falar

#: Toda rota que recebe id de recurso no caminho. Método, rota e corpo mínimo válido.
ROTAS_COM_RECURSO: list[tuple[str, str, dict[str, Any] | None]] = [
    ("GET", "/devedores/{devedor_id}", None),
    ("PATCH", "/devedores/{devedor_id}", {"nome": "Outro Nome"}),
    ("DELETE", "/devedores/{devedor_id}", None),
    (
        "POST",
        "/devedores/{devedor_id}/pagamentos",
        {"valor_centavos": 100, "pago_em": "2026-08-27"},
    ),
    ("POST", "/devedores/{devedor_id}/quitar", None),
    ("PATCH", "/dividas/{divida_id}", {"valor_centavos": 70000}),
    ("DELETE", "/dividas/{divida_id}", None),
    ("POST", "/dividas/{divida_id}/quitar", None),
    ("PATCH", "/pagamentos/{pagamento_id}", {"valor_centavos": 5000}),
    ("DELETE", "/pagamentos/{pagamento_id}", None),
    ("POST", "/journal/{journal_id}/desfazer", None),
    ("GET", "/exportacoes/{devedor_id}.csv", None),
    ("GET", "/exportacoes/{devedor_id}.pdf", None),
    ("POST", "/teo/propostas/{proposta_id}/confirmar", None),
    # RN-194 — o acompanhamento, do lado de quem emprestou, passa pela mesma cadeia.
    ("GET", "/devedores/{devedor_id}/acompanhamento", None),
    ("POST", "/devedores/{devedor_id}/convite", {}),
    ("POST", "/devedores/{devedor_id}/convite/reenviar", None),
    ("DELETE", "/devedores/{devedor_id}/convite", None),
    ("DELETE", "/devedores/{devedor_id}/acompanhamento", None),
]

#: Parâmetros de caminho que não são recurso de ninguém — ficam fora da varredura.
#:
#: As duas de quem deve (`/acompanhando/...`) têm dono do outro lado do vínculo: montar aqui o
#: recurso exigiria uma terceira conta e um convite aceito em cada um dos testes da varredura.
#: A posse delas — o Bob recebe 404 — é provada em `test_acompanhamento.py` (RN-194).
_PARAMETROS_IGNORADOS: set[str] = {"quem_emprestou_id", "aviso_id"}


async def _montar_recursos(
    cliente: AsyncClient, dono: Conta, provedor: ProvedorRoteirizado
) -> dict[str, str]:
    """Cria um devedor, uma dívida, um pagamento e uma proposta do Téo pertencentes a `dono`."""
    resposta = await cliente.post(
        "/dividas",
        json={
            "nome": "Carlos Silva",
            "valor_centavos": 60000,
            "emprestado_em": "2026-06-02",
            "vence_em": "2026-08-15",
            "descricao": "Conserto do carro",
        },
        headers=dono.cabecalho,
    )
    assert resposta.status_code == 201, resposta.text
    devedor = resposta.json()

    pagamento = await cliente.post(
        f"/devedores/{devedor['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-10"},
        headers=dono.cabecalho,
    )
    assert pagamento.status_code == 201, pagamento.text

    provedor.responder_com(
        chamar("criar_divida", nome="Bianca Ramos", valor_centavos=8000), falar("Confere?")
    )
    conversa = await cliente.post(
        "/teo/mensagens", json={"texto": "a Bianca pegou 80"}, headers=dono.cabecalho
    )
    assert conversa.status_code == 200, conversa.text

    # Um convite aberto, para "reenviar" ter o que reenviar na contraprova.
    convite = await cliente.post(
        f"/devedores/{devedor['id']}/convite", json={}, headers=dono.cabecalho
    )
    assert convite.status_code == 201, convite.text

    return {
        "devedor_id": devedor["id"],
        "divida_id": devedor["dividas"][0]["id"],
        "journal_id": pagamento.json()["desfazer"]["journal_id"],
        "pagamento_id": pagamento.json()["devedor"]["dividas"][0]["pagamentos"][0]["id"],
        "proposta_id": conversa.json()["blocos"][1]["proposta_id"],
    }


async def test_resolver_o_token_nao_carrega_o_historico_inteiro(
    cliente: AsyncClient, marina: Conta, provedor: ProvedorRoteirizado
) -> None:
    """Toda rota autenticada resolve o portador do token — e só isso.

    Com carregamento ansioso na relação de devedores, o SQLAlchemy trazia devedores, dívidas e
    pagamentos junto, em requisições que não olham para dívida nenhuma. A conta inteira era
    materializada para responder um `PATCH /configuracoes`.
    """
    await _montar_recursos(cliente, marina, provedor)

    resposta = await cliente.patch(
        "/configuracoes", json={"lembrete_diario": True}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200


async def test_a_posse_e_provada_pela_cadeia_inteira(
    cliente: AsyncClient, marina: Conta, bob: Conta, provedor: ProvedorRoteirizado
) -> None:
    """RN-090 — `pagamento → dívida → devedor → usuário`, e cada elo é conferido.

    O Bob tem conta, tem devedor, tem dívida e tem pagamento — só que os dele. Pedir pelos ids
    da Marina, um a um, tem de dar 404 em cada nível: é a cadeia que decide, não o fato de o
    recurso existir.
    """
    da_marina = await _montar_recursos(cliente, marina, provedor)
    await _montar_recursos(cliente, bob, provedor)

    for caminho in (
        f"/devedores/{da_marina['devedor_id']}",
        f"/exportacoes/{da_marina['devedor_id']}.csv",
    ):
        resposta = await cliente.get(caminho, headers=bob.cabecalho)
        assert resposta.status_code == 404, caminho

    # A dívida existe e é de um devedor que existe — mas de outro dono.
    editar = await cliente.patch(
        f"/dividas/{da_marina['divida_id']}",
        json={"valor_centavos": 100},
        headers=bob.cabecalho,
    )
    assert editar.status_code == 404

    # E o journal, que é o elo mais fundo: o pagamento é da dívida, que é do devedor, que é dela.
    desfazer = await cliente.post(
        f"/journal/{da_marina['journal_id']}/desfazer", headers=bob.cabecalho
    )
    assert desfazer.status_code == 404

    # Contraprova: os recursos do Bob continuam alcançáveis por ele.
    assert (await cliente.get("/devedores", headers=bob.cabecalho)).status_code == 200


@pytest.mark.parametrize(
    ("metodo", "rota", "corpo"), ROTAS_COM_RECURSO, ids=lambda v: v if isinstance(v, str) else ""
)
async def test_ninguem_alcanca_recurso_de_outro_usuario(
    cliente: AsyncClient,
    marina: Conta,
    bob: Conta,
    provedor: ProvedorRoteirizado,
    metodo: str,
    rota: str,
    corpo: dict[str, Any] | None,
) -> None:
    """RN-091 — o Bob nunca vê nem toca no que é da Marina."""
    recursos = await _montar_recursos(cliente, marina, provedor)
    caminho = rota.format(**recursos)

    resposta = await cliente.request(metodo, caminho, json=corpo, headers=bob.cabecalho)

    assert resposta.status_code == 404, f"{metodo} {caminho} devolveu {resposta.status_code}"
    assert resposta.json()["regra"] == "RN-091"


@pytest.mark.parametrize(
    ("metodo", "rota", "corpo"), ROTAS_COM_RECURSO, ids=lambda v: v if isinstance(v, str) else ""
)
async def test_dono_alcanca_o_proprio_recurso(
    cliente: AsyncClient,
    marina: Conta,
    provedor: ProvedorRoteirizado,
    metodo: str,
    rota: str,
    corpo: dict[str, Any] | None,
) -> None:
    """Contraprova: sem isto, uma rota quebrada passaria na varredura devolvendo 404 para todos."""
    recursos = await _montar_recursos(cliente, marina, provedor)
    caminho = rota.format(**recursos)

    resposta = await cliente.request(metodo, caminho, json=corpo, headers=marina.cabecalho)

    # 402 conta como passar: o dono foi reconhecido e barrado pelo plano (RN-145), não pela posse.
    # Um 3xx aqui seria redirecionamento — e um redirecionamento silencioso esconderia
    # exatamente o que esta contraprova existe para mostrar.
    aceitos = {*range(200, 300), 402}
    assert resposta.status_code in aceitos, f"{metodo} {caminho}: {resposta.text}"


@pytest.mark.parametrize(
    ("metodo", "rota", "corpo"), ROTAS_COM_RECURSO, ids=lambda v: v if isinstance(v, str) else ""
)
async def test_sem_token_nao_se_alcanca_nada(
    cliente: AsyncClient,
    marina: Conta,
    provedor: ProvedorRoteirizado,
    metodo: str,
    rota: str,
    corpo: dict[str, Any] | None,
) -> None:
    """Rota com recurso sem autenticação responde 401 — nunca vaza por falta de cabeçalho."""
    recursos = await _montar_recursos(cliente, marina, provedor)
    resposta = await cliente.request(metodo, rota.format(**recursos), json=corpo)
    assert resposta.status_code == 401


def _todas_as_rotas(rotas: Iterable[BaseRoute]) -> Iterator[APIRoute]:
    """Achata os routers incluídos até chegar nas rotas de verdade."""
    for rota in rotas:
        internas = getattr(rota, "routes", None) or getattr(
            getattr(rota, "original_router", None), "routes", None
        )
        if internas:
            yield from _todas_as_rotas(internas)
        elif isinstance(rota, APIRoute):
            yield rota


def test_toda_rota_com_id_de_recurso_esta_na_varredura(aplicacao: FastAPI) -> None:
    """O teste de completude.

    Sem ele, a varredura vira uma lista que envelhece: alguém adiciona um endpoint com id no
    caminho, esquece de incluir aqui, e o buraco passa despercebido.

    A lista vem do **roteador**, não do OpenAPI: rota com `include_in_schema=False` não aparece
    no esquema, e uma delas existe (`GET /nova-senha`). Uma rota escondida do contrato com id de
    recurso no caminho ficaria de fora da varredura de isolamento sem ninguém notar — o esquema
    diz o que o client Dart enxerga, não o que o servidor atende.

    O achatamento é recursivo porque as versões recentes do FastAPI guardam cada router incluído
    num invólucro (`original_router`) em vez de copiar as rotas para `app.routes`.
    """
    declaradas = {(metodo, rota) for metodo, rota, _ in ROTAS_COM_RECURSO}

    registradas: set[tuple[str, str]] = set()
    for rota in _todas_as_rotas(aplicacao.routes):
        parametros = set(re.findall(r"\{(\w+)\}", rota.path))
        if not parametros or parametros <= _PARAMETROS_IGNORADOS:
            continue
        for metodo in rota.methods or set():
            registradas.add((metodo.upper(), rota.path))

    assert registradas, (
        "nenhuma rota com id de recurso encontrada — o teste não está verificando nada"
    )

    faltando = registradas - declaradas
    assert not faltando, (
        "rotas com id de recurso fora da varredura de isolamento — "
        f"inclua em ROTAS_COM_RECURSO: {sorted(faltando)}"
    )

    sobrando = declaradas - registradas
    assert not sobrando, f"rotas na varredura que não existem mais: {sorted(sobrando)}"


async def test_divida_de_outro_devedor_nao_recebe_o_pagamento(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-085 e RN-091 — o id de recurso também viaja no **corpo**, e a varredura não o vê.

    `ROTAS_COM_RECURSO` cobre id de caminho, e o teste de completude o procura com uma expressão
    sobre `rota.path`: um id no corpo nunca seria acusado. `divida_id` é um deles. O
    comportamento está certo hoje — o casamento é contra as dívidas **daquele** devedor —, mas
    trocá-lo por uma busca no escopo do usuário moveria dinheiro entre devedores da mesma conta
    com a suíte inteira verde.
    """
    carlos = await _devedor_com_divida(cliente, marina, "Carlos Silva", 45000)
    ana = await _devedor_com_divida(cliente, marina, "Ana Beatriz", 38000)

    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 100, "pago_em": "2026-08-27", "divida_id": ana["divida_id"]},
        headers=marina.cabecalho,
    )

    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-085"

    # E o saldo do outro devedor não se mexeu.
    depois = await cliente.get(f"/devedores/{ana['id']}", headers=marina.cabecalho)
    assert depois.status_code == 200, depois.text
    assert depois.json()["total_aberto_centavos"] == 38000


async def test_divida_de_outra_conta_nao_recebe_o_pagamento(
    cliente: AsyncClient, marina: Conta, bob: Conta
) -> None:
    """O mesmo pelo corpo, atravessando contas: o pior caso de RN-091."""
    carlos = await _devedor_com_divida(cliente, marina, "Carlos Silva", 45000)
    alheio = await _devedor_com_divida(cliente, bob, "Devedor do Bob", 20000)

    resposta = await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 100, "pago_em": "2026-08-27", "divida_id": alheio["divida_id"]},
        headers=marina.cabecalho,
    )

    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-085"

    depois = await cliente.get(f"/devedores/{alheio['id']}", headers=bob.cabecalho)
    assert depois.json()["total_aberto_centavos"] == 20000


async def _devedor_com_divida(
    cliente: AsyncClient, dono: Conta, nome: str, centavos: int
) -> dict[str, str]:
    """Um devedor com uma dívida aberta, e os dois ids que os testes acima cruzam."""
    divida = await cliente.post(
        "/dividas",
        json={
            "nome": nome,
            "valor_centavos": centavos,
            "emprestado_em": "2026-08-01",
            "vence_em": "2026-08-15",
        },
        headers=dono.cabecalho,
    )
    assert divida.status_code == 201, divida.text
    # `POST /dividas` devolve o detalhe do devedor (`7a`), não a dívida.
    corpo = divida.json()
    return {"id": corpo["id"], "divida_id": corpo["dividas"][0]["id"]}


async def test_a_lista_principal_e_os_chips_dela_param_na_conta(
    cliente: AsyncClient, marina: Conta, bob: Conta, provedor: ProvedorRoteirizado
) -> None:
    """`27a` — a rota não tem id no caminho, então a varredura de posse não a alcança.

    Ela devolve a lista, dois totais em dinheiro e as contagens dos chips (RN-182): uma consulta
    que esqueça o `usuario_id` não daria 404 nenhum, daria o dinheiro e a contagem de outra
    pessoa no topo da tela.
    """
    await _montar_recursos(cliente, marina, provedor)

    for caminho in ("/devedores", "/devedores?filtro=atrasados", "/devedores?busca=carlos"):
        do_bob = (await cliente.get(caminho, headers=bob.cabecalho)).json()
        assert do_bob["devedores"] == [], caminho
        assert do_bob["total_aberto_centavos"] == 0, caminho
        assert do_bob["total_recebido_centavos"] == 0, caminho
        assert do_bob["quantidade_atrasados"] == 0, caminho
        assert do_bob["quantidade_em_dia"] == 0, caminho
        assert do_bob["quantidade_quitados"] == 0, caminho
        assert do_bob["total_atrasado_centavos"] == 0, caminho
        assert do_bob["total_em_dia_centavos"] == 0, caminho
        assert do_bob["proximo_vencimento_dias"] is None, caminho

    # E a dona vê o que é dela: sem isto, o teste passaria com a rota devolvendo vazio sempre.
    dela = (await cliente.get("/devedores", headers=marina.cabecalho)).json()
    assert len(dela["devedores"]) == 1
    assert dela["total_aberto_centavos"] > 0


async def test_o_extrato_do_resumo_para_na_conta(
    cliente: AsyncClient, marina: Conta, bob: Conta, provedor: ProvedorRoteirizado
) -> None:
    """`45a` — sem id no caminho: uma consulta sem `usuario_id` mostraria o dinheiro e os nomes
    de outra pessoa no extrato, e a varredura de posse não pegaria."""
    await _montar_recursos(cliente, marina, provedor)

    do_bob = (await cliente.get("/resumo/extrato", headers=bob.cabecalho)).json()
    assert do_bob["meses"] == []
    assert do_bob["total_aberto_centavos"] == 0
    assert do_bob["total_atrasado_centavos"] == 0
    assert do_bob["devedores_atrasados"] == 0

    dela = (await cliente.get("/resumo/extrato", headers=marina.cabecalho)).json()
    assert dela["meses"]
    assert dela["total_aberto_centavos"] > 0


async def test_a_lista_de_quitados_e_o_total_dela_param_na_conta(
    cliente: AsyncClient, marina: Conta, bob: Conta, provedor: ProvedorRoteirizado
) -> None:
    """`27e` — a rota não tem id no caminho, então a varredura de posse não a alcança.

    Ela devolve **uma lista inteira e um total somado**: uma consulta que esqueça o `usuario_id`
    não daria 404 nenhum, daria o dinheiro de outra pessoa no topo da tela de quem olhasse.
    """
    da_marina = await _montar_recursos(cliente, marina, provedor)
    await cliente.post(f"/dividas/{da_marina['divida_id']}/quitar", headers=marina.cabecalho)

    do_bob = (await cliente.get("/devedores/quitados", headers=bob.cabecalho)).json()
    assert do_bob["devedores"] == []
    assert do_bob["total_pago_centavos"] == 0
    assert do_bob["quantidade_de_dividas"] == 0
    assert do_bob["desde"] is None

    # E a dona vê o que é dela: sem isto, o teste passaria com a rota devolvendo vazio sempre.
    dela = (await cliente.get("/devedores/quitados", headers=marina.cabecalho)).json()
    assert len(dela["devedores"]) == 1
    assert dela["total_pago_centavos"] > 0
