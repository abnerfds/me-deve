#!/usr/bin/env python3
"""Confere a cobertura do app e reprova abaixo de 100%.

Lê o `lcov.info` que o `flutter test --coverage` gera. Não usa o `lcov` do sistema de propósito:
é uma dependência a mais para instalar em toda máquina e no CI, e o formato é simples o bastante
para ler aqui — o que também deixa a lista de exclusões visível no repositório, em vez de
escondida numa linha de comando.
"""

from __future__ import annotations

import fnmatch
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ARQUIVO = RAIZ / "app" / "coverage" / "lcov.info"

#: Fora da medição. Código gerado e ponto de entrada não são código que a gente escreveu, e
#: deixá-los dentro infla o número e esconde o que ficou descoberto de verdade.
EXCLUIDOS = (
    "*/pacotes/medeve_api/*",
    "*.g.dart",
    "*.freezed.dart",
    "lib/main.dart",
    # Só constantes: sem linha executável, o lcov não emite registro para eles. Os valores são
    # verificados em test/design/tokens_test.dart.
    "lib/design/cores.dart",
    "lib/design/medidas.dart",
)

MINIMO = 100.0


def _excluido(caminho: str) -> bool:
    return any(fnmatch.fnmatch(caminho, padrao) for padrao in EXCLUIDOS)


def _fontes_esperadas() -> set[str]:
    """Todo `.dart` sob `app/lib` que não está excluído.

    O `lcov.info` só lista arquivos que **algum teste importou**. Um arquivo sem nenhum teste
    simplesmente não aparece — e a conta daria 100% ignorando o que ninguém testou. Comparar
    contra o disco fecha esse buraco.
    """
    lib = RAIZ / "app" / "lib"
    encontrados = set()
    for caminho in lib.rglob("*.dart"):
        relativo = caminho.relative_to(RAIZ / "app").as_posix()
        if not _excluido(relativo):
            encontrados.add(relativo)
    return encontrados


def main() -> int:
    if not ARQUIVO.exists():
        print(f"não achei {ARQUIVO}. Rode: cd app && flutter test --coverage", file=sys.stderr)
        return 1

    arquivo_atual = ""
    guardar = False
    medidos: set[str] = set()
    linhas_totais = 0
    linhas_cobertas = 0
    descobertos: dict[str, list[int]] = {}

    for linha in ARQUIVO.read_text(encoding="utf-8").splitlines():
        if linha.startswith("SF:"):
            arquivo_atual = linha[3:].strip()
            guardar = not _excluido(arquivo_atual)
            if guardar:
                medidos.add(arquivo_atual)
        elif guardar and linha.startswith("DA:"):
            numero, execucoes = linha[3:].split(",")[:2]
            linhas_totais += 1
            if int(execucoes) > 0:
                linhas_cobertas += 1
            else:
                descobertos.setdefault(arquivo_atual, []).append(int(numero))

    ausentes = _fontes_esperadas() - set(medidos)
    if ausentes:
        print("\narquivos sem teste nenhum — não aparecem no lcov:", file=sys.stderr)
        for caminho in sorted(ausentes):
            print(f"  {caminho}", file=sys.stderr)
        return 1

    if linhas_totais == 0:
        print("nenhuma linha medida — o filtro excluiu tudo?", file=sys.stderr)
        return 1

    percentual = linhas_cobertas * 100 / linhas_totais
    print(f"cobertura do app: {percentual:.2f}% ({linhas_cobertas}/{linhas_totais} linhas)")

    if percentual < MINIMO:
        print(f"\nabaixo do mínimo de {MINIMO:.0f}%. Linhas sem teste:", file=sys.stderr)
        for arquivo, numeros in sorted(descobertos.items()):
            resumo = ", ".join(str(n) for n in numeros[:12])
            reticencias = " …" if len(numeros) > 12 else ""
            print(f"  {arquivo}: {resumo}{reticencias}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
