"""Limite de tentativas por origem (RN-165).

Senha de seis caracteres sem limite é senha adivinhada, e cada tentativa custa um Argon2 inteiro
de CPU — o que transforma o próprio `/auth/login` em alvo de negação de serviço. O que está aqui
é a contagem, sem HTTP nenhum: janela deslizante em memória, uma fila de instantes por chave.

Memória basta porque a API roda numa instância só. Com mais de uma, isto vira contagem
compartilhada (Redis) — e o formato da chave e da janela continua valendo.
"""

from __future__ import annotations

from collections import defaultdict, deque
from dataclasses import dataclass, field


@dataclass(frozen=True, slots=True)
class Teto:
    """Quantas tentativas cabem na janela, e de quantos segundos ela é."""

    tentativas: int
    janela_em_segundos: float


@dataclass
class Limitador:
    """Conta tentativas por chave — normalmente `(rota, origem)`.

    O instante vem de fora: quem chama passa um relógio monotônico, e o teste passa o seu.
    """

    _quando: dict[str, deque[float]] = field(default_factory=lambda: defaultdict(deque))

    def permitir(self, chave: str, teto: Teto, agora: float) -> bool:
        """Registra a tentativa e diz se ela cabe. Fora da janela, o histórico é descartado."""
        marcas = self._quando[chave]
        limite = agora - teto.janela_em_segundos
        while marcas and marcas[0] <= limite:
            marcas.popleft()

        if len(marcas) >= teto.tentativas:
            # A tentativa recusada **não** entra na fila: senão quem insiste sem parar nunca
            # sairia do bloqueio, e o limite viraria banimento.
            return False

        marcas.append(agora)
        return True

    def esquecer(self, chave: str) -> None:
        """Zera o histórico de uma chave — o que o login bem-sucedido faz com o IP de quem
        acertou a senha."""
        self._quando.pop(chave, None)
