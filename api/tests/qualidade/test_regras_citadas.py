"""Nenhuma regra de negócio sem um teste que a cite.

`docs/regras-de-negocio.md` é o contrato do produto, e a estratégia é explícita: regra sem teste
é bloqueante. O gate de cobertura não pega isso — dá para ter 100% de linhas e nenhuma linha
que prove a regra.

A conferência é textual de propósito. Não há como um teste saber, sozinho, se ele "cobre" uma
regra; o que dá para exigir é que quem escreveu a regra tenha deixado o número no teste que a
verifica, e que ninguém apague o último teste que a citava sem perceber.
"""

from __future__ import annotations

import re
from pathlib import Path

AQUI = Path(__file__).resolve()
RAIZ = AQUI.parents[3]

REGRAS = RAIZ / "docs" / "regras-de-negocio.md"

#: Onde os testes moram, dos dois lados.
DIRETORIOS_DE_TESTE = (
    RAIZ / "api" / "tests",
    RAIZ / "app" / "test",
    RAIZ / "app" / "integration_test",
)

_REFERENCIA = re.compile(r"\bRN-\d{3}\b")


def _regras_do_documento() -> set[str]:
    return set(_REFERENCIA.findall(REGRAS.read_text(encoding="utf-8")))


def _tudo_que_os_testes_dizem() -> str:
    partes = []
    for diretorio in DIRETORIOS_DE_TESTE:
        for arquivo in sorted(diretorio.rglob("*")):
            if arquivo.suffix in (".py", ".dart") and arquivo.is_file() and arquivo != AQUI:
                partes.append(arquivo.read_text(encoding="utf-8"))
    return "\n".join(partes)


def test_o_documento_de_regras_existe_e_tem_regras() -> None:
    """Sem isto, o teste abaixo passaria por vacuidade se o arquivo sumisse."""
    assert len(_regras_do_documento()) > 50


def test_toda_regra_tem_ao_menos_um_teste_que_a_cita() -> None:
    corpo = _tudo_que_os_testes_dizem()
    sem_teste = sorted(regra for regra in _regras_do_documento() if regra not in corpo)
    assert sem_teste == [], f"regras sem nenhum teste que as cite: {sem_teste}"


def test_nenhum_teste_cita_regra_que_nao_existe() -> None:
    """Uma regra citada e inexistente é regra renumerada, ou inventada: mentira nos dois casos."""
    do_documento = _regras_do_documento()
    citadas = set(_REFERENCIA.findall(_tudo_que_os_testes_dizem()))
    assert citadas <= do_documento, f"citam regra inexistente: {sorted(citadas - do_documento)}"
