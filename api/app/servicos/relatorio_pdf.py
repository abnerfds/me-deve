"""O relatório de dívidas em PDF — um modelo só para `25b`, `11f` e `4d`.

O desenho é `design/Relatorio PDF Template.dc.html`. As três entradas mudam só o recorte:

* `25b` — o que a pessoa escolheu em Ajustes: tudo, um período, algumas pessoas, ou os dois;
* `11f` — "por pessoas", com uma pessoa só;
* `4d` — "por período", com o mês que o Téo pediu.

As medidas do desenho estão em pt, mm e px. Os px são do CSS (96 por polegada), e viram pontos
por `PX`; o resto o reportlab já entende.
"""

from __future__ import annotations

import io
from collections.abc import Sequence
from datetime import date, datetime
from functools import cache
from pathlib import Path
from typing import Any
from uuid import UUID
from xml.sax.saxutils import escape

from reportlab.lib.colors import Color, HexColor
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas
from reportlab.platypus import (
    BaseDocTemplate,
    Flowable,
    Frame,
    PageBreak,
    PageTemplate,
    Paragraph,
    Spacer,
    Table,
)

from app.dominio import dinheiro
from app.dominio.modelos import Devedor, Divida, Pagamento, StatusDivida
from app.dominio.ordenacao import ordenar_para_lista, ordenar_quitados
from app.dominio.relogio import FUSO

#: Como o mês aparece por extenso — no card de `4d` ("PDF de agosto pronto") e no relatório.
MESES_POR_EXTENSO = (
    "janeiro",
    "fevereiro",
    "março",
    "abril",
    "maio",
    "junho",
    "julho",
    "agosto",
    "setembro",
    "outubro",
    "novembro",
    "dezembro",
)

# ---------------------------------------------------------------------------
# Fonte — Figtree, a mesma do app, embutida no arquivo
# ---------------------------------------------------------------------------
#
# Os TTF moram dentro de `app/` porque a imagem da API só copia essa pasta. A licença (SIL Open
# Font License 1.1) vai dentro de cada arquivo, no campo de licença da tabela `name` — a OFL
# aceita essa forma, e o projeto não tem um arquivo de licença separado para copiar junto.
_FONTES = Path(__file__).resolve().parent.parent / "fontes"

REGULAR = "Figtree-Regular"
SEMI = "Figtree-SemiBold"
NEGRITO = "Figtree-Bold"
EXTRA = "Figtree-ExtraBold"

for _fonte in (REGULAR, SEMI, NEGRITO, EXTRA):
    pdfmetrics.registerFont(TTFont(_fonte, str(_FONTES / f"{_fonte}.ttf")))

# ---------------------------------------------------------------------------
# Medidas e cores do desenho
# ---------------------------------------------------------------------------

#: Um px do CSS, em pontos.
PX = 0.75
#: O `padding:16mm` da folha.
MARGEM = 16 * mm
LARGURA = A4[0] - 2 * MARGEM

TINTA = "#202124"
CINZA = "#5F6368"
VERDE = "#197A34"
VERDE_ESCURO = "#15662D"
VERDE_CLARO = "#6FCB80"
FUNDO_VERDE = "#E6F4EA"
VERMELHO = "#C5221F"
AMBAR = "#7A5900"
LINHA = "#EEF0F1"
LINHA_MEDIA = "#DADCE0"
BRANCO = "#FFFFFF"

#: Onde o cabeçalho da folha termina e o rodapé começa: 10pt de texto, 8px de respiro e 1px de
#: linha em cima; 9,5pt com entrelinha 1,3, 8px e 1px embaixo.
_FIM_DO_CABECALHO = A4[1] - MARGEM - 10 - 9 * PX
_INICIO_DO_RODAPE = MARGEM + 9.5 * 1.3 + 9 * PX

RODAPE = "Registros feitos pelo próprio usuário no app. Não substituem recibo nem contrato."

#: Quantos nomes a frase do topo cita antes de virar "e mais N". A frase é parte de uma peça que
#: não se divide entre folhas: com duzentos nomes ela passava da altura da página, e o reportlab
#: desistia do arquivo inteiro.
NOMES_NA_FRASE = 3


def _base(tamanho: float, entrelinha: float) -> float:
    """Do topo da linha até a linha de base, como o navegador calcula.

    A Figtree sobe 0,95 e desce 0,25 do corpo; a sobra da entrelinha divide-se meio a meio.
    """
    return tamanho * (entrelinha / 2 + 0.35)


def _largura(texto: str, fonte: str, tamanho: float, espaco: float = 0.0) -> float:
    return pdfmetrics.stringWidth(texto, fonte, tamanho) + espaco * len(texto)


@cache
def _cor(hexa: str) -> Color:
    """A mesma cor é pedida milhares de vezes num relatório longo; o parse sai uma vez só."""
    return HexColor(hexa)


def _escrever(
    tela: canvas.Canvas,
    x: float,
    y: float,
    texto: str,
    fonte: str,
    tamanho: float,
    cor: str,
    espaco: float = 0.0,
    *,
    direita: bool = False,
) -> None:
    """Uma linha de texto com o `letter-spacing` do desenho, que o `Paragraph` não tem."""
    tela.setFillColor(_cor(cor))
    tela.setFont(fonte, tamanho)
    if direita:
        x -= _largura(texto, fonte, tamanho, espaco)
    tela.drawString(x, y, texto, charSpace=espaco)


@cache
def _estilo(
    tamanho: float, fonte: str = REGULAR, cor: str = TINTA, entrelinha: float = 1.45
) -> ParagraphStyle:
    """Um estilo por combinação, criado uma vez: cada linha de histórico pedia um novo."""
    return ParagraphStyle(
        "relatorio",
        fontName=fonte,
        fontSize=tamanho,
        leading=tamanho * entrelinha,
        textColor=_cor(cor),
    )


def _span(texto: str, fonte: str | None = None, cor: str | None = None, tamanho: float = 0) -> str:
    """Um trecho com outra fonte, cor ou tamanho. O texto é escapado: nome e observação vêm do
    usuário, e um "<" num nome quebraria o parser do `Paragraph`."""
    atributos = "".join(
        (
            f' name="{fonte}"' if fonte else "",
            f' color="{cor}"' if cor else "",
            f' size="{tamanho}"' if tamanho else "",
        )
    )
    return f"<font{atributos}>{escape(texto)}</font>"


def _reais(centavos: int) -> str:
    return dinheiro.formatar_reais(centavos)


def _data(dia: date) -> str:
    return dia.strftime("%d/%m/%Y")


def _extenso(dia: date, *, com_ano: bool = True) -> str:
    """ "1º de setembro de 2026" — o dia primeiro é ordinal, como se escreve."""
    texto = f"{'1º' if dia.day == 1 else dia.day} de {MESES_POR_EXTENSO[dia.month - 1]}"
    return f"{texto} de {dia.year}" if com_ano else texto


def _pessoas(quantas: int) -> str:
    return f"{quantas} {'pessoa' if quantas == 1 else 'pessoas'}"


def _dentro(dia: date, periodo: tuple[date, date] | None) -> bool:
    return periodo is None or periodo[0] <= dia <= periodo[1]


def _validos(divida: Divida) -> list[Pagamento]:
    """Os pagamentos que contam (RN-032), na ordem em que aconteceram."""
    return sorted(
        (p for p in divida.pagamentos if p.vale), key=lambda p: (p.pago_em, str(p.identificador))
    )


def _saldo_antes(divida: Divida, dia: date) -> int:
    """O que faltava da dívida antes de `dia` começar — o "Saldo anterior" do período."""
    return divida.valor_centavos - sum(
        p.valor_centavos for p in _validos(divida) if p.pago_em < dia
    )


def _no_recorte(devedor: Devedor, periodo: tuple[date, date] | None) -> tuple[int, int]:
    """(emprestado, pago). No período, contam só o empréstimo e o pagamento de dentro dele.

    Pagamento desfeito não conta em nada (RN-032).
    """
    emprestado = sum(d.valor_centavos for d in devedor.dividas if _dentro(d.emprestado_em, periodo))
    pago = sum(
        p.valor_centavos
        for d in devedor.dividas
        for p in d.pagamentos
        if p.vale and _dentro(p.pago_em, periodo)
    )
    return emprestado, pago


# ---------------------------------------------------------------------------
# Peças que o platypus não tem
# ---------------------------------------------------------------------------


class _Texto(Flowable):
    """Texto sem quebra (`white-space:nowrap`), com espaçamento entre letras e alinhamento."""

    def __init__(
        self,
        texto: str,
        fonte: str,
        tamanho: float,
        cor: str,
        *,
        espaco: float = 0.0,
        entrelinha: float = 1.3,
        direita: bool = False,
    ) -> None:
        super().__init__()
        self.linhas = texto.split("\n")
        self.fonte, self.tamanho, self.cor = fonte, tamanho, cor
        self.espaco, self.entrelinha, self.direita = espaco, entrelinha, direita

    def wrap(self, largura: float, altura: float) -> tuple[float, float]:
        self.width = largura
        self.height = len(self.linhas) * self.tamanho * self.entrelinha
        return largura, self.height

    def draw(self) -> None:
        passo = self.tamanho * self.entrelinha
        for indice, linha in enumerate(self.linhas):
            y = self.height - indice * passo - _base(self.tamanho, self.entrelinha)
            x = self.width if self.direita else 0
            _escrever(self.canv, x, y, linha, self.fonte, self.tamanho, self.cor, self.espaco,
                      direita=self.direita)  # fmt: skip


def _rotulo(texto: str, cor: str = CINZA, *, direita: bool = False, **extra: Any) -> _Texto:
    """O cabeçalho de coluna do desenho: 9pt, 700, `letter-spacing:.3px`."""
    return _Texto(texto, NEGRITO, 9, cor, espaco=0.3 * PX, direita=direita, **extra)


def _largura_da_marca() -> float:
    return 38 * PX + 10 * PX + _largura("Me Deve", EXTRA, 14, -0.3 * PX)


def _desenhar_marca(tela: canvas.Canvas, x: float, topo: float) -> None:
    """O "md" com o ponto, no quadrado verde, e o nome ao lado — os dois centrados na altura."""
    lado = 38 * PX
    tela.setFillColor(_cor(VERDE))
    tela.roundRect(x, topo - lado, lado, lado, 10 * PX, stroke=0, fill=1)

    corpo, espaco = 18 * PX, -1.2 * PX
    largura_md = _largura("md", EXTRA, corpo, espaco)
    inicio = x + (lado - (largura_md + 6 * PX)) / 2
    base = topo - (lado - corpo * 1.45) / 2 - _base(corpo, 1.45)
    _escrever(tela, inicio, base, "md", EXTRA, corpo, BRANCO, espaco)
    # O ponto é item do flex que centra o quadrado: fica no meio da altura, não na linha de base.
    tela.setFillColor(_cor(VERDE_CLARO))
    raio = 2.5 * PX
    tela.circle(inicio + largura_md + PX + raio, topo - lado / 2, raio, stroke=0, fill=1)

    base = topo - (lado - 14 * 1.45) / 2 - _base(14, 1.45)
    _escrever(tela, x + lado + 10 * PX, base, "Me Deve", EXTRA, 14, TINTA, -0.3 * PX)


class _Titulo(Flowable):
    """O topo da primeira folha: o título, a frase do recorte e a marca à direita."""

    def __init__(self, frase: str, *, compacto: bool) -> None:
        super().__init__()
        self.frase = Paragraph(frase, _estilo(11, cor=CINZA))
        self.respiro = (6 if compacto else 8) * PX

    def wrap(self, largura: float, altura: float) -> tuple[float, float]:
        self.width = largura
        _, self.altura_da_frase = self.frase.wrap(largura - _largura_da_marca() - 24 * PX, altura)
        self.height = 24 * 1.1 + self.respiro + self.altura_da_frase
        return largura, self.height

    def draw(self) -> None:
        topo = self.height
        _escrever(self.canv, 0, topo - _base(24, 1.1), "Relatório de dívidas", EXTRA, 24, TINTA,
                  -0.6 * PX)  # fmt: skip
        self.frase.drawOn(self.canv, 0, 0)
        _desenhar_marca(self.canv, self.width - _largura_da_marca(), topo - 2 * PX)


class _Destaque(Flowable):
    """O quadro verde: quanto falta receber e as quatro contas embaixo."""

    def __init__(
        self, rotulo: str, valor: str, colunas: list[tuple[str, str, str]], *, compacto: bool
    ) -> None:
        super().__init__()
        self.rotulo, self.valor, self.colunas = rotulo, valor, colunas
        self.spaceBefore = (16 if compacto else 20) * PX
        self.cima, self.baixo = (14, 12) if compacto else (18, 16)

    def wrap(self, largura: float, altura: float) -> tuple[float, float]:
        self.width = largura
        textos = 10.5 * 1.45 + 26 * 1.1 + 9.5 * 1.45 + 12 * 1.45
        self.height = textos + (self.cima + 3 + 14 + 1 + 13 + 2 + self.baixo) * PX
        return largura, self.height

    def draw(self) -> None:
        tela = self.canv
        tela.setFillColor(_cor(FUNDO_VERDE))
        tela.roundRect(0, 0, self.width, self.height, 16 * PX, stroke=0, fill=1)

        x = 22 * PX
        y = self.height - self.cima * PX
        _escrever(tela, x, y - _base(10.5, 1.45), self.rotulo, SEMI, 10.5, VERDE_ESCURO)
        y -= 10.5 * 1.45 + 3 * PX
        _escrever(tela, x, y - _base(26, 1.1), self.valor, EXTRA, 26, TINTA, -0.7 * PX)
        y -= 26 * 1.1 + 14 * PX

        tela.setStrokeColor(_cor(VERDE_CLARO))
        tela.setLineWidth(PX)
        tela.line(x, y - PX / 2, self.width - x, y - PX / 2)
        y -= 14 * PX

        coluna = (self.width - 2 * x - 3 * 16 * PX) / 4
        for indice, (rotulo, valor, cor) in enumerate(self.colunas):
            esquerda = x + indice * (coluna + 16 * PX)
            _escrever(tela, esquerda, y - _base(9.5, 1.45), rotulo, SEMI, 9.5, VERDE_ESCURO)
            topo_do_valor = y - 9.5 * 1.45 - 2 * PX
            _escrever(tela, esquerda, topo_do_valor - _base(12, 1.45), valor, NEGRITO, 12, cor)


class _Bloco(Flowable):
    """Cabeça, tabela e pé que andam juntos; a tabela que não cabe continua na folha seguinte.

    A continuação abre com outra cabeça — "Quem me deve · continuação", "Carlos Silva ·
    continuação" — e a tabela repete a linha de títulos (`repeatRows=1`). O `Table.split` não
    corta antes da primeira linha de dados: cabeça e títulos nunca ficam sozinhos no pé da folha.
    O pé (a nota embaixo da tabela) vai sempre com a última linha: sozinho, ele ocupava uma folha
    quase em branco.
    """

    def __init__(
        self,
        cabeca: list[Flowable],
        tabela: Flowable,
        continuacao: list[Flowable],
        *,
        pe: Sequence[Flowable] = (),
        pe_na_continuacao: Sequence[Flowable] | None = None,
        espaco_antes: float = 0.0,
    ) -> None:
        super().__init__()
        self.cabeca, self.tabela, self.continuacao = cabeca, tabela, continuacao
        self.pe = list(pe)
        self.pe_na_continuacao = self.pe if pe_na_continuacao is None else list(pe_na_continuacao)
        self.spaceBefore = espaco_antes

    @staticmethod
    def _altura(pecas: Sequence[Flowable], largura: float) -> float:
        return sum(peca.wrap(largura, A4[1])[1] for peca in pecas)

    def wrap(self, largura: float, altura: float) -> tuple[float, float]:
        self.width = largura
        self.alturas = [peca.wrap(largura, A4[1])[1] for peca in self.cabeca]
        self.alturas.append(self.tabela.wrap(largura, altura)[1])
        self.alturas += [peca.wrap(largura, A4[1])[1] for peca in self.pe]
        self.height = sum(self.alturas)
        return largura, self.height

    def draw(self) -> None:
        y = self.height
        pecas = [*self.cabeca, self.tabela, *self.pe]
        for peca, altura in zip(pecas, self.alturas, strict=True):
            y -= altura
            peca.drawOn(self.canv, 0, y)

    def split(self, largura: float, altura: float) -> list[Flowable]:
        livre = altura - self._altura(self.cabeca, largura)
        partes = self.tabela.split(largura, livre)
        if len(partes) == 1:
            # A tabela cabe e o pé não: as últimas linhas descem com ele.
            partes = self.tabela.split(largura, livre - self._altura(self.pe, largura))
        if len(partes) < 2:
            # Não coube nem a primeira linha: o bloco inteiro desce para a folha seguinte.
            return []
        # A primeira parte mantém o espaço de cima: é ela que ocupa o lugar do bloco na folha.
        primeira = _Bloco(self.cabeca, partes[0], [], espaco_antes=self.spaceBefore)
        resto = _Bloco(self.continuacao, partes[1], self.continuacao, pe=self.pe_na_continuacao)
        return [primeira, PageBreak(), resto]


class _CanvasNumerado(canvas.Canvas):
    """ "Página N de M": o total só se sabe no fim, então as folhas esperam até o `save`."""

    def __init__(self, *args: Any, **kwargs: Any) -> None:
        super().__init__(*args, **kwargs)
        self._folhas: list[dict[str, Any]] = []

    def showPage(self) -> None:  # noqa: N802
        self._folhas.append(dict(self.__dict__))
        # É o que o próprio `showPage` faz depois de fechar a folha; aqui ela só é guardada.
        self._startPage()  # type: ignore[attr-defined]

    def save(self) -> None:
        total = len(self._folhas)
        for numero, folha in enumerate(self._folhas, 1):
            self.__dict__.update(folha)
            base = _INICIO_DO_RODAPE - 9 * PX - _base(9.5, 1.3)
            _escrever(self, A4[0] - MARGEM, base, f"Página {numero} de {total}", SEMI, 9.5, CINZA,
                      direita=True)  # fmt: skip
            super().showPage()
        super().save()


#: O que toda tabela declara. As células de texto simples são desenhadas pelo próprio `Table` —
#: bem mais rápido que um `Flowable` por célula —, e com entrelinha 13 numa célula centrada a
#: linha de base cai onde o navegador põe a de `line-height:1.3`. A fonte vale até para as
#: células vazias: sem ela o `Table` abre cada uma em Helvetica, que entraria no arquivo.
_ESTILO_DE_TABELA: list[tuple[Any, ...]] = [
    ("FONTNAME", (0, 0), (-1, -1), REGULAR),
    ("FONTSIZE", (0, 0), (-1, -1), 10),
    ("LEADING", (0, 0), (-1, -1), 13),
    ("TEXTCOLOR", (0, 0), (-1, -1), _cor(TINTA)),
    ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
]


def _celula(coluna: int, linha: int, **estilo: Any) -> list[tuple[Any, ...]]:
    """Os comandos de estilo de uma célula só: fonte, tamanho, cor."""
    nomes = {"fonte": "FONTNAME", "tamanho": "FONTSIZE", "entrelinha": "LEADING"}
    comandos: list[tuple[Any, ...]] = []
    for chave, valor in estilo.items():
        comando = nomes.get(chave, "TEXTCOLOR")
        comandos.append(
            (comando, (coluna, linha), (coluna, linha), _cor(valor) if chave == "cor" else valor)
        )
    return comandos


# ---------------------------------------------------------------------------
# O relatório
# ---------------------------------------------------------------------------


class _Relatorio:
    """Monta a história do platypus para um recorte. Um objeto por arquivo."""

    def __init__(
        self,
        todos: Sequence[Devedor],
        escolhidos: Sequence[Devedor],
        periodo: tuple[date, date] | None,
        escolhidas: bool,
        agora: datetime,
    ) -> None:
        self.agora = agora.astimezone(FUSO)
        self.hoje = self.agora.date()
        self.periodo, self.escolhidas = periodo, escolhidas
        self.todos = list(todos)
        #: O recorte de cada pessoa: só as dívidas que o período escolheu (RN-175).
        self.recorte: dict[UUID, Devedor] = {d.identificador: d for d in escolhidos}
        # Mesma ordem do Início (RN-071), sobre a pessoa inteira: é a situação de hoje.
        self.abertos = list(ordenar_para_lista(tuple(todos), self.hoje))
        self.quitados = list(ordenar_quitados(tuple(todos)))

    # -- textos ---------------------------------------------------------------

    def cabecalho(self) -> str:
        """O canto direito do alto de cada folha: "Tudo · 3 pessoas · gerado em ... às 17:42"."""
        partes = [
            f"{_data(self.periodo[0])} a {_data(self.periodo[1])}" if self.periodo else "Tudo"
        ]
        if self.escolhidas:
            partes.append(_pessoas(len(self.todos)))
        partes.append(f"gerado em {_data(self.hoje)} às {self.agora:%H:%M}")
        return " · ".join(partes)

    def _nomes(self) -> str:
        # Na ordem da tabela. Quem ficou sem dívida nenhuma (RN-123) não está em lista nenhuma
        # das duas, e ainda assim foi escolhido.
        sem_divida = [d for d in self.todos if not d.dividas]
        nomes = [d.nome for d in [*self.abertos, *self.quitados, *sem_divida]]
        if len(nomes) > NOMES_NA_FRASE:
            return f"{', '.join(nomes[:NOMES_NA_FRASE])} e mais {len(nomes) - NOMES_NA_FRASE}"
        return nomes[0] if len(nomes) == 1 else f"{', '.join(nomes[:-1])} e {nomes[-1]}"

    def _frase(self) -> str:
        if self.escolhidas:
            quantas = len(self.todos)
            quem = f"{_pessoas(quantas)} {'escolhida' if quantas == 1 else 'escolhidas'}: "
            quem += f"{self._nomes()}."
        elif self.periodo:
            quantas = len(self.recorte)
            verbo = "teve" if quantas == 1 else "tiveram"
            quem = f"todo mundo: {_pessoas(quantas)} {verbo} movimentação."
        else:
            quem = f"todo mundo: {_pessoas(len(self.abertos))} em aberto"
            if self.quitados:
                quitou = "quitou" if len(self.quitados) == 1 else "quitaram"
                quem += f" e {len(self.quitados)} que já {quitou}"
            quem += "."

        if self.periodo is None:
            return escape(f"Tudo o que registrei até {_extenso(self.hoje)} · {quem}")
        de, ate = self.periodo
        intervalo = f"de {_extenso(de, com_ano=de.year != ate.year)} a {_extenso(ate)}"
        return escape(
            f"Empréstimos e pagamentos {intervalo} · {quem} "
            f"Saldos e situação são de {_data(self.hoje)}."
        )

    # -- topo -----------------------------------------------------------------

    def destaque(self) -> _Destaque:
        """Quanto falta receber — de todo mundo do recorte de pessoas, hoje.

        O período não estreita o total: quem não teve movimentação continua devendo, e o
        desenho diz isso ("os demais seguem no total a receber"). Só Emprestei e Recebi contam
        o período.
        """
        rotulo = f"Ainda tenho a receber em {_data(self.hoje)}"
        if self.escolhidas:
            quantas = len(self.todos)
            rotulo += " · só de 1 pessoa" if quantas == 1 else f" · só das {quantas} pessoas"

        atrasados, em_dia = self._separar(self.abertos)
        emprestei = sum(_no_recorte(d, self.periodo)[0] for d in self.todos)
        recebi = sum(_no_recorte(d, self.periodo)[1] for d in self.todos)
        sufixo = " no período" if self.periodo else ""
        colunas = [
            (f"Atrasado · {_pessoas(len(atrasados))}", _soma(atrasados), VERMELHO),
            (f"Em dia · {_pessoas(len(em_dia))}", _soma(em_dia), TINTA),
            (f"Emprestei{sufixo}", _reais(emprestei), TINTA),
            (f"Recebi{sufixo}", _reais(recebi), VERDE),
        ]
        return _Destaque(
            rotulo,
            _reais(sum(d.total_aberto for d in self.abertos)),
            colunas,
            compacto=self.periodo is not None,
        )

    # -- "Quem me deve" -------------------------------------------------------

    def _grupos(self) -> list[tuple[str, str, list[Devedor]]]:
        """Atrasados, em dia e — fora do "Tudo" de todo mundo — quem quitou, por último.

        No "Tudo" de todo mundo a tabela é só de quem deve, como o Início; quem quitou aparece
        no histórico e na frase de baixo. Num recorte, quem quitou também é resposta.
        """
        atrasados, em_dia = self._separar(
            [d for d in self.abertos if d.identificador in self.recorte]
        )
        grupos = [
            (f"Atrasado · {_pessoas(len(atrasados))}", VERMELHO, atrasados),
            (f"Em dia · {_pessoas(len(em_dia))}", CINZA, em_dia),
        ]
        if self.periodo or self.escolhidas:
            quitados = self._quitados_do_recorte()
            # "No período" só quando é verdade para todos: num intervalo que terminou antes de
            # hoje, quem quitou depois dele quitou fora do período.
            no_periodo = self.periodo and all(
                _dentro(d.quitado_em or self.hoje, self.periodo) for d in quitados
            )
            rotulo = "Quitou no período" if no_periodo else "Quitou"
            grupos.append((f"{rotulo} · {_pessoas(len(quitados))}", VERDE, quitados))
        return [grupo for grupo in grupos if grupo[2]]

    def _separar(self, abertos: list[Devedor]) -> tuple[list[Devedor], list[Devedor]]:
        """(atrasados, em dia), sem mexer na ordem do Início."""
        atrasados = [d for d in abertos if d.status(self.hoje) is StatusDivida.ATRASADA]
        return atrasados, [d for d in abertos if d.status(self.hoje) is not StatusDivida.ATRASADA]

    def _quitados_do_recorte(self) -> list[Devedor]:
        return [d for d in self.quitados if d.identificador in self.recorte]

    def _celula_do_nome(self, devedor: Devedor) -> list[Flowable]:
        """O nome, e embaixo a conta das dívidas quando alguma já foi quitada.

        A linha soma a dívida antiga quitada junto com a atual; sem a contagem, o "Emprestado"
        maior que o "Falta" pareceria pagamento parcial.
        """
        celula: list[Flowable] = [
            Paragraph(escape(devedor.nome), _estilo(10, SEMI, entrelinha=1.3))
        ]
        dividas = self.recorte[devedor.identificador].dividas
        quitadas = sum(1 for d in dividas if d.quitada_em and _dentro(d.quitada_em, self.periodo))
        if quitadas and not devedor.quitado:
            texto = (
                f"{len(dividas)} dívidas · {quitadas} {'quitada' if quitadas == 1 else 'quitadas'}"
            )
            texto += " no período" if self.periodo else ""
            celula.append(Paragraph(escape(texto), _estilo(9, cor=CINZA, entrelinha=1.3)))
        return celula

    def _situacao(self, devedor: Devedor) -> tuple[str, str, str, str | None]:
        """(texto, fonte, cor, a linha de baixo) da coluna Situação."""
        if devedor.quitado:
            return f"Quitada em {_data(devedor.quitado_em or self.hoje)}", SEMI, VERDE, None
        vencimento = devedor.proximo_vencimento()
        if devedor.status(self.hoje) is StatusDivida.ATRASADA:
            dias = devedor.dias_de_atraso(self.hoje)
            texto = f"Em atraso há {dias} {'dia' if dias == 1 else 'dias'}"
            return texto, SEMI, VERMELHO, f"venceu {_data(vencimento or self.hoje)}"
        if vencimento is None:
            return "Sem data", SEMI, CINZA, None
        if vencimento == self.hoje:
            return f"Vence em {_data(vencimento)}", NEGRITO, AMBAR, None
        return f"Vence em {_data(vencimento)}", SEMI, CINZA, None

    def _rotulo_do_total(self, quantas: int) -> str:
        if self.periodo:
            return f"{_pessoas(quantas)} com movimentação"
        return _pessoas(quantas) if self.escolhidas else f"{_pessoas(quantas)} em aberto"

    def tabela(self) -> _Bloco:
        grupos = self._grupos()
        linhas: list[list[Any]] = [
            [
                _rotulo("PESSOA"),
                _rotulo("EMPRESTADO", direita=True),
                _rotulo("PAGO", direita=True),
                _rotulo("FALTA", direita=True),
                _rotulo(f"SITUAÇÃO\nEM {_data(self.hoje)}", entrelinha=1.2),
            ]
        ]
        estilo: list[tuple[Any, ...]] = [
            *_ESTILO_DE_TABELA,
            ("ALIGN", (1, 0), (3, -1), "RIGHT"),
            ("LEFTPADDING", (0, 0), (0, -1), 0),
            ("RIGHTPADDING", (0, 0), (3, -1), 8 * PX),
            ("LEFTPADDING", (1, 0), (3, -1), 8 * PX),
            ("LEFTPADDING", (4, 0), (4, -1), 14 * PX),
            ("RIGHTPADDING", (4, 0), (4, -1), 0),
            ("TOPPADDING", (0, 0), (-1, 0), 0),
            # Com `border-collapse`, a linha ocupa altura na tabela do navegador; aqui ela é só
            # desenhada, então a espessura entra no respiro de baixo de cada linha.
            ("BOTTOMPADDING", (0, 0), (-1, 0), 7.5 * PX),
        ]
        emprestado_total = pago_total = falta_total = pessoas = 0
        larguras: list[list[float]] = [[], [], [], []]
        for indice, (rotulo, cor, devedores) in enumerate(grupos):
            linha = len(linhas)
            falta = sum(d.total_aberto for d in devedores)
            # Só o rótulo tem o `letter-spacing`; o valor do grupo, não.
            linhas.append([_rotulo(rotulo, cor), "", "", _reais(falta), ""])
            estilo += [
                ("SPAN", (0, linha), (2, linha)),
                ("TOPPADDING", (0, linha), (-1, linha), (12 if indice else 10) * PX),
                ("BOTTOMPADDING", (0, linha), (-1, linha), 5 * PX),
                ("LINEBELOW", (0, linha), (-1, linha), PX, _cor(LINHA_MEDIA)),
                *_celula(3, linha, fonte=NEGRITO, tamanho=9, entrelinha=9 * 1.3, cor=cor),
                # O título do grupo não fica sozinho no pé da folha.
                ("NOSPLIT", (0, linha), (0, linha + 1)),
            ]
            for devedor in devedores:
                linha = len(linhas)
                emprestado, pago = _no_recorte(self.recorte[devedor.identificador], self.periodo)
                texto, fonte, cor_da_situacao, embaixo = self._situacao(devedor)
                situacao: Any = texto
                if embaixo:
                    situacao = [
                        _Texto(texto, fonte, 10, cor_da_situacao),
                        _Texto(embaixo, REGULAR, 9, CINZA),
                    ]
                linhas.append(
                    [
                        self._celula_do_nome(devedor),
                        _reais(emprestado),
                        _reais(pago),
                        _reais(devedor.total_aberto),
                        situacao,
                    ]
                )
                respiro = (6 if embaixo else 7) * PX
                estilo += [
                    ("TOPPADDING", (0, linha), (3, linha), 7 * PX),
                    ("BOTTOMPADDING", (0, linha), (3, linha), 8 * PX),
                    ("TOPPADDING", (4, linha), (4, linha), respiro),
                    ("BOTTOMPADDING", (4, linha), (4, linha), respiro + PX),
                    ("LINEBELOW", (0, linha), (-1, linha), PX, _cor(LINHA)),
                    ("FONTNAME", (3, linha), (3, linha), NEGRITO),
                    *_celula(4, linha, fonte=fonte, cor=cor_da_situacao),
                ]
                emprestado_total += emprestado
                pago_total += pago
                falta_total += devedor.total_aberto
                pessoas += 1
                for coluna, valor in enumerate((emprestado, pago, devedor.total_aberto)):
                    larguras[coluna].append(_largura(_reais(valor), NEGRITO, 10))
                larguras[3].append(_largura(texto, fonte, 10))
                if embaixo:
                    larguras[3].append(_largura(embaixo, REGULAR, 9))

        ultima = len(linhas) - 1
        estilo += [
            ("LINEBELOW", (0, ultima), (-1, ultima), 1.5 * PX, _cor(TINTA)),
            # O total não abre a folha de continuação sozinho: desce com a última pessoa.
            ("NOSPLIT", (0, ultima), (0, ultima + 1)),
        ]
        linhas.append(
            [
                _Texto(self._rotulo_do_total(pessoas), NEGRITO, 10, TINTA),
                _reais(emprestado_total),
                _reais(pago_total),
                _reais(falta_total),
                "",
            ]
        )
        estilo += [
            ("TOPPADDING", (0, -1), (-1, -1), 9 * PX),
            ("BOTTOMPADDING", (0, -1), (-1, -1), 0),
            ("FONTNAME", (1, -1), (2, -1), NEGRITO),
            ("FONTNAME", (3, -1), (3, -1), EXTRA),
            # Por último: ao partir a tabela, o reportlab repete a linha de baixo da última linha
            # da folha em cima da primeira da continuação — bem onde fica a dos títulos. Desenhada
            # depois, a dos títulos é a que aparece.
            ("LINEBELOW", (0, 0), (-1, 0), 1.5 * PX, _cor(TINTA)),
        ]
        for coluna, valor in enumerate((emprestado_total, pago_total, falta_total)):
            larguras[coluna].append(_largura(_reais(valor), EXTRA, 10))

        tabela = Table(
            linhas, colWidths=_colunas_de_pessoas(larguras, self.hoje), repeatRows=1, style=estilo
        )
        titulo = _estilo(14, EXTRA, entrelinha=1.2)
        cabeca: list[Flowable] = [Paragraph("Quem me deve", titulo)]
        if self.periodo:
            nota = (
                "Só quem emprestou ou pagou algo no período; os demais seguem no total a receber. "
                "Emprestado e Pago contam só o período; Falta e Situação são de "
                f"{_data(self.hoje)}."
            )
            cabeca += [Spacer(0, 4 * PX), Paragraph(escape(nota), _estilo(9.5, cor=CINZA))]
        cabeca.append(Spacer(0, 8 * PX))
        continuacao: list[Flowable] = [
            Paragraph("Quem me deve " + _span("· continuação", SEMI, CINZA, 10.5), titulo),
            Spacer(0, 8 * PX),
        ]
        pe = self._nota_da_tabela()
        # Quando a tabela passou da primeira folha, o histórico ainda começa numa folha nova.
        aviso = "O histórico por pessoa começa na próxima página."
        pe_na_continuacao = [*pe, Spacer(0, 22 * PX), Paragraph(aviso, _estilo(9.5, SEMI, CINZA))]
        return _Bloco(
            cabeca,
            tabela,
            continuacao,
            pe=pe,
            pe_na_continuacao=pe_na_continuacao,
            espaco_antes=(18 if self.periodo else 22) * PX,
        )

    def _nota_da_tabela(self) -> list[Flowable]:
        """A explicação da ordem, embaixo da tabela. No período ela já veio em cima."""
        if self.periodo:
            return []
        texto = "Mesma ordem do Início: em atraso há mais tempo primeiro, depois por data de "
        texto += "vencimento, por fim sem data"
        if self.escolhidas:
            texto += "; quem já quitou vem por último."
        else:
            texto += ". Quem tem dívida antiga já quitada tem ela somada na própria linha."
            quitados = self._quitados_do_recorte()
            if len(quitados) == 1:
                texto += (
                    f" A pessoa que já quitou tudo soma {_soma(quitados, emprestado=True)} "
                    "emprestados e devolvidos; ela aparece no histórico, marcada como quitada."
                )
            elif quitados:
                texto += (
                    f" As {len(quitados)} pessoas que já quitaram tudo somam "
                    f"{_soma(quitados, emprestado=True)} emprestados e devolvidos; elas aparecem "
                    "no histórico, marcadas como quitadas."
                )
        return [Spacer(0, 10 * PX), Paragraph(escape(texto), _estilo(9.5, cor=CINZA))]

    # -- histórico ------------------------------------------------------------

    def introducao_do_historico(self) -> list[Flowable]:
        if self.periodo:
            texto = (
                "Só as movimentações do período, na ordem em que aconteceram. Dívida anterior ao "
                f"recorte entra com o saldo que tinha em {_data(self.periodo[0])}."
            )
        else:
            texto = (
                "Cada dívida com seus pagamentos, na ordem em que aconteceram. O saldo é o que "
                "faltava depois de cada movimentação."
            )
            if not self.escolhidas:
                texto += " Mesma ordem da tabela; quem já quitou vem por último."
        return [
            Paragraph("Histórico por pessoa", _estilo(14, EXTRA, entrelinha=1.2)),
            Spacer(0, 4 * PX),
            Paragraph(escape(texto), _estilo(9.5, cor=CINZA)),
        ]

    def pessoas_do_historico(self) -> list[Devedor]:
        """Mesma ordem da tabela; quem quitou vem por último — inclusive no "Tudo"."""
        abertos = [d for d in self.abertos if d.identificador in self.recorte]
        return abertos + self._quitados_do_recorte()

    def _dividas_do_bloco(self, devedor: Devedor) -> list[Divida]:
        """As dívidas que o bloco da pessoa mostra (RN-175).

        No período, além das que tiveram movimento, entra toda dívida que estava aberta no
        primeiro dia, pela linha "Saldo anterior": sem ela, o cabeçalho do bloco falava de um
        atraso e de um "Falta" de dívida que não estava no papel.
        """
        escolhidas = {d.identificador for d in self.recorte[devedor.identificador].dividas}
        dividas = [
            d
            for d in devedor.dividas
            if d.identificador in escolhidas
            or (
                self.periodo is not None
                and d.emprestado_em < self.periodo[0]
                and _saldo_antes(d, self.periodo[0]) > 0
            )
        ]
        return sorted(dividas, key=lambda d: d.chave_de_antiguidade())

    def _situacao_do_bloco(self, devedor: Devedor, dividas: Sequence[Divida]) -> str:
        """ "2 dívidas, 1 quitada · a atual vence em 30/10/2026" — a linha embaixo do nome."""
        quitadas = sum(1 for d in dividas if d.quitada)
        texto = escape(f"{len(dividas)} {'dívida' if len(dividas) == 1 else 'dívidas'}")
        if quitadas and not devedor.quitado:
            texto += escape(f", {quitadas} {'quitada' if quitadas == 1 else 'quitadas'}")
        texto += " · "

        if devedor.quitado:
            quando = _data(devedor.quitado_em or self.hoje)
            frase = (
                f"quitada em {quando}" if len(dividas) == 1 else f"quitadas, a última em {quando}"
            )
            return texto + _span(frase, SEMI, VERDE)

        abertas = len(devedor.dividas_abertas())
        vencimento = devedor.proximo_vencimento()
        atual = "a atual " if abertas == 1 and len(dividas) > 1 else ""
        if devedor.status(self.hoje) is StatusDivida.ATRASADA:
            dias = devedor.dias_de_atraso(self.hoje)
            atraso = f"em atraso há {dias} {'dia' if dias == 1 else 'dias'}"
            texto += escape(f"{atual}venceu em {_data(vencimento or self.hoje)} · ")
            return texto + _span(atraso, SEMI, VERMELHO)
        if vencimento is None:
            return texto + _span("sem data de vencimento", SEMI)
        if abertas > 1:
            atual = "a próxima "
        frase = f"vence em {_data(vencimento)}"
        if vencimento == self.hoje:
            return texto + escape(atual) + _span(frase, NEGRITO, AMBAR)
        return texto + escape(atual) + _span(frase, SEMI)

    def _cabeca_da_pessoa(
        self, devedor: Devedor, dividas: Sequence[Divida], *, continuacao: bool
    ) -> list[Flowable]:
        nome = escape(devedor.nome)
        if continuacao:
            nome += " " + _span("· continuação", SEMI, CINZA, 10.5)
        esquerda: list[Flowable] = [Paragraph(nome, _estilo(13, EXTRA, entrelinha=1.2))]
        if not continuacao:
            esquerda += [
                Spacer(0, 2 * PX),
                Paragraph(self._situacao_do_bloco(devedor, dividas), _estilo(10, cor=CINZA)),
            ]
        falta = _reais(devedor.total_aberto)
        # Os dois herdam a entrelinha 1,45 da folha: o valor assenta na altura da linha da
        # situação, ao lado.
        direita = [
            _Texto("Falta", SEMI, 9.5, CINZA, entrelinha=1.45, direita=True),
            _Texto(falta, EXTRA, 13, VERDE if devedor.quitado else TINTA, entrelinha=1.45,
                   direita=True),
        ]  # fmt: skip
        coluna = max(_largura(falta, EXTRA, 13), _largura("Falta", SEMI, 9.5)) + 1
        estilo: list[tuple[Any, ...]] = [
            *_ESTILO_DE_TABELA,
            ("VALIGN", (0, 0), (-1, -1), "BOTTOM"),
            ("LEFTPADDING", (0, 0), (-1, -1), 0),
            ("RIGHTPADDING", (0, 0), (-1, -1), 0),
            ("RIGHTPADDING", (0, 0), (0, 0), 16 * PX),
            ("BOTTOMPADDING", (0, 0), (-1, -1), 0),
            ("TOPPADDING", (0, 0), (-1, -1), 0 if continuacao else 13.5 * PX),
        ]
        if not continuacao:
            estilo.append(("LINEABOVE", (0, 0), (-1, 0), 1.5 * PX, _cor(TINTA)))
        tabela = Table([[esquerda, direita]], colWidths=[LARGURA - coluna, coluna], style=estilo)
        return [tabela, Spacer(0, 10 * PX)]

    def _movimentos(self, divida: Divida) -> list[tuple[list[Any], dict[int, dict[str, Any]]]]:
        """Cada dívida com seus pagamentos, e o saldo dela depois de cada um.

        Cada linha vem com o estilo das células que fogem do padrão. No período, a dívida de
        antes do recorte entra pelo saldo que tinha no primeiro dia — sem isso, a coluna de saldo
        desceria de um número que o arquivo não mostra.
        """
        descricao = escape(divida.descricao or "")
        linhas: list[tuple[list[Any], dict[int, dict[str, Any]]]]
        if self.periodo and divida.emprestado_em < self.periodo[0]:
            inicio = self.periodo[0]
            saldo = _saldo_antes(divida, inicio)
            origem = f"empréstimo de {_data(divida.emprestado_em)}"
            texto = _span("Saldo anterior", SEMI) + " · " + (f"{descricao}, " if descricao else "")
            celulas = [
                _data(inicio),
                Paragraph(texto + escape(origem), _estilo(10, cor=CINZA, entrelinha=1.3)),
                "—",
                _reais(saldo),
            ]
            linhas = [(celulas, {2: {"cor": CINZA}})]
        else:
            saldo = divida.valor_centavos
            texto = _span("Empréstimo", SEMI) + (f" · {descricao}" if descricao else "")
            celulas = [
                _data(divida.emprestado_em),
                Paragraph(texto, _estilo(10, entrelinha=1.3)),
                _reais(saldo),
                _reais(saldo),
            ]
            linhas = [(celulas, {})]
        for pagamento in _validos(divida):
            if not _dentro(pagamento.pago_em, self.periodo):
                continue
            saldo -= pagamento.valor_centavos
            # O "Pagamento" sozinho é texto simples da tabela; o que quita leva o separador na cor
            # do texto, entre os dois trechos verdes, como no desenho.
            rotulo: Any = "Pagamento"
            if saldo == 0:
                quitou = (
                    _span("Pagamento", SEMI, VERDE) + " · " + _span("quitou a dívida", SEMI, VERDE)
                )
                rotulo = Paragraph(quitou, _estilo(10, entrelinha=1.3))
            celulas = [
                _data(pagamento.pago_em),
                rotulo,
                f"+{_reais(pagamento.valor_centavos)}",
                _reais(saldo),
            ]
            linhas.append((celulas, {1: {"fonte": SEMI, "cor": VERDE}, 2: {"cor": VERDE}}))
        return linhas

    def bloco(self, devedor: Devedor, *, primeiro: bool) -> _Bloco:
        dividas = self._dividas_do_bloco(devedor)
        linhas: list[list[Any]] = [
            [
                _rotulo("DATA"),
                _rotulo("MOVIMENTAÇÃO"),
                _rotulo("VALOR", direita=True),
                _rotulo("SALDO", direita=True),
            ]
        ]
        estilo: list[tuple[Any, ...]] = [
            *_ESTILO_DE_TABELA,
            ("TEXTCOLOR", (0, 0), (0, -1), _cor(CINZA)),
            ("ALIGN", (2, 0), (-1, -1), "RIGHT"),
            ("LEFTPADDING", (0, 0), (0, -1), 0),
            ("LEFTPADDING", (1, 0), (-1, -1), 8 * PX),
            ("RIGHTPADDING", (0, 0), (2, -1), 8 * PX),
            ("RIGHTPADDING", (3, 0), (3, -1), 0),
            ("TOPPADDING", (0, 0), (-1, 0), 0),
            ("BOTTOMPADDING", (0, 0), (-1, 0), 6 * PX),
        ]
        for divida in dividas:
            for celulas, extra in self._movimentos(divida):
                linha = len(linhas)
                linhas.append(celulas)
                estilo += [
                    ("TOPPADDING", (0, linha), (-1, linha), 6 * PX),
                    ("BOTTOMPADDING", (0, linha), (-1, linha), 7 * PX),
                    ("LINEBELOW", (0, linha), (-1, linha), PX, _cor(LINHA)),
                ]
                for coluna, mudancas in extra.items():
                    estilo += _celula(coluna, linha, **mudancas)
        # Por último, pelo mesmo motivo da tabela de pessoas: na continuação, a linha repetida
        # da folha anterior cai em cima desta, e ela tem de sair com a cor dos títulos.
        estilo.append(("LINEBELOW", (0, 0), (-1, 0), PX, _cor(LINHA_MEDIA)))
        # As larguras do desenho são de conteúdo (86px e 112px); o padding vem por fora.
        colunas = [94 * PX, LARGURA - (94 + 128 + 120) * PX, 128 * PX, 120 * PX]
        tabela = Table(linhas, colWidths=colunas, repeatRows=1, style=estilo)
        return _Bloco(
            self._cabeca_da_pessoa(devedor, dividas, continuacao=False),
            tabela,
            self._cabeca_da_pessoa(devedor, dividas, continuacao=True),
            espaco_antes=(14 if primeiro else 16) * PX,
        )

    # -- montagem -------------------------------------------------------------

    def historia(self) -> list[Flowable]:
        historia: list[Flowable] = [
            _Titulo(self._frase(), compacto=self.periodo is not None),
            self.destaque(),
            self.tabela(),
        ]
        pessoas = self.pessoas_do_historico()
        if pessoas:
            historia += [PageBreak(), *self.introducao_do_historico()]
            historia += [self.bloco(d, primeiro=i == 0) for i, d in enumerate(pessoas)]
        return historia

    def moldura(self, tela: canvas.Canvas, _documento: Any) -> None:
        """Cabeçalho e rodapé de toda folha — o número da página fica com o `_CanvasNumerado`."""
        largura, altura = A4
        base = altura - MARGEM - _base(10, 1)
        _escrever(tela, MARGEM, base, "Me Deve · Relatório de dívidas", SEMI, 10, CINZA)
        _escrever(tela, largura - MARGEM, base, self.cabecalho(), SEMI, 10, CINZA, direita=True)
        tela.setStrokeColor(_cor(LINHA))
        tela.setLineWidth(PX)
        tela.line(MARGEM, _FIM_DO_CABECALHO + PX / 2, largura - MARGEM, _FIM_DO_CABECALHO + PX / 2)
        tela.line(MARGEM, _INICIO_DO_RODAPE - PX / 2, largura - MARGEM, _INICIO_DO_RODAPE - PX / 2)
        base = _INICIO_DO_RODAPE - 9 * PX - _base(9.5, 1.3)
        _escrever(tela, MARGEM, base, RODAPE, SEMI, 9.5, CINZA)


def _soma(devedores: Sequence[Devedor], *, emprestado: bool = False) -> str:
    return _reais(sum(d.total_emprestado if emprestado else d.total_aberto for d in devedores))


def _colunas_de_pessoas(larguras: list[list[float]], hoje: date) -> list[float]:
    """PESSOA fica com os 34% do desenho; as outras dividem o resto pelo tamanho do que trazem.

    Valor nunca quebra de linha (RN-180): se a soma não couber, quem cede é a coluna do nome,
    que quebra.
    """
    titulos = ("EMPRESTADO", "PAGO", "FALTA", f"EM {_data(hoje)}")
    precisa = [
        max([*valores, _largura(titulo, NEGRITO, 9, 0.3 * PX)]) + (16 if indice < 3 else 14) * PX
        for indice, (valores, titulo) in enumerate(zip(larguras, titulos, strict=True))
    ]
    pessoa = 0.34 * LARGURA
    sobra = LARGURA - pessoa - sum(precisa)
    if sobra < 0:
        return [pessoa + sobra, *precisa]
    return [pessoa, *(p + sobra * p / sum(precisa) for p in precisa)]


def gerar(
    todos: Sequence[Devedor],
    escolhidos: Sequence[Devedor],
    *,
    periodo: tuple[date, date] | None,
    escolhidas: bool,
    agora: datetime,
) -> bytes:
    """O PDF do relatório.

    `todos` são as pessoas do recorte de pessoas, com o histórico inteiro — é delas o total a
    receber e a situação de hoje. `escolhidos` é o que `selecionar` deixou: quem teve atividade,
    só com as dívidas escolhidas (RN-175).
    """
    relatorio = _Relatorio(todos, escolhidos, periodo, escolhidas, agora)
    buffer = io.BytesIO()
    altura_util = _FIM_DO_CABECALHO - 18 * PX - (_INICIO_DO_RODAPE + 8 * PX)
    folha = Frame(
        MARGEM,
        _INICIO_DO_RODAPE + 8 * PX,
        LARGURA,
        altura_util,
        leftPadding=0,
        rightPadding=0,
        topPadding=0,
        bottomPadding=0,
    )
    documento = BaseDocTemplate(
        buffer,
        pagesize=A4,
        pageTemplates=[PageTemplate(frames=[folha], onPage=relatorio.moldura)],
        title="Relatório de dívidas — Me Deve",
        author="Me Deve",
        subject=relatorio.cabecalho(),
        # Sem isto o reportlab abre toda folha com a Helvetica, que entra no arquivo sem uso.
        initialFontName=REGULAR,
    )
    documento.build(relatorio.historia(), canvasmaker=_CanvasNumerado)
    return buffer.getvalue()
