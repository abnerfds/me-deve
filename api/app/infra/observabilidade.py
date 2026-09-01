"""O que fica visível depois do deploy.

A suíte cobre até o momento de subir; o resto da garantia é conseguir enxergar o que está
acontecendo em produção. `docs/estrategia-de-testes.html`, seção 09, nomeia quatro pontos, e três
deles moram no servidor: taxa de erro por endpoint, falha de ferramenta do Téo e latência do loop.

O formato é uma linha de JSON por evento, no logger `medeve`. É o mínimo que qualquer coletor lê
sem configuração: quem calcula taxa e desvio é o painel, não a aplicação — alertar em número fixo
dentro do código envelheceria na primeira mudança de tráfego.
"""

from __future__ import annotations

import json
import logging
from typing import Any

_log = logging.getLogger("medeve")


def registrar(evento: str, **campos: Any) -> None:
    """Uma linha de JSON com o nome do evento e o que interessa medir.

    Nada de dado de usuário: nem e-mail, nem nome, nem valor — o que sai daqui vai para um lugar
    com outra política de acesso que o banco (RN-164).
    """
    _log.info(json.dumps({"evento": evento, **campos}, ensure_ascii=False, sort_keys=True))


def gritar(evento: str, **campos: Any) -> None:
    """O que é bug de código, não condição de operação: sai em `error`, para acordar alguém."""
    _log.error(json.dumps({"evento": evento, **campos}, ensure_ascii=False, sort_keys=True))
