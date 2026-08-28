"""Um provedor de mentira, roteirizado — nenhum teste fala com o Gemini.

O roteiro é uma fila de respostas. Cada chamada consome uma; acabando a fila, o provedor
responde um texto neutro, que é o que um modelo faria depois de receber o resultado da última
ferramenta.
"""

from __future__ import annotations

from collections.abc import Sequence
from typing import Any

from app.teo.provedor import ChamadaDeFerramenta, ErroDoProvedor, RespostaDoModelo, Turno

TEXTO_PADRAO = "Pronto!"


class ProvedorRoteirizado:
    """Guarda o que recebeu, para o teste conferir instrução, histórico e ferramentas."""

    def __init__(self, *respostas: RespostaDoModelo | Exception) -> None:
        self.roteiro: list[RespostaDoModelo | Exception] = list(respostas)
        self.chamadas: list[tuple[str, list[Turno], list[dict[str, Any]]]] = []

    def responder_com(self, *respostas: RespostaDoModelo | Exception) -> None:
        """Reprograma o roteiro no meio do teste."""
        self.roteiro = list(respostas)

    async def responder(
        self,
        instrucao: str,
        turnos: Sequence[Turno],
        ferramentas: Sequence[dict[str, Any]],
    ) -> RespostaDoModelo:
        self.chamadas.append((instrucao, list(turnos), list(ferramentas)))
        if not self.roteiro:
            return RespostaDoModelo(texto=TEXTO_PADRAO)
        proxima = self.roteiro.pop(0)
        if isinstance(proxima, Exception):
            raise proxima
        return proxima


def chamar(ferramenta: str, /, **argumentos: Any) -> RespostaDoModelo:
    """Açúcar: uma resposta que só pede uma ferramenta.

    O nome da ferramenta é posicional só: `nome` é argumento de quase toda ferramenta do Téo.
    """
    return RespostaDoModelo(chamadas=(ChamadaDeFerramenta(ferramenta, argumentos),))


def falar(texto: str) -> RespostaDoModelo:
    return RespostaDoModelo(texto=texto)


def falhar(mensagem: str = "sem resposta") -> ErroDoProvedor:
    return ErroDoProvedor(mensagem)
