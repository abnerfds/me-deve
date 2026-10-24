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
#: O que o app chama, e o das páginas da loja.
DOMINIO_DA_API = "api.medeve.atoslogos.com"
DOMINIO_DAS_PAGINAS = "medeve.atoslogos.com"


#: O mínimo para o compose de produção renderizar: todas as obrigatórias, com valores falsos.
_OBRIGATORIAS_DE_PRODUCAO = {
    "BANCO_SENHA": "senha0de0teste",
    "JWT_SEGREDO": "x" * 32,
    "RESEND_API_KEY": "re_teste",
    "GEMINI_API_KEY": "chave-de-teste",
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


@pytest.mark.skipif(shutil.which("docker") is None, reason="sem docker nesta máquina")
def test_o_nginx_aceita_a_propria_configuracao() -> None:
    """Escrito à mão, e o erro só apareceria na VM — com o `reload` recusado.

    Quem valida é o próprio nginx, na versão da VM (o pacote do Ubuntu, 1.24).
    """
    saida = subprocess.run(
        [
            "docker",
            "run",
            "--rm",
            "-v",
            f"{NGINX}:/etc/nginx/conf.d/medeve.conf:ro",
            "nginx:1.24-alpine",
            "nginx",
            "-t",
        ],
        capture_output=True,
        text=True,
    )
    assert saida.returncode == 0, saida.stderr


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
    texto = DEPLOY.read_text()
    comandos = re.findall(r"docker compose -f api/docker-compose\.yml(.*)", texto)
    assert comandos, "o deploy deixou de usar o compose"
    for resto in comandos:
        assert "docker-compose.producao.yml" in resto, f"comando sem o overlay: {resto!r}"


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
    tmp_path: Path, *, de_pe: bool = True, dump_falha: bool = False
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
        },
    )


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


def _primeiro_opaco(caminho: Path) -> tuple[int, int, int]:
    """A cor do anel externo: o primeiro pixel opaco varrendo do lado, na altura do centro."""
    from PIL import Image

    imagem = Image.open(caminho).convert("RGBA")
    meio = imagem.height // 2
    for x in range(imagem.width):
        pixel = imagem.getpixel((x, meio))
        assert isinstance(pixel, tuple)
        if pixel[3] > 200:
            return (pixel[0], pixel[1], pixel[2])
    raise AssertionError(f"{caminho} não tem pixel opaco no meio")


def test_a_marca_do_escuro_foi_misturada_contra_o_escuro() -> None:
    """Os anéis são o mesmo verde a 30% e 55%, e translucidez tem de virar cor de algum fundo.

    Misturados contra o container claro, saíam dois anéis verde-menta berrantes sobre um fundo
    quase preto — e o arquivo "para conferência" era o único gerado certo, então olhar para ele
    não mostrava o defeito. A conferência agora é sobre o que vai no APK.
    """
    escuro = _primeiro_opaco(RES / "drawable-night-xxhdpi" / "marca.png")
    # Perto do fundo `#121417`, e longe do container claro `#E6F4EA`.
    assert sum(escuro) < sum((0x60, 0x60, 0x60)), f"o anel do escuro saiu claro demais: {escuro}"

    claro = _primeiro_opaco(RES / "drawable-xxhdpi" / "marca.png")
    assert sum(claro) > sum((0x90, 0x90, 0x90)), f"o anel do claro saiu escuro demais: {claro}"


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
    assert "COPY ferramentas ./ferramentas" in dockerfile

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
_ADITIVAS = {"add_column", "create_table", "create_index"}


def test_o_rollback_nunca_desfaz_o_schema() -> None:
    # O comando, e não a palavra: o comentário que explica por que ele saiu também a cita.
    assert not re.search(r"alembic\s+downgrade", DEPLOY.read_text())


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

    texto = DEPLOY.read_text()
    subida, volta = texto.split("Se falhou: voltar à versão anterior", 1)
    assert subida.index("up -d --wait banco") < subida.index("alembic upgrade head")
    subida_da_api = re.search(r"up -d api\b", subida)
    assert subida_da_api is not None, "o deploy não sobe a API"
    assert subida.index("alembic upgrade head") < subida_da_api.start()
    assert "alembic" not in volta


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
