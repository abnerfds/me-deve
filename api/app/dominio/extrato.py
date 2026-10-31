"""O extrato do Resumo (`45a`) — o que aconteceu, mês a mês.

O extrato é **fato, não estado** (t45): cada dívida entra no dia em que foi emprestada e cada
pagamento no dia em que foi pago. "Pagou tudo" é o pagamento depois do qual a pessoa não devia
mais nada. Pagamento desfeito (RN-032) some do extrato e não conta para o que veio depois dele.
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
    #: Só do pagamento — "Pagou tudo" quando, depois dele, a pessoa não devia mais nada.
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
        movimentos.extend(_pagamentos(devedor))
    return movimentos


def _pagamentos(devedor: Devedor) -> list[Movimento]:
    """Uma linha por **pagamento**, e não por parcela.

    Um pagamento que cobre mais de uma dívida é gravado em parcelas, uma por dívida, todas com o
    mesmo dia, a mesma origem e o mesmo instante. Elas se juntam de novo aqui: listadas soltas,
    "paguei R$ 150" virava duas linhas, e uma delas dizia "Pagou tudo" para quem ainda devia.
    O instante vai ao segundo porque as parcelas gravadas antes do instante em comum diferem
    por microssegundos.
    """
    grupos: dict[tuple[date, datetime, str], list[tuple[UUID, int, str]]] = {}
    for divida in devedor.dividas:
        for pagamento in divida.pagamentos:
            if not pagamento.vale:
                continue
            instante = (pagamento.criado_em or INSTANTE_MINIMO).replace(microsecond=0)
            chave = (pagamento.pago_em, instante, pagamento.origem)
            grupos.setdefault(chave, []).append(
                (divida.identificador, pagamento.valor_centavos, str(pagamento.identificador))
            )

    pago: dict[UUID, int] = {}
    movimentos: list[Movimento] = []
    for (dia, instante, _origem), parcelas in sorted(grupos.items()):
        for divida_id, centavos, _ in parcelas:
            pago[divida_id] = pago.get(divida_id, 0) + centavos
        # "Pagou tudo": depois deste pagamento a pessoa não devia mais nada do que já tinha
        # pegado até aquele dia.
        quitou = all(
            pago.get(d.identificador, 0) == d.valor_centavos
            for d in devedor.dividas
            if d.emprestado_em <= dia
        )
        movimentos.append(
            Movimento(
                pagamento=True,
                data=dia,
                devedor_id=devedor.identificador,
                nome=devedor.nome,
                valor_centavos=sum(c for _, c, _ in parcelas),
                vence_em=None,
                quitou=quitou,
                anotado_em=instante,
                identificador=min(i for _, _, i in parcelas),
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
