"""Quem a pessoa quis dizer, falando como se fala (RN-170).

Estes casos vieram do uso de verdade: com "Ti Clemilton" e "Tia Joelma" cadastrados, as duas
perguntas — "quanto meu tio clemilton está devendo" e "e a tia Joelma" — voltaram "não encontrei
ninguém com esse nome", com as duas pessoas na lista. A busca do Téo era igualdade exata, que é o
que a criação de devedor precisa (RN-011) e o oposto do que a conversa precisa.
"""

from __future__ import annotations

import uuid

import pytest
from httpx import AsyncClient
from sqlalchemy.ext.asyncio import AsyncSession

from app.infra import repositorio
from tests.api.conftest import Conta
from tests.teo.roteiro import ProvedorRoteirizado, chamar, falar


async def _cadastrar(cliente: AsyncClient, dono: Conta, nome: str) -> None:
    resposta = await cliente.post(
        "/dividas",
        json={"nome": nome, "valor_centavos": 45000, "emprestado_em": "2026-08-01"},
        headers=dono.cabecalho,
    )
    assert resposta.status_code == 201, resposta.text


@pytest.mark.parametrize(
    "dito",
    [
        "Ti Clemilton",
        "meu tio clemilton",
        "tio Clemilton",
        "clemilton",
        "CLEMILTON",
    ],
    ids=["exato", "com-parentesco", "tio-clemilton", "so-o-nome", "gritando"],
)
async def test_o_nome_e_encontrado_do_jeito_que_a_pessoa_fala(
    cliente: AsyncClient, marina: Conta, sessao: AsyncSession, dito: str
) -> None:
    await _cadastrar(cliente, marina, "Ti Clemilton")

    achados = await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), dito)

    assert [linha.nome for linha in achados] == ["Ti Clemilton"]


@pytest.mark.parametrize(
    "dito",
    ["Tia Joelma", "a tia Joelma", "joelma", "JOELMA"],
    ids=["exato", "com-artigo", "so-o-nome", "gritando"],
)
async def test_o_segundo_caso_real(
    cliente: AsyncClient, marina: Conta, sessao: AsyncSession, dito: str
) -> None:
    await _cadastrar(cliente, marina, "Tia Joelma")

    achados = await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), dito)

    assert [linha.nome for linha in achados] == ["Tia Joelma"]


async def test_o_acento_nao_atrapalha(
    cliente: AsyncClient, marina: Conta, sessao: AsyncSession
) -> None:
    """Ninguém digita acento no meio de uma frase falada, e o teclado do celular erra sozinho."""
    await _cadastrar(cliente, marina, "João Antônio")

    for dito in ["joao antonio", "Joao", "antônio"]:
        achados = await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), dito)
        assert [linha.nome for linha in achados] == ["João Antônio"], dito


async def test_conectivo_sozinho_nao_casa_com_todo_mundo(
    cliente: AsyncClient, marina: Conta, sessao: AsyncSession
) -> None:
    """ "de", "da", "do" aparecem em qualquer frase — casariam com qualquer pessoa."""
    await _cadastrar(cliente, marina, "Maria de Souza")
    await _cadastrar(cliente, marina, "Ana da Silva")

    assert await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), "de") == []


async def test_quando_duas_pessoas_cabem_o_teo_pergunta_qual(
    cliente: AsyncClient, marina: Conta, sessao: AsyncSession
) -> None:
    """Escolher sozinho seria mexer no dinheiro de quem a pessoa não citou.

    "tia" cabe nas duas; "tia joelma" desempata, porque casa duas palavras contra uma.
    """
    await _cadastrar(cliente, marina, "Tia Joelma")
    await _cadastrar(cliente, marina, "Tia Maria")

    ambiguo = await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), "tia")
    assert sorted(linha.nome for linha in ambiguo) == ["Tia Joelma", "Tia Maria"]

    desempatado = await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), "tia joelma")
    assert [linha.nome for linha in desempatado] == ["Tia Joelma"]


async def test_a_lista_e_percorrida_inteira(
    cliente: AsyncClient, marina: Conta, sessao: AsyncSession
) -> None:
    """Quem casa no meio da lista não interrompe a varredura.

    Parar no primeiro que serve devolveria uma pessoa provável em vez da mais provável — e
    esconderia a ambiguidade que o Téo precisa perguntar.
    """
    await _cadastrar(cliente, marina, "Tia Joelma")
    await _cadastrar(cliente, marina, "Kiwi")
    await _cadastrar(cliente, marina, "Tia Maria")

    achados = await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), "tia")

    assert sorted(linha.nome for linha in achados) == ["Tia Joelma", "Tia Maria"]


async def test_nome_de_outra_conta_nunca_aparece(
    cliente: AsyncClient, marina: Conta, bob: Conta, sessao: AsyncSession
) -> None:
    """RN-091 — a busca tolerante não pode ser a porta que atravessa contas."""
    await _cadastrar(cliente, bob, "Tia Joelma")

    assert await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), "Tia Joelma") == []


async def test_o_teo_devolve_a_ambiguidade_ao_modelo_em_vez_de_escolher(
    cliente: AsyncClient, marina: Conta, provedor: ProvedorRoteirizado
) -> None:
    """O caminho de ponta a ponta: duas "tias" e uma pergunta que não desempata.

    O modelo recebe o erro com os dois nomes e pergunta qual — em vez de o app mexer no dinheiro
    de quem a pessoa não citou.
    """
    await _cadastrar(cliente, marina, "Tia Joelma")
    await _cadastrar(cliente, marina, "Tia Maria")
    provedor.responder_com(
        chamar("consultar_devedor", nome="tia"),
        falar("Você tem duas tias na lista. É a Joelma ou a Maria?"),
    )

    resposta = await cliente.post(
        "/teo/mensagens", json={"texto": "quanto a tia me deve?"}, headers=marina.cabecalho
    )

    assert resposta.status_code == 200
    # O erro que o modelo recebeu nomeia as duas — é dele que sai a pergunta de volta.
    assert "Joelma" in resposta.json()["blocos"][0]["texto"]


async def test_quem_nao_tem_devedor_nenhum_nao_encontra_ninguem(
    cliente: AsyncClient, marina: Conta, sessao: AsyncSession
) -> None:
    """Conta vazia: a varredura não tem o que percorrer, e a resposta é a mesma."""
    assert (
        await repositorio.procurar_devedores(sessao, uuid.UUID(marina.id), "quem quer que seja")
        == []
    )
