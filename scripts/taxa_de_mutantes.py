#!/usr/bin/env python3
"""Conta os mutantes que o domínio **não** matou.

É **sinal**, não gate: roda no noturno e nunca reprova um merge. O que ele reprova é a piora —
o número subir significa que alguém acrescentou regra sem teste que a distinga. O valor
absoluto não interessa; a tendência, sim.

`mutmut results` lista só o que sobrou (`survived` e `no tests`), então é isso que se conta.

    python3 scripts/taxa_de_mutantes.py            # compara com o teto versionado
    python3 scripts/taxa_de_mutantes.py --gravar   # move o teto para o número de agora
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
TETO = RAIZ / "api" / "mutantes-sobreviventes.txt"

_SOBREVIVENTE = re.compile(r":\s*survived\s*$", re.MULTILINE)
_SEM_TESTE = re.compile(r":\s*no tests\s*$", re.MULTILINE)


def _resultado() -> str:
    saida = subprocess.run(
        ["uv", "run", "mutmut", "results"],
        cwd=RAIZ / "api",
        capture_output=True,
        text=True,
        check=False,
    )
    return saida.stdout


def contar(relatorio: str) -> tuple[int, int]:
    """(sobreviventes, sem teste que os alcance)."""
    return len(_SOBREVIVENTE.findall(relatorio)), len(_SEM_TESTE.findall(relatorio))


def main() -> int:
    if not (RAIZ / "api" / "mutants").is_dir():
        print(
            "o mutmut não rodou: sem `api/mutants/` não há resultado nenhum para comparar, e "
            "'0 mutantes vivos' aqui seria mentira",
            file=sys.stderr,
        )
        return 1

    sobreviventes, sem_teste = contar(_resultado())
    total = sobreviventes + sem_teste
    print(
        f"mutantes vivos no domínio: {total} ({sobreviventes} sobreviveram, {sem_teste} sem teste)"
    )

    if "--gravar" in sys.argv:
        TETO.write_text(f"{total}\n", encoding="utf-8")
        print(f"teto gravado em {TETO.relative_to(RAIZ)}")
        return 0

    if not TETO.exists():
        print(f"sem teto em {TETO.relative_to(RAIZ)}: rode com --gravar", file=sys.stderr)
        return 1

    teto = int(TETO.read_text(encoding="utf-8").strip())
    if total > teto:
        print(
            f"piorou: {total} mutantes vivos contra o teto de {teto}. "
            "Alguma regra nova não tem teste que a distinga.",
            file=sys.stderr,
        )
        return 1

    print(f"teto de {teto} mantido")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
