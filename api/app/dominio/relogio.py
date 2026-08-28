"""Relógio injetado (RN-061).

`datetime.now()` é proibido dentro do domínio. Quem precisa saber a hora recebe um `Relogio`.
O fuso de referência é America/Sao_Paulo (RN-060): "hoje" é o dia civil daqui, não o de UTC.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from typing import Protocol
from zoneinfo import ZoneInfo

FUSO = ZoneInfo("America/Sao_Paulo")

#: Início do calendário, com fuso — sentinela para ordenar quando a data de criação falta.
INSTANTE_MINIMO = datetime.min.replace(tzinfo=FUSO)


class Relogio(Protocol):
    """Fonte de tempo do domínio."""

    def agora(self) -> datetime:
        """Instante atual, sempre com timezone."""

    def hoje(self) -> date:
        """Dia civil corrente em America/Sao_Paulo (RN-063)."""


class RelogioDoSistema:
    """Relógio real. Só é montado na fronteira de composição da aplicação."""

    def agora(self) -> datetime:
        return datetime.now(FUSO)

    def hoje(self) -> date:
        return self.agora().date()


@dataclass(frozen=True)
class RelogioFixo:
    """Relógio parado num instante. Usado nos testes e no cenário canônico do design."""

    instante: datetime

    def __post_init__(self) -> None:
        """RN-060 — datetime ingênuo faria `hoje()` depender do fuso da máquina que roda o teste."""
        if self.instante.tzinfo is None:
            raise ValueError("RelogioFixo exige um datetime com timezone")

    def agora(self) -> datetime:
        return self.instante.astimezone(FUSO)

    def hoje(self) -> date:
        return self.agora().date()
