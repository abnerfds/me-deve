#!/usr/bin/env bash
# Smoke test depois do deploy: prova que a versão no ar responde e fala com o banco.
#
# Não é a suíte — é a checagem de que o deploy subiu de pé. Falhou? O deploy volta atrás.
#
#   scripts/smoke.sh https://api.medeve.app
set -euo pipefail

BASE="${1:-${MEDEVE_API:-http://localhost:8000}}"
echo "smoke em $BASE"

# 1. O processo está de pé.
saude=$(curl -sS --max-time 10 "$BASE/saude")
[[ "$saude" == '{"status":"ok"}' ]] || { echo "saúde respondeu: $saude" >&2; exit 1; }

# 2. O contrato está publicado e traz as rotas que o app usa.
esquema=$(curl -sS --max-time 10 "$BASE/openapi.json")
for rota in /auth/login /devedores /resumo /teo/mensagens; do
  grep -q "\"$rota\"" <<<"$esquema" || { echo "rota ausente no contrato: $rota" >&2; exit 1; }
done

# 3. O banco responde: um login com credencial inválida precisa consultar o usuário para
#    devolver 401. Um 500 aqui é banco fora, e é o que este passo existe para pegar.
codigo=$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' \
  -X POST "$BASE/auth/login" \
  -H 'content-type: application/json' \
  -d '{"email":"smoke@medeve.app","senha":"senha-que-nao-existe"}')
[[ "$codigo" == "401" ]] || { echo "login de smoke respondeu $codigo" >&2; exit 1; }

echo "smoke ok"
