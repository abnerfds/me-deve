"""O que a VM recebe, e não só o que `criar_app()` faz por padrão (U06).

O padrão da aplicação já era fechado, e havia teste disso. O compose passava por cima com
`${MEDEVE_DOCS:-1}`: variável **não** definida é exatamente o caso da VM, e era o caso em que o
`:-1` entrava — `/docs`, `/redoc` e `/openapi.json` abertos em produção, com o comentário do
próprio arquivo afirmando o contrário. Configuração de segurança tem que falhar fechada no
arquivo que o deploy usa, não só no código.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
from pathlib import Path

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
