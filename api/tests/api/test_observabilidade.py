"""O que fica visível depois do deploy (estratégia, seção 09).

Três dos quatro pontos são do servidor: taxa de erro por endpoint, falha de ferramenta do Téo e
latência do loop. O que se verifica é que o evento sai, com a forma que um coletor consegue ler —
e sem dado de usuário dentro (RN-164).
"""

from __future__ import annotations

import json

import pytest
from httpx import AsyncClient

from tests.api.conftest import Conta
from tests.teo.roteiro import ProvedorRoteirizado, chamar, falar


def _eventos(capturado: pytest.LogCaptureFixture, nome: str) -> list[dict[str, object]]:
    linhas = [json.loads(r.getMessage()) for r in capturado.records if r.name == "medeve"]
    return [linha for linha in linhas if linha["evento"] == nome]


async def test_cada_requisicao_vira_uma_linha_com_rota_status_e_duracao(
    cliente: AsyncClient, marina: Conta, caplog: pytest.LogCaptureFixture
) -> None:
    """A taxa de erro por endpoint sai daqui: sem a linha, não há o que somar."""
    with caplog.at_level("INFO", logger="medeve"):
        await cliente.get("/devedores", headers=marina.cabecalho)

    evento = _eventos(caplog, "requisicao")[-1]
    assert evento["metodo"] == "GET"
    assert evento["rota"] == "/devedores"
    assert evento["status"] == 200
    assert isinstance(evento["duracao_ms"], float)


async def test_a_rota_vai_como_molde_e_sem_dado_de_usuario(
    cliente: AsyncClient, marina: Conta, caplog: pytest.LogCaptureFixture
) -> None:
    """`/devedores/{devedor_id}`, não o id concreto.

    Com o id dentro, cada requisição vira uma série própria e não existe "taxa de erro por
    endpoint" nenhuma. E o token do cabeçalho não pode vazar para o log (RN-164).
    """
    criado = (
        await cliente.post(
            "/dividas",
            json={"nome": "Carlos Silva", "valor_centavos": 60000, "emprestado_em": "2026-06-02"},
            headers=marina.cabecalho,
        )
    ).json()

    with caplog.at_level("INFO", logger="medeve"):
        await cliente.get(f"/devedores/{criado['id']}", headers=marina.cabecalho)

    evento = _eventos(caplog, "requisicao")[-1]
    assert evento["rota"] == "/devedores/{devedor_id}"
    inteiro = json.dumps(evento)
    assert criado["id"] not in inteiro
    assert marina.cabecalho["Authorization"].removeprefix("Bearer ") not in inteiro
    assert marina.email not in inteiro


async def test_o_erro_tambem_e_medido(
    cliente: AsyncClient, marina: Conta, caplog: pytest.LogCaptureFixture
) -> None:
    """Alertar em desvio exige ver o 4xx e o 5xx com a mesma forma do 200."""
    with caplog.at_level("INFO", logger="medeve"):
        await cliente.get(
            "/devedores/00000000-0000-0000-0000-000000000009", headers=marina.cabecalho
        )

    assert _eventos(caplog, "requisicao")[-1]["status"] == 404


async def test_a_latencia_do_loop_do_teo_e_registrada(
    cliente: AsyncClient,
    marina: Conta,
    provedor: ProvedorRoteirizado,
    caplog: pytest.LogCaptureFixture,
) -> None:
    """O loop degrada de fora para dentro sem quebrar nada — só medindo se enxerga."""
    provedor.responder_com(falar("Oi!"))

    with caplog.at_level("INFO", logger="medeve"):
        await cliente.post("/teo/mensagens", json={"texto": "oi"}, headers=marina.cabecalho)

    evento = _eventos(caplog, "teo.loop")[-1]
    assert evento["desfecho"] == "respondeu"
    assert evento["rodadas"] == 1
    assert isinstance(evento["duracao_ms"], float)


async def test_ferramenta_que_estoura_grita(
    cliente: AsyncClient,
    marina: Conta,
    provedor: ProvedorRoteirizado,
    caplog: pytest.LogCaptureFixture,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Tool que levanta exceção é bug de código, não do modelo, e deve gritar (seção 09).

    O defeito é simulado na fronteira do catálogo — a ferramenta é substituída por uma que
    estoura —, porque nenhuma das nossas o faz de propósito: é justamente isso que o alerta
    existe para pegar no dia em que uma passar a fazer.
    """
    import dataclasses

    from app.teo import ferramentas

    async def explodir(contexto: object, argumentos: dict[str, object]) -> ferramentas.Resultado:
        raise RuntimeError("banco fora do ar")

    quebrada = dataclasses.replace(ferramentas.POR_NOME["listar_devedores"], executar=explodir)
    monkeypatch.setitem(ferramentas.POR_NOME, "listar_devedores", quebrada)
    provedor.responder_com(chamar("listar_devedores"))

    # O erro sobe — no servidor de verdade ele vira 500; aqui o transporte ASGI o repassa ao
    # teste. O que não pode acontecer é a conversa seguir fingindo que a ação deu certo.
    with caplog.at_level("ERROR", logger="medeve"), pytest.raises(RuntimeError):
        await cliente.post(
            "/teo/mensagens", json={"texto": "quem me deve?"}, headers=marina.cabecalho
        )

    assert _eventos(caplog, "teo.ferramenta.falhou")[-1]["ferramenta"] == "listar_devedores"
