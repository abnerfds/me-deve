"""`ferramentas/semear.py` — o cenário de mão que enche uma conta para conferir o app.

A ferramenta não é fixture nem seed de produção, mas passa pelos **serviços** de propósito: o que
ela cria obedece às regras, ou não entra. Foi assim que RN-023 reprovou a primeira versão do
cenário, que datava um vencimento antes do empréstimo.

O teste existe por isso: o cenário é dado escrito à mão e envelhece calado. Se uma regra apertar,
é aqui que ele fica vermelho — e não no aparelho, com a conta pela metade.
"""

from __future__ import annotations

import uuid

import pytest
from ferramentas import semear as ferramenta
from httpx import AsyncClient
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncConnection, AsyncSession, async_sessionmaker

from app.configuracoes import Configuracoes
from app.infra import tabelas

from .conftest import Conta


@pytest.fixture
def semeadora(
    conexao: AsyncConnection, configuracoes: Configuracoes, monkeypatch: pytest.MonkeyPatch
) -> None:
    """A ferramenta apontando para a transação do teste, e não para o banco de desenvolvimento."""
    fabrica = async_sessionmaker(
        bind=conexao,
        expire_on_commit=False,
        autoflush=False,
        join_transaction_mode="create_savepoint",
    )
    monkeypatch.setattr(ferramenta, "_sessoes", lambda: fabrica)
    monkeypatch.setattr(ferramenta, "obter_configuracoes", lambda: configuracoes)


async def _quantas_dividas(sessao: AsyncSession, conta: Conta) -> int:
    total = await sessao.scalar(
        select(func.count())
        .select_from(tabelas.Divida)
        .join(tabelas.Devedor)
        .where(tabelas.Devedor.usuario_id == uuid.UUID(conta.id))
    )
    return total or 0


async def test_o_cenario_inteiro_obedece_as_regras(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession, semeadora: None
) -> None:
    """Toda dívida e todo pagamento do cenário passam pelos serviços sem uma recusa."""
    await ferramenta.semear(marina.email)

    esperadas = len(ferramenta.CENARIO) + ferramenta.QUANTAS_A_MAIS
    assert await _quantas_dividas(sessao_da_api, marina) == esperadas


async def test_a_conta_que_nao_existe_sai_sem_escrever(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession, semeadora: None
) -> None:
    """Errar o e-mail não pode encher a conta errada — nem a primeira que aparecer."""
    with pytest.raises(SystemExit):
        await ferramenta.semear("ninguem@lugar-nenhum.com")

    assert await _quantas_dividas(sessao_da_api, marina) == 0


async def test_o_cenario_cobre_os_extremos_que_o_app_precisa_mostrar(
    semeadora: None,
) -> None:
    """O valor do cenário está na variedade; sem ela ele vira "trinta e nove linhas iguais"."""
    valores = [item.centavos for item in ferramenta.CENARIO]
    assert min(valores) == 1  # um centavo
    assert max(valores) == 99_999_999  # R$ 999.999,99

    # Uma pessoa com mais de uma dívida, para `7b`; uma dívida com muitos pagamentos, para `11d`.
    nomes = [item.nome for item in ferramenta.CENARIO]
    assert max(nomes.count(nome) for nome in nomes) >= 3
    assert max(len(item.pagamentos) for item in ferramenta.CENARIO) >= 7

    # E gente suficiente para a lista passar da primeira página, que é de 30.
    assert len(set(nomes)) + ferramenta.QUANTAS_A_MAIS > 30
