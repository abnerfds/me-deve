#!/usr/bin/env bash
# Build do app com os identificadores de produção.
#
#   scripts/build_app.sh apk        # APK de release
#   scripts/build_app.sh appbundle  # o que sobe para o Play
#
# Sem estes `--dart-define`, o app cai nos identificadores **de teste** do AdMob e no produto
# `pro_mensal` — que é o que se quer em desenvolvimento. Anúncio real em build de
# desenvolvimento gera impressão inválida e derruba a conta do AdMob.
#
# Nenhum valor aqui é segredo: todos aparecem no APK. O que é segredo — chave de assinatura,
# credencial do Play — nunca passa por aqui.
set -euo pipefail

ALVO="${1:-apk}"
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# As duas unidades de anúncio do app `Me Deve` (ca-app-pub-3678564207241079~4598785165).
FAIXA="${MEDEVE_ADMOB_FAIXA:-ca-app-pub-3678564207241079/3778808888}"
INTERSTICIAL="${MEDEVE_ADMOB_INTERSTICIAL:-ca-app-pub-3678564207241079/9294754240}"
PRODUTO="${MEDEVE_PRODUTO_PRO:-pro_mensal}"
API="${MEDEVE_API:-https://api.medeve.app}"

cd "$RAIZ/app"
flutter build "$ALVO" --release \
  --dart-define=MEDEVE_ADMOB_FAIXA="$FAIXA" \
  --dart-define=MEDEVE_ADMOB_INTERSTICIAL="$INTERSTICIAL" \
  --dart-define=MEDEVE_PRODUTO_PRO="$PRODUTO" \
  --dart-define=MEDEVE_API="$API"
