"""Formato único de erro da API.

Toda recusa — regra de negócio, validação de payload, recurso ausente, prazo vencido ou plano —
sai com estes três campos. Uma forma só significa um caminho só de tratamento no app: a
mensagem aparece embaixo do campo que `campo` indica (`11b`).
"""

from __future__ import annotations

from pydantic import BaseModel, Field


class ErroDaApi(BaseModel):
    mensagem: str = Field(description="Texto exibido ao usuário, já em português")
    campo: str | None = Field(
        default=None, description="Campo do formulário ao qual a mensagem se prende"
    )
    regra: str | None = Field(
        default=None, description="Identificador da regra em docs/regras-de-negocio.md"
    )
