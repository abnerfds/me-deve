"""A página de exclusão é executada, não lida por substring (`12f`, RN-092).

O teste anterior conferia que a string `encerrarSessao` aparecia no `catch`. Aparecia — e não
rodava: `const sessao` estava declarada dentro do `try`, e `const` é escopado ao bloco, então a
linha estourava `ReferenceError` antes de encerrar a sessão. O token de 60 dias continuava vivo
num navegador que pode não ser o da pessoa, e o botão ficava travado para sempre porque o
`disabled = false` também não era alcançado.

Aqui o `<script>` que a API serve é executado no Node, com `fetch` roteirizado e um DOM mínimo.
"""

from __future__ import annotations

import json
import shutil
import subprocess

import pytest
from httpx import AsyncClient

NODE = shutil.which("node")

#: DOM e rede de mentira, só com o que a página usa. `roteiro` diz o que cada `fetch` faz, na
#: ordem em que a página os chama.
BANCADA = """
const chamadas = [];
const roteiro = ROTEIRO;
globalThis.fetch = async (url, opcoes) => {
  chamadas.push(url);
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
  if (!elementos[id]) {
    elementos[id] = {
      id, value: id === 'email' ? 'marina@medeve.app' : 'senha-boa',
      className: '', textContent: '', disabled: false, removido: false,
      remove() { this.removido = true; },
      addEventListener(_, ouvinte) { this.ouvinte = ouvinte; },
    };
  }
  return elementos[id];
}
globalThis.document = { getElementById: elemento };
globalThis.location = { hash: '', pathname: '/excluir-conta' };
globalThis.history = { replaceState() {} };
"""

RELATO = """
// Nome próprio: a própria página já declara `formulario` no escopo do módulo.
await document.getElementById('formulario').ouvinte({ preventDefault() {} });
console.log(JSON.stringify({
  chamadas,
  aviso: document.getElementById('aviso').textContent,
  travado: document.getElementById('botao').disabled,
}));
"""


def _rodar(pagina: str, roteiro: list[dict[str, object]]) -> dict[str, object]:
    """Executa o script da página com o roteiro de rede pedido e devolve o que sobrou na tela."""
    script = pagina.split("<script>", 1)[1].split("</script>", 1)[0]
    fonte = BANCADA.replace("ROTEIRO", json.dumps(roteiro)) + script + RELATO
    assert NODE is not None
    saida = subprocess.run(
        [NODE, "--input-type=module", "-e", fonte], capture_output=True, text=True, timeout=30
    )
    assert saida.returncode == 0, saida.stderr
    # Nada de exceção escapando do manipulador: uma que escape deixa a página muda e travada.
    assert "ReferenceError" not in saida.stderr, saida.stderr
    return dict(json.loads(saida.stdout.strip().splitlines()[-1]))


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_rede_caindo_apos_o_login_encerra_a_sessao(cliente: AsyncClient) -> None:
    """O ramo mais provável dos dois: entrou, e a rede caiu antes de a conta ser apagada."""
    pagina = (await cliente.get("/excluir-conta")).text
    tela = _rodar(
        pagina,
        [
            {"status": 200, "corpo": {"sessao": {"token_de_acesso": "t"}}},
            {"erro": "Failed to fetch"},
            {"status": 204},
        ],
    )

    assert tela["chamadas"] == ["/auth/login", "/auth/conta/excluir", "/auth/sair"]
    assert tela["aviso"] == "Sem conexão. Tente de novo."
    # E dá para tentar de novo sem recarregar a página.
    assert tela["travado"] is False


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_rede_caindo_antes_do_login_nao_quebra_a_pagina(cliente: AsyncClient) -> None:
    """Sem sessão aberta não há o que encerrar — e o `catch` não pode estourar por causa disso."""
    pagina = (await cliente.get("/excluir-conta")).text
    tela = _rodar(pagina, [{"erro": "Failed to fetch"}])

    assert tela["chamadas"] == ["/auth/login"]
    assert tela["aviso"] == "Sem conexão. Tente de novo."
    assert tela["travado"] is False


@pytest.mark.skipif(NODE is None, reason="sem node nesta máquina")
async def test_a_exclusao_recusada_tambem_encerra_a_sessao(cliente: AsyncClient) -> None:
    """Senha certa no login e recusa na exclusão: a sessão aberta aqui não pode sobrar."""
    pagina = (await cliente.get("/excluir-conta")).text
    tela = _rodar(
        pagina,
        [
            {"status": 200, "corpo": {"sessao": {"token_de_acesso": "t"}}},
            {"status": 422, "corpo": {"mensagem": "Senha incorreta."}},
            {"status": 204},
        ],
    )

    assert tela["chamadas"] == ["/auth/login", "/auth/conta/excluir", "/auth/sair"]
    assert tela["aviso"] == "Senha incorreta."
    assert tela["travado"] is False
