"""`/convite` — a página do link quando o app não abre, e o `assetlinks.json` que deixa o app abrir.

A página não sabe nada do convite (RN-188): o token chega no fragmento, e quem o lê é o script,
executado aqui no Node com um DOM mínimo.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from urllib.parse import parse_qs, unquote, urlsplit

import pytest
from httpx import AsyncClient

from app.configuracoes import Configuracoes
from tests.api.test_paginas_executadas import bancada_da_pagina

NODE = shutil.which("node")
ANDROID = "Mozilla/5.0 (Linux; Android 14; SM-A256E) AppleWebKit/537.36 Chrome/130 Mobile"
IPHONE = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15"
COMPUTADOR = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/130 Safari/537.36"
TOKEN = "A" * 30 + "-_" + "b" * 32


@pytest.mark.parametrize(
    ("navegador", "titulo", "ids"),
    [
        (ANDROID, "Você recebeu um convite no Me Deve", ["continuar"]),
        (IPHONE, "O convite só abre no app para Android", ["copiar"]),
        (COMPUTADOR, "Abra este convite no seu celular Android", ["codigo", "copiar"]),
    ],
)
async def test_a_versao_e_a_do_navegador(
    cliente: AsyncClient, navegador: str, titulo: str, ids: list[str]
) -> None:
    resposta = await cliente.get("/convite", headers={"user-agent": navegador})

    assert resposta.status_code == 200
    assert f"<h1>{titulo}</h1>" in resposta.text
    for id_ in ids:
        assert f'id="{id_}"' in resposta.text
    # Um cache no meio não pode servir a versão do Android para o computador.
    assert resposta.headers["vary"] == "User-Agent"


async def test_a_pagina_nao_mostra_nada_do_convite(cliente: AsyncClient) -> None:
    """Nem quem convidou, nem valor, nem validade: a página não consulta o convite."""
    pagina = (await cliente.get("/convite", headers={"user-agent": ANDROID})).text
    assert "R$" not in pagina and "vale até" not in pagina.lower()
    assert "Por segurança, esta página não mostra nada do" in pagina


def _executar(script: str, ids: list[str], hash_da_url: str) -> dict[str, object]:
    bancada = """
const IDS = LISTA_DE_IDS;
const elementos = {};
const copiados = [];
globalThis.document = { getElementById(id) {
  if (!IDS.includes(id)) return null;
  if (!elementos[id]) {
    const rotulo = { textContent: 'Copiar link' };
    elementos[id] = { id, href: 'LOJA', src: '', addEventListener(_, f) { this.ouvinte = f; },
                      querySelector() { return rotulo; }, rotulo };
  }
  return elementos[id];
} };
globalThis.location = { hash: HASH, host: 'medeve.atoslogos.com',
                        href: 'https://medeve.atoslogos.com/convite' + HASH };
Object.defineProperty(globalThis, 'navigator', { value: { clipboard: {
  writeText: async (texto) => { copiados.push(texto); } } } });
"""
    relato = """
const copiar = document.getElementById('copiar');
if (copiar) { copiar.ouvinte(); await new Promise((r) => setTimeout(r, 0)); }
const ver = (id) => document.getElementById(id);
console.log(JSON.stringify({
  href: ver('continuar') && ver('continuar').href,
  src: ver('codigo') && ver('codigo').src.slice(0, 22),
  copiados,
  rotulo: copiar && copiar.rotulo.textContent,
}));
"""
    fonte = (
        bancada.replace("LISTA_DE_IDS", json.dumps(ids)).replace("HASH", json.dumps(hash_da_url))
        + script
        + relato
    )
    assert NODE is not None
    saida = subprocess.run(
        [NODE, "--input-type=module", "-e", fonte], capture_output=True, text=True, timeout=30
    )
    assert saida.returncode == 0, saida.stderr
    return dict(json.loads(saida.stdout.strip().splitlines()[-1]))


async def _bancada(cliente: AsyncClient, navegador: str) -> tuple[str, list[str]]:
    cliente.headers["user-agent"] = navegador
    try:
        return await bancada_da_pagina(cliente, "/convite")
    finally:
        del cliente.headers["user-agent"]


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
@pytest.mark.parametrize("marca", ["", "e."])
async def test_o_botao_abre_o_app_e_sem_ele_a_loja_com_o_convite(
    cliente: AsyncClient, marca: str
) -> None:
    """O token vai no caminho do `intent://` (o `#` é da URL de intent) e no `referrer` da loja."""
    tela = _executar(*await _bancada(cliente, ANDROID), hash_da_url=f"#{marca}{TOKEN}")

    href = str(tela["href"])
    alvo, intent = href.split("#", 1)
    assert alvo == f"intent://medeve.atoslogos.com/convite/{marca}{TOKEN}"
    assert intent.startswith("Intent;scheme=https;package=br.com.medeve.app;")
    assert intent.endswith(";end")
    loja = unquote(intent.split("S.browser_fallback_url=", 1)[1].removesuffix(";end"))
    partes = urlsplit(loja)
    assert (partes.netloc, partes.path) == ("play.google.com", "/store/apps/details")
    consulta = parse_qs(partes.query)
    assert consulta["id"] == ["br.com.medeve.app"]
    assert consulta["referrer"] == [f"convite={marca}{TOKEN}"]


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
@pytest.mark.parametrize("fragmento", ["", "#curto", '#"><script>', f"#x.{TOKEN}"])
async def test_sem_token_valido_o_botao_fica_na_loja(cliente: AsyncClient, fragmento: str) -> None:
    """O fragmento é de quem montou o link: o que não tem a forma do token não entra no intent."""
    tela = _executar(*await _bancada(cliente, ANDROID), hash_da_url=fragmento)
    assert tela["href"] == "LOJA"


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_no_computador_o_codigo_e_o_copiar_levam_o_mesmo_link(cliente: AsyncClient) -> None:
    tela = _executar(*await _bancada(cliente, COMPUTADOR), hash_da_url=f"#{TOKEN}")

    assert tela["src"] == "data:image/gif;base64,"
    assert tela["copiados"] == [f"https://medeve.atoslogos.com/convite#{TOKEN}"]
    assert tela["rotulo"] == "Link copiado"


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_no_iphone_so_copiar(cliente: AsyncClient) -> None:
    tela = _executar(*await _bancada(cliente, IPHONE), hash_da_url=f"#{TOKEN}")
    assert tela["href"] is None and tela["src"] is None
    assert tela["copiados"] == [f"https://medeve.atoslogos.com/convite#{TOKEN}"]


async def test_sem_digital_o_assetlinks_vai_vazio(cliente: AsyncClient) -> None:
    """Sem a digital da chave do Play, o Android não verifica o domínio: o link abre a página."""
    resposta = await cliente.get("/.well-known/assetlinks.json")
    assert resposta.status_code == 200
    assert resposta.json() == []


async def test_o_assetlinks_autoriza_o_app_pelas_digitais(
    cliente: AsyncClient, configuracoes: Configuracoes
) -> None:
    configuracoes.assetlinks_sha256 = " AA:BB , CC:DD ,"
    resposta = await cliente.get("/.well-known/assetlinks.json")

    assert resposta.headers["content-type"].startswith("application/json")
    assert resposta.json() == [
        {
            "relation": ["delegate_permission/common.handle_all_urls"],
            "target": {
                "namespace": "android_app",
                "package_name": "br.com.medeve.app",
                "sha256_cert_fingerprints": ["AA:BB", "CC:DD"],
            },
        }
    ]
