#!/usr/bin/env python3
"""Confere a cobertura do app e reprova abaixo de 100%.

Lê o `lcov.info` que o `flutter test --coverage` gera. Não usa o `lcov` do sistema de propósito:
é uma dependência a mais para instalar em toda máquina e no CI, e o formato é simples o bastante
para ler aqui — o que também deixa a lista de exclusões visível no repositório, em vez de
escondida numa linha de comando.
"""

from __future__ import annotations

import fnmatch
import re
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
)

#: Arquivos que são só constantes. Não entram na conta porque não têm o que executar — e o gate
#: **prova** isso: se um deles passar a emitir linha no lcov, ganhou lógica e precisa de teste,
#: em vez de sair da medição por causa do nome do arquivo. Os valores em si são verificados em
#: `test/design/tokens_test.dart`.
SO_CONSTANTES = (
    "lib/design/cores.dart",
    "lib/design/medidas.dart",
)

MINIMO = 100.0

#: A única forma de ramo dispensada da conta, e o motivo.
#:
#: `if (!mounted) return;` é a guarda de ciclo de vida do Flutter: depois de um `await`, o widget
#: pode ter saído da árvore, e tocar em `setState` ou `context` aí estoura. O lado verdadeiro só
#: acontece se a rota for descartada no meio exato da chamada — provocá-lo exigiria encenar essa
#: corrida em cada um dos pontos de espera do app, e o que o teste verificaria seria a encenação,
#: não o comportamento. A guarda continua obrigatória: é o que impede o estouro.
#:
#: A forma é conferida por `api/tests/qualidade/test_exclusoes.py`, que reprova qualquer linha
#: dispensada que não seja exatamente esta guarda — nenhuma outra decisão entra por aqui.
RAMO_DISPENSADO = re.compile(r"^if \(!mounted\) return( [A-Za-z0-9_]+)?;$")


def _excluido(caminho: str) -> bool:
    return any(fnmatch.fnmatch(caminho, padrao) for padrao in EXCLUIDOS)


def _so_constantes(caminho: str) -> bool:
    return any(fnmatch.fnmatch(caminho, padrao) for padrao in SO_CONSTANTES)


def _dispensado(caminho: str, numero: int) -> bool:
    """A linha é a guarda de `mounted` — a única forma que sai da conta de ramos."""
    fonte = _linhas_de(caminho)
    if not 1 <= numero <= len(fonte):
        return False
    return bool(RAMO_DISPENSADO.match(fonte[numero - 1].strip()))


_cache: dict[str, list[str]] = {}


def _linhas_de(caminho: str) -> list[str]:
    if caminho not in _cache:
        arquivo = RAIZ / "app" / caminho
        _cache[caminho] = (
            arquivo.read_text(encoding="utf-8").splitlines() if arquivo.exists() else []
        )
    return _cache[caminho]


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
        if not _excluido(relativo) and not _so_constantes(relativo):
            encontrados.add(relativo)
    return encontrados


def main() -> int:
    if not ARQUIVO.exists():
        print(f"não achei {ARQUIVO}. Rode: cd app && flutter test --coverage", file=sys.stderr)
        return 1

    arquivo_atual = ""
    guardar = False
    medidos: set[str] = set()
    constantes_com_codigo: set[str] = set()
    linhas_totais = 0
    linhas_cobertas = 0
    ramos_totais = 0
    ramos_cobertos = 0
    ramos_dispensados = 0
    descobertos: dict[str, list[int]] = {}
    ramos_descobertos: dict[str, list[int]] = {}

    for linha in ARQUIVO.read_text(encoding="utf-8").splitlines():
        if linha.startswith("SF:"):
            arquivo_atual = linha[3:].strip()
            guardar = not _excluido(arquivo_atual) and not _so_constantes(arquivo_atual)
            if guardar:
                medidos.add(arquivo_atual)
        elif linha.startswith("DA:") and _so_constantes(arquivo_atual):
            constantes_com_codigo.add(arquivo_atual)
        elif guardar and linha.startswith("DA:"):
            numero, execucoes = linha[3:].split(",")[:2]
            linhas_totais += 1
            if int(execucoes) > 0:
                linhas_cobertas += 1
            else:
                descobertos.setdefault(arquivo_atual, []).append(int(numero))
        elif guardar and linha.startswith("BRDA:"):
            # BRDA:<linha>,<bloco>,<ramo>,<execuções | "-">. O traço quer dizer que o bloco
            # inteiro nunca rodou, e conta como ramo descoberto igual.
            campos = linha[5:].split(",")
            numero, execucoes = campos[0], campos[3]
            if _dispensado(arquivo_atual, int(numero)):
                ramos_dispensados += 1
                continue
            ramos_totais += 1
            if execucoes != "-" and int(execucoes) > 0:
                ramos_cobertos += 1
            else:
                ramos_descobertos.setdefault(arquivo_atual, []).append(int(numero))

    if constantes_com_codigo:
        print(
            "\nestes arquivos deveriam ser só constantes e agora têm código executável:",
            file=sys.stderr,
        )
        for caminho in sorted(constantes_com_codigo):
            print(f"  {caminho} — tire de SO_CONSTANTES e escreva o teste", file=sys.stderr)
        return 1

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

    if ramos_totais:
        ramo_percentual = ramos_cobertos * 100 / ramos_totais
        dispensa = f" · {ramos_dispensados} guardas de `mounted` dispensadas"
        print(
            f"ramos do app: {ramo_percentual:.2f}% "
            f"({ramos_cobertos}/{ramos_totais} ramos){dispensa}"
        )
    else:
        # O `flutter test --coverage` sozinho não emite `BRDA:`. Sem `--branch-coverage` o gate
        # mediria metade do que promete, e passaria calado — daí reprovar.
        print(
            "nenhum ramo medido: rode com --branch-coverage, como o CI faz",
            file=sys.stderr,
        )
        return 1

    falhou = False
    if percentual < MINIMO:
        falhou = True
        print(f"\nabaixo do mínimo de {MINIMO:.0f}%. Linhas sem teste:", file=sys.stderr)
        _listar(descobertos)

    if ramo_percentual < MINIMO:
        falhou = True
        print(f"\nabaixo do mínimo de {MINIMO:.0f}%. Ramos sem teste:", file=sys.stderr)
        _listar(ramos_descobertos)

    return 1 if falhou else 0


def _listar(por_arquivo: dict[str, list[int]]) -> None:
    for arquivo, numeros in sorted(por_arquivo.items()):
        unicos = sorted(set(numeros))
        resumo = ", ".join(str(n) for n in unicos[:12])
        reticencias = " …" if len(unicos) > 12 else ""
        print(f"  {arquivo}: {resumo}{reticencias}", file=sys.stderr)


if __name__ == "__main__":
    raise SystemExit(main())
