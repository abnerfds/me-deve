"""RN-174 — nenhuma ferramenta do Téo alcança dado de outro usuário.

A varredura é parametrizada sobre o catálogo inteiro, e o teste de completude reprova quem
adicionar uma ferramenta e esquecer de incluí-la aqui. É a mesma ideia da varredura de rotas
(`test_isolamento.py`), no nível em que o modelo conversa com o sistema.
"""

from __future__ import annotations

import uuid
from typing import Any

import pytest
from httpx import AsyncClient
from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dominio.erros import NaoEncontrado
from app.dominio.relogio import Relogio
from app.infra import tabelas
from app.teo import ferramentas
from tests.api.conftest import Conta

#: Argumentos plausíveis para cada ferramenta, apontando para o que é da Marina.
ARGUMENTOS_DA_VARREDURA: dict[str, dict[str, Any]] = {
    "consultar_devedor": {"nome": "Carlos Silva"},
    "listar_devedores": {},
    "resumo_do_mes": {},
    "exportar_mes": {"mes": 8, "ano": 2026},
    "registrar_pagamento": {"nome": "Carlos Silva", "valor_centavos": 1000},
    "quitar_devedor": {"nome": "Carlos Silva"},
    "mudar_vencimento": {"nome": "Carlos Silva", "vence_em": "2026-09-15"},
    "mudar_lembrete": {"qual": "diario", "ligado": False},
    "criar_divida": {"nome": "Carlos Silva", "valor_centavos": 1000},
    "editar_divida": {"nome": "Carlos Silva", "descricao": "Kit Moto"},
    "apagar_divida": {"nome": "Carlos Silva"},
}

#: As que, por natureza, não olham para ninguém — mexem só na conta de quem chamou.
SEM_DADO_DE_OUTREM = {
    "mudar_lembrete",
    "exportar_mes",
    "listar_devedores",
    "resumo_do_mes",
    # Criar é legítimo em qualquer conta: o que não pode é anexar ao devedor de outro (RN-011
    # dentro da própria lista). Tem teste próprio, logo abaixo.
    "criar_divida",
}


def test_a_varredura_cobre_o_catalogo_inteiro() -> None:
    """Ferramenta nova sem entrada aqui reprova — é o que impede a varredura de envelhecer."""
    assert set(ARGUMENTOS_DA_VARREDURA) == set(ferramentas.POR_NOME)
    # E a lista das que não tocam em dado de ninguém precisa nomear ferramentas de verdade: a
    # asserção anterior já cobre o outro sentido, então conferir `POR_NOME >= SEM_DADO_DE_OUTREM`
    # era dizer duas vezes a mesma coisa.
    assert set(ferramentas.POR_NOME) > SEM_DADO_DE_OUTREM, (
        "toda ferramenta do catálogo está marcada como sem dado de outrem — a varredura não "
        "estaria verificando nada"
    )


async def _carlos_da_marina(cliente: AsyncClient, marina: Conta) -> None:
    resposta = await cliente.post(
        "/dividas",
        json={
            "nome": "Carlos Silva",
            "valor_centavos": 60000,
            "emprestado_em": "2026-06-02",
            "vence_em": "2026-08-15",
        },
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 201, resposta.text


@pytest.mark.parametrize(
    "nome",
    sorted(set(ARGUMENTOS_DA_VARREDURA) - SEM_DADO_DE_OUTREM),
    ids=lambda v: v,
)
async def test_ferramenta_nao_alcanca_quem_e_de_outro_usuario(
    cliente: AsyncClient,
    marina: Conta,
    bob: Conta,
    sessao: AsyncSession,
    relogio: Relogio,
    configuracoes: Configuracoes,
    nome: str,
) -> None:
    """RN-174 — o Bob pede pelo nome exato do devedor da Marina e não encontra nada."""
    await _carlos_da_marina(cliente, marina)

    usuario_do_bob = await sessao.get(tabelas.Usuario, uuid.UUID(bob.id))
    assert usuario_do_bob is not None
    contexto = ferramentas.Contexto(
        sessao=sessao,
        usuario=usuario_do_bob,
        relogio=relogio,
        configuracoes=configuracoes,
    )

    with pytest.raises(NaoEncontrado):
        await ferramentas.POR_NOME[nome].executar(contexto, ARGUMENTOS_DA_VARREDURA[nome])


async def test_listar_e_resumir_so_veem_a_propria_conta(
    cliente: AsyncClient,
    marina: Conta,
    bob: Conta,
    sessao: AsyncSession,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> None:
    """As duas que não recebem nome não podem trazer o Carlos da Marina por tabela."""
    await _carlos_da_marina(cliente, marina)

    usuario_do_bob = await sessao.get(tabelas.Usuario, uuid.UUID(bob.id))
    assert usuario_do_bob is not None
    contexto = ferramentas.Contexto(
        sessao=sessao,
        usuario=usuario_do_bob,
        relogio=relogio,
        configuracoes=configuracoes,
    )

    lista = await ferramentas.POR_NOME["listar_devedores"].executar(contexto, {})
    assert lista.dados["devedores"] == []
    assert "Carlos" not in str(lista.dados)

    resumo = await ferramentas.POR_NOME["resumo_do_mes"].executar(contexto, {})
    assert resumo.dados["devedores_ativos"] == 0


async def test_criar_divida_do_bob_nao_anexa_ao_devedor_da_marina(
    cliente: AsyncClient,
    marina: Conta,
    bob: Conta,
    sessao: AsyncSession,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> None:
    """RN-174 com RN-011 — o nome bate, a conta não: a proposta é de uma pessoa nova."""
    await _carlos_da_marina(cliente, marina)

    usuario_do_bob = await sessao.get(tabelas.Usuario, uuid.UUID(bob.id))
    assert usuario_do_bob is not None
    contexto = ferramentas.Contexto(
        sessao=sessao,
        usuario=usuario_do_bob,
        relogio=relogio,
        configuracoes=configuracoes,
    )

    resultado = await ferramentas.POR_NOME["criar_divida"].executar(
        contexto, ARGUMENTOS_DA_VARREDURA["criar_divida"]
    )
    # "já está na sua lista" só aparece quando o nome existe na conta de quem pede.
    assert resultado.blocos[0].aviso is None
    assert resultado.dados["aguardando_confirmacao"] is True
