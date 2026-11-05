#!/usr/bin/env bash
# Exporta o OpenAPI da API e regenera o client Dart.
#
# O resultado é versionado. O CI roda este mesmo script e reprova se algo mudar: assim, alterar
# o payload sem atualizar o app deixa o PR vermelho no mesmo commit, e não três semanas depois
# numa loja de aplicativos.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$RAIZ/api"

BANCO_URL="${BANCO_URL:-postgresql+asyncpg://contrato/contrato}" \
JWT_SEGREDO="${JWT_SEGREDO:-segredo-usado-so-para-exportar-o-contrato}" \
uv run python -c "
import json, pathlib
from app.principal import criar_app
esquema = criar_app().openapi()
pathlib.Path('$RAIZ/contrato/openapi.json').write_text(
    json.dumps(esquema, indent=2, ensure_ascii=False, sort_keys=True) + '\n'
)
"

cd "$RAIZ"
# Os tipos da web saem do mesmo contrato (RN-106 mora nele): a web e o app nunca divergem da API.
npx --yes openapi-typescript@7.13.0 contrato/openapi.json -o web/src/api/contrato.ts >/dev/null
rm -rf "$RAIZ/app/pacotes/medeve_api"
npx --yes @openapitools/openapi-generator-cli generate \
  -i contrato/openapi.json -g dart -o "$RAIZ/app/pacotes/medeve_api" \
  --additional-properties=pubName=medeve_api,pubLibrary=medeve_api \
  >/dev/null

cd "$RAIZ/app/pacotes/medeve_api"
rm -rf .openapi-generator .openapi-generator-ignore .gitignore test doc .travis.yml git_push.sh README.md
echo "contrato e client regenerados"
