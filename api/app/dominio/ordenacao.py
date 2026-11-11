"""Ordem e paginação da lista do Início (RN-070 a RN-072).

Atrasados primeiro, depois por data do próximo vencimento. A ordem precisa ser **total** — sem
empate possível — e o cursor precisa ser a **chave inteira**, não o id.

Cursor por id tem um buraco silencioso: se o devedor do cursor sair da lista entre duas páginas
(quitou a dívida, RN-070), o id some e a paginação encerra sem avisar, escondendo todo o resto.
Guardando a chave, a próxima página é "tudo que vem depois desta posição", exista aquele devedor
ou não.
"""

from __future__ import annotations

import base64
import binascii
from datetime import date, datetime

from app.dominio.modelos import Devedor, StatusDivida
from app.dominio.relogio import INSTANTE_MINIMO

#: Tamanho da página da lista (RN-072).
TAMANHO_DA_PAGINA = 30

#: Chave: (atrasado?, sem vencimento?, vencimento, primeiro empréstimo, criação, id).
#: O segundo campo separa "não tem vencimento" de "tem vencimento muito distante" — sentinela de
#: data colidiria com uma data real no teto do calendário.
#: O empréstimo entra antes da criação porque é o que o usuário vê no card: entre duas pessoas
#: sem data combinada, aparece antes quem pegou emprestado antes.
Chave = tuple[int, int, date, date, datetime, str]

_SEM_DATA = date.min


def chave_de_ordenacao(devedor: Devedor, hoje: date) -> Chave:
    """Chave total e estável (RN-071)."""
    atrasado = devedor.status(hoje) is StatusDivida.ATRASADA
    vencimento = devedor.proximo_vencimento()
    return (
        0 if atrasado else 1,
        1 if vencimento is None else 0,
        vencimento or _SEM_DATA,
        devedor.primeiro_emprestimo or _SEM_DATA,
        devedor.criado_em.replace(tzinfo=None),
        str(devedor.identificador),
    )


def _codificar(chave: Chave) -> str:
    bruto = "|".join(
        [
            str(chave[0]),
            str(chave[1]),
            chave[2].isoformat(),
            chave[3].isoformat(),
            chave[4].isoformat(),
            chave[5],
        ]
    )
    return base64.urlsafe_b64encode(bruto.encode("utf-8")).decode("ascii")


def decodificar_cursor(cursor: str) -> Chave | None:
    """Devolve `None` para cursor corrompido — a lista recomeça em vez de estourar 500."""
    try:
        bruto = base64.urlsafe_b64decode(cursor.encode("ascii")).decode("utf-8")
        atraso, sem_venc, vencimento, emprestimo, criacao, identificador = bruto.split("|")
        instante = datetime.fromisoformat(criacao)
        if instante.tzinfo is not None:
            # A chave grava o instante **sem** fuso (`criado_em.replace(tzinfo=None)`), e comparar
            # um com fuso contra um sem estoura `TypeError` lá na frente, dentro do `sorted` —
            # longe daqui e como 500 na tela de Início. Um cursor com offset é cursor forjado:
            # vale a mesma resposta de qualquer outro corrompido.
            return None
        return (
            int(atraso),
            int(sem_venc),
            date.fromisoformat(vencimento),
            date.fromisoformat(emprestimo),
            instante,
            identificador,
        )
    except (ValueError, binascii.Error, UnicodeDecodeError):
        return None


def ordenar_para_lista(devedores: tuple[Devedor, ...], hoje: date) -> tuple[Devedor, ...]:
    """Só quem tem saldo em aberto; quitados vão para `11c` (RN-070)."""
    abertos = [d for d in devedores if not d.quitado and d.dividas]
    return tuple(sorted(abertos, key=lambda d: chave_de_ordenacao(d, hoje)))


def ordenar_quitados(devedores: tuple[Devedor, ...]) -> tuple[Devedor, ...]:
    """Tela `11c` — quem já acertou, do mais recente para o mais antigo."""
    quitados = [d for d in devedores if d.quitado]
    return tuple(
        sorted(
            quitados,
            # `52k` — no mesmo dia, quem quitou por último vem primeiro: o cartão com o
            # "Desfazer quitação" fica no topo do mês.
            key=lambda d: (d.quitado_em or date.min, _ultima_anotacao(d), str(d.identificador)),
            reverse=True,
        )
    )


def _ultima_anotacao(devedor: Devedor) -> datetime:
    momentos = [
        p.criado_em for d in devedor.dividas for p in d.pagamentos if p.vale and p.criado_em
    ]
    return max(momentos, default=INSTANTE_MINIMO)


def paginar(
    devedores: tuple[Devedor, ...],
    cursor: str | None,
    hoje: date,
    tamanho: int = TAMANHO_DA_PAGINA,
) -> tuple[tuple[Devedor, ...], str | None]:
    """Fatia uma lista já ordenada e devolve o cursor da próxima página (RN-072).

    Retoma por **posição na ordem**, não por identidade: nada se perde quando um devedor sai da
    lista entre duas páginas.
    """
    inicio = 0
    if cursor is not None:
        anterior = decodificar_cursor(cursor)
        if anterior is not None:
            inicio = sum(1 for d in devedores if chave_de_ordenacao(d, hoje) <= anterior)

    pagina = devedores[inicio : inicio + tamanho]
    tem_mais = inicio + len(pagina) < len(devedores)
    proximo = _codificar(chave_de_ordenacao(pagina[-1], hoje)) if pagina and tem_mais else None
    return pagina, proximo
