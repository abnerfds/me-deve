#!/usr/bin/env bash
# Smoke test depois do deploy: prova que a versão no ar responde, fala com o banco e **escreve**.
#
# Não é a suíte — é a checagem de que o deploy subiu de pé. Falhou? O deploy volta atrás.
#
#   scripts/smoke.sh https://api.medeve.atoslogos.com
#
# O passo de escrita cria uma conta descartável, anota uma dívida, registra um pagamento, lê o
# resumo e apaga tudo no fim. Ler sem escrever deixava passar o pior caso: banco em somente
# leitura, migration pela metade, disco cheio.
set -euo pipefail

BASE="${1:-${MEDEVE_API:-http://localhost:8000}}"
echo "smoke em $BASE"

# O que sai daqui é sempre um campo de JSON simples: sem `jq`, que não está na VM. Vale a
# **primeira** ocorrência: no detalhe do devedor, `id` é o dele, e os das dívidas vêm depois.
campo() { grep -o "\"$1\":\"[^\"]*\"" <<<"$2" | head -1 | sed 's/.*://; s/"//g'; }

# 1. O processo está de pé.
saude=$(curl -sS --max-time 10 "$BASE/saude")
[[ "$saude" == '{"status":"ok"}' ]] || { echo "saúde respondeu: $saude" >&2; exit 1; }

# 2. A documentação não está publicada. Este passo já exigiu o contrário — exigia
#    `/openapi.json` aberto —, e por isso fechar a documentação reprovava todo deploy: o smoke
#    obrigava a API a publicar o próprio mapa em produção. As rotas que o app usa são provadas
#    no passo 4, usando-as.
#
#    Em desenvolvimento a documentação fica ligada de propósito (`MEDEVE_DOCS=1` no `.env`), e
#    aí o smoke roda com `SMOKE_DOCS_ABERTA=1`. O padrão é o de produção: fechada. A escolha é
#    explícita nos dois sentidos — quem roda contra a VM não passa a variável, e um deploy que
#    publicasse o mapa reprovaria.
codigo=$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' "$BASE/openapi.json")
if [[ "${SMOKE_DOCS_ABERTA:-}" == "1" ]]; then
  [[ "$codigo" == "200" ]] || { echo "esperava a documentação aberta e /openapi.json deu $codigo" >&2; exit 1; }
else
  [[ "$codigo" == "404" ]] || { echo "/openapi.json respondeu $codigo — a documentação está aberta" >&2; exit 1; }
fi

# 2b. A web está na imagem e abre. Sem a pasta compilada, a API sobe calada e `/app` some
#     (`_pasta_da_web` em `api/app/principal.py`) — é aqui que isso reprova.
web=$(curl -sS --max-time 10 "$BASE/app/")
grep -q '<div id="raiz">' <<<"$web" || { echo "a web não abriu em /app/" >&2; exit 1; }

# 3. O banco responde: um login com credencial inválida precisa consultar o usuário para
#    devolver 401. Um 500 aqui é banco fora, e é o que este passo existe para pegar.
codigo=$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' \
  -X POST "$BASE/auth/login" \
  -H 'content-type: application/json' \
  -d '{"email":"smoke@medeve.atoslogos.com","senha":"senha-que-nao-existe"}')
[[ "$codigo" == "401" ]] || { echo "login de smoke respondeu $codigo" >&2; exit 1; }

# 4. Escrita ponta a ponta, numa conta que só existe durante o smoke.
EMAIL="smoke-$(date +%s)-$$@medeve.atoslogos.com"
SENHA="smoke-$(date +%s)-$$"

conta=$(curl -sS --max-time 15 -X POST "$BASE/auth/cadastro" \
  -H 'content-type: application/json' \
  -d "{\"nome\":\"Smoke\",\"email\":\"$EMAIL\",\"senha\":\"$SENHA\"}")
TOKEN=$(campo token_de_acesso "$conta")
[[ -n "$TOKEN" ]] || { echo "cadastro de smoke não devolveu token: $conta" >&2; exit 1; }

# A conta descartável some mesmo que um passo abaixo falhe.
limpar() {
  curl -sS --max-time 15 -o /dev/null -X POST "$BASE/auth/conta/excluir" \
    -H "authorization: Bearer $TOKEN" \
    -H 'content-type: application/json' \
    -d "{\"senha\":\"$SENHA\"}" || true
}
trap limpar EXIT

autenticado() { curl -sS --max-time 15 -H "authorization: Bearer $TOKEN" "$@"; }

divida=$(autenticado -X POST "$BASE/dividas" \
  -H 'content-type: application/json' \
  -d '{"nome":"Smoke Silva","valor_centavos":10000,"emprestado_em":"2020-01-01"}')
DEVEDOR=$(campo id "$divida")
[[ -n "$DEVEDOR" ]] || { echo "não criou a dívida de smoke: $divida" >&2; exit 1; }

pago=$(autenticado -X POST "$BASE/devedores/$DEVEDOR/pagamentos" \
  -H 'content-type: application/json' \
  -d '{"valor_centavos":4000,"pago_em":"2020-01-02"}')
grep -q '"quitou":false' <<<"$pago" || { echo "pagamento de smoke não bateu: $pago" >&2; exit 1; }

lido=$(autenticado "$BASE/devedores/$DEVEDOR")
grep -q '"total_aberto_centavos":6000' <<<"$lido" || {
  echo "saldo de smoke errado: $lido" >&2
  exit 1
}

resumo=$(autenticado "$BASE/resumo")
grep -q '"total_recebido_centavos":4000' <<<"$resumo" || {
  echo "resumo de smoke errado: $resumo" >&2
  exit 1
}

apagado=$(curl -sS --max-time 15 -o /dev/null -w '%{http_code}' \
  -X DELETE "$BASE/devedores/$DEVEDOR" -H "authorization: Bearer $TOKEN")
[[ "$apagado" == "204" ]] || { echo "não apagou o devedor de smoke: $apagado" >&2; exit 1; }

echo "smoke ok"
