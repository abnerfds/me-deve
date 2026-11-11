"""O que a VM recebe, e não só o que `criar_app()` faz por padrão (U06).

O padrão da aplicação já era fechado, e havia teste disso. O compose passava por cima com
`${MEDEVE_DOCS:-1}`: variável **não** definida é exatamente o caso da VM, e era o caso em que o
`:-1` entrava — `/docs`, `/redoc` e `/openapi.json` abertos em produção, com o comentário do
próprio arquivo afirmando o contrário. Configuração de segurança tem que falhar fechada no
arquivo que o deploy usa, não só no código.
"""

from __future__ import annotations

import ast
import ipaddress
import json
import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

import pytest
import yaml

RAIZ = Path(__file__).resolve().parents[3]
COMPOSE = RAIZ / "api" / "docker-compose.yml"
SMOKE = RAIZ / "scripts" / "smoke.sh"


def test_o_compose_nao_liga_a_documentacao_por_padrao() -> None:
    linha = re.search(r"^\s*MEDEVE_DOCS:\s*(.+)$", COMPOSE.read_text(), re.MULTILINE)
    assert linha is not None, "o compose deixou de passar MEDEVE_DOCS"
    # `${MEDEVE_DOCS:-1}` liga; `${MEDEVE_DOCS:-}` e `${MEDEVE_DOCS}` deixam a decisão no `.env`.
    assert linha.group(1).strip() in ("${MEDEVE_DOCS:-}", "${MEDEVE_DOCS}"), (
        f"o compose liga a documentação quando a variável não existe: {linha.group(1)}"
    )


@pytest.mark.skipif(shutil.which("docker") is None, reason="sem docker nesta máquina")
def test_o_compose_renderizado_entrega_a_documentacao_fechada() -> None:
    """A prova pelo próprio `docker compose config`, que é quem interpreta o `${...:-}`."""
    ambiente = {k: v for k, v in os.environ.items() if k != "MEDEVE_DOCS"}
    saida = subprocess.run(
        ["docker", "compose", "--env-file", "/dev/null", "config"],
        cwd=COMPOSE.parent,
        env=ambiente,
        capture_output=True,
        text=True,
    )
    if saida.returncode != 0:
        pytest.skip(f"docker compose indisponível: {saida.stderr.strip()[:120]}")

    valor = re.search(r"^\s*MEDEVE_DOCS:\s*(.*)$", saida.stdout, re.MULTILINE)
    assert valor is not None
    assert valor.group(1).strip().strip('"') != "1"


def test_o_smoke_do_deploy_nao_exige_a_documentacao_publicada() -> None:
    """Os dois lados da mesma moeda: o smoke exigia `/openapi.json` aberto.

    Enquanto exigia, fechar a documentação reprovava todo deploy e o rollback voltava a versão
    que a publicava. Aqui o gate guarda o inverso — o smoke confere que ela está **fechada**.
    """
    texto = SMOKE.read_text()
    assert "/openapi.json" in texto, "o smoke deixou de olhar a documentação"
    assert "a documentação está aberta" in texto
    # A tolerância existe para desenvolvimento, onde o `.env` liga a documentação de propósito —
    # e é explícita: sem a variável, o smoke cobra o comportamento de produção.
    assert "SMOKE_DOCS_ABERTA:-" in texto


def test_toda_configuracao_chega_ao_container() -> None:
    """O `environment:` do compose lista as variáveis uma a uma — e esquecer uma é silencioso.

    Foi o que aconteceu com `PROXIES_CONFIAVEIS`: o campo existia em `Configuracoes`, o código
    que o lê existia e tinha teste, e a variável simplesmente não chegava ao container. O
    `Dockerfile` não copia o `.env`, então o valor ficava vazio para sempre e `X-Forwarded-For`
    era ignorado na VM — com terminador TLS na frente, o balde de RN-165 vira um só para o mundo
    inteiro e dez senhas erradas de qualquer pessoa trancam o login do app.

    Nenhum teste de comportamento pega isso, porque em teste a configuração é injetada. Só olhar
    o arquivo que o deploy usa pega — a mesma lição de `MEDEVE_DOCS`.
    """
    from app.configuracoes import Configuracoes

    bloco = COMPOSE.read_text().split("\n  api:\n", 1)[1]
    # Chave **e** valor: conferir só a chave deixava passar
    # `PROXIES_CONFIAVEIS: ${PROXY_CONFIAVEL:-}`, que renderiza vazio para sempre — o mesmo
    # efeito de não estar lá.
    # O nome tem que casar **inteiro**: `f"${{{chave}" in valor` era comparação de prefixo, e
    # `PROXIES_CONFIAVEIS: ${PROXIES_CONFIAVEIS_ANTIGO:-}` passava — renderizando vazio para
    # sempre, o mesmo efeito de não estar lá.
    entregues = set()
    for chave, valor in re.findall(r"^\s{6}([A-Z][A-Z0-9_]*):\s*(.+)$", bloco, re.MULTILINE):
        proprio = re.fullmatch(r"\$\{" + re.escape(chave) + r"(:[-?][^}]*)?\}", valor.strip())
        if proprio or not valor.strip().startswith("$"):
            entregues.add(chave)

    # Os campos que **precisam** vir do ambiente: os que nascem vazios, os opcionais e os
    # obrigatórios. Ficam de fora só os que têm padrão de produto no código — dias de carência,
    # comandos grátis por dia —, que não mudam por máquina. O critério anterior olhava apenas
    # `default == ""`, e um segredo obrigatório (o estilo que `configuracoes.py` prescreve, por
    # não haver padrão utilizável) passava sem chegar ao container.
    do_ambiente = {
        nome.upper()
        for nome, campo in Configuracoes.model_fields.items()
        if campo.is_required() or campo.default in ("", None)
    }
    faltando = do_ambiente - entregues
    assert not faltando, f"o compose não passa estas configurações ao container: {sorted(faltando)}"


PRODUCAO = RAIZ / "api" / "docker-compose.producao.yml"
NGINX = RAIZ / "api" / "nginx" / "medeve.conf"
DEPLOY = RAIZ / ".github" / "workflows" / "deploy.yml"
IMPLANTAR = RAIZ / "scripts" / "implantar.sh"
#: O que o app chama, e o das páginas da loja.
DOMINIO_DA_API = "api.medeve.atoslogos.com"
DOMINIO_DAS_PAGINAS = "medeve.atoslogos.com"


#: O mínimo para o compose de produção renderizar: todas as obrigatórias, com valores falsos.
_OBRIGATORIAS_DE_PRODUCAO = {
    "BANCO_SENHA": "senha0de0teste",
    "JWT_SEGREDO": "x" * 32,
    "RESEND_API_KEY": "re_teste",
    "PLAY_CONTA_DE_SERVICO": "{}",
}
#: Tudo o que os dois compose interpolam: nada disso pode vir do ambiente de quem roda o teste.
_VARIAVEIS_DO_COMPOSE = {
    *_OBRIGATORIAS_DE_PRODUCAO,
    *re.findall(r"\$\{([A-Z_][A-Z0-9_]*)", COMPOSE.read_text() + PRODUCAO.read_text()),
}
_ENV_DE_PRODUCAO = "".join(f"{nome}={valor}\n" for nome, valor in _OBRIGATORIAS_DE_PRODUCAO.items())


def _renderizar(env: Path, *arquivos: Path) -> subprocess.CompletedProcess[str]:
    comando = ["docker", "compose", "--env-file", str(env)]
    for arquivo in arquivos:
        comando += ["-f", str(arquivo)]
    # Só o `.env` do teste conta: o Compose interpola o ambiente do processo **antes** do
    # arquivo, e o CI define `JWT_SEGREDO` no job — "falta no `.env`" virava "achei no ambiente",
    # e a produção subia no teste que prova que ela não sobe.
    ambiente = {k: v for k, v in os.environ.items() if k not in _VARIAVEIS_DO_COMPOSE}
    return subprocess.run(
        [*comando, "config", "--format", "json"],
        cwd=COMPOSE.parent,
        capture_output=True,
        text=True,
        env=ambiente,
    )


@pytest.mark.parametrize("faltando", sorted(_OBRIGATORIAS_DE_PRODUCAO))
def test_sem_uma_chave_obrigatoria_a_producao_recusa_subir(tmp_path: Path, faltando: str) -> None:
    """Cada uma falta sozinha, e o erro diz qual: a produção não sobe calada sem ela.

    Sem a do Resend o "esqueci minha senha" respondia 202 e o e-mail não saía; sem a do Play
    ninguém virava Pro; sem a do banco, ele subiria com a senha `medeve` do arquivo base.
    """
    if shutil.which("docker") is None:
        pytest.skip("sem docker nesta máquina")
    env = tmp_path / ".env"
    env.write_text(
        "".join(f"{n}={v}\n" for n, v in _OBRIGATORIAS_DE_PRODUCAO.items() if n != faltando)
    )
    saida = _renderizar(env, COMPOSE, PRODUCAO)
    assert saida.returncode != 0
    assert faltando in saida.stderr


def test_a_conta_do_play_no_env_chega_inteira_ao_container(tmp_path: Path) -> None:
    """O JSON da conta de serviço vai numa linha só, entre aspas simples, e chega intacto.

    Com espaço, `/`, `+` e `\\n` dentro da chave privada, qualquer interpretação a mais do
    arquivo — aspas tiradas, barra comida — vira "credencial inválida" só na hora da compra.
    """
    if shutil.which("docker") is None:
        pytest.skip("sem docker nesta máquina")
    conta = {
        "type": "service_account",
        "client_email": "medeve@exemplo.iam.gserviceaccount.com",
        "private_key": "-----BEGIN PRIVATE KEY-----\nMIIEvABC+/=\n-----END PRIVATE KEY-----\n",
    }
    linha = f"PLAY_CONTA_DE_SERVICO='{json.dumps(conta)}'"
    outras = {k: v for k, v in _OBRIGATORIAS_DE_PRODUCAO.items() if k != "PLAY_CONTA_DE_SERVICO"}
    env = tmp_path / ".env"
    env.write_text("".join(f"{n}={v}\n" for n, v in outras.items()) + linha + "\n")

    saida = _renderizar(env, COMPOSE, PRODUCAO)
    assert saida.returncode == 0, saida.stderr
    ambiente = json.loads(saida.stdout)["services"]["api"]["environment"]
    assert json.loads(ambiente["PLAY_CONTA_DE_SERVICO"]) == conta


@pytest.fixture(scope="module")
def producao_renderizado(tmp_path_factory: pytest.TempPathFactory) -> dict[str, Any]:
    """O compose de produção como o Docker o entende, e não como os dois arquivos se leem.

    A conferência é sobre o resultado por um motivo concreto: listas **somam** ao mesclar
    arquivos. Um `!override` perdido no `ports` devolveria o `0.0.0.0:8000` do arquivo base
    junto do outro, e uma porta fechada em cima de uma aberta não fecha nada — o que é
    invisível lendo os dois arquivos separados.
    """
    if shutil.which("docker") is None:
        pytest.skip("sem docker nesta máquina")
    env = tmp_path_factory.mktemp("env") / ".env"
    env.write_text(_ENV_DE_PRODUCAO)
    saida = _renderizar(env, COMPOSE, PRODUCAO)
    assert saida.returncode == 0, saida.stderr
    return json.loads(saida.stdout)  # type: ignore[no-any-return]


def test_a_producao_exige_a_chave_do_teo_sem_fixar_o_provedor(
    producao_renderizado: dict[str, Any],
) -> None:
    """Quem exige a chave é a API (`teo_exigir_chave`), pela escolha de `TEO_PROVEDOR`.

    O compose exigia a do Gemini fixa: quem usa o Claude tinha de manter uma chave inútil.
    """
    ambiente = producao_renderizado["services"]["api"]["environment"]
    assert ambiente["TEO_EXIGIR_CHAVE"] == "1"


def test_a_producao_confia_no_nginx_sem_ninguem_lembrar(
    producao_renderizado: dict[str, Any],
) -> None:
    """RN-165 — o proxy confiável é o gateway da rede fixa, mesmo sem a variável no `.env`.

    O nginx da VM fala com `127.0.0.1:8000`, e a conexão chega à API vinda do gateway da rede
    do compose. Com a faixa errada, a API não confiaria no `X-Forwarded-For` e o limite de
    tentativas viraria um balde só para o mundo inteiro.
    """
    faixa = producao_renderizado["networks"]["frente"]["ipam"]["config"][0]["subnet"]
    assert faixa == "10.77.0.0/24"
    gateway = str(next(ipaddress.ip_network(faixa).hosts()))
    confiavel = producao_renderizado["services"]["api"]["environment"]["PROXIES_CONFIAVEIS"]
    assert confiavel == gateway

    # E é o endereço que o operador lê. A faixa inteira não: ela inclui os containers.
    for arquivo in (RAIZ / "docs" / "credenciais.md", RAIZ / "api" / ".env.exemplo"):
        assert gateway in arquivo.read_text(), f"{arquivo.name} não diz o endereço"


def test_em_producao_a_api_nao_escuta_na_rede(producao_renderizado: dict[str, Any]) -> None:
    """A porta 8000 em texto puro fica presa a `127.0.0.1`; quem entra é o nginx da VM."""
    portas = producao_renderizado["services"]["api"]["ports"]
    assert [p.get("host_ip") for p in portas] == ["127.0.0.1"], (
        f"a API de produção escuta em {portas}"
    )


def test_em_producao_o_banco_nao_escuta_em_porta_nenhuma(
    producao_renderizado: dict[str, Any],
) -> None:
    """Numa VM com endereço público, um Postgres publicado é um banco aberto ao mundo.

    A API fala com ele pela rede do compose, e o backup por `docker compose exec`: nenhum dos
    dois precisa de porta. O `127.0.0.1:55432` do arquivo base é para desenvolver.
    """
    assert producao_renderizado["services"]["banco"].get("ports", []) == []


def test_o_banco_de_producao_usa_a_senha_do_env_da_vm(tmp_path: Path) -> None:
    """A senha do `.env` vai para o Postgres **e** para a URL da API — a mesma, nos dois.

    O Compose só usa o arquivo de ambiente para **interpolar**: um valor literal ganha dele,
    sempre. Com o literal do arquivo base valendo também na VM, o banco de produção subiria com
    a senha `medeve`, escrita no repositório.
    """
    if shutil.which("docker") is None:
        pytest.skip("sem docker nesta máquina")
    env = tmp_path / ".env"
    env.write_text(_ENV_DE_PRODUCAO.replace("senha0de0teste", "a1b2c3"))
    saida = _renderizar(env, COMPOSE, PRODUCAO)
    assert saida.returncode == 0, saida.stderr
    servicos = json.loads(saida.stdout)["services"]
    assert servicos["banco"]["environment"]["POSTGRES_PASSWORD"] == "a1b2c3"
    assert (
        servicos["api"]["environment"]["BANCO_URL"]
        == "postgresql+asyncpg://medeve:a1b2c3@banco:5432/medeve"
    )

    # E o arquivo base, sozinho, ignora o `.env` — é o que faz o `up` de desenvolvimento
    # funcionar com o banco descartável.
    so_base = _renderizar(env, COMPOSE)
    assert so_base.returncode == 0, so_base.stderr
    ambiente = json.loads(so_base.stdout)["services"]["api"]["environment"]
    assert ambiente["BANCO_URL"] == "postgresql+asyncpg://medeve:medeve@banco:5432/medeve"


def test_nem_em_desenvolvimento_o_banco_escuta_na_rede() -> None:
    """A senha do banco de desenvolver é `medeve`, e ele não precisa sair da máquina."""
    banco = yaml.safe_load(COMPOSE.read_text())["services"]["banco"]
    for porta in banco["ports"]:
        assert porta.startswith("127.0.0.1:"), f"o banco escuta em {porta}"


def test_producao_volta_sozinha_depois_de_um_reinicio(
    producao_renderizado: dict[str, Any],
) -> None:
    """Uma VM que reinicia de madrugada não pode depender de alguém perceber."""
    servicos = producao_renderizado["services"]
    assert servicos["api"]["restart"] == "unless-stopped"
    assert servicos["banco"]["restart"] == "unless-stopped"


def test_o_log_tem_teto(producao_renderizado: dict[str, Any]) -> None:
    """Uma linha JSON por requisição enche disco; sem teto, o log derruba a VM."""
    for nome in ("api", "banco"):
        opcoes = producao_renderizado["services"][nome]["logging"]["options"]
        assert opcoes["max-size"], f"{nome} sem teto de log"
        assert opcoes["max-file"], f"{nome} sem rotação de log"


def test_a_producao_nao_anuncia_o_servidor(producao_renderizado: dict[str, Any]) -> None:
    """Sem `--no-server-header`, toda resposta diz `server: uvicorn`."""
    assert "--no-server-header" in producao_renderizado["services"]["api"]["command"]


def test_o_nginx_manda_o_pedido_para_a_api() -> None:
    """O domínio do Me Deve chega à porta que a API publica, com o IP de quem chamou.

    As páginas de termos, privacidade, suporte e exclusão de conta são HTML servido pela própria
    API e abrem em navegador de verdade — o Play exige que existam e sejam acessíveis.
    """
    nginx = NGINX.read_text()
    assert re.search(
        rf"server_name\s+{re.escape(DOMINIO_DA_API)}\s+{re.escape(DOMINIO_DAS_PAGINAS)};", nginx
    )
    assert "proxy_pass http://127.0.0.1:8000;" in nginx
    # O `X-Forwarded-For` **substituído**, e não acrescentado ao que o cliente mandou
    # (`$proxy_add_x_forwarded_for`): repassado, o valor inventado chegaria à API ao lado do
    # verdadeiro, e o limite de tentativas leria a lista inteira.
    assert "proxy_set_header X-Forwarded-For $remote_addr;" in nginx
    assert "proxy_add_x_forwarded_for" not in nginx
    # O teto do corpo: sem ele, quem chama escolhe quanta memória a API gasta com um pedido.
    assert "client_max_body_size 256k;" in nginx


@pytest.mark.skipif(
    shutil.which("docker") is None or shutil.which("openssl") is None,
    reason="sem docker ou openssl nesta máquina",
)
def test_o_nginx_aceita_a_propria_configuracao(tmp_path: Path) -> None:
    """Escrito à mão, e o erro só apareceria na VM — com o `reload` recusado.

    Quem valida é o próprio nginx, na versão da VM (o pacote do Ubuntu, 1.24), com um certificado
    de mentira no caminho que o certbot usa: o `nginx -t` abre os arquivos do certificado.
    """
    subprocess.run(
        [
            "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
            "-subj", f"/CN={DOMINIO_DA_API}",
            "-keyout", str(tmp_path / "privkey.pem"), "-out", str(tmp_path / "fullchain.pem"),
        ],
        check=True,
        capture_output=True,
    )  # fmt: skip
    saida = subprocess.run(
        [
            "docker",
            "run",
            "--rm",
            "-v",
            f"{NGINX}:/etc/nginx/conf.d/medeve.conf:ro",
            "-v",
            f"{tmp_path}:/etc/letsencrypt/live/medeve:ro",
            "nginx:1.24-alpine",
            "nginx",
            "-t",
        ],
        capture_output=True,
        text=True,
    )
    assert saida.returncode == 0, saida.stderr


def test_o_arquivo_do_nginx_e_o_que_vale_na_vm() -> None:
    """O repositório tem o arquivo inteiro, e o certbot só emite — nunca o reescreve.

    Com `certbot --nginx`, o HTTPS era escrito no arquivo da VM: a cópia de lá deixava de bater
    com esta, e copiar esta de novo (para mudar um limite, um domínio) apagava o HTTPS.
    """
    nginx = NGINX.read_text()
    assert "managed by Certbot" not in nginx
    assert "ssl_certificate /etc/letsencrypt/live/medeve/fullchain.pem;" in nginx
    assert "ssl_certificate_key /etc/letsencrypt/live/medeve/privkey.pem;" in nginx
    # O redirecionamento mora numa `location`: um `return` solto no bloco da porta 80 rodaria
    # antes da `location` do desafio que o certbot põe na renovação, e a renovação falharia.
    porta_80 = nginx.split("listen 443", 1)[0]
    assert re.search(r"location / \{\s*return 301 https://\$host\$request_uri;\s*\}", porta_80)
    assert not re.search(r"^    return ", porta_80, re.MULTILINE)
    # O roteiro: emitir sem tocar no arquivo, com o nome fixo, e recarregar a cada renovação.
    roteiro = (RAIZ / "docs" / "lancamento.md").read_text()
    assert "certbot certonly --nginx --cert-name medeve" in roteiro
    assert '--deploy-hook "systemctl reload nginx"' in roteiro
    assert "certbot --nginx -d" not in roteiro


def test_o_endereco_do_app_e_o_do_nginx() -> None:
    """O app de produção chama o domínio que o nginx atende — e nenhum outro.

    O endereço fica gravado no APK: errado aqui, toda instalação fala com lugar nenhum.
    """
    build = (RAIZ / "scripts" / "build_app.sh").read_text()
    assert f'API="${{MEDEVE_API:-https://{DOMINIO_DA_API}}}"' in build
    provedores = (RAIZ / "app" / "lib" / "estado" / "provedores.dart").read_text()
    assert f"defaultValue: 'https://{DOMINIO_DA_API}'" in provedores
    # As páginas abrem no navegador, pelo nome delas — que o mesmo nginx atende.
    links = (RAIZ / "app" / "lib" / "dados" / "links.dart").read_text()
    assert links.count(f"https://{DOMINIO_DAS_PAGINAS}/") == 4


def test_o_deploy_usa_o_compose_de_producao() -> None:
    """Escrever o arquivo e não usá-lo é a correção inerte de sempre.

    Todo comando de `docker compose` do deploy — subir, rodar o alembic e voltar atrás — precisa
    trazer o overlay: um deles sem ele reabriria a porta no meio de um rollback.
    """
    texto = IMPLANTAR.read_text()
    comandos = re.findall(r"docker compose -f api/docker-compose\.yml(.*)", texto)
    assert comandos, "o deploy deixou de usar o compose"
    for resto in comandos:
        assert "docker-compose.producao.yml" in resto, f"comando sem o overlay: {resto!r}"


def test_a_vm_sobe_a_imagem_que_o_deploy_publicou(
    producao_renderizado: dict[str, Any], tmp_path: Path
) -> None:
    """O endereço mora em dois arquivos, e divergir é silencioso até o dia do deploy.

    O workflow publica num endereço e o compose baixa de outro: o `pull` falha e nada sobe — ou,
    pior, o compose acha uma imagem velha com o mesmo nome. E sem o `build` do arquivo base
    zerado, uma imagem ausente faria a VM tentar construir sem ter o código.
    """
    deploy = yaml.safe_load(DEPLOY.read_text())
    api = producao_renderizado["services"]["api"]
    # Sem variável nenhuma — um comando à mão, o backup — é a que está no ar.
    assert api["image"] == f"{deploy['env']['IMAGEM']}:no-ar"
    assert "build" not in api
    # E a migration do deploy, que passa a etiqueta nova, roda com a imagem nova — e não com a do
    # ar, cujo head já está aplicado: o alembic não faria nada e a API nova subiria sem schema.
    env = tmp_path / ".env"
    env.write_text(_ENV_DE_PRODUCAO + "MEDEVE_TAG=abc123\n")
    saida = _renderizar(env, COMPOSE, PRODUCAO)
    assert saida.returncode == 0, saida.stderr
    imagem = json.loads(saida.stdout)["services"]["api"]["image"]
    assert imagem == f"{deploy['env']['IMAGEM']}:abc123"

    # E o que o build publica é esse endereço, com a etiqueta do commit, para a máquina da VM.
    publicar = next(
        passo["with"]
        for passo in deploy["jobs"]["imagem"]["steps"]
        if passo.get("uses", "").startswith("docker/build-push-action")
    )
    assert publicar["tags"] == "${{ env.IMAGEM }}:${{ github.sha }}"
    assert publicar["platforms"] == "linux/arm64"


# ---------------------------------------------------------------------------
# O `implantar.sh` rodado de verdade, com um `docker` de mentira que anota cada chamada e a
# etiqueta com que o compose a recebeu. O que se confere é o efeito — que imagem subiu, o que
# ficou em `.versao`, o que o rollback pôs de volta —, e não a ordem das linhas do script.
# ---------------------------------------------------------------------------

_IMAGEM = "registro.exemplo/ns/medeve-api"


def _vm(tmp_path: Path, versao: str | None = None) -> Path:
    """A `/home/deploy/medeve` da VM: vazia no primeiro deploy, ou com uma versão no ar."""
    vm = tmp_path / "vm"
    (vm / "api").mkdir(parents=True)
    if versao:
        (vm / ".versao").write_text(f"{versao}\n")
        (vm / "api" / ".env").write_text(f"env de {versao}\n")
        for nome in ("docker-compose.yml", "docker-compose.producao.yml"):
            (vm / "api" / nome).write_text(f"compose de {versao}")
        (vm / "scripts").mkdir()
        (vm / "scripts" / "backup.sh").write_text(f"backup de {versao}")
    return vm


def _implantar(
    tmp_path: Path, comando: str, *, marca: str = "7-1", tag: str = "nova", **falso: str
) -> tuple[subprocess.CompletedProcess[str], list[str]]:
    """Copia o que o deploy leva para `.chegando` e roda o script de lá, como na VM."""
    chegando = tmp_path / "chegando"
    if not chegando.exists():
        for origem in (COMPOSE, PRODUCAO, BACKUP, IMPLANTAR):
            destino = chegando / origem.relative_to(RAIZ)
            destino.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(origem, destino)
        (chegando / "oci-token").write_text("token-secreto")
        (chegando / "env-producao").write_text("env de nova\n")
    falsos = tmp_path / "bin"
    falsos.mkdir(exist_ok=True)
    (falsos / "docker").write_text(
        '#!/bin/sh\nprintf "%s|%s|%s\\n" "${MEDEVE_TAG:-}" "${DOCKER_CONFIG:+temp}" "$*"'
        ' >> "$REGISTRO"\n'
        # Com que compose cada comando rodou: o rollback tem de subir o banco com o anterior.
        'case "$*" in compose*) printf "%s|%s|%s\\n" "$*"'
        ' "$(head -n1 api/docker-compose.producao.yml)" "$(cat api/.env)"'
        ' >> "$REGISTRO.compose" ;; esac\n'
        'case "$*" in\n'
        # O token chega aberto (644) e tem de estar fechado antes do login.
        '  login*) cat > /dev/null; [ "$FALHA" != "login" ]'
        ' && [ "$(stat -c %a "$CHEGANDO/oci-token")" = 600 ] ;;\n'
        '  pull*) [ "$FALHA" != "pull" ] ;;\n'
        '  *alembic*) [ "$FALHA" != "migration" ] ;;\n'
        '  "images "*) printf "%s\\n" $IMAGENS ;;\n'
        '  "image inspect"*) [ "$FALHA" != "sem-anterior" ] ;;\n'
        "esac\n"
    )
    (falsos / "docker").chmod(0o755)
    # O crontab do `deploy`, num arquivo: `-l` lista (sem arquivo, falha como o de verdade), `-`
    # grava o que chega.
    (falsos / "crontab").write_text(
        '#!/bin/sh\ncase "$1" in\n'
        '  -l) [ -z "$CRONTAB_QUEBRADO" ] || { echo "fopen: Permission denied" >&2; exit 1; }\n'
        '      cat "$CRONTAB" 2>/dev/null || { echo "no crontab for deploy" >&2; exit 1; } ;;\n'
        '  -) cat > "$CRONTAB" ;;\n'
        "esac\n"
    )
    (falsos / "crontab").chmod(0o755)
    registro = tmp_path / "registro.txt"
    registro.write_text("")
    saida = subprocess.run(
        ["bash", str(chegando / "scripts" / "implantar.sh"), comando],
        capture_output=True,
        text=True,
        env={
            "PATH": f"{falsos}:{os.environ['PATH']}",
            "HOME": str(tmp_path),
            "MEDEVE_RAIZ": str(tmp_path / "vm"),
            "REGISTRO": str(registro),
            "CHEGANDO": str(chegando),
            "CRONTAB": str(tmp_path / "crontab.txt"),
            "CRONTAB_QUEBRADO": falso.get("crontab_quebrado", ""),
            "TAG": tag,
            "IMAGEM": _IMAGEM,
            "OCI_USUARIO": "ns/alguem",
            "MARCA": marca,
            "FALHA": falso.get("falha", ""),
            "IMAGENS": falso.get("imagens", ""),
        },
    )
    return saida, registro.read_text().splitlines()


def _chamadas(registro: list[str], trecho: str) -> list[str]:
    return [linha for linha in registro if trecho in linha]


def test_o_primeiro_deploy_sobe_a_imagem_nova(tmp_path: Path) -> None:
    vm = _vm(tmp_path)
    saida, registro = _implantar(tmp_path, "subir")
    assert saida.returncode == 0, saida.stderr

    # O pull com o login descartável, e o token apagado — nem na VM, nem em linha de comando.
    assert _chamadas(registro, f"pull {_IMAGEM}:nova") == [f"|temp|pull {_IMAGEM}:nova"]
    assert not (tmp_path / "chegando" / "oci-token").exists()
    assert not _chamadas(registro, "token-secreto")
    # A migration com a imagem nova, antes de a API subir; a API sobe pela etiqueta do ar.
    migration = registro.index(_chamadas(registro, "alembic upgrade head")[0])
    assert registro[migration].startswith("nova|")
    troca = registro.index(f"||tag {_IMAGEM}:nova {_IMAGEM}:no-ar")
    subida = registro.index(_chamadas(registro, "up -d --wait --no-deps --force-recreate api")[0])
    assert registro.index(_chamadas(registro, "up -d --wait banco")[0]) < migration < troca
    assert troca < subida and registro[subida].startswith("|")
    assert (vm / ".versao").read_text().strip() == "nova"
    # Os arquivos que a VM usa chegaram — inclusive o `.env`, que ninguém pôs lá à mão: só o
    # `deploy` o lê, a cópia que chegou some, e ele já estava no lugar quando o banco subiu.
    assert (vm / "api" / "docker-compose.producao.yml").read_text() == PRODUCAO.read_text()
    assert (vm / "scripts" / "backup.sh").read_text() == BACKUP.read_text()
    assert (vm / "api" / ".env").read_text() == "env de nova\n"
    assert oct((vm / "api" / ".env").stat().st_mode)[-3:] == "600"
    assert not (tmp_path / "chegando" / "env-producao").exists()
    composes = (tmp_path / "registro.txt.compose").read_text().splitlines()
    assert next(c for c in composes if "up -d --wait banco" in c).endswith("|env de nova")


@pytest.mark.parametrize("falha", ["login", "pull"])
def test_login_ou_pull_que_falha_nao_mexe_em_nada(tmp_path: Path, falha: str) -> None:
    """Nada no ar mudou — e a `.anterior` que está lá é do deploy passado, não deste."""
    vm = _vm(tmp_path, versao="velha")
    saida, registro = _implantar(tmp_path, "subir", falha=falha)
    assert saida.returncode != 0
    assert not (tmp_path / "chegando" / "oci-token").exists()
    assert not (tmp_path / "chegando" / "env-producao").exists()
    assert not _chamadas(registro, "compose")
    assert (vm / ".versao").read_text().strip() == "velha"
    assert (vm / "api" / ".env").read_text() == "env de velha\n"

    # Nada mudou na VM: o rollback desta execução não reinicia a API à toa.
    saida, registro = _implantar(tmp_path, "voltar")
    assert saida.returncode == 0, saida.stderr
    assert registro == []


#: O crontab do `deploy` como está na VM (2026-10-27): comentários, linhas em branco e a linha do
#: backup do Atos. É ele que o deploy do Me Deve reescreve.
_CRONTAB_DA_VM = """\
# Edit this file to introduce tasks to be run by cron.
#\x20
# m h  dom mon dow   command
#
# ──────────────────────────────────────────────────────────
# CRON JOBS - ATOS LOGOS PROD
# ──────────────────────────────────────────────────────────
# Backup diário do Banco de Dados às 03:00
0 3 * * * /home/deploy/backup_db.sh >> /home/deploy/backup_atos_logos.log 2>&1

# (Exemplo) Próximo job aqui:
# 0 4 * * * /home/deploy/outro_script.sh >> /home/deploy/outro_script.log 2>&1
"""


def test_o_backup_entra_no_cron_sem_tocar_no_da_outra_aplicacao(tmp_path: Path) -> None:
    """O crontab do `deploy` é dividido com o Atos: só a linha marcada do Me Deve é trocada."""
    vm = _vm(tmp_path, versao="velha")
    (tmp_path / "crontab.txt").write_text(_CRONTAB_DA_VM)

    for _ in range(2):  # dois deploys, cada um com a sua cópia: a linha não se repete
        shutil.rmtree(tmp_path / "chegando", ignore_errors=True)
        assert _implantar(tmp_path, "subir")[0].returncode == 0
    crontab = (tmp_path / "crontab.txt").read_text()
    # O do Atos, byte a byte — comentários e linhas em branco inclusive —, e a nossa no fim.
    assert crontab.startswith(_CRONTAB_DA_VM)
    linhas = crontab.splitlines()
    nossas = [linha for linha in linhas if linha.endswith(" # medeve-backup")]
    # Destino e PATH na própria linha: um `backup.sh` antigo (rollback) grava no lugar certo, e
    # um `PATH=` da outra aplicação no crontab não esconde o `docker`.
    assert nossas == [
        f"30 3 * * * PATH=/usr/local/bin:/usr/bin:/bin:/snap/bin DESTINO={vm}/backups"
        f" {vm}/scripts/backup.sh guardar >> {vm}/backups/backup.log 2>&1 # medeve-backup"
    ]
    assert len(linhas) == len(_CRONTAB_DA_VM.splitlines()) + 1
    # O `>>` do cron abre o log antes de o script rodar: a pasta tem de existir, e fechada.
    assert oct((vm / "backups").stat().st_mode)[-3:] == "700"


def test_crontab_ilegivel_para_o_deploy_sem_apagar_o_da_outra_aplicacao(tmp_path: Path) -> None:
    """Uma leitura que falha não é crontab vazio: regravar apagaria a linha do Atos em silêncio.

    E falha antes de qualquer coisa no ar mudar: nem compose, nem marca para o rollback.
    """
    vm = _vm(tmp_path, versao="velha")
    do_atos = "0 3 * * * /home/deploy/backup_db.sh"
    (tmp_path / "crontab.txt").write_text(f"{do_atos}\n")
    saida, registro = _implantar(tmp_path, "subir", crontab_quebrado="1")
    assert saida.returncode != 0
    assert "Permission denied" in saida.stderr
    assert (tmp_path / "crontab.txt").read_text() == f"{do_atos}\n"
    assert not _chamadas(registro, "compose")
    assert not (vm / ".anterior" / "marca").exists()


def test_o_backup_sem_destino_grava_na_pasta_do_me_deve(tmp_path: Path) -> None:
    """O padrão é a pasta ao lado do script, que o deploy cria — e não `/var/backups` (sudo)."""
    raiz = tmp_path / "medeve"
    (raiz / "scripts").mkdir(parents=True)
    shutil.copy2(BACKUP, raiz / "scripts" / "backup.sh")
    falsos = tmp_path / "bin"
    falsos.mkdir()
    (falsos / "docker").write_text('#!/bin/sh\ncase "$*" in *pg_dump*) printf dump ;; esac\n')
    (falsos / "docker").chmod(0o755)
    saida = subprocess.run(
        ["bash", str(raiz / "scripts" / "backup.sh"), "guardar"],
        capture_output=True,
        text=True,
        env={"PATH": f"{falsos}:{os.environ['PATH']}", "HOME": str(tmp_path)},
    )
    assert saida.returncode == 0, saida.stderr
    assert len(list((raiz / "backups").glob("medeve-*.dump"))) == 1


def test_o_primeiro_cron_do_deploy_tambem_entra(tmp_path: Path) -> None:
    """Sem crontab nenhum, o `crontab -l` falha — e isso não pode derrubar o deploy."""
    _vm(tmp_path)
    assert _implantar(tmp_path, "subir")[0].returncode == 0
    assert (tmp_path / "crontab.txt").read_text().endswith(" # medeve-backup\n")


def test_a_limpeza_guarda_a_nova_e_a_anterior(tmp_path: Path) -> None:
    _vm(tmp_path, versao="velha")
    saida, registro = _implantar(tmp_path, "subir", imagens="antiga velha nova no-ar")
    assert saida.returncode == 0, saida.stderr
    assert _chamadas(registro, "rmi") == [f"||rmi {_IMAGEM}:antiga"]


def test_a_migration_que_falha_deixa_no_ar_o_que_estava(tmp_path: Path) -> None:
    vm = _vm(tmp_path, versao="velha")
    saida, registro = _implantar(tmp_path, "subir", falha="migration")
    assert saida.returncode != 0
    assert not _chamadas(registro, "tag ") and not _chamadas(registro, "up -d --no-deps")
    assert (vm / ".versao").read_text().strip() == "velha"


def test_o_rollback_poe_de_volta_a_versao_o_compose_e_o_backup(tmp_path: Path) -> None:
    vm = _vm(tmp_path, versao="velha")
    assert _implantar(tmp_path, "subir")[0].returncode == 0

    saida, registro = _implantar(tmp_path, "voltar")
    assert saida.returncode == 0, saida.stderr
    assert f"||tag {_IMAGEM}:velha {_IMAGEM}:no-ar" in registro
    assert registro[-1].startswith(
        "||compose -f api/docker-compose.yml -f api/docker-compose.producao"
    )
    assert registro[-1].endswith(" up -d --wait --no-deps --force-recreate api")
    # O banco volta antes da API: a configuração dele pode ter sido o que falhou.
    banco = registro.index(_chamadas(registro, "up -d --wait banco")[-1])
    assert banco < registro.index(f"||tag {_IMAGEM}:velha {_IMAGEM}:no-ar")
    # E com o compose anterior já de volta — com o novo, era só repetir o que falhou.
    composes = (tmp_path / "registro.txt.compose").read_text().splitlines()
    # O `.env` é o de agora: segredo não volta com a versão (uma chave revogada ficaria ativa).
    assert [c for c in composes if "up -d --wait banco" in c][-1].endswith(
        "|compose de velha|env de nova"
    )
    assert not _chamadas(registro, "alembic")
    assert (vm / ".versao").read_text().strip() == "velha"
    assert (vm / "api" / "docker-compose.producao.yml").read_text() == "compose de velha"
    assert (vm / "scripts" / "backup.sh").read_text() == "backup de velha"
    assert (vm / "api" / ".env").read_text() == "env de nova\n"


@pytest.mark.parametrize("marca", ["7-2", "8-1"], ids=["re-run", "outra execução"])
def test_o_rollback_de_outra_execucao_nao_mexe_em_nada(tmp_path: Path, marca: str) -> None:
    """O `subir` desta execução falhou antes de rodar na VM: a `.anterior` é de outra vez.

    Rodar o mesmo commit de novo (re-run, ou o *Run workflow* com a main parada) repete o
    commit — por isso a marca é a execução. Com o commit, a volta derrubava uma versão que
    tinha passado no smoke para a de antes dela.
    """
    vm = _vm(tmp_path, versao="velha")
    assert _implantar(tmp_path, "subir", marca="7-1")[0].returncode == 0

    saida, registro = _implantar(tmp_path, "voltar", marca=marca)
    assert saida.returncode == 0, saida.stderr
    assert registro == []
    assert (vm / ".versao").read_text().strip() == "nova"


def test_o_rollback_sem_a_imagem_anterior_diz_por_que(tmp_path: Path) -> None:
    _vm(tmp_path, versao="velha")
    assert _implantar(tmp_path, "subir")[0].returncode == 0
    saida, registro = _implantar(tmp_path, "voltar", falha="sem-anterior")
    assert saida.returncode == 1
    assert "não está mais na VM" in saida.stderr
    assert not _chamadas(registro, "up -d")


def test_os_segredos_nao_passam_por_variavel_do_ssh() -> None:
    """O `envs` do ssh-action vira `export` no comando do SSH, que qualquer usuário lê em `ps`."""
    deploy = yaml.safe_load(DEPLOY.read_text())
    passos = deploy["jobs"]["deploy"]["steps"]
    for passo in passos:
        if passo.get("uses", "").startswith("appleboy/ssh-action"):
            for segredo in ("OCI_TOKEN", "ENV_PRODUCAO"):
                assert segredo not in passo.get("env", {})
                assert segredo not in passo["with"].get("envs", "")
    # Eles vão em arquivo, pelo scp — e com os nomes que o script lê. O pacote que o scp monta
    # (644) fica numa pasta que já existe e é fechada: a casa do `deploy`.
    copia = next(p for p in passos if p.get("uses", "").startswith("appleboy/scp-action"))
    assert {"oci-token", "env-producao"} <= set(copia["with"]["source"].split(","))
    assert copia["with"]["tar_tmp_path"] == "/home/deploy/"
    assert copia["with"]["target"].startswith(copia["with"]["tar_tmp_path"])


def _separar_segredos(tmp_path: Path, **segredos: str) -> subprocess.CompletedProcess[str]:
    """Roda o passo do workflow que grava o token e o `.env` em arquivo, como o runner roda."""
    passos = yaml.safe_load(DEPLOY.read_text())["jobs"]["deploy"]["steps"]
    passo = next(p for p in passos if "oci-token" in p.get("run", ""))
    return subprocess.run(
        ["bash", "-e", "-c", passo["run"]],
        cwd=tmp_path,
        capture_output=True,
        text=True,
        env={"PATH": os.environ["PATH"], **segredos},
    )


def test_o_env_chega_byte_a_byte(tmp_path: Path) -> None:
    """A chave do Play tem `\\n` literal, e o resto pode ter `$`, `%`, aspas e `+/=`.

    Com `printf "$ENV_PRODUCAO"` o `\\n` virava quebra de linha de verdade e um `%` virava
    formato: a chave chegava corrompida, e só a compra descobria.
    """
    env = (
        "JWT_SEGREDO=a+b/c=$HOME%s%%\n"
        'PLAY_CONTA_DE_SERVICO=\'{"private_key": "-----BEGIN\\nMIIE\\n-----END\\n"}\''
    )
    saida = _separar_segredos(tmp_path, OCI_TOKEN="tok%en$", ENV_PRODUCAO=env)
    assert saida.returncode == 0, saida.stderr
    assert (tmp_path / "env-producao").read_text() == env + "\n"
    assert (tmp_path / "oci-token").read_text() == "tok%en$"
    # Legíveis por outro usuário: o scp-action os empacota de dentro de um container.
    for nome in ("env-producao", "oci-token"):
        assert oct((tmp_path / nome).stat().st_mode)[-3:] == "644"


@pytest.mark.parametrize("faltando", ["OCI_TOKEN", "ENV_PRODUCAO"])
def test_secret_que_falta_para_antes_de_tocar_na_vm(tmp_path: Path, faltando: str) -> None:
    segredos = {"OCI_TOKEN": "tok", "ENV_PRODUCAO": "A=1"} | {faltando: ""}
    saida = _separar_segredos(tmp_path, **segredos)
    assert saida.returncode != 0
    assert faltando in saida.stderr


def test_o_deploy_so_sobe_com_a_imagem_publicada() -> None:
    deploy = yaml.safe_load(DEPLOY.read_text())
    assert set(deploy["jobs"]["deploy"]["needs"]) == {"esperar-o-ci", "imagem"}


def test_o_rollback_do_workflow_e_desta_execucao_e_roda_na_falha() -> None:
    """As duas metades do script só conversam se a marca for a mesma, e for da execução.

    Com o commit, um re-run derrubava a versão que tinha passado no smoke; com marcas
    diferentes, o `voltar` dizia "nada a voltar" e a versão reprovada ficava no ar. E sem
    `failure()` no `if:`, o GitHub assume `success()`: o rollback nunca rodaria.
    """
    passos = {p.get("id"): p for p in yaml.safe_load(DEPLOY.read_text())["jobs"]["deploy"]["steps"]}
    subir, voltar = passos["atualizar"], passos["rollback"]
    assert subir["env"]["MARCA"] == voltar["env"]["MARCA"]
    assert subir["env"]["MARCA"] == "${{ github.run_id }}-${{ github.run_attempt }}"
    assert "MARCA" in subir["with"]["envs"] and "MARCA" in voltar["with"]["envs"]
    assert subir["with"]["script"].endswith("implantar.sh subir")
    assert voltar["with"]["script"].endswith("implantar.sh voltar")
    # Os dois casos: o script falhou na VM, ou subiu e o smoke reprovou — o principal.
    assert voltar["if"].startswith("failure() &&")
    assert "steps.atualizar.outcome == 'failure'" in voltar["if"]
    assert "steps.smoke.outcome == 'failure'" in voltar["if"]
    # E a anterior é conferida: sem `failure()`, o `success()` implícito pularia o passo.
    conferir = next(p for p in passos.values() if p["name"].startswith("Ver se a versão anterior"))
    assert conferir["if"] == "failure() && steps.rollback.outcome == 'success'"


BACKUP = RAIZ / "scripts" / "backup.sh"
WORKFLOWS = RAIZ / ".github" / "workflows"


class _SemDuplicatas(yaml.SafeLoader):
    """Um carregador que enxerga o que o GitHub enxerga.

    O YAML permissivo aceita chave repetida no mesmo mapa e fica com a última; o parser do
    GitHub Actions **recusa o arquivo inteiro**. Um `working-directory:` duplicado por um
    copiar-e-colar não deixaria nada vermelho aqui, e lá derrubaria o CI — inclusive o
    `wait-on-check-action` do deploy e do release, que ficariam esperando para sempre por um
    check que nunca aparece.
    """


def _mapa_sem_duplicatas(loader: yaml.SafeLoader, no: yaml.MappingNode) -> dict[Any, Any]:
    vistas: set[Any] = set()
    for chave, _ in no.value:
        nome = loader.construct_object(chave)
        if nome in vistas:
            linha = chave.start_mark.line + 1
            raise yaml.YAMLError(f"chave duplicada {nome!r} na linha {linha}")
        vistas.add(nome)
    return yaml.SafeLoader.construct_mapping(loader, no)


_SemDuplicatas.add_constructor(
    yaml.resolver.BaseResolver.DEFAULT_MAPPING_TAG,
    _mapa_sem_duplicatas,
)


@pytest.mark.parametrize("arquivo", sorted(WORKFLOWS.glob("*.yml")), ids=lambda p: p.name)
def test_o_workflow_carrega_como_o_github_carrega(arquivo: Path) -> None:
    yaml.load(arquivo.read_text(encoding="utf-8"), _SemDuplicatas)


def _rodar_backup(
    tmp_path: Path,
    *,
    de_pe: bool = True,
    dump_falha: bool = False,
    env: str = "",
    aws_falha: bool = False,
    gpg_corrompe: bool = False,
) -> subprocess.CompletedProcess[str]:
    """Roda o `backup.sh` com um `docker` de mentira no `PATH`.

    O que interessa aqui não é o Postgres — é o que o script faz **em volta** dele: de onde tira
    o dump, com que permissão o arquivo nasce, e o que sobra quando algo falha. As três coisas são
    invisíveis num teste que precise de banco, e são as que expõem dado ou dão confiança falsa.
    """
    falso = tmp_path / "bin"
    falso.mkdir()
    (falso / "docker").write_text(
        '#!/bin/sh\nprintf "%s\\n" "$*" >> "$TMP_ARGUMENTOS"\n'
        'case "$*" in\n'
        '  *pg_isready*) [ "$DE_PE" = "1" ] ;;\n'
        '  *pg_dump*) printf "dump"; [ "$DUMP_FALHA" != "1" ] ;;\n'
        "esac\n"
    )
    (falso / "docker").chmod(0o755)
    # O `aws` anota a chave que recebeu pelo ambiente, o arquivo de configuração e os argumentos,
    # e "envia" copiando para uma pasta que faz o papel do bucket.
    (falso / "aws").write_text(
        '#!/bin/sh\nprintf "%s|%s|%s|%s|%s|%s\\n" "$AWS_ACCESS_KEY_ID" "$AWS_CONFIG_FILE"'
        ' "$AWS_SHARED_CREDENTIALS_FILE" "$AWS_REQUEST_CHECKSUM_CALCULATION"'
        ' "$AWS_RESPONSE_CHECKSUM_VALIDATION" "$*" >> "$TMP_AWS"\n'
        '[ "$AWS_FALHA" != "1" ] || exit 1\n'
        'for a in "$@"; do case "$a" in s3://*) d="${a#s3://}" ;; *.gpg) o="$a" ;; esac; done\n'
        'mkdir -p "$TMP_BUCKET/$(dirname "$d")" && cp "$o" "$TMP_BUCKET/$d"\n'
    )
    (falso / "aws").chmod(0o755)
    # O `gpg` de verdade, por trás de um que anota a linha de comando — onde a senha não pode ir.
    if gpg := shutil.which("gpg"):
        # Com GPG_CORROMPE, o `--decrypt` devolve outra coisa: um cifrado que não abre direito.
        (falso / "gpg").write_text(
            f'#!/bin/sh\nprintf "%s\\n" "$*" >> "$TMP_GPG"\n'
            'case "$*" in *--decrypt*)'
            ' [ "$GPG_CORROMPE" != 1 ] || { printf lixo; exit 0; } ;; esac\n'
            f'exec {gpg} "$@"\n'
        )
        (falso / "gpg").chmod(0o755)
    (tmp_path / "env").write_text(env)
    return subprocess.run(
        ["bash", str(BACKUP), "guardar"],
        capture_output=True,
        text=True,
        env={
            "PATH": f"{falso}:{os.environ['PATH']}",
            "HOME": str(tmp_path),
            "DESTINO": str(tmp_path / "backups"),
            "TMP_ARGUMENTOS": str(tmp_path / "argumentos.txt"),
            "DE_PE": "1" if de_pe else "0",
            "DUMP_FALHA": "1" if dump_falha else "0",
            "ARQUIVO_ENV": str(tmp_path / "env"),
            "TMP_AWS": str(tmp_path / "aws.txt"),
            "TMP_BUCKET": str(tmp_path / "bucket"),
            "TMP_GPG": str(tmp_path / "gpg.txt"),
            "AWS_FALHA": "1" if aws_falha else "0",
            "GPG_CORROMPE": "1" if gpg_corrompe else "0",
        },
    )


#: O `.env` de produção com o bucket — e uma linha com JSON entre aspas, como a do Play.
_ENV_COM_BUCKET = (
    'PLAY_CONTA_DE_SERVICO=\'{"a": "b"}\'\n'
    "BACKUP_SENHA=s3nh4+/=forte\n"
    "R2_BACKUP_ACCESS_KEY_ID=chave-do-bucket\n"
    "R2_BACKUP_SECRET_ACCESS_KEY=segredo-do-bucket\n"
    "R2_BACKUP_ENDPOINT=https://conta.r2.cloudflarestorage.com\n"
    "R2_BACKUP_BUCKET=medeve-backups\n"
)


@pytest.mark.skipif(shutil.which("gpg") is None, reason="sem gpg nesta máquina")
def test_o_dump_vai_para_fora_da_vm_criptografado(tmp_path: Path) -> None:
    """No bucket só chega o cifrado, que a senha abre; e nada secreto passa por linha de comando."""
    saida = _rodar_backup(tmp_path, env=_ENV_COM_BUCKET)
    assert saida.returncode == 0, saida.stderr

    enviados = list((tmp_path / "bucket" / "medeve-backups").glob("medeve-*.dump.gpg"))
    assert len(enviados) == 1
    assert enviados[0].read_bytes() != b"dump"
    aberto = subprocess.run(
        ["gpg", "--batch", "--quiet", "--pinentry-mode", "loopback", "--passphrase",
         "s3nh4+/=forte", "--decrypt", str(enviados[0])],
        capture_output=True,
        env={**os.environ, "GNUPGHOME": str(tmp_path / ".gnupg")},
    )  # fmt: skip
    assert aberto.stdout == b"dump"

    chamada = (tmp_path / "aws.txt").read_text().strip()
    chave, configuracao, credenciais, pedido, resposta, argumentos = chamada.split("|")
    assert chave == "chave-do-bucket"
    assert configuracao == credenciais == "/dev/null", "o aws leria o ~/.aws da outra aplicação"
    # Os checksums do aws 2.23+ só quando exigidos: o R2 já recusou os que vêm por padrão.
    assert pedido == resposta == "when_required"
    assert "--region auto" in argumentos
    for segredo in ("segredo-do-bucket", "s3nh4+/=forte", "chave-do-bucket"):
        assert segredo not in argumentos
    assert "s3nh4+/=forte" not in (tmp_path / "gpg.txt").read_text()
    assert "--endpoint-url https://conta.r2.cloudflarestorage.com" in argumentos
    # A cópia local fica; o cifrado temporário, não.
    assert len(list((tmp_path / "backups").glob("medeve-*.dump"))) == 1
    assert list((tmp_path / "backups").glob("*.gpg")) == []


@pytest.mark.skipif(shutil.which("gpg") is None, reason="sem gpg nesta máquina")
def test_cifrado_que_nao_abre_igual_nao_e_enviado(tmp_path: Path) -> None:
    """A prova de que a senha abre o que vai para fora vem antes do envio — e barra o envio."""
    saida = _rodar_backup(tmp_path, env=_ENV_COM_BUCKET, gpg_corrompe=True)
    assert saida.returncode != 0
    assert "não volta igual" in saida.stderr
    assert not (tmp_path / "aws.txt").exists()


@pytest.mark.skipif(shutil.which("gpg") is None, reason="sem gpg nesta máquina")
def test_o_env_e_lido_como_o_compose_le(tmp_path: Path) -> None:
    """Salvo no Windows, com `export`, aspas, espaço no fim e linha repetida — a última vale.

    Uma senha lida com um `\\r` ou um espaço a mais cifraria com outra senha que a do cofre: o
    backup sairia, e não abriria no dia em que fizesse falta.
    """
    env = (
        "BACKUP_SENHA=antiga\r\n"
        'export BACKUP_SENHA="s3nh4+/=forte"  \r\n'
        "R2_BACKUP_ACCESS_KEY_ID='chave-do-bucket'\r\n"
        "R2_BACKUP_SECRET_ACCESS_KEY=segredo-do-bucket \r\n"
        "R2_BACKUP_ENDPOINT=https://conta.r2.cloudflarestorage.com\r\n"
        "R2_BACKUP_BUCKET=medeve-backups\r\n"
    )
    saida = _rodar_backup(tmp_path, env=env)
    assert saida.returncode == 0, saida.stderr
    enviado = next((tmp_path / "bucket" / "medeve-backups").glob("medeve-*.dump.gpg"))
    aberto = subprocess.run(
        ["gpg", "--batch", "--quiet", "--pinentry-mode", "loopback", "--passphrase",
         "s3nh4+/=forte", "--decrypt", str(enviado)],
        capture_output=True,
        env={**os.environ, "GNUPGHOME": str(tmp_path / ".gnupg")},
    )  # fmt: skip
    assert aberto.stdout == b"dump"
    assert (tmp_path / "aws.txt").read_text().startswith("chave-do-bucket|")


def test_o_cifrado_orfao_sai_com_a_retencao(tmp_path: Path) -> None:
    """Um envio morto no meio (reboot) deixa um `.gpg` que o `trap` não apagou."""
    (tmp_path / "backups").mkdir()
    orfao = tmp_path / "backups" / "medeve-20200101T000000Z.dump.gpg"
    orfao.write_text("velho")
    os.utime(orfao, (0, 0))
    assert _rodar_backup(tmp_path).returncode == 0
    assert not orfao.exists()


def test_sem_bucket_configurado_fica_so_a_copia_local(tmp_path: Path) -> None:
    saida = _rodar_backup(tmp_path)
    assert saida.returncode == 0, saida.stderr
    assert "só a cópia local" in saida.stderr
    assert not (tmp_path / "aws.txt").exists()
    assert len(list((tmp_path / "backups").glob("medeve-*.dump"))) == 1


def test_bucket_pela_metade_no_env_e_erro(tmp_path: Path) -> None:
    """Esquecer uma linha não pode virar "só local" em silêncio: o log da noite mostra o erro."""
    env = _ENV_COM_BUCKET.replace("R2_BACKUP_BUCKET=medeve-backups\n", "")
    saida = _rodar_backup(tmp_path, env=env)
    assert saida.returncode != 0
    assert "incompleta" in saida.stderr
    assert len(list((tmp_path / "backups").glob("medeve-*.dump"))) == 1


@pytest.mark.skipif(shutil.which("gpg") is None, reason="sem gpg nesta máquina")
def test_envio_que_falha_e_erro_e_guarda_a_copia_local(tmp_path: Path) -> None:
    saida = _rodar_backup(tmp_path, env=_ENV_COM_BUCKET, aws_falha=True)
    assert saida.returncode != 0
    assert len(list((tmp_path / "backups").glob("medeve-*.dump"))) == 1
    assert list((tmp_path / "backups").glob("*.gpg")) == []


def test_o_dump_nasce_ilegivel_para_o_resto_da_maquina(tmp_path: Path) -> None:
    """Ele traz nome, e-mail, hash de senha e todas as dívidas de todo mundo.

    Com o umask do cron (0022) o arquivo saía 0644, legível por qualquer conta local da VM —
    inclusive as da outra aplicação que divide a máquina.
    """
    saida = _rodar_backup(tmp_path)
    assert saida.returncode == 0, saida.stderr

    dumps = list((tmp_path / "backups").glob("medeve-*.dump"))
    assert len(dumps) == 1
    assert dumps[0].read_text() == "dump"
    assert oct(dumps[0].stat().st_mode)[-3:] == "600"
    assert oct((tmp_path / "backups").stat().st_mode)[-3:] == "700"


def test_o_dump_sai_do_banco_de_producao_e_sem_senha(tmp_path: Path) -> None:
    """De dentro do container do banco de produção, pelo socket: nenhuma senha em lugar nenhum.

    O `pg_dump` da VM é mais velho que o servidor e recusaria o dump. Sem o overlay de produção,
    o `exec` acharia outro compose — ou nenhum.
    """
    saida = _rodar_backup(tmp_path)
    assert saida.returncode == 0, saida.stderr

    dump = next(
        linha
        for linha in (tmp_path / "argumentos.txt").read_text().splitlines()
        if "pg_dump" in linha
    )
    assert "docker-compose.producao.yml" in dump
    assert "exec -T banco pg_dump" in dump
    assert "--schema=medeve" in dump
    assert "postgresql://" not in dump


def test_sem_o_banco_de_pe_o_backup_nao_faz_nada(tmp_path: Path) -> None:
    """Rodar sem banco não pode criar um arquivo vazio que pareça um backup."""
    saida = _rodar_backup(tmp_path, de_pe=False)
    assert saida.returncode == 2
    assert not (tmp_path / "backups").exists()


def test_o_dump_que_falha_no_meio_nao_fica_no_destino(tmp_path: Path) -> None:
    """Pela metade, ele tem nome e tamanho de backup e não restaura — pior que nenhum."""
    saida = _rodar_backup(tmp_path, dump_falha=True)
    assert saida.returncode == 1
    assert list((tmp_path / "backups").glob("medeve-*.dump")) == []


def test_a_restauracao_de_conferencia_nao_sai_da_maquina() -> None:
    """Durante a conferência esse container tem **todos** os dados de produção dentro.

    Com a senha `teste`, e o cabeçalho manda rodar isto na VM: com porta publicada, ele ficaria
    alcançável pelo tempo da restauração. Tudo entra por `docker exec`.
    """
    subida = next(linha for linha in BACKUP.read_text().splitlines() if "docker run -d" in linha)
    assert " -p " not in subida


RES = RAIZ / "app" / "android" / "app" / "src" / "main" / "res"


@pytest.mark.parametrize("pasta", ["values-v31", "values-night-v31"])
def test_a_abertura_do_sistema_e_so_o_verde(pasta: str) -> None:
    """`29c` — no Android 12+ o sistema desenha a abertura antes do Flutter: só o verde, sem ícone.

    O `night` vence o `v31` na escolha de recurso. Sem a pasta noturna, o escuro caía em
    `values-night`, sem nada disso: abertura preta com o ícone do app, e depois o salto para o
    verde do Flutter.
    """
    estilos = (RES / pasta / "styles.xml").read_text()
    assert 'windowSplashScreenBackground">@color/fundo_da_abertura<' in estilos
    assert 'windowSplashScreenAnimatedIcon">@android:color/transparent<' in estilos


def test_o_fundo_da_abertura_e_o_verde_do_flutter() -> None:
    """A abertura nativa emenda na `29c`: as duas cores têm de ser a mesma, ou o salto volta."""
    nativo = re.search(
        r'name="fundo_da_abertura">#([0-9A-Fa-f]{6})<', (RES / "values" / "cores.xml").read_text()
    )
    flutter = re.search(
        r"static const verde = Color\(0xFF([0-9A-Fa-f]{6})\)",
        (RAIZ / "app" / "lib" / "design" / "cores.dart").read_text(),
    )
    assert nativo and flutter
    assert nativo[1].upper() == flutter[1].upper()


def test_o_icone_monocromatico_tem_a_forma_no_alfa() -> None:
    """O Android 13+ tinge essa camada pelo **alfa**, e ignora a cor.

    Reaproveitar a frente colorida dava um disco chapado sem rosto: lá a forma está na cor, e o
    alfa é 255 em tudo, inclusive nos olhos.
    """
    from PIL import Image

    mono = Image.open(RES / "mipmap-xxhdpi" / "ic_launcher_monochrome.png").convert("RGBA")
    meio = mono.width // 2
    # O olho é um furo: o tema aparece através dele.
    olho = mono.getpixel((round(meio - 6.5 * mono.width * 0.52 / 88), meio))
    nucleo = mono.getpixel((meio, meio + round(mono.width * 0.05)))
    assert isinstance(olho, tuple) and isinstance(nucleo, tuple)
    assert olho[3] == 0, "o olho não é furo — o ícone temático fica sem rosto"
    assert nucleo[3] == 255


def test_a_ferramenta_de_mao_chega_ao_container() -> None:
    """`ferramentas/semear.py` documenta um comando que roda **dentro** do container.

    A imagem copiava só `app/`, então o comando do próprio módulo falhava com
    `ModuleNotFoundError` — e o jeito de descobrir era precisar dele.
    """
    dockerfile = (RAIZ / "api" / "Dockerfile").read_text()
    assert "COPY api/ferramentas ./ferramentas" in dockerfile

    documentado = (RAIZ / "api" / "ferramentas" / "semear.py").read_text()
    assert "docker compose exec -T api python -m ferramentas.semear" in documentado


def test_o_backup_confere_todas_as_tabelas() -> None:
    """A lista do `backup.sh` é dado escrito à mão, e uma migration nova a deixa para trás.

    Um backup que perdeu uma tabela em silêncio é pior que não ter backup: dá confiança falsa,
    e só se descobre no dia em que era para ele servir.
    """
    from app.infra.tabelas import Base

    declarada = re.search(r"TABELAS=\(([^)]*)\)", BACKUP.read_text(), re.DOTALL)
    assert declarada is not None, "o backup deixou de declarar as tabelas"
    # As chaves do metadata vêm qualificadas com o schema (`medeve.usuarios`).
    do_banco = {nome.split(".")[-1] for nome in Base.metadata.tables}
    assert set(declarada.group(1).split()) == do_banco, (
        f"o backup não confere {do_banco - set(declarada.group(1).split())}"
    )


# ---------------------------------------------------------------------------
# O rollback do deploy volta só o código. Isso só é seguro se o código anterior rodar sobre o
# schema novo — ou seja, se toda migration daqui em diante só **acrescentar**. O `downgrade`
# automático que existia fazia o contrário do que um rollback promete: um smoke que falhasse por
# um soluço de rede apagava colunas e tabelas com o que as pessoas escreveram nelas.
# ---------------------------------------------------------------------------

MIGRATIONS = RAIZ / "api" / "app" / "migrations" / "versions"

#: As que rodaram antes de a produção existir. Toda outra — com o nome que tiver: `alembic
#: revision` sem `--rev-id` gera um hexadecimal — está sob a regra.
_HISTORICAS = {"0001", "0002", "0003", "0004", "0005", "0006"}

#: O que uma migration pode fazer sem que o código anterior quebre ou perca dado. Índice único e
#: `CHECK` ficam de fora: o código anterior grava o que eles recusariam, e cada gravação vira 500.
#: `bulk_insert` só acrescenta linha — a da `empresa`, que o código anterior nem lê.
_ADITIVAS = {"add_column", "create_table", "create_index", "bulk_insert"}


def test_o_rollback_nunca_desfaz_o_schema() -> None:
    # O comando, e não a palavra: o comentário que explica por que ele saiu também a cita.
    for arquivo in (DEPLOY, IMPLANTAR):
        assert not re.search(r"alembic\s+downgrade", arquivo.read_text())


def test_a_migration_e_passo_do_deploy_e_nao_da_partida(
    producao_renderizado: dict[str, Any],
) -> None:
    """Em produção a API só sobe; a migration roda antes, no deploy, e nunca no rollback.

    Na partida, o alembic do código anterior para em "Can't locate revision" diante de uma
    revisão nova — e com o `&&` a API nunca subia: o rollback derrubava a produção.
    """
    comando = " ".join(producao_renderizado["services"]["api"]["command"])
    assert "alembic" not in comando
    assert comando.startswith("uvicorn ")


def _revisao(arquivo: Path) -> str:
    # Aspas simples ou duplas: o template do projeto (`script.py.mako`) escreve com `repr`.
    achada = re.search(
        r"""^revision(?:: str)? = ['"]([^'"]+)['"]""", arquivo.read_text(), re.MULTILINE
    )
    assert achada, f"{arquivo.name} sem `revision`"
    return achada.group(1)


def _migrations_aditivas() -> list[Path]:
    return [
        arquivo
        for arquivo in sorted(MIGRATIONS.glob("*.py"))
        if _revisao(arquivo) not in _HISTORICAS
    ]


def test_ha_migrations_sob_a_regra() -> None:
    """A varredura vazia passaria calada — e as históricas são todas conhecidas."""
    assert _migrations_aditivas()
    assert {_revisao(a) for a in MIGRATIONS.glob("*.py")} >= _HISTORICAS


@pytest.mark.parametrize("arquivo", _migrations_aditivas(), ids=lambda a: a.name)
def test_a_migration_so_acrescenta(arquivo: Path) -> None:
    """Nada de apagar, renomear, alterar ou restringir; e o código anterior grava na tabela nova.

    O módulo inteiro é lido, menos o `downgrade`: um `op.drop_table` num helper chamado pelo
    `upgrade` passava pela varredura que só olhava o corpo dele.
    """
    arvore = ast.parse(arquivo.read_text(encoding="utf-8"))
    corpo = [
        no for no in arvore.body if not (isinstance(no, ast.FunctionDef) and no.name == "downgrade")
    ]
    chamadas = [
        no
        for raiz in corpo
        for no in ast.walk(raiz)
        if isinstance(no, ast.Call)
        and isinstance(no.func, ast.Attribute)
        and isinstance(no.func.value, ast.Name)
        and no.func.value.id == "op"
    ]
    assert chamadas, "upgrade sem operação nenhuma"
    for chamada in chamadas:
        assert isinstance(chamada.func, ast.Attribute)
        operacao = chamada.func.attr
        argumentos = {k.arg: ast.unparse(k.value) for k in chamada.keywords}
        assert operacao in _ADITIVAS, f"{arquivo.name}: op.{operacao}"
        assert argumentos.get("unique") != "True", f"{arquivo.name}: índice único"
        if operacao == "add_column":
            coluna = next(
                a
                for a in chamada.args
                if isinstance(a, ast.Call) and ast.unparse(a.func) == "sa.Column"
            )
            da_coluna = {k.arg: ast.unparse(k.value) for k in coluna.keywords}
            # Sem o padrão, o código anterior — que não conhece a coluna — falharia em todo
            # `INSERT` naquela tabela depois de um rollback.
            if da_coluna.get("nullable") == "False":
                assert "server_default" in da_coluna, f"{arquivo.name}: {ast.unparse(coluna)}"

    # Chave estrangeira sem `ondelete`: excluir a conta (RN-092) apaga em cascata, e uma tabela
    # nova que não acompanhe faz o `DELETE` do usuário falhar com 500.
    for no in ast.walk(arvore):
        # As duas formas: `sa.ForeignKey(...)` na coluna e `sa.ForeignKeyConstraint(...)` na
        # tabela — esta é a que as migrations do projeto usam.
        if isinstance(no, ast.Call) and re.search(
            r"ForeignKey(Constraint)?$", ast.unparse(no.func)
        ):
            assert any(k.arg == "ondelete" for k in no.keywords), (
                f"{arquivo.name}: {ast.unparse(no)} sem ondelete"
            )


@pytest.mark.parametrize("arquivo", ["deploy.yml", "release.yml"])
def test_a_espera_do_ci_cobre_todos_os_jobs_do_ci_e_so_eles(arquivo: str) -> None:
    """O `check-regexp` da espera precisa casar com cada job do `ci.yml`, e com nenhum do Noturno.

    Renomear um job do CI sem mexer no filtro faria a Release esperar um CI incompleto; o filtro
    largo demais voltaria a travar no Noturno, como em 2026-11-01.
    """
    ci = yaml.safe_load((WORKFLOWS / "ci.yml").read_text(encoding="utf-8"))
    noturno = yaml.safe_load((WORKFLOWS / "noturno.yml").read_text(encoding="utf-8"))
    fluxo = yaml.safe_load((WORKFLOWS / arquivo).read_text(encoding="utf-8"))
    passo = next(
        p
        for p in fluxo["jobs"]["esperar-o-ci"]["steps"]
        if str(p.get("uses", "")).startswith("lewagon/wait-on-check-action")
    )
    filtro = re.compile(passo["with"]["check-regexp"])

    assert all(filtro.search(job["name"]) for job in ci["jobs"].values())
    assert not any(filtro.search(job["name"]) for job in noturno["jobs"].values())


def test_o_envio_ao_play_nao_usa_a_entrada_track_obsoleta() -> None:
    """`track` virou `tracks` no `upload-google-play`, e a action só avisa ao rodar a Release.

    O `action.yml` dela não marca a entrada como obsoleta, então nenhum linter de workflow vê;
    sem este teste, o aviso só aparecia depois de 27 minutos de Release.
    """
    fluxo = yaml.safe_load((WORKFLOWS / "release.yml").read_text(encoding="utf-8"))
    envios = [
        passo
        for job in fluxo["jobs"].values()
        for passo in job.get("steps", [])
        if str(passo.get("uses", "")).startswith("r0adkll/upload-google-play")
    ]
    assert envios
    for passo in envios:
        assert "track" not in passo["with"]
        assert "tracks" in passo["with"]


def test_o_envio_ao_play_deixa_quem_dispara_dizer_se_ha_outra_mudanca_em_revisao() -> None:
    """O Play exige `changesNotSentForReview` com outra mudança em revisão e o recusa sem ela.

    Fixo em `true`, derrubou a Release de 2026-11-04 ("must not be set"); fixo em `false`, a de
    2026-11-02 ("cannot be sent for review automatically"). Nenhum valor fixo serve.
    """
    fluxo = yaml.safe_load((WORKFLOWS / "release.yml").read_text(encoding="utf-8"))
    entrada = fluxo[True]["workflow_dispatch"]["inputs"]["outra_mudanca_em_revisao"]
    assert entrada["type"] == "boolean"
    assert entrada["default"] is False
    envios = [
        passo
        for job in fluxo["jobs"].values()
        for passo in job.get("steps", [])
        if str(passo.get("uses", "")).startswith("r0adkll/upload-google-play")
    ]
    assert envios
    assert all(
        passo["with"].get("changesNotSentForReview") == "${{ inputs.outra_mudanca_em_revisao }}"
        for passo in envios
    )
