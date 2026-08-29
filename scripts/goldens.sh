#!/usr/bin/env bash
# Goldens no container, com o Flutter fixado.
#
# O pixel depende do motor gráfico e das fontes: gerar na máquina de quem desenvolve e comparar
# no CI produz diferença que não é regressão nenhuma. Aqui os dois rodam na mesma imagem.
#
#   scripts/goldens.sh             # compara (é o que o CI faz)
#   scripts/goldens.sh --atualizar # regrava as imagens depois de uma mudança de propósito
#
# O repositório entra somente-leitura e é copiado para dentro: `flutter pub get` reescreve o
# `package_config.json` com os caminhos do container, e isso quebraria o ambiente de quem chamou.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGEM="ghcr.io/cirruslabs/flutter:3.41.7"
IMAGENS="$RAIZ/app/test/goldens/imagens"

ATUALIZAR=""
[[ "${1:-}" == "--atualizar" ]] && ATUALIZAR="--update-goldens"

mkdir -p "$IMAGENS"

docker run --rm \
  -v "$RAIZ":/src:ro \
  -v "$IMAGENS":/saida \
  -e ATUALIZAR="$ATUALIZAR" \
  "$IMAGEM" \
  bash -lc '
    set -euo pipefail
    cp -r /src /repo
    cd /repo/app
    flutter pub get >/dev/null
    estado=0
    flutter test test/goldens --tags golden --run-skipped ${ATUALIZAR:-} || estado=$?
    # As imagens novas e, quando falha, os diffs voltam para quem chamou.
    cp -f test/goldens/imagens/*.png /saida/ 2>/dev/null || true
    if [ -d test/goldens/imagens/failures ]; then
      mkdir -p /saida/failures && cp -f test/goldens/imagens/failures/*.png /saida/failures/
    fi
    exit $estado
  '
