"""Ordem e paginação da lista do Início — RN-070, RN-071, RN-072."""

from __future__ import annotations

import base64
from datetime import date, datetime
from uuid import UUID

from app.dominio import ordenacao
from app.dominio.modelos import Devedor, Divida, Pagamento
from app.dominio.relogio import FUSO
from tests.dominio import cenario


def _instante(ano: int, mes: int, dia: int) -> datetime:
    return datetime(ano, mes, dia, 12, 0, tzinfo=FUSO)


def _devedor(
    numero: int,
    nome: str,
    *,
    criado_em: datetime | None = None,
    vence_em: date | None = None,
    quitada: bool = False,
    sem_dividas: bool = False,
) -> Devedor:
    if sem_dividas:
        dividas: tuple[Divida, ...] = ()
    else:
        pagamentos = (
            (Pagamento(UUID(int=9000 + numero), 1000, date(2026, 2, 1)),) if quitada else ()
        )
        dividas = (
            Divida(
                UUID(int=5000 + numero),
                1000,
                date(2026, 1, 1),
                vence_em=vence_em,
                criada_em=_instante(2026, 1, 1),
                pagamentos=pagamentos,
            ),
        )
    return Devedor(UUID(int=numero), nome, criado_em or _instante(2026, 1, 1), dividas=dividas)


def test_ordem_da_lista_reproduz_o_desenho_de_5a() -> None:
    """RN-071 — atrasado primeiro, depois por vencimento e por criação."""
    lista = ordenacao.ordenar_para_lista(cenario.TODOS, cenario.HOJE)
    assert tuple(d.nome for d in lista) == cenario.ORDEM_DA_LISTA


def test_quitados_ficam_fora_da_lista_principal() -> None:
    """RN-070 — o Rafael não aparece em `5a`; ele vive em `11c`."""
    lista = ordenacao.ordenar_para_lista(cenario.TODOS, cenario.HOJE)
    assert "Rafael Costa" not in {d.nome for d in lista}
    assert len(lista) == 4


def test_devedor_sem_divida_nao_aparece_em_lista_nenhuma() -> None:
    """RN-123 — apagar a última dívida não pode fazer a pessoa virar "quitada" sem ter quitado."""
    vazio = _devedor(1, "Sem dívida", sem_dividas=True)
    assert ordenacao.ordenar_para_lista((vazio,), cenario.HOJE) == ()
    assert ordenacao.ordenar_quitados((vazio,)) == ()
    assert vazio.quitado is False
    assert vazio.percentual_pago == 0


def test_atrasado_vem_antes_de_quem_vence_amanha() -> None:
    """RN-071 — o atraso tem precedência sobre a data do próximo vencimento."""
    atrasado = _devedor(2, "Atrasado", vence_em=date(2026, 8, 1))
    vence_amanha = _devedor(3, "Vence amanhã", vence_em=date(2026, 8, 28))
    lista = ordenacao.ordenar_para_lista((vence_amanha, atrasado), cenario.HOJE)
    assert [d.nome for d in lista] == ["Atrasado", "Vence amanhã"]


def test_entre_dois_em_dia_vence_primeiro_quem_vence_antes() -> None:
    """RN-071 — o ramo do meio da regra, que o atraso e a sentinela não exercitam."""
    tarde = _devedor(4, "Vence em dezembro", vence_em=date(2026, 12, 1))
    cedo = _devedor(5, "Vence em setembro", vence_em=date(2026, 9, 1))
    lista = ordenacao.ordenar_para_lista((tarde, cedo), cenario.HOJE)
    assert [d.nome for d in lista] == ["Vence em setembro", "Vence em dezembro"]


def test_sem_vencimento_vai_para_o_fim() -> None:
    """RN-071 — quem não combinou data fica depois de quem combinou."""
    com_data = _devedor(6, "Com data", vence_em=date(2026, 12, 1))
    sem_data = _devedor(7, "Sem data")
    lista = ordenacao.ordenar_para_lista((sem_data, com_data), cenario.HOJE)
    assert [d.nome for d in lista] == ["Com data", "Sem data"]


def test_sem_vencimento_perde_ate_para_a_data_maxima_do_calendario() -> None:
    """RN-071 — "sem vencimento" é campo próprio da chave, não uma data-sentinela.

    Sentinela `date.max` colidiria com um vencimento real em 9999-12-31 e inverteria a ordem.
    """
    no_teto = _devedor(8, "Vence no teto", vence_em=date.max)
    sem_data = _devedor(9, "Sem data", criado_em=_instante(2025, 1, 1))
    lista = ordenacao.ordenar_para_lista((sem_data, no_teto), cenario.HOJE)
    assert [d.nome for d in lista] == ["Vence no teto", "Sem data"]


def test_ordem_e_total_mesmo_com_tudo_empatado() -> None:
    """RN-071 — sem ordem total, a paginação por cursor pula ou repete devedor."""
    iguais = tuple(_devedor(100 + i, f"Pessoa {i}") for i in range(5))
    uma_ordem = ordenacao.ordenar_para_lista(iguais, cenario.HOJE)
    outra_ordem = ordenacao.ordenar_para_lista(tuple(reversed(iguais)), cenario.HOJE)
    assert uma_ordem == outra_ordem


def test_quitados_do_mais_recente_para_o_mais_antigo() -> None:
    """`11c` — Rafael, quitado em 20/08, encabeça a lista."""
    antigo = _devedor(10, "Antigo", quitada=True)
    quitados = ordenacao.ordenar_quitados((antigo, cenario.RAFAEL))
    assert [d.nome for d in quitados] == ["Rafael Costa", "Antigo"]


# ---------------------------------------------------------------------------
# Paginação
# ---------------------------------------------------------------------------


def _muitos(n: int) -> tuple[Devedor, ...]:
    return tuple(_devedor(1000 + i, f"Pessoa {i:03d}") for i in range(n))


def test_primeira_pagina_tem_trinta() -> None:
    """RN-072."""
    lista = ordenacao.ordenar_para_lista(_muitos(70), cenario.HOJE)
    pagina, cursor = ordenacao.paginar(lista, None, cenario.HOJE)
    assert len(pagina) == ordenacao.TAMANHO_DA_PAGINA
    assert cursor is not None


def test_paginacao_percorre_tudo_sem_repetir_nem_pular() -> None:
    """RN-072 — a propriedade que importa: a união das páginas é a lista inteira."""
    lista = ordenacao.ordenar_para_lista(_muitos(70), cenario.HOJE)
    vistos: list[Devedor] = []
    cursor: str | None = None
    while True:
        pagina, cursor = ordenacao.paginar(lista, cursor, cenario.HOJE)
        vistos.extend(pagina)
        if cursor is None:
            break
    assert tuple(vistos) == lista


def test_ultima_pagina_nao_devolve_cursor() -> None:
    """RN-072 — cursor nulo é o sinal de fim para o app parar de pedir."""
    lista = ordenacao.ordenar_para_lista(_muitos(30), cenario.HOJE)
    _, cursor = ordenacao.paginar(lista, None, cenario.HOJE)
    assert cursor is None


def test_lista_vazia_devolve_pagina_vazia() -> None:
    """Estado vazio de `1f`."""
    pagina, cursor = ordenacao.paginar((), None, cenario.HOJE)
    assert pagina == ()
    assert cursor is None


def test_devedor_do_cursor_sair_da_lista_nao_esconde_o_resto() -> None:
    """RN-072 — o buraco que o cursor por id abria.

    Entre a primeira e a segunda página, o devedor apontado pelo cursor quita e sai da lista
    (RN-070). Com cursor por id, a paginação encerrava ali e escondia os 39 seguintes.
    """
    lista = ordenacao.ordenar_para_lista(_muitos(70), cenario.HOJE)
    primeira, cursor = ordenacao.paginar(lista, None, cenario.HOJE)
    assert cursor is not None

    sumiu = primeira[-1].identificador
    depois = tuple(d for d in lista if d.identificador != sumiu)

    segunda, _ = ordenacao.paginar(depois, cursor, cenario.HOJE)
    assert len(segunda) == ordenacao.TAMANHO_DA_PAGINA
    assert segunda[0] == lista[len(primeira)]


def test_cursor_corrompido_recomeca_a_lista_em_vez_de_estourar() -> None:
    """RN-072 — cursor inválido é entrada do cliente; não pode virar 500."""
    lista = ordenacao.ordenar_para_lista(_muitos(5), cenario.HOJE)
    pagina, cursor = ordenacao.paginar(lista, "isto-nao-e-um-cursor", cenario.HOJE)
    assert pagina == lista
    assert cursor is None
    assert ordenacao.decodificar_cursor("!!!") is None


def test_cursor_com_fuso_tambem_recomeca_a_lista() -> None:
    """RN-072 — o `TypeError` mais longe daqui é 500 na tela de Início.

    A chave de ordenação guarda o instante **sem** fuso. Um cursor forjado com offset passava na
    decodificação e só estourava dentro do `sorted`, comparando naive com aware — longe da
    entrada, e como erro de servidor.
    """
    forjado = base64.urlsafe_b64encode(
        b"1|0|2030-01-01|2026-08-01|2026-08-01T00:00:00+00:00|" + b"0" * 32
    ).decode("ascii")

    assert ordenacao.decodificar_cursor(forjado) is None

    lista = ordenacao.ordenar_para_lista(_muitos(5), cenario.HOJE)
    pagina, cursor = ordenacao.paginar(lista, forjado, cenario.HOJE)
    assert pagina == lista
    assert cursor is None
