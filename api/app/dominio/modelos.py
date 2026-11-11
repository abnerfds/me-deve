"""Modelos do domínio — imutáveis, sem banco e sem rede.

São a projeção que o domínio enxerga. A camada de persistência mapeia as linhas do Postgres
para cá; nenhum cálculo depende de SQLAlchemy.

Os invariantes prometidos nos docstrings são **verificados na construção**. Um modelo que não
pode ser montado em estado inválido dispensa checagem defensiva em todo lugar que o consome.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, datetime
from enum import StrEnum
from uuid import UUID

from app.dominio import dinheiro
from app.dominio.erros import ErroDeRegra
from app.dominio.relogio import INSTANTE_MINIMO


class StatusDivida(StrEnum):
    """Estados da dívida (RN-050 a RN-053). Derivados na leitura, nunca persistidos (RN-054)."""

    EM_DIA = "em_dia"
    ATRASADA = "atrasada"
    QUITADA = "quitada"


@dataclass(frozen=True, slots=True)
class Pagamento:
    identificador: UUID
    valor_centavos: int
    pago_em: date
    criado_em: datetime | None = None
    desfeito_em: datetime | None = None
    #: RN-115 — quem registrou: "manual" ou "teo".
    origem: str = "manual"

    @property
    def vale(self) -> bool:
        """Pagamento desfeito não conta em cálculo nenhum (RN-032)."""
        return self.desfeito_em is None


@dataclass(frozen=True, slots=True)
class Divida:
    identificador: UUID
    valor_centavos: int
    emprestado_em: date
    vence_em: date | None = None
    descricao: str | None = None
    criada_em: datetime | None = None
    pagamentos: tuple[Pagamento, ...] = field(default_factory=tuple)

    def __post_init__(self) -> None:
        """Garante o que os docstrings prometem.

        RN-021: valor estritamente positivo. RN-041: o pago nunca passa do valor — RN-030 impede
        isso na escrita, e aqui a impossibilidade fica explícita, em vez de virar saldo negativo
        e dívida eternamente atrasada.
        """
        if self.valor_centavos <= 0:
            raise ErroDeRegra("RN-021", "Digite um valor maior que zero", "valor")
        pago = sum(p.valor_centavos for p in self.pagamentos if p.vale)
        if pago > self.valor_centavos:
            raise ErroDeRegra(
                "RN-041",
                f"Pagamentos somam {dinheiro.formatar_reais(pago)}, "
                f"acima dos {dinheiro.formatar_reais(self.valor_centavos)} da dívida",
                "valor",
            )

    @property
    def total_pago(self) -> int:
        """RN-040."""
        return sum(p.valor_centavos for p in self.pagamentos if p.vale)

    @property
    def saldo(self) -> int:
        """RN-041. Invariante garantido na construção: 0 <= saldo <= valor_centavos."""
        return self.valor_centavos - self.total_pago

    @property
    def percentual_pago(self) -> int:
        """RN-042."""
        return dinheiro.percentual(self.total_pago, self.valor_centavos)

    @property
    def quitada(self) -> bool:
        """RN-050."""
        return self.saldo == 0

    @property
    def valor_para_quitar(self) -> int:
        """RN-055 — "Marcar como quitado" encerra com um pagamento do saldo exato."""
        return self.saldo

    def status(self, hoje: date) -> StatusDivida:
        """RN-050 a RN-053."""
        if self.quitada:
            return StatusDivida.QUITADA
        if self.vence_em is not None and self.vence_em < hoje:
            return StatusDivida.ATRASADA
        return StatusDivida.EM_DIA

    def dias_de_atraso(self, hoje: date) -> int:
        """RN-062. Zero quando não está atrasada — inclusive sem data combinada (RN-053)."""
        if self.quitada or self.vence_em is None or self.vence_em >= hoje:
            return 0
        return (hoje - self.vence_em).days

    @property
    def quitada_em(self) -> date | None:
        """Data do pagamento que zerou a dívida, para o texto "quitado em 20/08" de `5b`."""
        if not self.quitada:
            return None
        return max(p.pago_em for p in self.pagamentos if p.vale)

    @property
    def ultimo_pagamento(self) -> Pagamento | None:
        """O pagamento válido anotado por último — o que quitou, se a dívida está quitada."""
        return max(
            (p for p in self.pagamentos if p.vale),
            key=lambda p: (p.criado_em or INSTANTE_MINIMO, str(p.identificador)),
            default=None,
        )

    def chave_de_antiguidade(self) -> tuple[date, datetime, str]:
        """Ordem de RN-081: empréstimo, criação, id. Total e estável."""
        return (
            self.emprestado_em,
            self.criada_em or INSTANTE_MINIMO,
            str(self.identificador),
        )


@dataclass(frozen=True, slots=True)
class Devedor:
    """Uma pessoa. Um card na lista é um devedor, não uma dívida (RN-010)."""

    identificador: UUID
    nome: str
    criado_em: datetime
    dividas: tuple[Divida, ...] = field(default_factory=tuple)

    @property
    def total_emprestado(self) -> int:
        """RN-044."""
        return sum(d.valor_centavos for d in self.dividas)

    @property
    def total_pago(self) -> int:
        """RN-044."""
        return sum(d.total_pago for d in self.dividas)

    @property
    def total_aberto(self) -> int:
        """RN-044 — soma dos saldos das dívidas não quitadas."""
        return sum(d.saldo for d in self.dividas if not d.quitada)

    @property
    def percentual_pago(self) -> int:
        """RN-046 — o percentual do card é sobre o valor original, não sobre o saldo.

        Pessoa sem nenhuma dívida (a última foi apagada, RN-123) devolve 0 em vez de estourar.
        """
        if not self.dividas:
            return 0
        return dinheiro.percentual(self.total_pago, self.total_emprestado)

    @property
    def quitado(self) -> bool:
        """Sai da lista principal e vai para `11c` (RN-070).

        Exige ter alguma dívida: quem nunca deveu nada não "quitou" nada, e ficaria invisível
        nas duas telas.
        """
        return bool(self.dividas) and all(d.quitada for d in self.dividas)

    def dividas_abertas(self) -> tuple[Divida, ...]:
        return tuple(d for d in self.dividas if not d.quitada)

    def status(self, hoje: date) -> StatusDivida:
        """O status da pessoa é o pior status entre as dívidas dela.

        Sem dívida nenhuma o estado é `em_dia` — não há atraso nem quitação a mostrar.
        """
        estados = {d.status(hoje) for d in self.dividas}
        if StatusDivida.ATRASADA in estados:
            return StatusDivida.ATRASADA
        if estados == {StatusDivida.QUITADA}:
            return StatusDivida.QUITADA
        return StatusDivida.EM_DIA

    def dias_de_atraso(self, hoje: date) -> int:
        """O maior atraso entre as dívidas — é o número que o card mostra (`5a`)."""
        return max((d.dias_de_atraso(hoje) for d in self.dividas), default=0)

    def proximo_vencimento(self) -> date | None:
        """Menor `vence_em` entre as dívidas abertas. Ordena a lista do Início (RN-071)."""
        datas = [d.vence_em for d in self.dividas_abertas() if d.vence_em is not None]
        return min(datas) if datas else None

    @property
    def primeiro_emprestimo(self) -> date | None:
        """Data do empréstimo aberto mais antigo — critério de ordem em RN-071."""
        datas = [d.emprestado_em for d in self.dividas_abertas()]
        return min(datas) if datas else None

    @property
    def quitado_em(self) -> date | None:
        """Quando a última dívida foi zerada — ordena a tela `11c`."""
        datas = [d.quitada_em for d in self.dividas if d.quitada_em is not None]
        return max(datas) if datas else None
