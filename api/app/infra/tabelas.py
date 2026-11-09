"""Tabelas do Postgres — schema `medeve`, e só ele.

Dinheiro é `BigInteger` de centavos em toda parte (RN-020). Status da dívida **não** é coluna:
é derivado na leitura (RN-054), então não pode ficar defasado.
"""

from __future__ import annotations

import uuid
from datetime import date, datetime

from sqlalchemy import (
    BigInteger,
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Identity,
    Index,
    MetaData,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    func,
)
from sqlalchemy.dialects import postgresql
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship

from app.configuracoes import SCHEMA


class Base(DeclarativeBase):
    metadata = MetaData(schema=SCHEMA)


def _id() -> Mapped[uuid.UUID]:
    return mapped_column(postgresql.UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)


def _criado_em() -> Mapped[datetime]:
    return mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)


class Usuario(Base):
    __tablename__ = "usuarios"

    id: Mapped[uuid.UUID] = _id()
    nome: Mapped[str] = mapped_column(String(60), nullable=False)
    email: Mapped[str] = mapped_column(String(320), nullable=False, unique=True)
    senha_hash: Mapped[str] = mapped_column(Text, nullable=False)

    lembrete_atraso: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    lembrete_diario: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    #: RN-149 — a aparência de `16d` mora na conta, não no aparelho: quem escolhe escuro no
    #: celular e entra no tablet não escolhe de novo, e reinstalar não devolve o tema anterior.
    tema: Mapped[str] = mapped_column(String(8), nullable=False, default="sistema")
    pro_ate: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    #: RN-190 — o cadastro não confere o e-mail. Convite por e-mail só aparece nas notificações
    #: depois que a conta provou que o endereço é dela.
    email_confirmado_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    #: `48a` — o ponto do sino some quando a pessoa abre Notificações, mesmo sem decidir.
    notificacoes_vistas_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    criado_em: Mapped[datetime] = _criado_em()

    #: A cascata da exclusão de conta (RN-092) passa por aqui — não a leitura.
    #:
    #: `lazy="raise"` de propósito: `obter_usuario` roda em **toda** rota autenticada, e com
    #: carregamento ansioso o SQLAlchemy trazia o grafo inteiro de devedores, dívidas e
    #: pagamentos só para resolver o portador do token. Quem lê a lista passa pelo repositório,
    #: que carrega o que precisa de uma vez.
    devedores: Mapped[list[Devedor]] = relationship(
        back_populates="usuario",
        cascade="all, delete-orphan",
        lazy="raise",
        foreign_keys="Devedor.usuario_id",
    )

    __table_args__ = (
        # RN-003: o e-mail já chega normalizado, mas o banco é a última linha de defesa.
        CheckConstraint("email = lower(email)", name="ck_usuarios_email_minusculo"),
        CheckConstraint("char_length(nome) between 1 and 60", name="ck_usuarios_nome"),
        # RN-149: o banco também recusa aparência que o app não sabe pintar.
        CheckConstraint("tema IN ('sistema', 'claro', 'escuro')", name="ck_usuarios_tema"),
    )


class Devedor(Base):
    __tablename__ = "devedores"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False
    )
    nome: Mapped[str] = mapped_column(String(60), nullable=False)

    #: O nome como RN-011 o compara: espaços colapsados e `casefold`. Guardado porque o Postgres
    #: não tem `casefold`, e é ele que o índice único usa.
    nome_normalizado: Mapped[str] = mapped_column(String(120), nullable=False)

    #: RN-185 — a conta que acompanha esta pessoa, só leitura. Uma por devedor.
    acompanhante_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="SET NULL"), index=True
    )
    acompanhado_desde: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    #: RN-193 — "Carlos Henrique Souza não acompanha mais desde 12/11". Copiado aqui porque a
    #: conta que acompanhava pode ter sido excluída.
    ultimo_acompanhante_nome: Mapped[str | None] = mapped_column(String(60))
    acompanhamento_encerrado_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    criado_em: Mapped[datetime] = _criado_em()

    usuario: Mapped[Usuario] = relationship(back_populates="devedores", foreign_keys=[usuario_id])
    dividas: Mapped[list[Divida]] = relationship(
        back_populates="devedor", cascade="all, delete-orphan", lazy="selectin"
    )

    __table_args__ = (
        # RN-011: nome único por usuário, sem diferenciar maiúsculas. O índice é sobre a coluna
        # normalizada, e não sobre `lower(nome)`: o Python normaliza com `casefold` e colapsa
        # espaços internos, e comparar com `lower` no SQL deixava passar "Carlos  Silva" como
        # pessoa diferente de "Carlos Silva".
        Index(
            "uq_devedores_usuario_nome",
            "usuario_id",
            "nome_normalizado",
            unique=True,
        ),
        CheckConstraint("char_length(nome) between 1 and 60", name="ck_devedores_nome"),
    )


class Divida(Base):
    __tablename__ = "dividas"

    id: Mapped[uuid.UUID] = _id()
    devedor_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.devedores.id", ondelete="CASCADE"), nullable=False, index=True
    )
    valor_centavos: Mapped[int] = mapped_column(BigInteger, nullable=False)
    descricao: Mapped[str | None] = mapped_column(String(120))
    emprestado_em: Mapped[date] = mapped_column(Date, nullable=False)
    vence_em: Mapped[date | None] = mapped_column(Date)
    criada_em: Mapped[datetime] = _criado_em()

    devedor: Mapped[Devedor] = relationship(back_populates="dividas")
    pagamentos: Mapped[list[Pagamento]] = relationship(
        back_populates="divida", cascade="all, delete-orphan", lazy="selectin"
    )

    __table_args__ = (
        # RN-021 e RN-023 no banco: o domínio valida antes, o banco impede o impossível.
        CheckConstraint("valor_centavos > 0", name="ck_dividas_valor_positivo"),
        CheckConstraint(
            "vence_em is null or vence_em >= emprestado_em", name="ck_dividas_vencimento"
        ),
    )


class Pagamento(Base):
    __tablename__ = "pagamentos"

    id: Mapped[uuid.UUID] = _id()
    divida_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.dividas.id", ondelete="CASCADE"), nullable=False, index=True
    )
    valor_centavos: Mapped[int] = mapped_column(BigInteger, nullable=False)
    pago_em: Mapped[date] = mapped_column(Date, nullable=False)
    criado_em: Mapped[datetime] = _criado_em()
    #: RN-032 — pagamento desfeito não é apagado; sai dos cálculos e fica no histórico.
    desfeito_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    #: RN-115 — quem registrou: "manual" ou "teo". `11d` mostra isso em cada linha.
    origem: Mapped[str] = mapped_column(String(10), nullable=False, server_default="manual")

    divida: Mapped[Divida] = relationship(back_populates="pagamentos")

    __table_args__ = (
        CheckConstraint("valor_centavos > 0", name="ck_pagamentos_valor_positivo"),
        CheckConstraint("origem IN ('manual', 'teo')", name="ck_pagamentos_origem"),
    )


class JournalAcao(Base):
    """Registro do que dá para desfazer (RN-120 a RN-122)."""

    __tablename__ = "journal_acoes"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    tipo: Mapped[str] = mapped_column(String(40), nullable=False)
    payload_reversao: Mapped[dict[str, object]] = mapped_column(postgresql.JSONB, nullable=False)
    criado_em: Mapped[datetime] = _criado_em()
    revertido_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    #: RN-200 — editar um pagamento recém-anotado encerra o desfazer dele: a edição já é a
    #: correção, e "desfazer" ficaria ambíguo (a edição ou o pagamento?).
    encerrado_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class Sessao(Base):
    """Token de renovação vivo. O hash é guardado, nunca o token (RN-164)."""

    __tablename__ = "sessoes"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    token_hash: Mapped[str] = mapped_column(String(64), nullable=False, unique=True)
    expira_em: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    revogada_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    criado_em: Mapped[datetime] = _criado_em()


class TokenDeRedefinicao(Base):
    """Link de "esqueci minha senha" — uso único, 60 minutos (RN-104)."""

    __tablename__ = "tokens_de_redefinicao"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    token_hash: Mapped[str] = mapped_column(String(64), nullable=False, unique=True)
    expira_em: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    usado_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    criado_em: Mapped[datetime] = _criado_em()


class Convite(Base):
    """Convite para acompanhar uma pessoa da lista (RN-186 a RN-188).

    Do token só fica o hash: por isso reenviar gera outro, e o anterior para de valer. As linhas
    resolvidas ficam, porque são o histórico de "Antes" em Notificações (`48b`).
    """

    __tablename__ = "convites"

    id: Mapped[uuid.UUID] = _id()
    devedor_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.devedores.id", ondelete="CASCADE"), nullable=False, index=True
    )
    token_hash: Mapped[str] = mapped_column(String(64), nullable=False, unique=True)
    #: Nulo quando o convite é por link. Normalizado como o e-mail da conta (RN-003).
    email_destino: Mapped[str | None] = mapped_column(String(320), index=True)
    expira_em: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    usado_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    #: Trocado por outro, cancelado por quem emprestou ou desfeito com o vínculo.
    cancelado_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    #: RN-187 — recusado por quem recebeu. Quem emprestou não fica sabendo.
    recusado_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    criado_em: Mapped[datetime] = _criado_em()

    __table_args__ = (
        CheckConstraint(
            "email_destino is null or email_destino = lower(email_destino)",
            name="ck_convites_email_minusculo",
        ),
    )


class CodigoDeConfirmacao(Base):
    """O código de 6 números que prova o e-mail da conta (RN-190)."""

    __tablename__ = "codigos_de_confirmacao"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    codigo_hash: Mapped[str] = mapped_column(String(64), nullable=False)
    expira_em: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    usado_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    erros: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    criado_em: Mapped[datetime] = _criado_em()


class AvisoDeFim(Base):
    """A faixa de `50g`: o acompanhamento acabou do outro lado (RN-196).

    Nome copiado porque a conta de quem emprestou pode não existir mais. Sai quando quem deve
    fecha a faixa.
    """

    __tablename__ = "avisos_de_fim"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    #: Para a faixa sair quando quem deve volta a acompanhar a mesma pessoa. Nulo quando a conta
    #: de quem emprestou foi excluída — aí não há como voltar.
    quem_emprestou_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="SET NULL")
    )
    nome_quem_emprestou: Mapped[str] = mapped_column(String(60), nullable=False)
    criado_em: Mapped[datetime] = _criado_em()


class Empresa(Base):
    """Quem assina os e-mails — razão social, CNPJ e endereço do rodapé.

    Mora no banco para mudar sem deploy: é um `UPDATE`. Uma linha só, e a trava é do banco.
    """

    __tablename__ = "empresa"

    id: Mapped[int] = mapped_column(SmallInteger, primary_key=True, default=1)
    razao_social: Mapped[str] = mapped_column(String(120), nullable=False)
    cnpj: Mapped[str] = mapped_column(String(18), nullable=False)
    #: Opcional: sem endereço, o rodapé fica só com a razão social e o CNPJ.
    endereco: Mapped[str | None] = mapped_column(String(200))

    __table_args__ = (CheckConstraint("id = 1", name="ck_empresa_linha_unica"),)


class MensagemDoTeo(Base):
    """Histórico da conversa com o Téo (`3b`)."""

    __tablename__ = "teo_mensagens"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    papel: Mapped[str] = mapped_column(String(16), nullable=False)
    conteudo: Mapped[str] = mapped_column(Text, nullable=False)
    criado_em: Mapped[datetime] = _criado_em()

    #: Ordem de inserção. `criado_em` não serve para ordenar a conversa: a pergunta e a resposta
    #: nascem no mesmo instante, e com relógio fixo elas empatam — a conversa aparecia trocada.
    ordem: Mapped[int] = mapped_column(BigInteger, Identity(), nullable=False)

    __table_args__ = (UniqueConstraint("id", "usuario_id", name="uq_teo_mensagens_id_usuario"),)


class ComandoDoTeo(Base):
    """Contador diário de comandos grátis de quem não é Pro (RN-144)."""

    __tablename__ = "teo_comandos"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    #: Dia civil em America/Sao_Paulo — o contador zera na meia-noite daqui (RN-144).
    dia: Mapped[date] = mapped_column(Date, nullable=False)
    usados: Mapped[int] = mapped_column(BigInteger, nullable=False, default=0)

    __table_args__ = (UniqueConstraint("usuario_id", "dia", name="uq_teo_comandos_usuario_dia"),)


class PropostaDoTeo(Base):
    """Proposta do padrão de duas fases (RN-171).

    O modelo só escreve aqui: quem executa é o toque do usuário no card, por uma rota REST que
    não passa pelo provedor (RN-172). Por isso o payload é fechado e validado na confirmação.
    """

    __tablename__ = "teo_propostas"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    tipo: Mapped[str] = mapped_column(String(32), nullable=False)
    payload: Mapped[dict[str, object]] = mapped_column(postgresql.JSONB, nullable=False)
    criada_em: Mapped[datetime] = _criado_em()
    confirmada_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    __table_args__ = (UniqueConstraint("id", "usuario_id", name="uq_teo_propostas_id_usuario"),)


class Exportacao(Base):
    """Cada relatório que saiu (RN-145).

    Existe por causa de `12b`, que mostra "N relatórios gerados este mês" — um dado real da
    conta, e não um número inventado na tela. Guardar a linha, e não um contador, é o que faz
    "este mês" continuar certo na virada do mês sem ninguém zerar nada.

    Não tem conteúdo: o arquivo é gerado na hora e nunca fica no servidor.
    """

    __tablename__ = "exportacoes"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False
    )
    #: `pdf` ou `csv`. Guardado porque a ficha do Play distingue os dois, e um dia a tela pode.
    formato: Mapped[str] = mapped_column(String(3), nullable=False)
    criado_em: Mapped[datetime] = _criado_em()

    __table_args__ = (
        CheckConstraint("formato IN ('pdf', 'csv')", name="ck_exportacoes_formato"),
        # A contagem é sempre "deste usuário, neste mês": o índice cobre as duas colunas na
        # ordem em que a consulta filtra. Um índice só de `usuario_id` deixaria o Postgres
        # varrer todas as exportações da conta para contar as do mês.
        Index("ix_exportacoes_usuario_criado", "usuario_id", "criado_em"),
    )


class Assinatura(Base):
    """Assinatura Pro validada no servidor (RN-140)."""

    __tablename__ = "assinaturas"

    id: Mapped[uuid.UUID] = _id()
    usuario_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey(f"{SCHEMA}.usuarios.id", ondelete="CASCADE"), nullable=False, index=True
    )
    token_de_compra: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    produto: Mapped[str] = mapped_column(String(80), nullable=False)
    inicia_em: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    expira_em: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    em_carencia: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    #: RN-142 — cancelada no Play: vale até `expira_em` e não renova.
    cancelada: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    #: A última vez que o servidor perguntou ao Google por esta compra — o freio da reconferência.
    conferida_em: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    #: O Google disse que acabou de vez (expirada): ninguém pergunta mais.
    encerrada: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    criado_em: Mapped[datetime] = _criado_em()
