"""Contratos da conversa com o Téo (`3b`, `4b`, `4c`, `4d`, `4f`).

Os blocos são **um** modelo com um campo `tipo`, não uma união. O gerador de client Dart traduz
`oneOf` para `Object`, e o app perderia a tipagem justamente na tela mais dinâmica do produto.
"""

from __future__ import annotations

from pydantic import BaseModel, Field

from app.esquemas.devedores import DevedorNaLista
from app.esquemas.resumo import Resumo


class CampoDaProposta(BaseModel):
    """Uma linha do card "Entendi assim — confere?" (`4b`)."""

    rotulo: str
    valor: str

    #: "dos contatos", "não informado" — a nota cinza ao lado do valor.
    nota: str | None = None


class MesExportado(BaseModel):
    """`4d` — qual mês o card verde manda compartilhar.

    O PDF não viaja dentro do bloco: a conversa fica guardada, e um base64 de arquivo em cada
    mensagem inchava o histórico. O toque busca o arquivo na hora.
    """

    ano: int
    mes: int


class BlocoDaConversa(BaseModel):
    """Um pedaço da resposta do Téo. O app desenha conforme `tipo`."""

    #: `texto`, `devedor`, `resumo`, `feito`, `proposta` ou `confirmacao`.
    tipo: str

    #: `texto` — a fala do Téo, já formatada em reais.
    texto: str | None = None

    #: `devedor` — o card de `3b`, com as ações "Cobrar no WhatsApp" e "Ver detalhe".
    #: `feito` — quem o card verde abre quando a ação é "Ver na lista" (`4b`).
    devedor: DevedorNaLista | None = None

    #: `resumo` — os números do mês e o gráfico de `4d`.
    resumo: Resumo | None = None

    #: `feito` — "Rafael Costa quitado" / "R$ 200 recebidos no total" (`4c`).
    titulo: str | None = None
    detalhe: str | None = None

    #: `feito` — o que "Desfazer" chama (RN-173, RN-120). Nulo quando não dá para desfazer.
    journal_id: str | None = None

    #: `proposta` e `confirmacao` — o que o toque no card executa (RN-171).
    proposta_id: str | None = None
    campos: list[CampoDaProposta] = Field(default_factory=list)

    #: O rótulo da ação à direita: "Ver na lista" (`4b`), "Compartilhar" (`4d`) ou o que o card
    #: de proposta escreve no botão. Nulo no `feito` que só dá para desfazer — aí o app escreve
    #: "Desfazer" (RN-173).
    rotulo_da_acao: str | None = None

    #: `feito` — o mês que "Compartilhar" vai buscar em `/exportacoes/mensal.pdf` (`4d`).
    exportacao: MesExportado | None = None

    #: `confirmacao` — "Isso apaga a dívida de R$ 380 da Ana e o histórico dela."
    aviso: str | None = None


class MensagemDaConversa(BaseModel):
    """Uma fala do histórico (`3b`): a da pessoa ou a do Téo."""

    id: str
    papel: str
    texto: str
    blocos: list[BlocoDaConversa] = Field(default_factory=list)


class PedidoDeMensagem(BaseModel):
    """O que a pessoa disse — ditado em `3c` ou digitado em `12c`."""

    texto: str = Field(min_length=1, max_length=1000)


class RespostaDoTeo(BaseModel):
    """A resposta pronta para desenhar."""

    mensagem_id: str
    blocos: list[BlocoDaConversa]

    #: Quantos comandos grátis ainda restam hoje (RN-144). Nulo em quem é Pro: não há limite.
    comandos_gratis_restantes: int | None = None

    #: A cota do dia, que vem daqui para o app poder escrever "1 de 3" sem repetir o número.
    comandos_gratis_por_dia: int
    pro: bool


class HistoricoDoTeo(BaseModel):
    """O que `3b` mostra ao abrir."""

    mensagens: list[MensagemDaConversa]
    comandos_gratis_restantes: int | None = None
    comandos_gratis_por_dia: int
    pro: bool
