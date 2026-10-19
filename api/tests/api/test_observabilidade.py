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


async def test_o_4xx_tambem_e_medido(
    cliente: AsyncClient, marina: Conta, caplog: pytest.LogCaptureFixture
) -> None:
    """Alertar em desvio exige ver o 4xx com a mesma forma do 200.

    O 5xx tem teste próprio logo abaixo — ele é o que some quando falta o `finally`.
    """
    with caplog.at_level("INFO", logger="medeve"):
        await cliente.get(
            "/devedores/00000000-0000-0000-0000-000000000009", headers=marina.cabecalho
        )

    assert _eventos(caplog, "requisicao")[-1]["status"] == 404


async def test_o_erro_nao_tratado_tambem_vira_linha(
    cliente: AsyncClient,
    marina: Conta,
    provedor: ProvedorRoteirizado,
    caplog: pytest.LogCaptureFixture,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """O 5xx é o evento que mais importa depois do deploy — e era o único que não saía.

    Sem `finally`, a exceção não tratada subia por cima do registro: a taxa de erro por endpoint
    enxergava 2xx e 4xx e ficava cega justamente para o que precisa acordar alguém.
    """
    import dataclasses

    from app.teo import ferramentas

    async def explodir(contexto: object, argumentos: dict[str, object]) -> ferramentas.Resultado:
        raise RuntimeError("banco fora do ar")

    quebrada = dataclasses.replace(ferramentas.POR_NOME["listar_devedores"], executar=explodir)
    monkeypatch.setitem(ferramentas.POR_NOME, "listar_devedores", quebrada)
    provedor.responder_com(chamar("listar_devedores"))

    with caplog.at_level("INFO", logger="medeve"), pytest.raises(RuntimeError):
        await cliente.post(
            "/teo/mensagens", json={"texto": "quem me deve?"}, headers=marina.cabecalho
        )

    evento = _eventos(caplog, "requisicao")[-1]
    assert evento["rota"] == "/teo/mensagens"
    assert evento["status"] == 500


async def test_url_sem_rota_nao_vira_serie_propria(
    cliente: AsyncClient, caplog: pytest.LogCaptureFixture
) -> None:
    """Scanner não pode criar série nova no coletor a cada endereço inventado."""
    with caplog.at_level("INFO", logger="medeve"):
        await cliente.get("/nao-existe/dd0f9c1e-1111-2222-3333-444455556666/segredo?q=1")

    evento = _eventos(caplog, "requisicao")[-1]
    assert evento["rota"] == "(desconhecida)"
    assert "dd0f9c1e" not in json.dumps(evento)


async def test_o_429_do_limite_sai_com_a_rota_que_foi_barrada(
    cliente: AsyncClient, caplog: pytest.LogCaptureFixture
) -> None:
    """RN-165 — o 429 volta antes do roteamento, e caía no log como "(desconhecida)".

    Com isso, força bruta contra o login ia para o mesmo balde das URLs inventadas por scanner, e
    a taxa de erro por endpoint ficava cega justamente no caminho de segurança.
    """
    with caplog.at_level("INFO", logger="medeve"):
        for _ in range(12):
            resposta = await cliente.post(
                "/auth/login", json={"email": "ninguem@medeve.atoslogos.com", "senha": "errada12"}
            )

    assert resposta.status_code == 429
    evento = _eventos(caplog, "requisicao")[-1]
    assert evento["rota"] == "/auth/login"
    assert evento["status"] == 429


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


async def test_pedido_de_pro_nao_acorda_o_plantao(
    cliente: AsyncClient,
    marina: Conta,
    provedor: ProvedorRoteirizado,
    caplog: pytest.LogCaptureFixture,
) -> None:
    """O 402 de RN-145 é resposta prevista, não bug de código.

    `PrecisaSerPro` não é `ErroDeRegra`, então caía no `except Exception` que grita "para acordar
    alguém" — a cada vez que alguém sem Pro pedisse o PDF do mês.
    """
    provedor.responder_com(chamar("exportar_mes", mes=8))

    with caplog.at_level("INFO", logger="medeve"):
        resposta = await cliente.post(
            "/teo/mensagens", json={"texto": "me manda o PDF de agosto"}, headers=marina.cabecalho
        )

    assert resposta.status_code == 402
    assert _eventos(caplog, "teo.ferramenta.falhou") == []
    # E a latência do loop continua sendo registrada neste caminho.
    assert _eventos(caplog, "teo.loop")[-1]["desfecho"] == "precisa-de-pro"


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
