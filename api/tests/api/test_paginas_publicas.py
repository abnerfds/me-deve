"""As quatro páginas que o app abre no navegador.

Os endereços já estavam escritos em `app/lib/dados/links.dart` e não existiam: o rodapé de `8b` e
de `1l`, o "Falar com o suporte" de RN-162 e o "Excluir conta pelo site" que o Play exige levavam
a lugar nenhum. O que se verifica aqui é que existem, que respondem HTML e que a exclusão pela web
faz o que promete — sem rota nova, pelas mesmas duas chamadas que o app usa.
"""

from __future__ import annotations

import re
from collections.abc import Iterable, Iterator
from html.parser import HTMLParser
from pathlib import Path
from typing import get_type_hints
from urllib.parse import urlparse

import pytest
from fastapi import FastAPI
from fastapi.responses import HTMLResponse
from fastapi.routing import APIRoute
from httpx import AsyncClient
from starlette.routing import BaseRoute, Mount

from app.configuracoes import Configuracoes, obter_configuracoes
from tests.api.conftest import Conta
from tests.api.test_paginas_executadas import script_da_pagina

RAIZ = Path(__file__).resolve().parents[3]


@pytest.mark.parametrize(
    ("caminho", "titulo"),
    [
        ("/termos", "Termos de Uso"),
        ("/privacidade", "Política de Privacidade"),
        ("/suporte", "Suporte"),
        ("/excluir-conta", "Excluir a sua conta"),
    ],
)
async def test_as_quatro_paginas_respondem(cliente: AsyncClient, caminho: str, titulo: str) -> None:
    resposta = await cliente.get(caminho)

    assert resposta.status_code == 200
    assert resposta.headers["content-type"].startswith("text/html")
    assert titulo in resposta.text
    # O contato é o mesmo nas quatro: é para onde o suporte de RN-162 aponta.
    assert "abnerferreira84@gmail.com" in resposta.text


async def test_a_raiz_e_o_site_que_a_ficha_da_loja_declara(cliente: AsyncClient) -> None:
    """A raiz dava 404, e o campo Website da ficha ficava vazio — sem ele não há `app-ads.txt`."""
    resposta = await cliente.get("/")

    assert resposta.status_code == 200
    assert resposta.headers["content-type"].startswith("text/html")
    assert "https://play.google.com/store/apps/details?id=br.com.medeve.app" in resposta.text
    for caminho in ("/suporte", "/termos", "/privacidade", "/excluir-conta"):
        assert f'href="{caminho}"' in resposta.text


async def test_o_app_ads_txt_autoriza_so_a_conta_do_admob(cliente: AsyncClient) -> None:
    """O robô do AdMob lê texto puro, uma linha por vendedor autorizado.

    O `pub-` tem de ser o da conta que serve os anúncios do app — o mesmo do `APPLICATION_ID`
    no manifesto. Outro número ali autoriza quem não vende, e o próprio dono fica de fora.
    """
    resposta = await cliente.get("/app-ads.txt")

    assert resposta.status_code == 200
    assert resposta.headers["content-type"].startswith("text/plain")
    linhas = resposta.text.strip().splitlines()
    assert linhas == ["google.com, pub-3678564207241079, DIRECT, f08c47fec0942fa0"]
    manifesto = (RAIZ / "app/android/app/src/main/AndroidManifest.xml").read_text()
    assert "ca-app-pub-3678564207241079~" in manifesto


async def test_o_app_ads_txt_responde_ao_head_do_robo(cliente: AsyncClient) -> None:
    """Robô pergunta com HEAD antes de baixar; 405 ali e o AdMob não verifica o app."""
    resposta = await cliente.head("/app-ads.txt")

    assert resposta.status_code == 200
    assert resposta.headers["content-type"].startswith("text/plain")


async def test_os_enderecos_sao_os_que_o_app_abre(cliente: AsyncClient) -> None:
    """O app é quem diz quais endereços existem — este teste **lê** `links.dart`.

    Repetir os quatro literais aqui provaria só que eu os digitei duas vezes: renomear
    `Enderecos.suporte` no app deixaria os dois lados verdes e o link morto no aparelho.
    """
    fonte = (RAIZ / "app" / "lib" / "dados" / "links.dart").read_text(encoding="utf-8")
    caminhos = {
        urlparse(endereco).path
        for endereco in re.findall(r"'(https://medeve\.atoslogos\.com[^']*)'", fonte)
    }
    # `/nova-senha` sai do e-mail, não do app, e tem teste próprio.
    assert caminhos == {"/termos", "/privacidade", "/suporte", "/excluir-conta"}, caminhos

    for caminho in sorted(caminhos):
        assert (await cliente.get(caminho)).status_code == 200, caminho


async def test_a_pagina_de_exclusao_nao_tem_rota_propria(cliente: AsyncClient) -> None:
    """Ela usa `/auth/login` e `/auth/conta/excluir` — as mesmas do app, com a senha nos dois."""
    script = await script_da_pagina(cliente, "/excluir-conta")

    assert "'/auth/login'" in script
    assert "'/auth/conta/excluir'" in script
    # E não inventa uma rota sem autenticação para apagar conta.
    assert "/excluir-conta'" not in script


async def test_a_exclusao_que_falha_nao_deixa_sessao_de_pe(cliente: AsyncClient) -> None:
    """Entrar para excluir abre uma sessão de 60 dias; se a exclusão não acontece, ela cai.

    O dono não vê essa sessão em tela nenhuma e não teria como revogá-la — só trocando a senha.
    """
    script = await script_da_pagina(cliente, "/excluir-conta")

    # A página encerra a sessão no caminho de falha da exclusão.
    assert "encerrarSessao" in script
    assert "'/auth/sair'" in script

    corpo = script.split("if (resposta.status === 204)", 1)[1]
    assert corpo.index("encerrarSessao") < corpo.index("botao.disabled = false")

    # E também no `catch`: caindo a rede depois do login, a sessão ficava viva por 60 dias num
    # navegador que pode não ser o da pessoa. O ramo do erro de rede é o mais provável dos dois.
    # O último `catch` da página é o do envio; o primeiro é o do próprio `encerrarSessao`.
    rede = script.rsplit("} catch (erro) {", 1)[1]
    assert "encerrarSessao" in rede.split("});", 1)[0]


async def test_a_exclusao_pela_web_apaga_a_conta(cliente: AsyncClient, marina: Conta) -> None:
    """O caminho inteiro que a página percorre, na ordem em que ela o percorre (RN-092)."""
    entrada = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert entrada.status_code == 200
    token = entrada.json()["sessao"]["token_de_acesso"]

    exclusao = await cliente.post(
        "/auth/conta/excluir",
        json={"senha": "senha-boa"},
        headers={"Authorization": f"Bearer {token}"},
    )
    assert exclusao.status_code == 204

    # A conta sumiu: o mesmo login não abre mais.
    de_novo = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert de_novo.status_code == 401


async def test_as_paginas_ficam_fora_do_contrato(cliente: AsyncClient) -> None:
    """São telas, não API: no OpenAPI virariam métodos que o app nunca chamaria."""
    caminhos = (await cliente.get("/openapi.json")).json()["paths"]

    for caminho in ("/", "/app-ads.txt", "/termos", "/privacidade", "/suporte", "/excluir-conta"):
        assert caminho not in caminhos


@pytest.mark.parametrize("caminho", ["/", "/termos", "/privacidade", "/suporte", "/excluir-conta"])
async def test_as_paginas_publicas_tambem_saem_sem_chave_escapada(
    cliente: AsyncClient, caminho: str
) -> None:
    """A mesma armadilha da página de `11e`: chave dobrada é resto de molde, e quebra tudo."""
    pagina = (await cliente.get(caminho)).text

    assert "{{" not in pagina
    assert "}}" not in pagina
    assert pagina.count("<style>") == 1
    estilo = pagina.split("<style>", 1)[1].split("</style>", 1)[0]
    assert estilo.count("{") == estilo.count("}")


async def test_o_javascript_da_exclusao_tem_sintaxe_valida(cliente: AsyncClient) -> None:
    """O formulário que apaga a conta não pode chegar quebrado ao navegador."""
    script = await script_da_pagina(cliente, "/excluir-conta")

    assert script.count("{") == script.count("}")
    assert script.count("(") == script.count(")")
    assert "fetch('/auth/login', {" in script
    assert "fetch('/auth/conta/excluir', {" in script


# ---------------------------------------------------------------------------
# As páginas sob a CSP de produção — a que a própria API manda, lida da resposta. Quando o
# cabeçalho morava no proxy, o gate antigo só conferia que a linha estava no arquivo dele. Estava
# — e com `default-src 'self'` o navegador recusava todo `<script>` escrito dentro do HTML: a
# exclusão pela web e a troca de senha não faziam nada, e o formulário de nova senha, sem
# `method`, caía num GET que punha a senha na URL e no log do proxy. O que se mede aqui é o
# **efeito** da política sobre o HTML que a API serve.
# ---------------------------------------------------------------------------

#: As páginas HTML que a API serve. Fixa de propósito: quem a confere é a varredura de
#: `test_o_gate_enxerga_todas_as_paginas`, que pergunta à **aplicação** o que responde HTML.
#: Arquivos de texto que o site serve ao lado das páginas — nunca HTML (`test_o_gate_...` confere).
ARQUIVOS_DE_TEXTO = ["/app-ads.txt"]

#: As páginas cujo script não fala com rede nenhuma.
SEM_REDE = {"/convite"}

PAGINAS = ["/", "/convite", "/excluir-conta", "/nova-senha", "/privacidade", "/suporte", "/termos"]

#: A cadeia de recuo de cada tipo de recurso: sem a diretiva específica, vale a seguinte.
_SCRIPT = ("script-src-elem", "script-src", "default-src")
_ESTILO = ("style-src-elem", "style-src", "default-src")
_ESTILO_EM_ATRIBUTO = ("style-src-attr", "style-src", "default-src")
_REDE = ("connect-src", "default-src")


def _diretivas_da_csp(politica: str) -> dict[str, list[str]]:
    diretivas: dict[str, list[str]] = {}
    for parte in politica.split(";"):
        nome, *fontes = parte.split()
        # Repetida, o navegador fica com a primeira e ignora as outras.
        diretivas.setdefault(nome, fontes)
    # `sandbox` põe a página numa origem opaca: sem script, e com o `fetch` para a própria API
    # virando pedido de outra origem. Nenhuma das páginas sobrevive a ela.
    assert "sandbox" not in diretivas
    return diretivas


def _permite(diretivas: dict[str, list[str]], cadeia: tuple[str, ...], fonte: str) -> bool:
    """O que o navegador decide: a primeira diretiva presente na cadeia é a que vale.

    Diretiva nenhuma na cadeia é "tudo liberado"; `'none'` é lista sem fonte nenhuma.
    """
    for nome in cadeia:
        if nome in diretivas:
            fontes = diretivas[nome]
            # Com `'strict-dynamic'`, o navegador ignora `'self'`: só vale script com nonce/hash.
            if fonte == "'self'" and "'strict-dynamic'" in fontes:
                return False
            # Com nonce ou hash na lista, o navegador ignora `'unsafe-inline'`.
            if fonte == "'unsafe-inline'" and any(
                f.startswith(("'nonce-", "'sha")) for f in fontes
            ):
                return False
            return fonte in fontes
    return True


class _Marcacao(HTMLParser):
    """O que a CSP e o envio do formulário enxergam numa página."""

    def __init__(self) -> None:
        super().__init__()
        self.scripts: list[dict[str, str | None]] = []
        self.inline: list[str] = []
        self.estilos_inline = 0
        self.estilos_em_atributo = 0
        self.aviso_inicial = ""
        self.eventos: list[str] = []
        self.formularios: list[str] = []
        self.botoes_de_envio: list[dict[str, str | None]] = []
        self.campos_com_nome: list[str | None] = []
        self.enderecos: list[str] = []
        self.links: list[str] = []
        self._dentro_do_script = False
        self._dentro_do_aviso = False

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        atributos = dict(attrs)
        self.eventos += [nome for nome in atributos if nome.startswith("on")]
        # O `href` de um `<a>` é para onde a pessoa vai ao tocar, e não algo que a página
        # carrega: a CSP não o restringe, e o link da Play Store na raiz é de outra origem.
        alvos = [valor for nome, valor in attrs if nome in ("src", "href") and valor is not None]
        if tag == "a":
            self.links += alvos
        else:
            self.enderecos += alvos
        if tag == "script":
            self.scripts.append(atributos)
            self._dentro_do_script = True
        if tag == "style":
            self.estilos_inline += 1
        if "style" in atributos:
            self.estilos_em_atributo += 1
        if atributos.get("id") == "aviso":
            self._dentro_do_aviso = True
        if tag == "form":
            self.formularios.append((atributos.get("method") or "get").lower())
        elif tag == "button" and atributos.get("type", "submit") == "submit":
            self.botoes_de_envio.append(atributos)
        elif tag in ("input", "textarea", "select") and "name" in atributos:
            self.campos_com_nome.append(atributos.get("id"))

    def handle_endtag(self, tag: str) -> None:
        if tag == "script":
            self._dentro_do_script = False
        self._dentro_do_aviso = False

    def handle_data(self, data: str) -> None:
        if self._dentro_do_aviso:
            self.aviso_inicial += data.strip()
        if self._dentro_do_script and data.strip():
            self.inline.append(data.strip()[:60])


def _rotas_de_tudo(rotas: Iterable[BaseRoute]) -> Iterator[BaseRoute]:
    """Toda rota da árvore, de qualquer tipo — `_todas_as_rotas` só devolve `APIRoute`."""
    for rota in rotas:
        internas = getattr(rota, "routes", None) or getattr(
            getattr(rota, "original_router", None), "routes", None
        )
        if internas and not isinstance(rota, Mount):
            yield from _rotas_de_tudo(internas)
        else:
            yield rota


async def test_o_gate_enxerga_todas_as_paginas(aplicacao: FastAPI, cliente: AsyncClient) -> None:
    """Toda rota que pode servir HTML está em `PAGINAS` — por declaração **ou** por resposta.

    Filtrar só por `response_class` ou por módulo deixava escapar a página declarada de outro
    jeito, e só pela resposta anônima escapava a que tem parâmetro no caminho ou pede login. Ela
    nasceria com script inline, morta em produção, com o gate verde.
    """
    # As rotas da documentação são do próprio FastAPI e só existem com `MEDEVE_DOCS=1`, que a
    # produção não liga (`test_implantacao.py`). Qualquer outra que não seja `APIRoute` —
    # `mount`, `add_route`, `StaticFiles` — é HTML que este gate não sabe ler: reprova aqui.
    documentacao = {
        aplicacao.openapi_url,
        aplicacao.docs_url,
        aplicacao.redoc_url,
        aplicacao.swagger_ui_oauth2_redirect_url,
    }
    html = []
    for rota in _rotas_de_tudo(aplicacao.routes):
        if not isinstance(rota, APIRoute):
            assert getattr(rota, "path", None) in documentacao, rota
            continue
        if "GET" not in (rota.methods or set()):
            continue
        retorno = get_type_hints(rota.endpoint).get("return")
        declarada = rota.response_class is HTMLResponse or retorno is HTMLResponse
        respondida = "{" not in rota.path and (await cliente.get(rota.path)).headers.get(
            "content-type", ""
        ).startswith("text/html")
        if declarada or respondida:
            html.append(rota.path)

    assert sorted(html) == PAGINAS
    for caminho in ARQUIVOS_DE_TEXTO:
        assert (await cliente.get(caminho)).headers["content-type"].startswith("text/plain")


def test_html_so_nasce_nos_modulos_de_pagina() -> None:
    """A metade da varredura que lê o **código**, e não o que a rota responde.

    A varredura por rota não alcança a página que devolve `Response(..., media_type="text/html")`
    com parâmetro no caminho, ou atrás de login: a declaração não diz HTML e o GET anônimo recebe
    JSON. Aqui vale o contrário — HTML só nasce em `pagina.py` e `paginas.py`, e toda rota desses
    dois arquivos é uma das páginas de `PAGINAS`, o script de uma delas ou um dos
    `ARQUIVOS_DE_TEXTO`.
    """
    app = RAIZ / "api" / "app"
    # Todo jeito de servir HTML que não escreve `text/html`: o tipo vem da extensão do arquivo
    # (`FileResponse`, `StaticFiles`) ou de dentro do molde (`TemplateResponse`).
    servir_html = r"HTMLResponse|text/html|FileResponse|StaticFiles|TemplateResponse|Jinja2"
    com_html = {
        str(arquivo.relative_to(app))
        for arquivo in app.rglob("*.py")
        if re.search(servir_html, arquivo.read_text(encoding="utf-8"))
    }
    # `principal.py` monta a web em `/app`: a saída do Vite a partir de `web/index.html`, que
    # `test_web.py` audita com a mesma régua. Só o import e a montagem — HTML escrito ali, não.
    assert com_html == {"principal.py", "rotas/pagina.py", "rotas/paginas.py"}, com_html
    principal = (app / "principal.py").read_text(encoding="utf-8")
    assert re.findall(servir_html, principal) == ["StaticFiles", "StaticFiles"]
    com_html.remove("principal.py")
    # E nenhum `.html` solto para ser servido do disco: o HTML mora dentro dos dois módulos.
    assert not [*app.rglob("*.htm*")], [*app.rglob("*.htm*")]

    for arquivo in sorted(com_html):
        fonte = (app / arquivo).read_text()
        # Só o decorador com o caminho como primeiro argumento — a forma que a regex abaixo lê.
        assert "add_api_route" not in fonte and "path=" not in fonte, arquivo
        for caminho in re.findall(r'@rotas\.\w+\(\s*"([^"]+)"', fonte):
            assert caminho.removesuffix(".js") in PAGINAS or caminho in ARQUIVOS_DE_TEXTO, caminho


@pytest.mark.parametrize("caminho", PAGINAS)
async def test_a_pagina_roda_sob_a_propria_csp(cliente: AsyncClient, caminho: str) -> None:
    """O que se mede é se a política **deixa** a página funcionar — nos dois sentidos.

    Só conferir que o HTML não tem script inline aprovava `default-src 'none'`, que recusa também
    o arquivo; e `connect-src 'none'`, que deixa o script rodar e derruba todo `fetch`.
    """
    pagina = await cliente.get(caminho)
    diretivas = _diretivas_da_csp(pagina.headers["content-security-policy"])
    marcacao = _Marcacao()
    marcacao.feed(pagina.text)

    # Código dentro do HTML — `<script>`, `onclick=`, `href="javascript:"` — só roda com
    # `'unsafe-inline'`, que a política não dá e não deve dar.
    assert marcacao.inline == [], marcacao.inline
    assert marcacao.eventos == [], marcacao.eventos
    assert not any(e.lower().startswith("javascript:") for e in marcacao.enderecos + marcacao.links)
    # Link para fora só para a loja, e só por HTTPS.
    for link in marcacao.links:
        assert link.startswith(("/", "mailto:", "https://play.google.com/")), link

    # Todo endereço que a página carrega é da própria API: nada de outra origem.
    for endereco in marcacao.enderecos:
        assert endereco.startswith(("/", "mailto:")), endereco
        assert not endereco.startswith("//"), endereco

    if marcacao.estilos_inline:
        assert _permite(diretivas, _ESTILO, "'unsafe-inline'"), "o estilo da página é recusado"
    if marcacao.estilos_em_atributo:
        assert _permite(diretivas, _ESTILO_EM_ATRIBUTO, "'unsafe-inline'"), "o `style=` é recusado"

    for script in marcacao.scripts:
        src = script.get("src")
        assert src is not None, "script sem arquivo"
        assert _permite(diretivas, _SCRIPT, "'self'"), "a política recusa o arquivo do script"
        # No fim do `<body>` ou com `defer`: no `<head>` sem ele, o script roda antes de os
        # elementos existirem e o primeiro `getElementById` devolve `null`.
        assert "defer" in script, src

        arquivo = await cliente.get(src)
        assert arquivo.status_code == 200, src
        # A API manda `nosniff`: servido com outro tipo, o navegador não executa.
        assert arquivo.headers["content-type"].startswith("text/javascript"), src

        # A página do convite não consulta nada (RN-188): o token não pode sair do navegador.
        if caminho in SEM_REDE:
            assert not re.search(r"\bfetch\(|XMLHttpRequest|sendBeacon|WebSocket", arquivo.text)
            continue
        # O script fala com a API por `fetch` — e só a mesma origem, liberada em `connect-src`.
        chamadas = re.findall(r"fetch\('([^']+)'", arquivo.text)
        assert chamadas, src
        assert all(c.startswith("/") and not c.startswith("//") for c in chamadas), chamadas
        assert _permite(diretivas, _REDE, "'self'"), "a política recusa o fetch para a API"

    if marcacao.formularios:
        assert "'self'" in diretivas.get("form-action", ["'self'"]), "o envio é recusado"
        # Sem o script, o navegador envia o formulário sozinho. Em GET, o que tiver `name` vai
        # para a URL — e a URL vai para o log. Por isso POST, e nenhum campo com nome.
        assert set(marcacao.formularios) == {"post"}, marcacao.formularios
        assert marcacao.campos_com_nome == [], marcacao.campos_com_nome
        # E o botão nasce desligado: quem o liga é o script, quando carrega. Antes disso (rede
        # lenta, arquivo que não chegou, JavaScript desligado) o Enter não envia nada — em vez
        # de um 405 em JSON cru, com o que a pessoa digitou perdido.
        assert marcacao.botoes_de_envio, "formulário sem botão de envio"
        assert all("disabled" in b for b in marcacao.botoes_de_envio), marcacao.botoes_de_envio
        # E o aviso já nasce dizendo o que fazer: com o arquivo do script perdido no caminho, o
        # `<noscript>` não aparece, e sem isto a pessoa via só um botão cinza, sem motivo.
        assert marcacao.aviso_inicial, "o botão nasce desligado sem dizer por quê"


@pytest.mark.parametrize(
    ("provedor", "nome"),
    [("gemini", "Google (Gemini)"), ("openai", "OpenAI"), ("claude", "Anthropic (Claude)")],
)
async def test_a_politica_nomeia_quem_de_fato_recebe_o_texto_do_teo(
    aplicacao: FastAPI,
    cliente: AsyncClient,
    configuracoes: Configuracoes,
    provedor: str,
    nome: str,
) -> None:
    """Trocar `TEO_PROVEDOR` troca quem recebe a conversa — e a política acompanha sozinha."""
    escolhido = configuracoes.model_copy(update={"teo_provedor": provedor})
    aplicacao.dependency_overrides[obter_configuracoes] = lambda: escolhido

    pagina = (await cliente.get("/privacidade")).text

    assert f"<b>{nome}</b>" in pagina
    outros = {"Google (Gemini)", "OpenAI", "Anthropic (Claude)"} - {nome}
    assert not any(f"<b>{o}</b>" in pagina for o in outros)
    assert "<!--modelo-do-teo-->" not in pagina


async def test_a_exclusao_diz_o_que_some_e_por_quanto_tempo_o_backup_guarda(
    cliente: AsyncClient,
) -> None:
    """O Play exige que a página de exclusão diga o que é apagado e o prazo de retenção extra.

    As cópias cifradas no R2 vivem 30 dias (`scripts/backup.sh`); a política diz o mesmo.
    """
    exclusao = (await cliente.get("/excluir-conta")).text
    privacidade = (await cliente.get("/privacidade")).text

    for pagina in (exclusao, privacidade):
        assert "por até 30 dias" in pagina
    assert "dívidas e pagamentos" in exclusao
