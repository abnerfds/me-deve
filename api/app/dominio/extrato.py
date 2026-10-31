"""O extrato do Resumo (`45a`) — o que aconteceu, mês a mês.

O extrato é **fato, não estado** (t45): cada dívida entra no dia em que foi emprestada e cada
pagamento no dia em que foi pago. "Pagou tudo" é o pagamento que zerou a dívida naquele momento.
Pagamento desfeito (RN-032) some do extrato e não conta para o que veio depois dele.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from uuid import UUID

from app.dominio.modelos import Devedor
from app.dominio.relogio import INSTANTE_MINIMO


@dataclass(frozen=True, slots=True)
class Movimento:
    """Uma linha do extrato: uma dívida nova ou um pagamento."""

    pagamento: bool
    data: date
    devedor_id: UUID
    nome: str
    valor_centavos: int
    #: Só da dívida nova — "Emprestei · vence 11/11".
    vence_em: date | None
    #: Só do pagamento — "Pagou tudo" quando ele zerou a dívida.
    quitou: bool
    #: Desempate dentro do mesmo dia: quem foi anotado por último aparece primeiro.
    anotado_em: datetime
    identificador: str


@dataclass(frozen=True, slots=True)
class Mes:
    ano: int
    mes: int
    recebido_centavos: int
    emprestado_centavos: int
    pagamentos: int
    dividas_novas: int
    #: Mais novo primeiro.
    movimentos: tuple[Movimento, ...]


def _movimentos(devedores: tuple[Devedor, ...]) -> list[Movimento]:
    movimentos: list[Movimento] = []
    for devedor in devedores:
        for divida in devedor.dividas:
            movimentos.append(
                Movimento(
                    pagamento=False,
                    data=divida.emprestado_em,
                    devedor_id=devedor.identificador,
                    nome=devedor.nome,
                    valor_centavos=divida.valor_centavos,
                    vence_em=divida.vence_em,
                    quitou=False,
                    anotado_em=divida.criada_em or INSTANTE_MINIMO,
                    identificador=str(divida.identificador),
                )
            )
            pago = 0
            validos = sorted(
                (p for p in divida.pagamentos if p.vale),
                key=lambda p: (p.pago_em, p.criado_em or INSTANTE_MINIMO, str(p.identificador)),
            )
            for pagamento in validos:
                pago += pagamento.valor_centavos
                movimentos.append(
                    Movimento(
                        pagamento=True,
                        data=pagamento.pago_em,
                        devedor_id=devedor.identificador,
                        nome=devedor.nome,
                        valor_centavos=pagamento.valor_centavos,
                        vence_em=None,
                        quitou=pago == divida.valor_centavos,
                        anotado_em=pagamento.criado_em or INSTANTE_MINIMO,
                        identificador=str(pagamento.identificador),
                    )
                )
    return movimentos


def _recuar(ano: int, mes: int) -> tuple[int, int]:
    return (ano - 1, 12) if mes == 1 else (ano, mes - 1)


def montar(devedores: tuple[Devedor, ...], hoje: date) -> tuple[Mes, ...]:
    """Os meses do mais novo ao primeiro com movimento — **inclusive os vazios**.

    O mês vazio existe de verdade (`45m`): o chip dele acende e a tela diz "Nada aconteceu em
    julho". Sem nenhum movimento não há mês nenhum, e a tela é a da conta nova (`45k`).
    """
    movimentos = _movimentos(devedores)
    if not movimentos:
        return ()

    por_mes: dict[tuple[int, int], list[Movimento]] = {}
    for movimento in movimentos:
        por_mes.setdefault((movimento.data.year, movimento.data.month), []).append(movimento)

    # Uma data adiante de hoje (anotada com o relógio do aparelho adiantado) não pode sumir: o
    # extrato começa no mês dela.
    ano, mes = max((hoje.year, hoje.month), *por_mes)
    primeiro = min(por_mes)
    meses: list[Mes] = []
    while (ano, mes) >= primeiro:
        do_mes = sorted(
            por_mes.get((ano, mes), []),
            key=lambda m: (m.data, m.anotado_em, m.identificador),
            reverse=True,
        )
        pagamentos = [m for m in do_mes if m.pagamento]
        dividas = [m for m in do_mes if not m.pagamento]
        meses.append(
            Mes(
                ano=ano,
                mes=mes,
                recebido_centavos=sum(m.valor_centavos for m in pagamentos),
                emprestado_centavos=sum(m.valor_centavos for m in dividas),
                pagamentos=len(pagamentos),
                dividas_novas=len(dividas),
                movimentos=tuple(do_mes),
            )
        )
        ano, mes = _recuar(ano, mes)
    return tuple(meses)
