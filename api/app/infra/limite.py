"""Limite de tentativas por origem (RN-165).

Senha de seis caracteres sem limite é senha adivinhada, e cada tentativa custa um Argon2 inteiro
de CPU — o que transforma o próprio `/auth/login` em alvo de negação de serviço. O que está aqui
é a contagem, sem HTTP nenhum: janela deslizante em memória, uma fila de instantes por chave.

Memória basta porque a API roda numa instância só. Com mais de uma, isto vira contagem
compartilhada (Redis) — e o formato da chave e da janela continua valendo.
"""

from __future__ import annotations

from collections import OrderedDict, deque
from dataclasses import dataclass, field


@dataclass(frozen=True, slots=True)
class Teto:
    """Quantas tentativas cabem na janela, e de quantos segundos ela é."""

    tentativas: int
    janela_em_segundos: float


#: De quantas em quantas chamadas a poda roda. Varrer a cada requisição custaria mais que o
#: próprio limite; deixar de varrer é o vazamento.
_A_CADA = 256

#: Quantas origens cabem na memória ao mesmo tempo.
#:
#: A poda por tempo não basta: dentro da janela nada é liberado, e quem quer encher a memória
#: manda tráfego, não espera. Cheio, o balde descarta a contagem mais antiga — que é a de quem
#: menos recentemente tentou, e portanto a menos útil. Quem está martelando agora continua
#: contado, que é o que o teto precisa garantir.
_CHAVES_MAXIMAS = 10_000

#: A maior janela em uso hoje (5 minutos, de "esqueci minha senha" e da redefinição). A poda
#: nunca descarta contagem mais nova que isto, mesmo quando chamada por uma rota de janela curta.
_JANELA_MAXIMA = 300.0


@dataclass
class Limitador:
    """Conta tentativas por chave — normalmente `(rota, origem)`.

    O instante vem de fora: quem chama passa um relógio monotônico, e o teste passa o seu.
    """

    _quando: OrderedDict[str, deque[float]] = field(default_factory=OrderedDict)
    _desde_a_poda: int = 0

    def permitir(self, chave: str, teto: Teto, agora: float) -> bool:
        """Registra a tentativa e diz se ela cabe. Fora da janela, o histórico é descartado.

        A poda das **outras** chaves acontece aqui também, de tempos em tempos: com uma entrada
        por origem e nada que apague, a memória cresce pela vida do processo, e basta rotacionar
        endereços IPv6 para enchê-la de propósito. Varrer só a própria chave não resolve — quem
        enche nunca volta.
        """
        self._podar(teto, agora)

        marcas = self._quando.setdefault(chave, deque())
        limite = agora - teto.janela_em_segundos
        while marcas and marcas[0] <= limite:
            marcas.popleft()

        # A chave vai para o fim da fila em toda visita, inclusive na recusada: quem está
        # martelando agora é o último que pode ser descartado por antiguidade — descartá-lo
        # abriria vaga no meio do ataque.
        self._quando.move_to_end(chave)
        while len(self._quando) > _CHAVES_MAXIMAS:
            self._quando.popitem(last=False)

        if len(marcas) >= teto.tentativas:
            # A tentativa recusada **não** entra na fila: senão quem insiste sem parar nunca
            # sairia do bloqueio, e o limite viraria banimento.
            return False

        marcas.append(agora)
        return True

    def _podar(self, teto: Teto, agora: float) -> None:
        """Descarta as chaves cuja última tentativa já saiu de qualquer janela em uso.

        Roda a cada `_A_CADA` chamadas para não pagar uma varredura por requisição. A janela de
        referência é a maior em uso, para não descartar contagem que ainda vale.
        """
        self._desde_a_poda += 1
        if self._desde_a_poda < _A_CADA:
            return

        self._desde_a_poda = 0
        limite = agora - max(teto.janela_em_segundos, _JANELA_MAXIMA)
        mortas = [
            chave for chave, marcas in self._quando.items() if not marcas or marcas[-1] <= limite
        ]
        for chave in mortas:
            del self._quando[chave]

    def quantas_chaves(self) -> int:
        """Quantas origens estão sendo lembradas agora — o que o teste de memória observa."""
        return len(self._quando)

    def esquecer(self, chave: str) -> None:
        """Zera o histórico de uma chave: quem acertou a senha não paga pelas tentativas que
        errou antes — e é o que impede um escritório inteiro atrás do mesmo IP de se trancar
        fora depois de alguns enganos."""
        self._quando.pop(chave, None)
