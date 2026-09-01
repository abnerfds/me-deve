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
    assert 'a documentação está aberta' in texto
