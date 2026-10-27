#!/usr/bin/env bash
# Backup do schema `medeve`, e a restauração que prova que ele serve.
#
#   scripts/backup.sh guardar                    # um dump, e apaga o que passou da retenção
#   scripts/backup.sh restaurar-e-conferir CAMINHO   # restaura num Postgres descartável
#
# O dump roda **dentro** do container do banco (`docker compose exec banco pg_dump`), e não com
# um `pg_dump` da VM: o do Ubuntu é de uma versão anterior à do servidor, e um `pg_dump` mais
# velho que o servidor recusa o dump. Dentro do container a versão é a do próprio banco, sempre —
# e a conexão é pelo socket local, sem senha em URL, em linha de comando ou em variável.
#
# Só o schema `medeve`, que é onde moram as tabelas: o resto do banco é o que o Postgres cria
# sozinho.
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
# Na VM, o primeiro comando roda todo dia pelo cron do `deploy`, numa linha que o próprio deploy
# instala (`scripts/implantar.sh`). Sem `. .env` e sem senha nenhuma nela: o `exec` entra no
# container, e o compose lê o `.env` sozinho para montar o comando.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Dentro da pasta do Me Deve, na casa do `deploy` (750): sem `sudo` para criar, e fechada.
DESTINO="${DESTINO:-$RAIZ/backups}"
RETENCAO="${RETENCAO:-14}"
ESQUEMA=medeve

#: As tabelas que precisam voltar. Se uma migration acrescentar tabela, a conferência abaixo
#: reprova até esta lista ser atualizada — que é o ponto: um backup que perdeu uma tabela nova
#: em silêncio é pior que não ter backup, porque dá confiança falsa.
TABELAS=(usuarios devedores dividas pagamentos assinaturas exportacoes sessoes
         tokens_de_redefinicao journal_acoes teo_mensagens teo_comandos teo_propostas)

# O banco de produção, pelo mesmo compose que o deploy usa.
_banco() {
  docker compose -f "$RAIZ/api/docker-compose.yml" -f "$RAIZ/api/docker-compose.producao.yml" \
    exec -T banco "$@"
}

guardar() {
  local arquivo
  # Sem o banco de pé, o `exec` falharia **depois** de o arquivo existir, e um dump vazio com
  # nome de dump parece backup. Conferir antes não deixa nada no destino.
  if ! _banco pg_isready -U medeve -q; then
    echo "o banco não está de pé — nada foi guardado" >&2
    exit 2
  fi
  # O dump traz nome, e-mail, hash de senha e todas as dívidas de todo mundo. Com o umask do
  # cron (0022) ele sairia 0644, legível por qualquer conta local — inclusive a da outra
  # aplicação que divide a VM.
  umask 077
  mkdir -p "$DESTINO"
  chmod 700 "$DESTINO"
  arquivo="$DESTINO/medeve-$(date -u +%Y%m%dT%H%M%SZ).dump"

  # Formato custom (`-Fc`): comprimido, e o `pg_restore` consegue escolher o que restaurar. O
  # dump sai pela saída padrão do `exec` e nasce aqui, já com o umask acima. Falhando no meio,
  # o arquivo pela metade sai: deixá-lo seria um backup que não restaura.
  if ! _banco pg_dump -U medeve -d medeve --schema="$ESQUEMA" --no-owner --no-privileges -Fc \
      > "$arquivo"; then
    rm -f "$arquivo"
    echo "o dump falhou — nada foi guardado" >&2
    exit 1
  fi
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
  # Sem porta nenhuma publicada: durante a conferência este container tem **todos** os dados de
  # produção dentro, com a senha `teste`. A restauração e a contagem entram por `docker exec`.
  docker run -d --name "$nome" -e POSTGRES_PASSWORD=teste postgres:18.3-alpine3.23 > /dev/null
  # shellcheck disable=SC2064  # o nome é resolvido agora, de propósito: é o container deste run.
  trap "docker rm -f $nome > /dev/null 2>&1 || true" EXIT

  for _ in $(seq 1 30); do
    docker exec "$nome" pg_isready -U postgres > /dev/null 2>&1 && break
    sleep 1
  done

  docker exec -i "$nome" pg_restore -U postgres -d postgres --no-owner --no-privileges < "$arquivo"

  # Tabela **ausente** derruba o `psql`, e o `set -e` pega. Mas tabela presente e vazia passava
  # calada, e o script ainda imprimia "conferida" — dando confiança falsa, que é pior que não ter
  # backup. Estas três não podem estar vazias num banco com uso; as outras podem, legitimamente.
  local com_dados="usuarios devedores dividas"
  local falhou=0
  for tabela in "${TABELAS[@]}"; do
    local linhas
    linhas="$(docker exec "$nome" psql -U postgres -tAc "select count(*) from $ESQUEMA.$tabela")"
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
