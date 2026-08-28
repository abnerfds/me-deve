"""Contrato da tela Resumo (`1k`)."""

from __future__ import annotations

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
