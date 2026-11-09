"""Contratos HTTP de conta e sessão — telas `1c`, `8a`, `8b`, `8c`, `9a`, `9c`, `11e`."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class PedidoDeCadastro(BaseModel):
    """`1c` + `8a` + `8b` — um campo por tela, enviados juntos no fim do onboarding."""

    model_config = ConfigDict(str_strip_whitespace=False)

    nome: str = Field(examples=["Marina"])
    email: str = Field(examples=["marina@gmail.com"])
    senha: str = Field(examples=["uma senha boa"])


class PedidoDeLogin(BaseModel):
    """`8c` — "Bom te ver de novo"."""

    email: str
    senha: str


class PedidoDeRenovacao(BaseModel):
    """RN-102 — o app renova sozinho, sem jogar o usuário para fora."""

    token_de_renovacao: str


class PedidoDeEsquecimento(BaseModel):
    """`11e` — responde 202 sempre, exista ou não a conta (RN-103)."""

    email: str


class PedidoDeRedefinicao(BaseModel):
    """Link do e-mail: token de uso único, 60 minutos (RN-104)."""

    token: str
    nova_senha: str


class PedidoDeTrocaDeSenha(BaseModel):
    """`9a` — exige a senha atual (RN-105)."""

    senha_atual: str
    nova_senha: str


class PedidoDeExclusaoDeConta(BaseModel):
    """`9c` — o único caso que pede senha por ser sem volta nenhuma (RN-092)."""

    senha: str


class Sessao(BaseModel):
    """Par de tokens (RN-100)."""

    token_de_acesso: str
    token_de_renovacao: str
    expira_em: datetime


class Perfil(BaseModel):
    """O card de conta em `1l`: "Marina · marina@gmail.com · dados na nuvem"."""

    id: str
    nome: str
    email: str
    lembrete_atraso: bool
    lembrete_diario: bool
    #: RN-149 — `"sistema"`, `"claro"` ou `"escuro"`. Vem na resposta de toda entrada na conta,
    #: para o app pintar a pele certa antes de a primeira tela aparecer.
    tema: str = "sistema"
    pro: bool
    pro_ate: datetime | None

    #: Quando a assinatura começou (`12b`: "tudo liberado desde 27/08"). Nulo em quem nunca
    #: assinou.
    assinante_desde: datetime | None = None

    #: RN-145 — quantos relatórios saíram no mês corrente. `12b` mostra este número no card
    #: "CSV e PDF ilimitados": o desenho pede um dado real da conta, não uma frase fixa.
    relatorios_no_mes: int = 0

    em_carencia: bool

    #: RN-190 — o e-mail da conta já foi provado (`48c` some, e os convites aparecem).
    email_confirmado: bool = False

    #: RN-142 — cancelada no Play: o Pro vale até `pro_ate` e não renova. `12b` troca a
    #: "próxima cobrança" pelo fim do Pro.
    assinatura_cancelada: bool = False


class ContaCriada(BaseModel):
    sessao: Sessao
    perfil: Perfil


class SessaoDaWeb(BaseModel):
    """RN-106 — só o token de acesso. O de renovação vai no cookie, longe do JavaScript."""

    token_de_acesso: str
    expira_em: datetime


class ContaNaWeb(BaseModel):
    sessao: SessaoDaWeb
    perfil: Perfil


class ConfiguracoesAtualizadas(BaseModel):
    """`1l` — ligar/desligar lembrete é reversível por 5 minutos (RN-120)."""

    perfil: Perfil
    journal_id: str | None = Field(
        default=None, description="Presente só quando algum toggle mudou de valor"
    )


class PedidoDeConfiguracoes(BaseModel):
    """`1l` — os dois toggles de lembrete e a aparência de `16d`."""

    lembrete_atraso: bool | None = None
    lembrete_diario: bool | None = None
    tema: str | None = None
