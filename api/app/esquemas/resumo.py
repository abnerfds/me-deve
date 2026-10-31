"""Contrato da tela Resumo (`1k`)."""

from __future__ import annotations

from datetime import date

from pydantic import BaseModel


class MesDoGrafico(BaseModel):
    """Uma barra de "Recebi por mês"."""

    ano: int
    mes: int
    rotulo: str
    recebido_centavos: int
    recebido_formatado: str


class DevedorAtrasado(BaseModel):
    """Uma linha de "Quem está atrasado", com o botão "Cobrar →"."""

    id: str
    nome: str
    inicial: str
    saldo_centavos: int
    saldo_formatado: str
    dias_de_atraso: int


class Resumo(BaseModel):
    recebido_no_mes_centavos: int
    recebido_no_mes_formatado: str
    mes_corrente: str
    melhor_mes: bool
    devedores_ativos: int
    devedores_atrasados: int
    total_emprestado_centavos: int
    total_emprestado_formatado: str
    total_recebido_centavos: int
    total_recebido_formatado: str
    total_aberto_centavos: int
    total_aberto_formatado: str
    percentual_recebido: int
    grafico: list[MesDoGrafico]
    atrasados: list[DevedorAtrasado]
    total_atrasado_centavos: int
    percentual_atrasado_do_aberto: int


class MovimentoDoExtrato(BaseModel):
    """Uma linha do extrato (`45a`): uma dívida nova ou um pagamento."""

    pagamento: bool
    data: date
    devedor_id: str
    nome: str
    valor_centavos: int
    valor_formatado: str
    #: Só da dívida nova — "Emprestei · vence 11/11". Sem data, a linha diz só "Emprestei".
    vence_em: date | None = None
    #: Só do pagamento — "Pagou tudo" quando ele zerou a dívida; senão "Pagou parte".
    quitou: bool = False


class MesDoExtrato(BaseModel):
    """Um mês do extrato: o chip, a barra de "Recebi por mês" e o cabeçalho."""

    ano: int
    mes: int
    #: "out" — o chip e o eixo do gráfico.
    rotulo: str
    #: "outubro" — "Recebi em outubro" e o cabeçalho "Outubro".
    nome: str
    recebido_centavos: int
    recebido_formatado: str
    emprestado_centavos: int
    emprestado_formatado: str
    pagamentos: int
    dividas_novas: int
    movimentos: list[MovimentoDoExtrato]


class Extrato(BaseModel):
    """`45a` — o Resumo novo: o total, a linha de atraso e os meses, do mais novo ao primeiro."""

    total_aberto_centavos: int
    total_aberto_formatado: str
    total_atrasado_centavos: int
    total_atrasado_formatado: str
    devedores_atrasados: int
    meses: list[MesDoExtrato]
