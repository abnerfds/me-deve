"""O que a VM recebe, e não só o que `criar_app()` faz por padrão (U06).

O padrão da aplicação já era fechado, e havia teste disso. O compose passava por cima com
`${MEDEVE_DOCS:-1}`: variável **não** definida é exatamente o caso da VM, e era o caso em que o
`:-1` entrava — `/docs`, `/redoc` e `/openapi.json` abertos em produção, com o comentário do
próprio arquivo afirmando o contrário. Configuração de segurança tem que falhar fechada no
arquivo que o deploy usa, não só no código.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

import pytest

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
CADDYFILE = RAIZ / "api" / "Caddyfile"
DEPLOY = RAIZ / ".github" / "workflows" / "deploy.yml"


@pytest.fixture(scope="module")
def producao_renderizado() -> dict[str, Any]:
    """O compose de produção como o Docker o entende, e não como os dois arquivos se leem.

    A conferência é sobre o resultado por um motivo concreto: listas **somam** ao mesclar
    arquivos. Um `!override` perdido no `ports` devolveria o `0.0.0.0:8000` do arquivo base
    junto do outro, e uma porta fechada em cima de uma aberta não fecha nada — o que é
    invisível lendo os dois arquivos separados.
    """
    if shutil.which("docker") is None:
        pytest.skip("sem docker nesta máquina")
    saida = subprocess.run(
        [
            "docker",
            "compose",
            "--env-file",
            "/dev/null",
            "-f",
            str(COMPOSE),
            "-f",
            str(PRODUCAO),
            "config",
            "--format",
            "json",
        ],
        cwd=COMPOSE.parent,
        capture_output=True,
        text=True,
        check=True,
    ).stdout
    return json.loads(saida)  # type: ignore[no-any-return]


def test_em_producao_a_api_nao_escuta_na_rede(producao_renderizado: dict[str, Any]) -> None:
    """A porta 8000 em texto puro fica presa a `127.0.0.1`; quem entra é o Caddy."""
    portas = producao_renderizado["services"]["api"]["ports"]
    assert [p.get("host_ip") for p in portas] == ["127.0.0.1"], (
        f"a API de produção escuta em {portas}"
    )


def test_producao_volta_sozinha_depois_de_um_reinicio(
    producao_renderizado: dict[str, Any],
) -> None:
    """Uma VM que reinicia de madrugada não pode depender de alguém perceber."""
    servicos = producao_renderizado["services"]
    assert servicos["api"]["restart"] == "unless-stopped"
    assert servicos["caddy"]["restart"] == "unless-stopped"


def test_o_log_tem_teto(producao_renderizado: dict[str, Any]) -> None:
    """Uma linha JSON por requisição enche disco; sem teto, o log derruba a VM."""
    for nome in ("api", "caddy"):
        opcoes = producao_renderizado["services"][nome]["logging"]["options"]
        assert opcoes["max-size"], f"{nome} sem teto de log"
        assert opcoes["max-file"], f"{nome} sem rotação de log"


def test_o_terminador_tls_manda_o_pedido_para_a_api() -> None:
    """E os dois domínios que `12f` publica passam por ele."""
    caddy = CADDYFILE.read_text()
    assert "reverse_proxy api:8000" in caddy
    assert "api.medeve.app" in caddy
    assert "medeve.app, www.medeve.app" in caddy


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
