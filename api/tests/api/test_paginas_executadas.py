"""As páginas que a API serve são executadas, não lidas por substring (`11e`, `12f`, RN-092).

O teste anterior conferia que a string `encerrarSessao` aparecia no `catch`. Aparecia — e não
rodava: `const sessao` estava declarada dentro do `try`, e `const` é escopado ao bloco, então a
linha estourava `ReferenceError` antes de encerrar a sessão. O token de 60 dias continuava vivo
num navegador que pode não ser o da pessoa, e o botão ficava travado para sempre porque o
`disabled = false` também não era alcançado.

Aqui o script que a página carrega — seguindo o `src` do HTML até o arquivo que a API serve — é
executado no Node, com `fetch` roteirizado e um DOM mínimo.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from typing import Any, cast

import pytest
from httpx import AsyncClient

NODE = shutil.which("node")

#: DOM e rede de mentira, só com o que a página usa. `roteiro` diz o que cada `fetch` faz, na
#: ordem em que a página os chama.
BANCADA = """
const chamadas = [];
const roteiro = ROTEIRO;
const IDS = LISTA_DE_IDS;
globalThis.fetch = async (url, opcoes) => {
  // Registra a chamada **inteira**: só a URL deixava passar trocar a chave do token no
  // fragmento (matando o "esqueci minha senha") e parar de mandar a senha na exclusão — a
  // segunda conferência que `12f` exige. Os dois são invisíveis para quem olha só o endereço.
  chamadas.push({
    url,
    metodo: (opcoes || {}).method || 'GET',
    cabecalhos: (opcoes || {}).headers || {},
    corpo: (opcoes || {}).body ? JSON.parse(opcoes.body) : null,
  });
  const passo = roteiro.shift() ?? { erro: 'roteiro acabou' };
  if (passo.erro) throw new TypeError(passo.erro);
  return {
    ok: passo.status < 400,
    status: passo.status,
    json: async () => passo.corpo ?? {},
  };
};

const elementos = {};
function elemento(id) {
  // Só existe o que o HTML declara: renomear um `id` na página quebrava o script com a suíte
  // verde, porque esta bancada criava qualquer elemento que o script pedisse.
  if (!IDS.includes(id)) return null;
  if (!elementos[id]) {
    elementos[id] = {
      id, value: id === 'email' ? 'marina@medeve.atoslogos.com' : 'senha-boa',
      className: '', textContent: id === 'aviso' ? 'texto do HTML' : '',
      disabled: id === 'botao', removido: false,
      remove() { this.removido = true; },
      addEventListener(_, ouvinte) { this.ouvinte = ouvinte; },
    };
  }
  return elementos[id];
}
globalThis.document = { getElementById: elemento };
globalThis.location = { hash: HASH, pathname: CAMINHO };
globalThis.history = { replaceState() {} };
"""

RELATO = """
// O botão nasce desligado no HTML, e quem o liga é o script ao carregar.
const ligadoAoCarregar = !document.getElementById('botao').disabled;
const avisoAoCarregar = document.getElementById('aviso').textContent;
// Nome próprio: a própria página já declara `formulario` no escopo do módulo.
await document.getElementById('formulario').ouvinte({ preventDefault() {} });
console.log(JSON.stringify({
  chamadas,
  enderecos: chamadas.map((c) => c.url),
  aviso: document.getElementById('aviso').textContent,
  travado: document.getElementById('botao').disabled,
  ligadoAoCarregar,
  avisoAoCarregar,
}));
"""


async def bancada_da_pagina(cliente: AsyncClient, caminho: str) -> tuple[str, list[str]]:
    """O script que a página carrega (o `src` do HTML) e os `id` que o HTML declara."""
    pagina = (await cliente.get(caminho)).text
    (endereco,) = re.findall(r'<script src="([^"]+)"', pagina)
    return (await cliente.get(endereco)).text, re.findall(r' id="([^"]+)"', pagina)


async def script_da_pagina(cliente: AsyncClient, caminho: str) -> str:
    """Só o script — para quem lê o código em vez de executá-lo."""
    return (await bancada_da_pagina(cliente, caminho))[0]


def _rodar(
    bancada: tuple[str, list[str]],
    roteiro: list[dict[str, object]],
    *,
    caminho: str = "/excluir-conta",
    hash_da_url: str = "",
) -> dict[str, object]:
    """Executa o script da página com o roteiro de rede pedido e devolve o que sobrou na tela."""
    script, ids = bancada
    fonte = (
        BANCADA.replace("ROTEIRO", json.dumps(roteiro))
        .replace("LISTA_DE_IDS", json.dumps(ids))
        .replace("HASH", json.dumps(hash_da_url))
        .replace("CAMINHO", json.dumps(caminho))
        + script
        + RELATO
    )
    assert NODE is not None
    saida = subprocess.run(
        [NODE, "--input-type=module", "-e", fonte], capture_output=True, text=True, timeout=30
    )
    assert saida.returncode == 0, saida.stderr
    # Nada de exceção escapando do manipulador: uma que escape deixa a página muda e travada.
    assert "ReferenceError" not in saida.stderr, saida.stderr
    tela = dict(json.loads(saida.stdout.strip().splitlines()[-1]))
    assert tela["ligadoAoCarregar"] is True, "o script não liga o botão que nasce desligado"
    assert tela["avisoAoCarregar"] == "", "o script não limpa o aviso de quando ele não chega"
    return tela


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_rede_caindo_apos_o_login_encerra_a_sessao(cliente: AsyncClient) -> None:
    """O ramo mais provável dos dois: entrou, e a rede caiu antes de a conta ser apagada."""
    bancada = await bancada_da_pagina(cliente, "/excluir-conta")
    tela = _rodar(
        bancada,
        [
            {"status": 200, "corpo": {"sessao": {"token_de_acesso": "t"}}},
            {"erro": "Failed to fetch"},
            {"status": 204},
        ],
    )

    assert tela["enderecos"] == ["/auth/login", "/auth/conta/excluir", "/auth/sair"]
    assert tela["aviso"] == "Sem conexão. Tente de novo."
    # E dá para tentar de novo sem recarregar a página.
    assert tela["travado"] is False

    # RN-092 e `12f` — a exclusão confere a senha **de novo**, e é este corpo que a leva. Sem
    # olhar o corpo, mandar `{}` aqui passava por todos os gates.
    chamadas = cast(list[dict[str, Any]], tela["chamadas"])
    exclusao = chamadas[1]
    assert exclusao["metodo"] == "POST"
    assert exclusao["corpo"] == {"senha": "senha-boa"}
    assert exclusao["cabecalhos"]["authorization"] == "Bearer t"


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_rede_caindo_antes_do_login_nao_quebra_a_pagina(cliente: AsyncClient) -> None:
    """Sem sessão aberta não há o que encerrar — e o `catch` não pode estourar por causa disso."""
    bancada = await bancada_da_pagina(cliente, "/excluir-conta")
    tela = _rodar(bancada, [{"erro": "Failed to fetch"}])

    assert tela["enderecos"] == ["/auth/login"]
    assert tela["aviso"] == "Sem conexão. Tente de novo."
    assert tela["travado"] is False


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_exclusao_recusada_tambem_encerra_a_sessao(cliente: AsyncClient) -> None:
    """Senha certa no login e recusa na exclusão: a sessão aberta aqui não pode sobrar."""
    bancada = await bancada_da_pagina(cliente, "/excluir-conta")
    tela = _rodar(
        bancada,
        [
            {"status": 200, "corpo": {"sessao": {"token_de_acesso": "t"}}},
            {"status": 422, "corpo": {"mensagem": "Senha incorreta."}},
            {"status": 204},
        ],
    )

    assert tela["enderecos"] == ["/auth/login", "/auth/conta/excluir", "/auth/sair"]
    assert tela["aviso"] == "Senha incorreta."
    assert tela["travado"] is False


# ---------------------------------------------------------------------------
# `11e` — a página de nova senha, a irmã desta. Mesma bancada, mesma razão: o teste que ela tinha
# contava chaves e procurava a substring `fetch('/auth/redefinir', {`, e é exatamente essa forma
# de conferência que deixou passar o `ReferenceError` da página de exclusão. `POST /auth/redefinir`
# só é alcançável por aqui: travar este botão é deixar a pessoa sem caminho para trocar a senha.
# ---------------------------------------------------------------------------


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_nova_senha_e_salva_com_o_token_do_fragmento(cliente: AsyncClient) -> None:
    """O token vem do `#`, e não da query: RN-164 — não pode entrar no histórico nem em log."""
    bancada = await bancada_da_pagina(cliente, "/nova-senha")
    tela = _rodar(
        bancada,
        [{"status": 200}],
        caminho="/nova-senha",
        hash_da_url="#t=token-do-email",
    )

    assert tela["enderecos"] == ["/auth/redefinir"]
    assert tela["aviso"] == "Senha alterada. Agora é só entrar no aplicativo."

    # O token sai do fragmento e entra no **corpo** — RN-164: ele não pode viajar na query, onde
    # entraria no log do servidor e no histórico do navegador. Conferir só a URL deixava passar
    # ler a chave errada do `#`, e aí toda redefinição seguia com token vazio.
    chamadas = cast(list[dict[str, Any]], tela["chamadas"])
    assert chamadas[0]["metodo"] == "POST"
    assert chamadas[0]["corpo"] == {"token": "token-do-email", "nova_senha": "senha-boa"}


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_nova_senha_recusada_libera_o_botao(cliente: AsyncClient) -> None:
    """Token expirado (RN-105): a mensagem do servidor aparece e dá para tentar de novo."""
    bancada = await bancada_da_pagina(cliente, "/nova-senha")
    tela = _rodar(
        bancada,
        [{"status": 422, "corpo": {"mensagem": "Esse link expirou."}}],
        caminho="/nova-senha",
        hash_da_url="#t=token-velho",
    )

    assert tela["aviso"] == "Esse link expirou."
    assert tela["travado"] is False


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_nova_senha_sem_rede_libera_o_botao(cliente: AsyncClient) -> None:
    """E o ramo que travava a página irmã: sem conexão, o botão volta a responder."""
    bancada = await bancada_da_pagina(cliente, "/nova-senha")
    tela = _rodar(
        bancada,
        [{"erro": "Failed to fetch"}],
        caminho="/nova-senha",
        hash_da_url="#t=token-do-email",
    )

    assert tela["aviso"] == "Sem conexão. Tente de novo."
    assert tela["travado"] is False
