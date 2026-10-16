"""Toda rota que escreve precisa commitar (RN-145 achou isto do pior jeito).

As três rotas de exportação gravavam a linha do contador e **não** commitavam. O `close()` da
sessão revertia tudo: a pessoa recebia o arquivo e `12b` dizia "0 relatórios gerados este mês",
para sempre. Em produção o contador nunca saía do zero.

A suíte não podia ver: `tests/api/conftest.py` injeta **uma** sessão para o teste inteiro, presa
à transação que só reverte no fim. Nenhuma requisição fecha sessão no meio, então "gravado" e
"gravado e commitado" são a mesma coisa ali — e continuam sendo. Por isso o gate é sobre o
código, e não sobre o comportamento: é a única camada em que a diferença aparece.
"""

from __future__ import annotations

import ast
from pathlib import Path

import pytest

ROTAS = Path(__file__).resolve().parents[2] / "app" / "rotas"
#: Dependência que escreve é rota que escreve: a reconferência do Pro (RN-141) grava em
#: `obter_usuario`, antes de qualquer rota autenticada.
DEPENDENCIAS = Path(__file__).resolve().parents[2] / "app" / "dependencias.py"
SERVICOS = Path(__file__).resolve().parents[2] / "app" / "servicos"

#: O que caracteriza uma função de serviço que escreve.
_ESCRITAS = ("add", "flush", "delete", "merge")


def _escreve(corpo: ast.AST) -> bool:
    """A função toca no banco para gravar?"""
    for no in ast.walk(corpo):
        if isinstance(no, ast.Attribute) and no.attr in _ESCRITAS:
            return True
        # `sessao.execute(delete(...))` e `update(...)`.
        if (
            isinstance(no, ast.Call)
            and isinstance(no.func, ast.Name)
            and no.func.id in ("delete", "update", "insert")
        ):
            return True
    return False


def _funcoes_que_escrevem() -> set[str]:
    escrevem: set[str] = set()
    for arquivo in sorted(SERVICOS.glob("*.py")):
        arvore = ast.parse(arquivo.read_text(encoding="utf-8"))
        for no in arvore.body:
            if isinstance(no, ast.AsyncFunctionDef | ast.FunctionDef) and _escreve(no):
                escrevem.add(no.name)
    return escrevem


def _rotas() -> list[tuple[str, ast.AsyncFunctionDef | ast.FunctionDef, str]]:
    achadas = []
    for arquivo in sorted(ROTAS.glob("*.py")):
        texto = arquivo.read_text(encoding="utf-8")
        for no in ast.parse(texto).body:
            if not isinstance(no, ast.AsyncFunctionDef | ast.FunctionDef):
                continue
            if any("rotas." in ast.unparse(d) for d in no.decorator_list):
                achadas.append((arquivo.name, no, texto))
    texto = DEPENDENCIAS.read_text(encoding="utf-8")
    for no in ast.parse(texto).body:
        if isinstance(no, ast.AsyncFunctionDef | ast.FunctionDef) and no.name.startswith("obter_"):
            achadas.append((DEPENDENCIAS.name, no, texto))
    return achadas


def test_ha_rotas_para_conferir() -> None:
    """A varredura vazia passaria calada — é o modo mais silencioso de um gate morrer."""
    assert len(_rotas()) > 20


@pytest.mark.parametrize(
    ("arquivo", "rota"),
    [(a, r) for a, r, _ in _rotas()],
    ids=lambda x: x.name if isinstance(x, ast.AsyncFunctionDef | ast.FunctionDef) else str(x),
)
def test_rota_que_escreve_commita(arquivo: str, rota: ast.AsyncFunctionDef) -> None:
    escrevem = _funcoes_que_escrevem()
    corpo = ast.unparse(rota)

    chamadas = {
        no.func.attr
        for no in ast.walk(rota)
        if isinstance(no, ast.Call) and isinstance(no.func, ast.Attribute)
    }
    grava = bool(chamadas & escrevem) or _escreve(rota)
    if not grava:
        pytest.skip("rota de leitura")

    assert "sessao.commit()" in corpo, (
        f"{arquivo}:{rota.name} grava e não commita — o `close()` da sessão reverte tudo, "
        "e a escrita some sem erro nenhum"
    )
