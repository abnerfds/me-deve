#!/usr/bin/env bash
# Regenera o contrato e reprova se o que está versionado divergir.
#
# É o job que fecha o buraco de "as duas suítes verdes e a produção quebrada": renomear um campo
# na API sem atualizar o app deixa de ser possível sem o PR ficar vermelho.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$RAIZ/scripts/gerar_contrato.sh" >/dev/null

# `git diff` sozinho não enxerga arquivo novo: um modelo a mais no client gerado — que é
# exatamente o que aparece quando um esquema novo entra na API — ficaria como "não rastreado" e
# passaria batido. O `add --intent-to-add` registra os novos no índice sem gravar conteúdo, e aí
# o diff os inclui.
git -C "$RAIZ" add --intent-to-add -- contrato app/pacotes/medeve_api web/src/api/contrato.ts

if ! git -C "$RAIZ" diff --quiet -- contrato app/pacotes/medeve_api web/src/api/contrato.ts; then
  echo "O contrato mudou e o que está versionado não foi atualizado." >&2
  echo "Rode scripts/gerar_contrato.sh e inclua o resultado no commit." >&2
  git -C "$RAIZ" --no-pager diff --stat -- contrato app/pacotes/medeve_api web/src/api/contrato.ts >&2
  exit 1
fi
echo "contrato em dia"
