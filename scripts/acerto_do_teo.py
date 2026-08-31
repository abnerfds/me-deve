#!/usr/bin/env python3
"""Compara a taxa de acerto do Téo com a linha de base versionada.

É **sinal**, não gate: a avaliação fala com o Gemini de verdade, e o resultado depende de rede,
de chave e de mudança de modelo do lado de lá. Bloquear merge com isso deixaria o gate inútil na
primeira semana. O que interessa é a **queda**: o número cair quer dizer que a instrução, o
catálogo de ferramentas ou o modelo mudaram de comportamento — e é isso que abre a investigação.

A folga existe pelo mesmo motivo: o modelo não é determinístico, e uma execução um ponto abaixo
da outra é ruído, não regressão.

    python3 scripts/acerto_do_teo.py            # compara com a linha de base
    python3 scripts/acerto_do_teo.py --gravar   # move a linha de base para o valor de agora
"""

from __future__ import annotations

import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
MEDIDO = RAIZ / "api" / "acerto-do-teo.txt"
BASE = RAIZ / "api" / "acerto-do-teo-base.txt"

#: Quantos pontos percentuais de queda ainda são ruído do modelo, e não regressão.
FOLGA = 10.0


def main() -> int:
    if not MEDIDO.exists():
        print(
            f"a avaliação não rodou: sem {MEDIDO.relative_to(RAIZ)} não há taxa para comparar",
            file=sys.stderr,
        )
        return 1

    acerto = float(MEDIDO.read_text(encoding="utf-8").strip())
    print(f"acerto do Téo: {acerto:.1f}%")

    if "--gravar" in sys.argv:
        BASE.write_text(f"{acerto:.1f}\n", encoding="utf-8")
        print(f"linha de base gravada em {BASE.relative_to(RAIZ)}")
        return 0

    if not BASE.exists():
        print(f"sem linha de base em {BASE.relative_to(RAIZ)}: rode com --gravar", file=sys.stderr)
        return 1

    base = float(BASE.read_text(encoding="utf-8").strip())
    if acerto < base - FOLGA:
        print(
            f"caiu: {acerto:.1f}% contra a linha de base de {base:.1f}% "
            f"(folga de {FOLGA:.0f} pontos). A instrução, o catálogo de ferramentas ou o modelo "
            "mudaram de comportamento.",
            file=sys.stderr,
        )
        return 1

    print(f"linha de base de {base:.1f}% mantida")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
