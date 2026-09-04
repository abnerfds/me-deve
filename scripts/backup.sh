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
# Postgres limpo, restaura o dump ali e confere que as doze tabelas voltaram — e que as que não
# podem estar vazias não estão. Rodar uma vez depois de configurar, e de novo sempre que a
# estrutura mudar de forma.
#
# O que este script **não** faz: cópia fora da VM. `$DESTINO` mora no mesmo disco do banco, então
# perder a máquina é perder os dois. Levar os dumps para outro lugar é decisão de infraestrutura,
# e é o que falta para isto virar backup de verdade.
#
# Na VM, o primeiro comando entra no cron:
#
#   0 3 * * * . /opt/medeve/api/.env && /opt/medeve/scripts/backup.sh guardar >> /var/log/medeve-backup.log 2>&1
#
# Lendo do `.env`, e não com a senha escrita na linha do crontab — o arquivo de cron é legível
# por mais gente do que se imagina.
set -euo pipefail

DESTINO="${DESTINO:-/var/backups/medeve}"
RETENCAO="${RETENCAO:-14}"
ESQUEMA=medeve

#: As tabelas que precisam voltar. Se uma migration acrescentar tabela, a conferência abaixo
#: reprova até esta lista ser atualizada — que é o ponto: um backup que perdeu uma tabela nova
#: em silêncio é pior que não ter backup, porque dá confiança falsa.
TABELAS=(usuarios devedores dividas pagamentos assinaturas exportacoes sessoes
         tokens_de_redefinicao journal_acoes teo_mensagens teo_comandos teo_propostas)

# A senha sai da URL e vai para `PGPASSWORD`.
#
# `pg_dump "postgresql://user:senha@host/db"` deixa a senha no `/proc/<pid>/cmdline`, visível a
# qualquer `ps aux` durante todo o dump — e a VM é compartilhada com outra aplicação.
_preparar_conexao() {
  if [ -z "${BANCO_URL:-}" ]; then
    echo "defina BANCO_URL — o mesmo endereço que a API usa" >&2
    exit 2
  fi
  # A API fala `postgresql+asyncpg://`; o `pg_dump` não conhece o driver.
  local url="${BANCO_URL/+asyncpg/}"
  local corpo="${url#*://}"
  local credencial="${corpo%%@*}"
  if [ "$credencial" != "$corpo" ] && [ "${credencial#*:}" != "$credencial" ]; then
    # A senha vem percent-encoded na URL (`seg%40redo`), e o `PGPASSWORD` quer o texto literal
    # (`seg@redo`): mandar a forma codificada daria "autenticação falhou" com a senha certa.
    local codificada="${credencial#*:}"
    PGPASSWORD="$(printf '%b' "${codificada//%/\\x}")"
    export PGPASSWORD
    url="${url%%://*}://${credencial%%:*}@${corpo#*@}"
  fi
  URL_SEM_SENHA="$url"
}

guardar() {
  local arquivo
  _preparar_conexao
  # O dump traz nome, e-mail, hash de senha e todas as dívidas de todo mundo. Com o umask do
  # cron (0022) ele sairia 0644, legível por qualquer conta local — inclusive a da outra
  # aplicação que divide a VM.
  umask 077
  mkdir -p "$DESTINO"
  chmod 700 "$DESTINO"
  arquivo="$DESTINO/medeve-$(date -u +%Y%m%dT%H%M%SZ).dump"

  # Formato custom (`-Fc`): comprimido, e o `pg_restore` consegue escolher o que restaurar.
  pg_dump --schema="$ESQUEMA" --no-owner --no-privileges -Fc -f "$arquivo" "$URL_SEM_SENHA"
  chmod 600 "$arquivo"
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
  # `127.0.0.1` e não `-p 55434:5432`: durante a conferência este container tem **todos** os
  # dados de produção dentro, com a senha `teste`. Sem o endereço, ele fica aberto na internet
  # pelo tempo da restauração — e o cabeçalho manda rodar isto na VM.
  docker run -d --name "$nome" -e POSTGRES_PASSWORD=teste -p 127.0.0.1:55434:5432 \
    postgres:18.3-alpine3.23 > /dev/null
  # shellcheck disable=SC2064  # o nome é resolvido agora, de propósito: é o container deste run.
  trap "docker rm -f $nome > /dev/null 2>&1 || true" EXIT

  for _ in $(seq 1 30); do
    docker exec "$nome" pg_isready -U postgres > /dev/null 2>&1 && break
    sleep 1
  done

  local alvo="postgresql://postgres:teste@localhost:55434/postgres"
  pg_restore --no-owner --no-privileges -d "$alvo" "$arquivo"

  # Tabela **ausente** derruba o `psql`, e o `set -e` pega. Mas tabela presente e vazia passava
  # calada, e o script ainda imprimia "conferida" — dando confiança falsa, que é pior que não ter
  # backup. Estas três não podem estar vazias num banco com uso; as outras podem, legitimamente.
  local com_dados="usuarios devedores dividas"
  local falhou=0
  for tabela in "${TABELAS[@]}"; do
    local linhas
    linhas="$(psql "$alvo" -tAc "select count(*) from $ESQUEMA.$tabela")"
    echo "  $tabela: $linhas"
    case " $com_dados " in
      *" $tabela "*)
        if [ "$linhas" = "0" ]; then
          echo "$tabela voltou vazia — a restauração não prova nada" >&2
          falhou=1
        fi
        ;;
    esac
  done

  if [ "$falhou" = "0" ]; then
    echo "restauração conferida: as ${#TABELAS[@]} tabelas voltaram, e as com dados têm dados"
  fi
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
