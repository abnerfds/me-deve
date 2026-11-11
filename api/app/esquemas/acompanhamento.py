"""Contratos do acompanhamento pelos dois lados (RN-185 a RN-199).

Quem deve tem esquemas **próprios**, sem reaproveitar os do dono (RN-192): nenhum campo
esquecido leva a observação, o nome que quem emprestou deu à pessoa ou o id interno do devedor.
"""

from __future__ import annotations

import uuid
from datetime import date, datetime

from pydantic import BaseModel, field_validator


class EstadoDoAcompanhamento(BaseModel):
    """A linha de `47a` nos estados de `47b`, e o que `47e` e `47f` abrem a partir dela."""

    #: `nenhum`, `convidado` ou `ativo` (RN-193).
    estado: str
    #: Só no `ativo`: o nome da **conta** que aceitou, nunca o apelido da lista.
    nome_da_conta: str | None = None
    desde: datetime | None = None
    #: `47f` — outras pessoas da lista que a mesma conta também acompanha.
    tambem_acompanha: list[str] = []
    #: Só no `convidado`: `email` ou `link`. O endereço digitado não volta (RN-187).
    convite_por: str | None = None
    convite_enviado_em: datetime | None = None
    convite_vale_ate: datetime | None = None
    #: `nenhum` com lembrança: "O último convite expirou em 16/11".
    ultimo_convite_expirou_em: datetime | None = None
    #: `nenhum` com lembrança: "Carlos Henrique Souza não acompanha mais desde 12/11".
    encerrado_nome: str | None = None
    encerrado_em: datetime | None = None
    #: `47i` — o teto diário de convites por e-mail já foi atingido (RN-191).
    convites_por_email_esgotados: bool = False


class PedidoDeConvite(BaseModel):
    """`47c` — com e-mail, o convite vai por e-mail; sem, é um link para compartilhar."""

    email: str | None = None


class ConviteCriado(BaseModel):
    """`47d` e a folha de compartilhar. O link só volta no convite por link."""

    por: str
    vale_ate: datetime
    link: str | None = None


#: RN-188 — o que o link do e-mail leva antes do token. O token (`token_urlsafe`) nunca tem ".".
MARCA_DO_EMAIL = "e."


class PedidoSobreConvite(BaseModel):
    """O convite que a pessoa abriu: pelo link (token) ou pela notificação (id)."""

    token: str | None = None
    convite_id: uuid.UUID | None = None

    @field_validator("token")
    @classmethod
    def _sem_a_marca_do_email(cls, token: str | None) -> str | None:
        """RN-188 — o link do e-mail leva `e.` antes do token, para o app saber, antes do login,
        que o convite veio por e-mail (`49c`). O app e a página repassam o fragmento como veio."""
        return token.removeprefix(MARCA_DO_EMAIL) if token else token


class PreviaDoConvite(BaseModel):
    """`49a` — quem convidou e quantas dívidas. Nenhum valor (RN-189)."""

    quem_convidou: str
    quantidade_de_dividas: int
    #: "Mais 1 dívida anotada" quando a conta já acompanha quem convidou (RN-199).
    ja_acompanha: bool
    vale_ate: datetime


class ConviteAceito(BaseModel):
    """Leva direto ao detalhe de quem emprestou em "Eu devo" (`50b`)."""

    quem_emprestou_id: str
    nome: str


class PagamentoAcompanhado(BaseModel):
    valor_centavos: int
    valor_formatado: str
    pago_em: date


class DividaAcompanhada(BaseModel):
    """Uma dívida em `50b`. Sem observação (RN-192)."""

    id: str
    valor_centavos: int
    valor_formatado: str
    saldo_centavos: int
    saldo_formatado: str
    total_pago_centavos: int
    total_pago_formatado: str
    percentual_pago: int
    emprestado_em: date
    vence_em: date | None
    quitada_em: date | None
    status: str
    dias_de_atraso: int
    pagamentos: list[PagamentoAcompanhado]


class QuemEmprestou(BaseModel):
    """Uma linha de `50a`: quem emprestou, pelo nome da conta, com as dívidas juntas (RN-199)."""

    id: str
    nome: str
    inicial: str
    status: str
    dias_de_atraso: int
    dias_para_vencer: int | None
    total_aberto_centavos: int
    total_aberto_formatado: str
    total_pago_centavos: int
    total_pago_formatado: str
    total_emprestado_centavos: int
    total_emprestado_formatado: str
    percentual_pago: int
    quantidade_de_dividas: int
    quantidade_atrasadas: int
    dividas: list[DividaAcompanhada]


class AvisoDeFimLido(BaseModel):
    """A faixa de `50g`, uma por quem parou de compartilhar."""

    id: str
    nome: str


class Acompanhamentos(BaseModel):
    """ "Eu devo" inteiro: `50a`, `50b`, `50f`, `50g` e `50i` saem daqui."""

    quem_emprestou: list[QuemEmprestou]
    avisos: list[AvisoDeFimLido]


class ConviteRecebido(BaseModel):
    """Um cartão de `48b`: só quem convidou, sem valor nem quantidade."""

    id: str
    quem_convidou: str
    criado_em: datetime
    vale_ate: datetime
    #: `pendente`, `aceito`, `recusado`, `expirou` ou `indisponivel`.
    estado: str
    resolvido_em: datetime | None = None


class Notificacoes(BaseModel):
    """`48b`, `48c` e `48e`. Sem o e-mail confirmado, a lista vem vazia (RN-190)."""

    email_confirmado: bool
    #: O ponto âmbar do sino: convites pendentes que a pessoa ainda não viu.
    novas: int
    convites: list[ConviteRecebido]


class PedidoDeConfirmacao(BaseModel):
    """`48d` — os 6 números do e-mail."""

    codigo: str
