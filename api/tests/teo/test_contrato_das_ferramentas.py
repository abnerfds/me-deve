"""O contrato das ferramentas do Téo: a forma dos schemas que o modelo enxerga.

Um schema torto não quebra teste nenhum. O Gemini simplesmente passa a chamar a ferramenta
errada, ou com o argumento errado, e ninguém descobre até a conversa de alguém dar em nada.

A varredura de RN-174 — cada ferramenta contra dados de outro usuário — mora em
`tests/api/test_isolamento_do_teo.py`, onde há banco e conta de verdade.
"""

from __future__ import annotations

import re
from typing import Any

import pytest

from app.teo import ferramentas

_NOME_DE_FERRAMENTA = re.compile(r"^[a-z][a-z_]*[a-z]$")

#: Os tipos JSON que o provedor aceita numa declaração de função.
_TIPOS = {"string", "integer", "number", "boolean", "array", "object"}


@pytest.mark.parametrize("ferramenta", ferramentas.CATALOGO, ids=lambda f: f.nome)
def test_a_declaracao_tem_a_forma_que_o_provedor_espera(ferramenta: ferramentas.Ferramenta) -> None:
    declaracao = ferramenta.declaracao()
    assert declaracao["name"] == ferramenta.nome
    assert _NOME_DE_FERRAMENTA.match(ferramenta.nome), "nome fora de snake_case"

    descricao = declaracao["description"]
    assert descricao and descricao[0].isupper() and descricao.rstrip().endswith("."), (
        "a descrição é o que o modelo lê para escolher: precisa ser uma frase"
    )

    parametros = declaracao["parameters"]
    assert parametros["type"] == "object"
    propriedades: dict[str, Any] = parametros.get("properties", {})
    assert isinstance(propriedades, dict)

    for nome, campo in propriedades.items():
        assert campo.get("type") in _TIPOS, f"{nome} declara tipo desconhecido: {campo}"

    for obrigatorio in parametros.get("required", []):
        assert obrigatorio in propriedades, f"{obrigatorio} é exigido e não existe no schema"


def test_nenhuma_ferramenta_repete_nome() -> None:
    """`POR_NOME` é um dicionário: um nome repetido some sem barulho."""
    assert len(ferramentas.POR_NOME) == len(ferramentas.CATALOGO)
    assert len(ferramentas.DECLARACOES) == len(ferramentas.CATALOGO)


def test_nenhum_valor_em_dinheiro_e_declarado_como_number() -> None:
    """RN-020 — centavos são inteiros; `number` convidaria o modelo a mandar 100.5."""
    for ferramenta in ferramentas.CATALOGO:
        for nome, campo in ferramenta.parametros.get("properties", {}).items():
            if "centavos" in nome:
                assert campo["type"] == "integer", f"{ferramenta.nome}.{nome} aceita fracionário"
