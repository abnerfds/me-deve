"""O relatório PDF contra o desenho — `design/Relatorio PDF Template.dc.html`.

O arquivo é lido de volta pelo pypdf: o teste não confia em quem gerou. As pessoas e os números
são os do desenho (`cenario_do_relatorio`), e os números do desenho fecham entre si.
"""

from __future__ import annotations

import io
from collections.abc import Sequence
from datetime import date, datetime
from typing import cast

import pytest
from pypdf import PdfReader
from pypdf.generic import DictionaryObject

from app.dominio.modelos import Devedor
from app.dominio.relogio import FUSO
from app.servicos.exportacao import Recorte, _relatorio_em_pdf
from tests.unidade import cenario_do_relatorio as c
from tests.unidade.cenario_do_relatorio import divida, pagamento, pessoa


def _paginas(
    devedores: Sequence[Devedor], recorte: Recorte | None = None, agora: datetime = c.AGORA
) -> list[str]:
    pdf = _relatorio_em_pdf(devedores, recorte or Recorte(), agora)
    return [pagina.extract_text() for pagina in PdfReader(io.BytesIO(pdf)).pages]


def _corrido(texto: str) -> str:
    """O texto sem as quebras de linha do parágrafo — a frase inteira, onde quer que quebre."""
    return " ".join(texto.split())


def _linhas(texto: str) -> list[str]:
    return [linha.strip() for linha in texto.splitlines()]


def _depois(texto: str, rotulo: str, quantas: int) -> list[str]:
    """As células que vêm depois de `rotulo` na mesma linha da tabela, na ordem do desenho."""
    linhas = _linhas(texto)
    inicio = linhas.index(rotulo) + 1
    return linhas[inicio : inicio + quantas]


def _ordem(texto: str, nomes: Sequence[str]) -> list[str]:
    """Os nomes na ordem em que aparecem no texto."""
    return sorted(nomes, key=texto.index)


PERIODO = Recorte(periodo="datas", de=c.PERIODO[0], ate=c.PERIODO[1])

ABERTOS_NA_ORDEM_DO_INICIO = [
    "Construtora Horizonte",
    "Dona Lúcia",
    "Bruno Sales",
    "Rafa Moura",
    "Marcos Vinícius",
    "Pedro Alencar",
    "Ana Paula",
    "Juliana Reis",
]


# ---------------------------------------------------------------------------
# Tudo — páginas 1 a 3 do desenho
# ---------------------------------------------------------------------------


def test_os_totais_do_tudo_sao_os_do_desenho_e_fecham() -> None:
    """O quadro verde, a linha de total e a frase dos quitados.

    RN-032: o pagamento desfeito de R$ 500,00 da Construtora não entra em conta nenhuma — com
    ele, o "Recebi" e o "Falta" da Construtora mudariam e nenhum número abaixo fecharia.
    """
    # Os números do desenho fecham entre si: atrasado + em dia = a receber; emprestado - pago
    # dos abertos = a receber; somando os quitados chega-se ao Emprestei e ao Recebi.
    assert 98593125 + 337779 == 98930904
    assert 100580126 - 1649222 == 98930904
    assert 100580126 + 300665 == 100880791
    assert 1649222 + 300665 == 1949887

    paginas = _paginas(c.desenho())
    primeira = paginas[0]
    assert "Tudo o que registrei até 30 de outubro de 2026 · todo mundo: 8 pessoas em" in primeira
    assert "aberto e 12 que já quitaram." in primeira
    assert _depois(primeira, "Ainda tenho a receber em 30/10/2026", 9) == [
        "R$ 989.309,04",
        "Atrasado · 3 pessoas",
        "R$ 985.931,25",
        "Em dia · 5 pessoas",
        "R$ 3.377,79",
        "Emprestei",
        "R$ 1.008.807,91",
        "Recebi",
        "R$ 19.498,87",
    ]
    assert _depois(primeira, "8 pessoas em aberto", 3) == [
        "R$ 1.005.801,26",
        "R$ 16.492,22",
        "R$ 989.309,04",
    ]
    assert "As 12 pessoas que já quitaram tudo somam R$ 3.006,65" in primeira
    assert "R$ 500,00" not in "".join(paginas)


def test_a_tabela_e_agrupada_na_ordem_do_inicio_e_sem_quem_quitou() -> None:
    """RN-071 — atrasado há mais tempo primeiro, depois vencimento, por fim sem data."""
    primeira = _paginas(c.desenho())[0]

    assert _ordem(primeira, ABERTOS_NA_ORDEM_DO_INICIO) == ABERTOS_NA_ORDEM_DO_INICIO
    # Os rótulos dos grupos também estão no quadro verde; a tabela começa nos títulos.
    tabela = primeira[primeira.index("PESSOA") :]
    assert tabela.index("Atrasado · 3 pessoas") < tabela.index("Construtora Horizonte")
    assert tabela.index("Bruno Sales") < tabela.index("Em dia · 5 pessoas")
    assert tabela.index("Em dia · 5 pessoas") < tabela.index("Rafa Moura")
    # No "Tudo" de todo mundo, quem quitou fica fora da tabela, como no Início.
    assert "Carla Mendes" not in primeira
    assert "Quitou" not in primeira


def test_a_situacao_de_cada_linha() -> None:
    primeira = _paginas(c.desenho())[0]

    assert _depois(primeira, "Construtora Horizonte", 5) == [
        "R$ 999.054,32",
        "R$ 16.400,00",
        "R$ 982.654,32",
        "Em atraso há 122 dias",
        "venceu 30/06/2026",
    ]
    assert _depois(primeira, "Bruno Sales", 5)[3] == "Em atraso há 1 dia"
    assert _depois(primeira, "Rafa Moura", 5) == [
        "2 dívidas · 1 quitada",
        "R$ 742,22",
        "R$ 92,22",
        "R$ 650,00",
        "Vence em 30/10/2026",
    ]
    assert _depois(primeira, "Juliana Reis", 4)[3] == "Sem data"


def test_o_historico_segue_a_tabela_e_quem_quitou_vem_por_ultimo() -> None:
    paginas = _paginas(c.desenho())
    historico = "\n".join(paginas[1:])

    assert "Histórico por pessoa" in paginas[1]
    quitados = ["Carla Mendes", *(f"Quitou {indice:02d}" for indice in range(11, 0, -1))]
    nomes = [*ABERTOS_NA_ORDEM_DO_INICIO, *quitados]
    # Quem quitou por último vem primeiro entre os quitados, como em `11c`.
    assert _ordem(historico, nomes) == nomes

    assert "1 dívida · venceu em 30/06/2026 · em atraso há 122 dias" in historico
    assert "2 dívidas, 1 quitada · a atual vence em 30/10/2026" in historico
    assert "1 dívida · sem data de vencimento" in historico
    assert "1 dívida · quitada em 26/09/2026" in historico
    assert "Empréstimo · Material da obra, nota 4471" in historico
    assert _depois(historico, "18/06/2026", 3) == ["Pagamento", "+R$ 16.400,00", "R$ 982.654,32"]
    # O pagamento que zera a dívida diz isso; o saldo de cada dívida é dela, não da pessoa.
    assert _depois(historico, "12/09/2026", 3) == [
        "Pagamento · quitou a dívida",
        "+R$ 90,00",
        "R$ 0,00",
    ]
    assert _depois(historico, "09/10/2026", 3) == [
        "Empréstimo · Ingressos",
        "R$ 652,22",
        "R$ 652,22",
    ]


def test_cada_folha_tem_cabecalho_rodape_e_numero() -> None:
    paginas = _paginas(c.desenho())
    for numero, texto in enumerate(paginas, 1):
        assert "Me Deve · Relatório de dívidas" in texto
        assert "Tudo · gerado em 30/10/2026 às 17:42" in texto
        assert "Não substituem recibo nem contrato." in texto
        assert f"Página {numero} de {len(paginas)}" in texto
    # Tabela que coube na primeira folha não anuncia continuação nenhuma.
    assert "continuação" not in "".join(paginas)
    assert "começa na próxima página" not in paginas[0]


def test_a_fonte_e_a_figtree_embutida() -> None:
    """Nenhuma fonte do sistema: o PDF abre igual no celular de quem recebe."""
    pdf = _relatorio_em_pdf(c.desenho(), Recorte(), c.AGORA)
    fontes: dict[str, DictionaryObject] = {}
    for pagina in PdfReader(io.BytesIO(pdf)).pages:
        recursos = cast(DictionaryObject, pagina["/Resources"])
        for referencia in cast(DictionaryObject, recursos["/Font"]).values():
            fonte = cast(DictionaryObject, referencia.get_object())
            fontes[str(fonte["/BaseFont"])] = fonte

    # O reportlab embute um subconjunto: "AAAAAA+Figtree-Bold".
    assert {nome.split("+")[-1] for nome in fontes} == {
        "Figtree-Regular",
        "Figtree-SemiBold",
        "Figtree-Bold",
        "Figtree-ExtraBold",
    }
    for fonte in fontes.values():
        descritor = cast(DictionaryObject, fonte["/FontDescriptor"].get_object())
        assert "/FontFile2" in descritor


# ---------------------------------------------------------------------------
# Por período — páginas 4 e 5 do desenho
# ---------------------------------------------------------------------------


def test_o_periodo_conta_so_o_que_aconteceu_nele() -> None:
    """Emprestado e Pago contam o período; Falta, Situação e o total a receber são de hoje."""
    paginas = _paginas(c.desenho(), PERIODO)
    primeira = paginas[0]

    assert "01/09/2026 a 30/10/2026 · gerado em 30/10/2026 às 17:42" in primeira
    assert "Empréstimos e pagamentos de 1º de setembro a 30 de outubro de 2026 · todo" in primeira
    assert "mundo: 6 pessoas tiveram movimentação. Saldos e situação são de 30/10/2026." in primeira
    # O total a receber é de todo mundo, inclusive de quem não se mexeu no período.
    assert _depois(primeira, "Ainda tenho a receber em 30/10/2026", 9) == [
        "R$ 989.309,04",
        "Atrasado · 3 pessoas",
        "R$ 985.931,25",
        "Em dia · 5 pessoas",
        "R$ 3.377,79",
        "Emprestei no período",
        "R$ 4.422,22",
        "Recebi no período",
        "R$ 2.492,22",
    ]
    assert _depois(primeira, "Atrasado · 1 pessoa", 1) == ["R$ 1.200,00"]
    assert _depois(primeira, "Em dia · 4 pessoas", 1) == ["R$ 3.220,00"]
    assert _depois(primeira, "Quitou no período · 1 pessoa", 1) == ["R$ 0,00"]
    assert _depois(primeira, "Rafa Moura", 4) == [
        "2 dívidas · 1 quitada no período",
        "R$ 652,22",
        "R$ 92,22",
        "R$ 650,00",
    ]
    assert _depois(primeira, "Carla Mendes", 4) == [
        "R$ 0,00",
        "R$ 2.400,00",
        "R$ 0,00",
        "Quitada em 26/09/2026",
    ]
    assert _depois(primeira, "6 pessoas com movimentação", 3) == [
        "R$ 4.422,22",
        "R$ 2.492,22",
        "R$ 4.420,00",
    ]
    nomes = ["Dona Lúcia", "Rafa Moura", "Marcos Vinícius", "Pedro Alencar", "Ana Paula"]
    assert _ordem(primeira, [*nomes, "Carla Mendes"]) == [*nomes, "Carla Mendes"]
    # Quem não emprestou nem pagou no período fica fora — inclusive a Construtora, cujo único
    # movimento de setembro é um pagamento desfeito (RN-032).
    for fora in ("Construtora Horizonte", "Bruno Sales", "Juliana Reis", "Quitou 01"):
        assert fora not in "".join(paginas)


def test_a_divida_de_antes_do_periodo_entra_pelo_saldo_anterior() -> None:
    historico = "\n".join(_paginas(c.desenho(), PERIODO)[1:])

    assert "Dívida anterior ao recorte entra com o saldo que tinha em 01/09/2026." in _corrido(
        historico
    )
    # A frase quebra na coluna, como no desenho; o valor e o saldo vêm depois dela.
    assert "Saldo anterior · Churrasco, empréstimo de 02/08/2026 — R$ 90,00" in _corrido(historico)
    # O empréstimo de agosto não aparece como movimentação, com data e valor próprios.
    assert "R$ 90,00\nR$ 90,00" not in historico
    assert _depois(historico, "26/09/2026", 3) == [
        "Pagamento · quitou a dívida",
        "+R$ 2.400,00",
        "R$ 0,00",
    ]
    assert "2 dívidas, 1 quitada · a atual vence em 30/10/2026" in historico


def test_quem_quitou_depois_do_intervalo_nao_quitou_no_periodo() -> None:
    """Num intervalo que terminou antes de hoje, "Quitou no período" seria mentira."""
    virada = pessoa(
        "Virada de Ano",
        divida(10000, date(2025, 12, 20), None, None, pagamento(10000, date(2026, 1, 15))),
    )
    recorte = Recorte(periodo="datas", de=date(2025, 12, 15), ate=date(2026, 1, 10))

    primeira = _paginas([virada], recorte)[0]

    assert "Quitou · 1 pessoa" in primeira
    assert "Quitou no período" not in primeira
    # Ano diferente nas duas pontas: as duas levam o ano.
    assert "de 15 de dezembro de 2025 a 10 de janeiro de 2026" in primeira
    assert "1 pessoa teve movimentação." in primeira


# ---------------------------------------------------------------------------
# Por pessoas — páginas 6 e 7 do desenho
# ---------------------------------------------------------------------------


def test_por_pessoas_so_conta_as_escolhidas_e_mostra_quem_quitou() -> None:
    desenho = c.desenho()
    construtora, rafa, carla = desenho[0], desenho[3], desenho[8]
    recorte = Recorte(pessoas=(construtora.identificador, rafa.identificador, carla.identificador))

    paginas = _paginas(desenho, recorte)
    primeira = paginas[0]

    assert "Tudo · 3 pessoas · gerado em 30/10/2026 às 17:42" in primeira
    assert "3 pessoas escolhidas:" in primeira
    assert "Construtora Horizonte, Rafa Moura e Carla Mendes." in primeira
    assert _depois(primeira, "Ainda tenho a receber em 30/10/2026 · só das 3 pessoas", 9) == [
        "R$ 983.304,32",
        "Atrasado · 1 pessoa",
        "R$ 982.654,32",
        "Em dia · 1 pessoa",
        "R$ 650,00",
        "Emprestei",
        "R$ 1.002.196,54",
        "Recebi",
        "R$ 18.892,22",
    ]
    assert _depois(primeira, "Quitou · 1 pessoa", 1) == ["R$ 0,00"]
    assert _depois(primeira, "Carla Mendes", 4) == [
        "R$ 2.400,00",
        "R$ 2.400,00",
        "R$ 0,00",
        "Quitada em 26/09/2026",
    ]
    assert _depois(primeira, "3 pessoas", 3) == [
        "R$ 1.002.196,54",
        "R$ 18.892,22",
        "R$ 983.304,32",
    ]
    assert "quem já quitou vem por último." in _corrido(primeira)
    assert "Dona Lúcia" not in "".join(paginas)
    historico = "\n".join(paginas[1:])
    nomes = ["Construtora Horizonte", "Rafa Moura", "Carla Mendes"]
    assert _ordem(historico, nomes) == nomes


def test_uma_pessoa_no_periodo() -> None:
    """`11f` é o "por pessoas" com uma só; aqui ela ainda vem com período."""
    rafa = c.desenho()[3]
    recorte = Recorte(
        periodo="datas", de=c.PERIODO[0], ate=c.PERIODO[1], pessoas=(rafa.identificador,)
    )

    primeira = _paginas([rafa], recorte)[0]

    assert "01/09/2026 a 30/10/2026 · 1 pessoa · gerado em" in primeira
    assert "1 pessoa escolhida: Rafa Moura. Saldos e situação são de 30/10/2026." in _corrido(
        primeira
    )
    assert "Ainda tenho a receber em 30/10/2026 · só de 1 pessoa" in primeira
    assert "1 pessoa com movimentação" in primeira


# ---------------------------------------------------------------------------
# Continuação — páginas 8 e 9 do desenho
# ---------------------------------------------------------------------------


def test_tabela_e_bloco_longos_continuam_na_folha_seguinte() -> None:
    paginas = _paginas(c.longo())
    tudo = "\n".join(paginas)

    for numero, texto in enumerate(paginas, 1):
        assert f"Página {numero} de {len(paginas)}" in texto
        assert "Me Deve · Relatório de dívidas" in texto

    # A tabela passa da primeira folha: o título volta com "continuação" e a linha de títulos
    # se repete.
    assert "Quem me deve · continuação" in paginas[1]
    assert "PESSOA" in paginas[1]
    assert "23 pessoas em aberto" in paginas[1]
    assert "O histórico por pessoa começa na próxima página." in paginas[1]
    assert "As 31 pessoas que já quitaram tudo somam R$ 8.370,00" in paginas[1]

    # O bloco da Construtora não cabe numa folha: o nome volta com "continuação", sem a linha
    # de situação, e com os títulos da tabela.
    continua = next(t for t in paginas if "Construtora Horizonte · continuação" in t)
    assert "DATA" in continua
    assert "em atraso há" not in continua.split("Construtora Horizonte · continuação")[1][:80]
    # Nenhum pagamento some na virada.
    assert tudo.count("+R$ 3.000,00") == 30
    assert tudo.count("Pessoa 21") == 2
    assert tudo.count("Quitada 30") == 1


def test_o_titulo_da_pessoa_nunca_fica_sozinho_no_pe_da_folha() -> None:
    """Todo "Falta" de cabeça de bloco tem uma linha de movimentação embaixo, na mesma folha."""
    pdf = _relatorio_em_pdf(c.longo(), Recorte(), c.AGORA)
    for pagina in PdfReader(io.BytesIO(pdf)).pages:
        desenhado: list[tuple[str, float]] = []

        def anotar(
            texto: str,
            _cm: object,
            tm: list[float],
            *_resto: object,
            onde: list[tuple[str, float]] = desenhado,
        ) -> None:
            if texto.strip():
                onde.append((texto.strip(), tm[5]))

        pagina.extract_text(visitor_text=anotar)
        for texto, altura in desenhado:
            if texto != "Falta":
                continue
            abaixo = [t for t, y in desenhado if y < altura and t.startswith(("Empr", "Pag"))]
            assert abaixo, "cabeça de bloco sozinha no pé da folha"


# ---------------------------------------------------------------------------
# Bordas do modelo
# ---------------------------------------------------------------------------


def test_as_frases_no_singular() -> None:
    uma = pessoa("Única Aberta", divida(10000, date(2026, 10, 1), date(2026, 12, 1)))
    quitou = pessoa(
        "Única Quitada",
        divida(5000, date(2026, 9, 1), None, None, pagamento(5000, date(2026, 9, 2))),
    )

    primeira = _corrido(_paginas([uma, quitou])[0])

    assert "todo mundo: 1 pessoa em aberto e 1 que já quitou." in primeira
    assert "A pessoa que já quitou tudo soma R$ 50,00 emprestados e devolvidos" in primeira
    assert "1 pessoa em aberto" in primeira


def test_as_variacoes_da_linha_de_situacao_do_bloco() -> None:
    duas_abertas = pessoa(
        "Duas Abertas",
        divida(10000, date(2026, 10, 1), date(2026, 11, 10)),
        divida(20000, date(2026, 10, 2), date(2026, 11, 5)),
    )
    atrasada = pessoa(
        "Atrasada Com Quitada",
        divida(3000, date(2026, 8, 1), None, "Pizza", pagamento(3000, date(2026, 8, 5))),
        divida(7000, date(2026, 9, 1), date(2026, 10, 10), "Gás"),
    )
    quitou_duas = pessoa(
        "Quitou Duas",
        divida(1000, date(2026, 8, 1), None, None, pagamento(1000, date(2026, 8, 3))),
        divida(2000, date(2026, 9, 1), None, None, pagamento(2000, date(2026, 9, 20))),
    )

    historico = "\n".join(_paginas([duas_abertas, atrasada, quitou_duas])[1:])

    assert "2 dívidas · a próxima vence em 05/11/2026" in historico
    assert "2 dívidas, 1 quitada · a atual venceu em 10/10/2026 · em atraso há 20 dias" in historico
    assert "2 dívidas · quitadas, a última em 20/09/2026" in historico
    # Sem observação, o empréstimo é só "Empréstimo".
    assert "\nEmpréstimo\n" in historico


def test_saldo_anterior_sem_observacao() -> None:
    antiga = pessoa(
        "Sem Observação",
        divida(10000, date(2026, 7, 1), None, None, pagamento(4000, date(2026, 9, 10))),
    )

    historico = "\n".join(_paginas([antiga], PERIODO)[1:])

    assert "Saldo anterior · empréstimo de 01/07/2026" in historico
    assert _depois(historico, "10/09/2026", 3) == ["Pagamento", "+R$ 40,00", "R$ 60,00"]


def test_sem_ninguem_o_relatorio_sai_numa_folha() -> None:
    paginas = _paginas([])

    assert len(paginas) == 1
    assert "0 pessoas em aberto" in paginas[0]
    assert "Histórico por pessoa" not in paginas[0]


def test_pessoa_sem_divida_escolhida_ainda_tem_nome() -> None:
    """RN-123 — a última dívida foi apagada, a pessoa ficou; escolhida, ela é citada."""
    vazia = Devedor(c._id(), "Sem Dívida", datetime(2026, 9, 1, 12, tzinfo=FUSO))
    outra = c.desenho()[1]
    recorte = Recorte(pessoas=(vazia.identificador, outra.identificador))

    primeira = _corrido(_paginas([vazia, outra], recorte)[0])

    assert "2 pessoas escolhidas: Dona Lúcia e Sem Dívida." in primeira


def test_valor_enorme_nao_quebra_e_o_nome_cede() -> None:
    """RN-180 — valor nunca quebra; quando a soma das colunas não cabe, quem cede é o nome."""
    grande = pessoa(
        "Pessoa Com Muitas Dívidas Grandes",
        *(divida(99999999, date(2026, 9, 1), date(2026, 12, 1)) for _ in range(101)),
    )

    primeira = _paginas([grande])[0]

    assert "R$ 100.999.998,99" in _linhas(primeira)


def test_nome_com_marcacao_nao_quebra_o_pdf() -> None:
    """Nome e observação vêm do usuário: um "<" viraria marcação do `Paragraph`."""
    estranho = pessoa("Ana <b>& Cia", divida(1000, date(2026, 10, 1), None, "<i>nota</i> & cia"))

    texto = "\n".join(_paginas([estranho]))

    assert "Ana <b>& Cia" in texto
    assert "Empréstimo · <i>nota</i> & cia" in texto


# ---------------------------------------------------------------------------
# Segunda rodada — o que os revisores acharam
# ---------------------------------------------------------------------------


def _alturas(pdf: bytes, pagina: int) -> list[tuple[str, float]]:
    """(texto, altura na folha) de cada trecho desenhado — a posição, não só a presença."""
    desenhado: list[tuple[str, float]] = []

    def anotar(texto: str, cm: list[float], tm: list[float], *_resto: object) -> None:
        if texto.strip():
            desenhado.append((texto.strip(), tm[5] * cm[3] + cm[5]))

    PdfReader(io.BytesIO(pdf)).pages[pagina].extract_text(visitor_text=anotar)
    return desenhado


def _altura_de(desenhado: list[tuple[str, float]], comeco: str) -> float:
    return next(y for texto, y in desenhado if texto.startswith(comeco))


def test_centenas_de_escolhidas_nao_estouram_a_folha() -> None:
    """A frase do topo não se divide entre folhas: com duzentos nomes ela passava da página e o
    reportlab desistia do arquivo (500). Ela cita três e conta o resto."""
    gente = [
        pessoa(f"Pessoa de nome bem comprido que ocupa a linha toda {i:03d}",
               divida(1000 + i, date(2026, 9, 1), date(2026, 12, 1)))
        for i in range(300)
    ]  # fmt: skip
    recorte = Recorte(pessoas=tuple(d.identificador for d in gente))

    paginas = _paginas(gente, recorte)

    primeira = _corrido(paginas[0])
    frase = primeira[primeira.index("300 pessoas escolhidas:") : primeira.index("e mais 297.")]
    assert frase.count("Pessoa de nome bem comprido") == 3
    assert f"Página {len(paginas)} de {len(paginas)}" in paginas[-1]


def test_no_periodo_o_bloco_traz_a_divida_aberta_sem_movimento() -> None:
    """RN-175 — a dívida aberta no começo do período entra no bloco pelo saldo anterior.

    Sem ela, "Este mês" do Carlos dizia "1 dívida · em atraso há 121 dias" e "Falta R$ 1.100,00"
    com só a linha do Mercado no papel: o atraso e os R$ 800 eram de uma dívida que não aparecia.
    """
    carlos = pessoa(
        "Carlos Silva",
        divida(5000, date(2026, 3, 1), None, "Antiga", pagamento(5000, date(2026, 4, 1))),
        divida(80000, date(2026, 6, 1), date(2026, 7, 1), "Aluguel"),
        divida(30000, date(2026, 10, 5), None, "Mercado"),
    )

    paginas = _paginas([carlos], Recorte(periodo="mes"))

    # A tabela continua contando o período; Falta é o de hoje.
    assert _depois(paginas[0], "Carlos Silva", 3) == ["R$ 300,00", "R$ 0,00", "R$ 1.100,00"]
    historico = _corrido("\n".join(paginas[1:]))
    assert "2 dívidas · venceu em 01/07/2026 · em atraso há 121 dias" in historico
    assert "Falta R$ 1.100,00" in historico
    assert "01/10/2026 Saldo anterior · Aluguel, empréstimo de 01/06/2026 — R$ 800,00" in historico
    assert "05/10/2026 Empréstimo · Mercado R$ 300,00 R$ 300,00" in historico
    # A dívida quitada antes do período não tinha saldo a trazer.
    assert "Antiga" not in historico


def test_pagamento_no_primeiro_dia_do_periodo_conta_uma_vez() -> None:
    """O pagamento do dia 1º é movimento do período: não pode sair também do saldo anterior."""
    antiga = pessoa("Dia Primeiro", divida(10000, date(2026, 7, 1), None, None,
                                           pagamento(4000, date(2026, 9, 1))))  # fmt: skip

    historico = _corrido("\n".join(_paginas([antiga], PERIODO)[1:]))

    assert "empréstimo de 01/07/2026 — R$ 100,00" in historico
    assert "01/09/2026 Pagamento +R$ 40,00 R$ 60,00" in historico


def test_quitou_no_periodo_vale_para_todos_ou_para_ninguem() -> None:
    """Dois quitados, um dentro do intervalo e outro depois: o grupo não pode dizer "no período"."""
    dentro = pessoa(
        "Quitou Dentro",
        divida(10000, date(2025, 12, 18), None, None, pagamento(10000, date(2026, 1, 5))),
    )
    depois = pessoa(
        "Quitou Depois",
        divida(10000, date(2025, 12, 20), None, None, pagamento(10000, date(2026, 1, 15))),
    )
    recorte = Recorte(periodo="datas", de=date(2025, 12, 15), ate=date(2026, 1, 10))

    primeira = _paginas([dentro, depois], recorte)[0]

    assert "Quitou · 2 pessoas" in primeira
    assert "Quitou no período" not in primeira


def test_a_nota_fica_com_a_ultima_linha_da_tabela() -> None:
    """A nota não desce sozinha: com a tabela enchendo a folha, ela levava uma folha inteira."""
    for quantas in range(8, 26):
        gente = [
            pessoa(f"Pessoa {i:02d}", divida(1000, date(2026, 9, 1), date(2026, 12, 1)))
            for i in range(quantas)
        ]
        paginas = _paginas(gente)

        assert "Quem me deve" in paginas[0], quantas
        nota = next(i for i, t in enumerate(paginas) if "Mesma ordem do Início" in t)
        assert f"{quantas} pessoas em aberto" in paginas[nota], quantas
        assert f"Pessoa {quantas - 1:02d}" in paginas[nota], quantas
        assert "Histórico por pessoa" in paginas[nota + 1], quantas


def test_o_espaco_de_cima_nao_some_quando_o_bloco_parte() -> None:
    """A primeira parte de um bloco partido fica onde o bloco inteiro ficaria."""
    curto = _relatorio_em_pdf(c.desenho(), Recorte(), c.AGORA)
    longo = _relatorio_em_pdf(c.longo(), Recorte(), c.AGORA)

    def respiro(pdf: bytes, pagina: int, de_cima: str, de_baixo: str) -> float:
        desenhado = _alturas(pdf, pagina)
        return _altura_de(desenhado, de_cima) - _altura_de(desenhado, de_baixo)

    # "Quem me deve" partido, no longo; inteiro, no curto.
    assert respiro(longo, 0, "Recebi", "Quem me deve") == pytest.approx(
        respiro(curto, 0, "Recebi", "Quem me deve")
    )
    # O bloco da Construtora, o primeiro do histórico, também parte no longo.
    folha = next(
        i for i, pagina in enumerate(PdfReader(io.BytesIO(longo)).pages)
        if "Histórico por pessoa" in pagina.extract_text()
    )  # fmt: skip
    assert respiro(longo, folha, "Cada dívida", "Construtora") == pytest.approx(
        respiro(curto, 1, "Cada dívida", "Construtora")
    )


def test_na_continuacao_a_linha_dos_titulos_tem_a_cor_dos_titulos() -> None:
    """Ao partir, o reportlab repete a linha de baixo da última linha da folha em cima da primeira
    da continuação — em cima da linha dos títulos. A dos títulos tem de ganhar."""
    from app.servicos import relatorio_pdf as r

    construtora = c.longo()[0]
    relatorio = r._Relatorio([construtora], [construtora], None, False, c.AGORA)
    bloco = relatorio.bloco(construtora, primeiro=True)
    bloco.wrap(r.LARGURA, 2000)
    resto = bloco.split(r.LARGURA, 300)[2]
    resto.wrap(r.LARGURA, 2000)

    linhas = vars(vars(resto)["tabela"])["_linecmds"]
    na_borda = [
        cmd
        for cmd in linhas
        if (cmd[0] == "LINEBELOW" and cmd[1][1] == 0) or (cmd[0] == "LINEABOVE" and cmd[1][1] == 1)
    ]
    assert na_borda[-1][4] == r._cor(r.LINHA_MEDIA)


def test_o_nome_do_arquivo_de_marco_vai_sem_cedilha() -> None:
    """RN-178 — o mês por extenso entra no nome, e o nome atravessa qualquer sistema de arquivos."""
    from app.servicos.exportacao import nome_da_exportacao

    assert nome_da_exportacao(Recorte(periodo="mes"), date(2026, 3, 9), "csv") == (
        "me-deve_marco-2026.csv"
    )
