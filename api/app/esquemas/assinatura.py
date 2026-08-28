"""Contrato da validação de compra (`2a`, `12b`)."""

from __future__ import annotations

from pydantic import BaseModel, Field


class PedidoDeCompra(BaseModel):
    """O que o Play devolve ao app depois da compra. A validação é toda no servidor (RN-140)."""

    token_de_compra: str = Field(min_length=1, max_length=2000)
    produto: str = Field(min_length=1, max_length=80)
