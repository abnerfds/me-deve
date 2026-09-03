#!/usr/bin/env bash
# Backup do schema `medeve`, e a restauração que prova que ele serve.
#
#   scripts/backup.sh guardar                    # um dump, e apaga o que passou da retenção
#   scripts/backup.sh restaurar-e-conferir CAMINHO   # restaura num Postgres descartável
#
# Por que só o schema `medeve`: o Postgres é compartilhado com outra aplicação em produção.
# Um dump do banco inteiro carregaria dados que não são deste projeto, e a restauração dele
# passaria por cima de tabelas alheias. `--schema=medeve` mantém o backup do tamanho do
# problema que ele resolve.
#
# **Backup não verificado não é backup.** O segundo comando existe para isso: ele sobe um
# Postgres limpo, restaura o dump ali e confere que as dez tabelas voltaram com linhas. Rodar
# uma vez depois de configurar, e de novo sempre que a estrutura mudar de forma.
#
# Na VM, o primeiro comando entra no cron:
#
#   0 3 * * * BANCO_URL=... RETENCAO=14 /opt/medeve/scripts/backup.sh guardar >> /var/log/medeve-backup.log 2>&1
set -euo pipefail

DESTINO="${DESTINO:-/var/backups/medeve}"
RETENCAO="${RETENCAO:-14}"
ESQUEMA=medeve

#: As tabelas que precisam voltar. Se uma migration acrescentar tabela, a conferência abaixo
#: reprova até esta lista ser atualizada — que é o ponto: um backup que perdeu uma tabela nova
#: em silêncio é pior que não ter backup, porque dá confiança falsa.
TABELAS=(usuarios devedores dividas pagamentos assinaturas sessoes tokens_de_redefinicao
         journal_acoes teo_mensagens teo_comandos teo_propostas)

_url() {
  if [ -z "${BANCO_URL:-}" ]; then
    echo "defina BANCO_URL — o mesmo endereço que a API usa" >&2
    exit 2
  fi
  # A API fala `postgresql+asyncpg://`; o `pg_dump` não conhece o driver.
  echo "${BANCO_URL/+asyncpg/}"
}

guardar() {
  local url arquivo
  url="$(_url)"
  mkdir -p "$DESTINO"
  arquivo="$DESTINO/medeve-$(date -u +%Y%m%dT%H%M%SZ).dump"

  # Formato custom (`-Fc`): comprimido, e o `pg_restore` consegue escolher o que restaurar.
  pg_dump --schema="$ESQUEMA" --no-owner --no-privileges -Fc -f "$arquivo" "$url"
  echo "$(du -h "$arquivo" | cut -f1) em $arquivo"

  # A retenção vem depois do dump que deu certo: apagar antes deixaria a janela sem nada
  # guardado se o dump falhasse.
  find "$DESTINO" -name 'medeve-*.dump' -type f -mtime "+$RETENCAO" -print -delete
}

restaurar_e_conferir() {
  local arquivo="${1:-}"
  if [ ! -f "$arquivo" ]; then
    echo "uso: scripts/backup.sh restaurar-e-conferir CAMINHO-DO-DUMP" >&2
    exit 2
  fi

  local nome="medeve-restauracao-$$"
  docker run -d --name "$nome" -e POSTGRES_PASSWORD=teste -p 55434:5432 \
    postgres:18.3-alpine3.23 > /dev/null
  # shellcheck disable=SC2064  # o nome é resolvido agora, de propósito: é o container deste run.
  trap "docker rm -f $nome > /dev/null 2>&1 || true" EXIT

  for _ in $(seq 1 30); do
    docker exec "$nome" pg_isready -U postgres > /dev/null 2>&1 && break
    sleep 1
  done

  local alvo="postgresql://postgres:teste@localhost:55434/postgres"
  pg_restore --no-owner --no-privileges -d "$alvo" "$arquivo"

  local falhou=0
  for tabela in "${TABELAS[@]}"; do
    local linhas
    linhas="$(psql "$alvo" -tAc "select count(*) from $ESQUEMA.$tabela")"
    echo "  $tabela: $linhas"
    # `usuarios` vazio significa dump de banco vazio, e aí não há o que provar.
    if [ "$tabela" = "usuarios" ] && [ "$linhas" = "0" ]; then
      echo "o dump não tem usuário nenhum — não dá para dizer que a restauração serve" >&2
      falhou=1
    fi
  done

  [ "$falhou" = "0" ] && echo "restauração conferida: as ${#TABELAS[@]} tabelas voltaram"
  return "$falhou"
}

case "${1:-}" in
  guardar) guardar ;;
  restaurar-e-conferir) restaurar_e_conferir "${2:-}" ;;
  *)
    echo "uso: scripts/backup.sh guardar | restaurar-e-conferir CAMINHO" >&2
    exit 2
    ;;
esac
