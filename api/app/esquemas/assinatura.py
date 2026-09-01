"""Contrato da validação de compra (`2a`, `12b`)."""

from __future__ import annotations

from pydantic import BaseModel, Field


class PedidoDeCompra(BaseModel):
    """O que o Play devolve ao app depois da compra. A validação é toda no servidor (RN-140)."""

    #: O token que o Google Play devolve na compra.
    #:
    #: A forma é fechada porque este valor entra no **caminho** da URL consultada no Google, com
    #: a credencial da conta de serviço do servidor: um token com `/` ou `..` faria a API pedir
    #: outro endpoint — sondar outros pacotes e SKUs visíveis a essa conta. O Play emite tokens
    #: em base64url, e é isso que se aceita.
    token_de_compra: str = Field(min_length=1, max_length=2000, pattern=r"^[A-Za-z0-9_.\-]+$")
    produto: str = Field(min_length=1, max_length=80)
