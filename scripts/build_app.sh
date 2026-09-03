#!/usr/bin/env bash
# Build do app com os identificadores de produção.
#
#   scripts/build_app.sh             # o `.aab` que sobe para o Play
#   scripts/build_app.sh apk         # APK, para instalar no aparelho à mão
#
# Os valores abaixo são os **reais** da conta do AdMob e o produto do Play. O fallback de teste
# mora no Dart (`anuncios_do_dispositivo.dart`): quem roda `flutter run` sem passar por aqui vê
# sempre o anúncio de teste, que é o que se quer em desenvolvimento — anúncio real em build de
# desenvolvimento gera impressão inválida e derruba a conta do AdMob.
#
# Nenhum valor aqui é segredo: todos aparecem no APK. O que é segredo — chave de assinatura,
# credencial do Play — nunca passa por aqui; a chave é lida de `key.properties`, fora do
# repositório, pelo Gradle.
set -euo pipefail

ALVO="${1:-appbundle}"
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# As duas unidades de anúncio do app `Me Deve` (ca-app-pub-3678564207241079~4598785165).
FAIXA="${MEDEVE_ADMOB_FAIXA:-ca-app-pub-3678564207241079/3778808888}"
INTERSTICIAL="${MEDEVE_ADMOB_INTERSTICIAL:-ca-app-pub-3678564207241079/9294754240}"
PRODUTO="${MEDEVE_PRODUTO_PRO:-pro_mensal}"
API="${MEDEVE_API:-https://api.medeve.app}"

# O Play recusa APK assinado com a chave de debug, e recusa em silêncio no upload — descobrir lá
# custa uma volta inteira. Aqui a recusa é imediata, e diz o que fazer.
CHAVE="${MEDEVE_CHAVE:-$HOME/.medeve/key.properties}"
if [ "$ALVO" = "appbundle" ] && [ ! -f "$CHAVE" ] && [ ! -f "$RAIZ/app/android/key.properties" ]; then
  echo "não achei key.properties — o .aab sairia assinado com a chave de debug, e o Play recusa." >&2
  echo "gere a chave de publicação e aponte MEDEVE_CHAVE para o arquivo." >&2
  exit 1
fi

# O `versionCode` que o Play exige crescer a cada envio. Vazio em build local: aí vale o `+1`
# do `pubspec.yaml`, que é o que `flutter run` e a instalação à mão usam.
NUMERO=()
if [ -n "${MEDEVE_BUILD:-}" ]; then
  NUMERO=(--build-number="$MEDEVE_BUILD")
fi

cd "$RAIZ/app"
flutter build "$ALVO" --release "${NUMERO[@]}" \
  --dart-define=MEDEVE_ADMOB_FAIXA="$FAIXA" \
  --dart-define=MEDEVE_ADMOB_INTERSTICIAL="$INTERSTICIAL" \
  --dart-define=MEDEVE_PRODUTO_PRO="$PRODUTO" \
  --dart-define=MEDEVE_API="$API"
