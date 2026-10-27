#!/usr/bin/env bash
# O deploy da API na VM, chamado por SSH pelo `.github/workflows/deploy.yml`:
#
#   implantar.sh subir    baixa $IMAGEM:$TAG, migra o banco e sobe a API
#   implantar.sh voltar   põe no ar de novo a versão de antes deste deploy
#
# Roda de dentro da pasta que o deploy acabou de copiar (`/home/deploy/medeve/.chegando`): os
# arquivos novos vêm de lá, e o `voltar` usa a mesma cópia — as duas metades são sempre da mesma
# versão.
#
# Nada na VM é posto à mão: o `.env` também chega a cada deploy, gerado do secret `ENV_PRODUCAO`
# do GitHub. A versão no ar é a imagem de etiqueta `no-ar`, que é a que o compose de produção
# sobe; o commit dela fica em `.versao`.
set -euo pipefail

RAIZ="${MEDEVE_RAIZ:-/home/deploy/medeve}"
NOVOS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
C=(docker compose -f api/docker-compose.yml -f api/docker-compose.producao.yml)

cd "$RAIZ"

# Troca o arquivo de uma vez: quem o estiver lendo (o cron do backup) segue com o antigo inteiro.
instalar() { cp "$1" "$2.novo" && mv -f "$2.novo" "$2"; }

case "${1:-}" in
  subir)
    : "${TAG:?}" "${IMAGEM:?}" "${OCI_USUARIO:?}" "${MARCA:?}"
    # O login vale só para este pull: numa pasta de credenciais descartável, que some junto com
    # o token mesmo se algo falhar. O login que outra aplicação tenha no mesmo registry não é
    # tocado.
    CREDENCIAIS="$(mktemp -d)"
    trap 'rm -rf "$CREDENCIAIS" "$NOVOS/oci-token" "$NOVOS/env-producao"' EXIT
    # Chegam com 644 (o scp precisa lê-los no runner); daqui em diante, só o `deploy` lê.
    chmod 600 "$NOVOS/oci-token" "$NOVOS/env-producao"

    DOCKER_CONFIG="$CREDENCIAIS" docker login "${IMAGEM%%/*}" -u "$OCI_USUARIO" \
      --password-stdin < "$NOVOS/oci-token"
    rm -f "$NOVOS/oci-token"
    DOCKER_CONFIG="$CREDENCIAIS" docker pull "$IMAGEM:$TAG"

    # O backup diário entra no cron do `deploy`, sem passo à mão — aqui, antes de qualquer coisa
    # no ar mudar: um problema de cron para o deploy sem desfazer uma API saudável. A linha leva
    # uma marca no fim, e só a linha marcada é trocada: as outras — as da outra aplicação que
    # divide a VM — ficam como estão. 03:30 e não 03:00, que é a hora do backup dela.
    #
    # Lido **antes** e gravado depois: no mesmo pipe, quem grava pode zerar o crontab enquanto
    # quem lê ainda não terminou. E só "não há crontab" conta como vazio — qualquer outra falha
    # da leitura (permissão, disco) faria o crontab ser regravado só com a nossa linha.
    #
    # A linha diz o destino e o PATH ela mesma: um `backup.sh` antigo, devolvido por um rollback,
    # grava no lugar certo, e um `PATH=` da outra aplicação no crontab não esconde o `docker`. O
    # `/snap/bin` é onde mora o `aws` da VM: sem ele, o dump saía e o envio ao bucket não. A
    # pasta já existe antes da primeira noite, porque o `>>` abre o log antes de o script rodar.
    mkdir -p -m 700 backups
    if ! ATUAL="$(crontab -l 2> "$CREDENCIAIS/crontab.erro")"; then
      if ! grep -q '^no crontab for' "$CREDENCIAIS/crontab.erro"; then
        echo "crontab -l falhou, nada foi mudado: $(cat "$CREDENCIAIS/crontab.erro")" >&2
        exit 1
      fi
      ATUAL=""
    fi
    {
      if [ -n "$ATUAL" ]; then printf '%s\n' "$ATUAL" | grep -v ' # medeve-backup$' || true; fi
      echo "30 3 * * * PATH=/usr/local/bin:/usr/bin:/bin:/snap/bin DESTINO=$RAIZ/backups $RAIZ/scripts/backup.sh guardar >> $RAIZ/backups/backup.log 2>&1 # medeve-backup"
    } | crontab -

    # A versão no ar **agora**, antes da primeira coisa que muda na VM: é para ela que o
    # `voltar` volta — a etiqueta, o compose que a sobe e o backup que conhece as tabelas dela. O
    # `.env` não: segredo não anda com versão de código — uma senha do banco já trocada lá dentro,
    # ou uma chave revogada, não pode voltar porque a imagem voltou.
    # A marca é desta execução do workflow, e não do commit, que um re-run repete: é ela que diz
    # ao `voltar` que a cópia é desta vez, e não a que sobrou de um deploy passado. Login e pull
    # que falham não chegam aqui, e o `voltar` não tem o que fazer.
    mkdir -p .anterior api scripts
    cp .versao .anterior/tag 2>/dev/null || : > .anterior/tag
    for arquivo in api/docker-compose.yml api/docker-compose.producao.yml scripts/backup.sh; do
      if [ -f "$arquivo" ]; then cp "$arquivo" .anterior/; fi
    done
    echo "$MARCA" > .anterior/marca

    instalar "$NOVOS/api/docker-compose.yml" api/docker-compose.yml
    instalar "$NOVOS/api/docker-compose.producao.yml" api/docker-compose.producao.yml
    instalar "$NOVOS/scripts/backup.sh" scripts/backup.sh
    # As senhas: só o `deploy` lê, e a cópia que chegou some logo.
    install -m 600 "$NOVOS/env-producao" api/.env.novo && mv -f api/.env.novo api/.env
    rm -f "$NOVOS/env-producao"

    # O banco é do Me Deve e sobe antes, para a migration ter com quem falar. Já de pé e com a
    # mesma configuração, o `up` não mexe nele; com a configuração mudada no commit, ele é
    # recriado — e o `voltar` o recria com a anterior.
    "${C[@]}" up -d --wait banco
    # A migration é um passo próprio, com a imagem nova e antes de a API subir — e não na
    # partida do container, onde travava a volta à versão anterior. Falhando, o `set -e` para
    # aqui: o alembic roda numa transação, e a API velha segue no ar, com a `no-ar` intacta.
    MEDEVE_TAG="$TAG" "${C[@]}" run --rm --no-deps -T api alembic upgrade head
    # Só a API: quem atende a 443 é o nginx da VM, fora do Docker (`api/nginx/medeve.conf`). O
    # nome da imagem não muda, só o que ele aponta — daí o `--force-recreate`. O `--wait` espera
    # o health check da imagem: sem ele, o smoke podia chegar antes do uvicorn e reprovar uma
    # versão boa.
    docker tag "$IMAGEM:$TAG" "$IMAGEM:no-ar"
    "${C[@]}" up -d --wait --no-deps --force-recreate api
    echo "$TAG" > .versao

    # Ficam a nova e a anterior, que é a do `voltar`; as outras só ocupam disco. Uma que não sai
    # (presa a algum container parado) não é motivo para reprovar o deploy.
    ANTERIOR="$(cat .anterior/tag)"
    for velha in $(docker images "$IMAGEM" --format '{{.Tag}}'); do
      case "$velha" in
        "$TAG" | "$ANTERIOR" | no-ar) ;;
        *) docker rmi "$IMAGEM:$velha" || true ;;
      esac
    done
    ;;

  voltar)
    : "${IMAGEM:?}" "${MARCA:?}"
    # Sem a marca desta execução, o `subir` não chegou a mexer na VM — e a `.anterior` que está
    # lá é de um deploy passado, uma versão para trás demais.
    if [ "$(cat .anterior/marca 2>/dev/null)" != "$MARCA" ]; then
      echo "a VM não chegou a ser mexida neste deploy: nada a voltar"
      exit 0
    fi
    ANTERIOR="$(cat .anterior/tag)"
    if [ -z "$ANTERIOR" ]; then
      echo "primeiro deploy: não há versão anterior para onde voltar" >&2
      exit 1
    fi
    # Sem login no registry, a anterior tem de estar no disco. Sem ela, o erro seria um de
    # autenticação que não diz isso.
    docker image inspect "$IMAGEM:$ANTERIOR" > /dev/null || {
      echo "a imagem $ANTERIOR não está mais na VM (alguém rodou prune?)" >&2
      exit 1
    }
    # Só a imagem volta; o schema fica. Toda migration é aditiva (gate em
    # `test_implantacao.py`), então a versão anterior roda sobre o schema novo. O `downgrade`
    # automático fazia o contrário do que um rollback promete: um smoke que falhasse por um
    # soluço de rede apagava colunas e tabelas com o que as pessoas escreveram nelas entre a
    # subida e a volta.
    instalar .anterior/docker-compose.yml api/docker-compose.yml
    instalar .anterior/docker-compose.producao.yml api/docker-compose.producao.yml
    instalar .anterior/backup.sh scripts/backup.sh
    # O banco também: se o commit novo mudou a configuração dele (a versão do Postgres, por
    # exemplo) e é isso que falhou, a API anterior subiria sem banco.
    "${C[@]}" up -d --wait banco
    docker tag "$IMAGEM:$ANTERIOR" "$IMAGEM:no-ar"
    "${C[@]}" up -d --wait --no-deps --force-recreate api
    echo "$ANTERIOR" > .versao
    ;;

  *)
    echo "uso: $0 subir | voltar" >&2
    exit 2
    ;;
esac
