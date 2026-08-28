"""Erros de regra de negócio.

Cada erro carrega o identificador da regra de `docs/regras-de-negocio.md` que foi violada e a
mensagem exata que o usuário vê, definida na seção 9 daquele documento.
"""

from __future__ import annotations


class ErroDeRegra(Exception):
    """Violação de uma regra de negócio.

    `regra` é o identificador `RN-xxx`; `mensagem` é o texto que o app exibe embaixo do campo.
    `campo` diz a qual campo do formulário a mensagem se prende (`None` quando é do formulário
    inteiro).
    """

    def __init__(self, regra: str, mensagem: str, campo: str | None = None) -> None:
        super().__init__(mensagem)
        self.regra = regra
        self.mensagem = mensagem
        self.campo = campo


class NaoEncontrado(Exception):
    """Recurso inexistente — ou pertencente a outro usuário.

    RN-091: as duas situações respondem 404. Quem chama nunca distingue os casos, para não
    confirmar a existência de um recurso alheio.
    """


class ForaDoPrazo(Exception):
    """Ação de desfazer chamada depois da janela de 5 minutos, ou já revertida (RN-121, RN-122)."""


class PrecisaSerPro(Exception):
    """Recurso exclusivo de assinante (RN-144, RN-145).

    A regra vem junto porque as duas portas levam a telas diferentes: RN-145 abre o convite do
    plano a partir da exportação (`11f`), RN-144 abre `4f`, com o contador de comandos grátis.
    """

    def __init__(
        self, regra: str = "RN-145", mensagem: str = "Isso faz parte do Me Deve Pro."
    ) -> None:
        super().__init__(mensagem)
        self.regra = regra
        self.mensagem = mensagem


class ServicoIndisponivel(Exception):
    """Um serviço de fora não respondeu (Google Play, provedor do modelo).

    Vira 503, não 500: o pedido pode ser repetido, e nada do que já existe é revogado por causa
    de uma indisponibilidade alheia.
    """
