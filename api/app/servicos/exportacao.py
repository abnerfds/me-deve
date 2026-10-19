"""Exportação do histórico — recurso do Me Deve Pro (`11f`, `2a`).

RN-145: sem assinatura, responde 402 e o app abre o convite do plano (`4f`).

Dois formatos: CSV para quem vai abrir numa planilha e PDF para mandar no WhatsApp — que é o
caso do desenho de `11f`, onde o arquivo é a prova do acerto entre duas pessoas.
"""

from __future__ import annotations

import base64
import csv
import io
import re
import uuid
from collections.abc import Sequence
from dataclasses import dataclass, replace
from datetime import date, datetime

from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio import dinheiro
from app.dominio.erros import ErroDeRegra, PrecisaSerPro
from app.dominio.modelos import Devedor, Divida
from app.dominio.relogio import FUSO
from app.esquemas import devedores as esquemas
from app.infra import repositorio, tabelas

#: Margem do A4, em pontos.
MARGEM = 56

#: O que sobra de um nome depois de tirar o que não cabe num nome de arquivo.
_PERMITIDO = re.compile(r"[^0-9A-Za-zÀ-ÿ-]+")


def nome_do_arquivo(nome: str, extensao: str) -> str:
    """`11f` — "Carlos-Silva-historico.pdf".

    O nome vai para o cabeçalho `Content-Disposition`, que só aceita latin-1: um devedor
    chamado "Ana 💜" derrubava a exportação inteira com `UnicodeEncodeError`, depois de o PDF
    já ter sido gerado. Aqui sobram letras, números e hífen — e nunca aspas ou quebra de linha,
    que quebrariam o parsing do cabeçalho.
    """
    limpo = _PERMITIDO.sub("-", nome).strip("-")
    seguro = limpo.encode("ascii", "ignore").decode("ascii").strip("-")
    if not seguro:
        return f"historico.{extensao}"
    return f"{seguro}-historico.{extensao}"


#: Caracteres que fazem a planilha tratar a célula como fórmula.
_INICIO_DE_FORMULA = ("=", "+", "-", "@", "\t", "\r")


def _celula(valor: str) -> str:
    """Neutraliza fórmula em célula de texto.

    O arquivo é feito para ser mandado no WhatsApp: quem abre não é necessariamente quem
    cadastrou o nome. Um devedor chamado `=HYPERLINK(...)` executaria no Excel de quem recebeu.
    """
    return f"'{valor}" if valor.startswith(_INICIO_DE_FORMULA) else valor


CABECALHO = (
    "pessoa",
    "divida",
    "valor_emprestado",
    "emprestado_em",
    "vence_em",
    "pagamento",
    "pago_em",
    "saldo",
)


def exigir_pro(usuario: tabelas.Usuario, agora: datetime) -> None:
    """RN-141 e RN-145."""
    if usuario.pro_ate is None or usuario.pro_ate <= agora:
        raise PrecisaSerPro


async def registrar(
    sessao: AsyncSession, usuario: tabelas.Usuario, formato: str, agora: datetime
) -> None:
    """RN-145 — a linha que `12b` conta para dizer quantos relatórios saíram no mês.

    Quem chama é a **rota**, e não este módulo, por dois motivos que só aparecem juntos:

    1. O arquivo só é um relatório gerado quando **chega na pessoa**. `exportar_mes` também é
       chamado por dentro, pela ferramenta do Téo, que joga o PDF fora e usa só a linha de
       resumo do card — registrar no serviço contava um relatório que ninguém recebeu.
    2. A rota é quem commita. Registrado aqui e não commitado lá, o `close()` da sessão revertia
       a linha: a pessoa recebia o arquivo e o contador continuava zerado, para sempre.
    """
    sessao.add(tabelas.Exportacao(usuario_id=usuario.id, formato=formato, criado_em=agora))
    await sessao.flush()


async def relatorios_no_mes(sessao: AsyncSession, usuario_id: uuid.UUID, agora: datetime) -> int:
    """Quantos saíram no mês corrente, no fuso de São Paulo (RN-060).

    O corte é o mês **civil daqui**: uma exportação às 22h de 31/01 em São Paulo é de janeiro,
    ainda que em UTC já seja fevereiro.
    """
    aqui = agora.astimezone(FUSO)
    comeco = datetime(aqui.year, aqui.month, 1, tzinfo=FUSO)
    total = await sessao.scalar(
        select(func.count())
        .select_from(tabelas.Exportacao)
        .where(
            tabelas.Exportacao.usuario_id == usuario_id,
            tabelas.Exportacao.criado_em >= comeco,
        )
    )
    return total or 0


async def exportar(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    devedor_id: uuid.UUID,
    agora: datetime,
    formato: str,
) -> esquemas.ArquivoExportado:
    """`11f` — o arquivo pronto, em base64, com a linha de resumo que o sheet mostra."""
    if formato == "pdf":
        nome, bytes_do_arquivo = await historico_em_pdf(sessao, usuario, devedor_id, agora)
        tipo = "application/pdf"
    else:
        nome, texto = await historico_em_csv(sessao, usuario, devedor_id, agora)
        bytes_do_arquivo = texto.encode("utf-8")
        tipo = "text/csv; charset=utf-8"

    devedor = await repositorio.carregar_devedor(sessao, usuario.id, devedor_id)
    return esquemas.ArquivoExportado(
        nome=nome,
        tipo=tipo,
        conteudo_base64=base64.b64encode(bytes_do_arquivo).decode("ascii"),
        resumo=resumo_do_historico(devedor),
    )


async def historico_em_csv(
    sessao: AsyncSession, usuario: tabelas.Usuario, devedor_id: uuid.UUID, agora: datetime
) -> tuple[str, str]:
    """Devolve (nome do arquivo, conteúdo). O nome segue o de `11f`: `Carlos-Silva-historico`."""
    # A posse vem ANTES do plano (RN-091 antes de RN-145): quem não é dono recebe 404 seja
    # assinante ou não. Na ordem inversa, um invasor sem Pro recebia 402 e aprendia que a rota
    # existe — e um invasor com Pro receberia 404 só por acidente da ordem das checagens.
    devedor = await repositorio.carregar_devedor(sessao, usuario.id, devedor_id)
    exigir_pro(usuario, agora)

    buffer = io.StringIO()
    escritor = csv.writer(buffer, delimiter=";")
    escritor.writerow(CABECALHO)
    for divida in devedor.dividas:
        base = [
            _celula(devedor.nome),
            _celula(divida.descricao or ""),
            dinheiro.formatar_reais(divida.valor_centavos),
            divida.emprestado_em.isoformat(),
            divida.vence_em.isoformat() if divida.vence_em else "",
        ]
        validos = [p for p in divida.pagamentos if p.vale]
        if not validos:
            escritor.writerow([*base, "", "", dinheiro.formatar_reais(divida.saldo)])
            continue
        restante = divida.valor_centavos
        for pagamento in sorted(validos, key=lambda p: (p.pago_em, str(p.identificador))):
            restante -= pagamento.valor_centavos
            escritor.writerow(
                [
                    *base,
                    dinheiro.formatar_reais(pagamento.valor_centavos),
                    pagamento.pago_em.isoformat(),
                    dinheiro.formatar_reais(restante),
                ]
            )

    return nome_do_arquivo(devedor.nome, "csv"), buffer.getvalue()


def _linhas_do_historico(devedor: Devedor) -> list[tuple[str, str, str, str]]:
    """As mesmas linhas do CSV, prontas para a tabela do PDF."""
    linhas: list[tuple[str, str, str, str]] = []
    for divida in sorted(devedor.dividas, key=lambda d: (d.emprestado_em, str(d.identificador))):
        # A descrição cede antes do sufixo: é ele que diz se a linha é empréstimo ou pagamento.
        descricao = (divida.descricao or "Dívida")[:38]
        linhas.append(
            (
                divida.emprestado_em.strftime("%d/%m/%Y"),
                f"{descricao} · emprestado",
                dinheiro.formatar_reais(divida.valor_centavos),
                dinheiro.formatar_reais(divida.saldo),
            )
        )
        restante = divida.valor_centavos
        validos = [p for p in divida.pagamentos if p.vale]
        for pagamento in sorted(validos, key=lambda p: (p.pago_em, str(p.identificador))):
            restante -= pagamento.valor_centavos
            linhas.append(
                (
                    pagamento.pago_em.strftime("%d/%m/%Y"),
                    f"{descricao} · pagamento",
                    f"- {dinheiro.formatar_reais(pagamento.valor_centavos)}",
                    dinheiro.formatar_reais(restante),
                )
            )
    return linhas


def resumo_do_historico(devedor: Devedor) -> str:
    """A linha do sheet de `11f`: "2 dívidas · 3 pagamentos"."""
    pagamentos = sum(1 for d in devedor.dividas for p in d.pagamentos if p.vale)
    dividas = len(devedor.dividas)
    return (
        f"{dividas} {'dívida' if dividas == 1 else 'dívidas'} · "
        f"{pagamentos} {'pagamento' if pagamentos == 1 else 'pagamentos'}"
    )


#: Como o mês aparece no card de `4d`: "PDF de agosto pronto".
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


def _pagamentos_do_mes(
    devedores: Sequence[Devedor], ano: int, mes: int
) -> list[tuple[date, str, str, int]]:
    """(dia, pessoa, o quê, valor) de tudo que entrou no mês, do mais antigo ao mais novo."""
    linhas = [
        (pagamento.pago_em, devedor.nome, divida.descricao or "Dívida", pagamento.valor_centavos)
        for devedor in devedores
        for divida in devedor.dividas
        for pagamento in divida.pagamentos
        if pagamento.vale and pagamento.pago_em.year == ano and pagamento.pago_em.month == mes
    ]
    return sorted(linhas, key=lambda linha: (linha[0], linha[1]))


def resumo_do_mes(linhas: list[tuple[date, str, str, int]]) -> str:
    """A linha do card de `4d`: "12 pagamentos · R$ 320 recebidos"."""
    quantos = len(linhas)
    total = sum(linha[3] for linha in linhas)
    return (
        f"{quantos} {'pagamento' if quantos == 1 else 'pagamentos'} · "
        f"{dinheiro.formatar_reais_compacto(total)} recebidos"
    )


def _mes_valido(ano: int, mes: int) -> None:
    if not 1 <= mes <= 12:
        raise ErroDeRegra("RN-146", "Mês precisa estar entre 1 e 12.")
    if not 2000 <= ano <= 2200:
        raise ErroDeRegra("RN-146", "Ano fora do que dá para exportar.")


async def exportar_mes(
    sessao: AsyncSession, usuario: tabelas.Usuario, ano: int, mes: int, agora: datetime
) -> esquemas.ArquivoExportado:
    """`4d` — o PDF dos pagamentos de um mês, pronto para mandar no WhatsApp. Pro (RN-145)."""
    _mes_valido(ano, mes)
    exigir_pro(usuario, agora)

    devedores = await repositorio.carregar_devedores(sessao, usuario.id)
    linhas = _pagamentos_do_mes(devedores, ano, mes)
    titulo = f"Pagamentos de {MESES_POR_EXTENSO[mes - 1]} de {ano}"
    resumo = resumo_do_mes(linhas)

    buffer = io.BytesIO()
    tela = canvas.Canvas(buffer, pagesize=A4)
    largura, altura = A4

    tela.setTitle(f"{titulo} — Me Deve")
    tela.setFont("Helvetica-Bold", 18)
    tela.drawString(MARGEM, altura - MARGEM, titulo)

    tela.setFont("Helvetica", 10)
    tela.drawString(
        MARGEM,
        altura - MARGEM - 18,
        f"{resumo} · gerado em {agora.date().strftime('%d/%m/%Y')}",
    )

    y = altura - MARGEM - 52
    tela.setFont("Helvetica-Bold", 10)
    for texto, x in (("Data", 0), ("Pessoa", 90), ("O quê", 250), ("Valor", 430)):
        tela.drawString(MARGEM + x, y, texto)
    y -= 6
    tela.line(MARGEM, y, largura - MARGEM, y)

    tela.setFont("Helvetica", 10)
    for dia, pessoa, descricao, valor in linhas:
        y -= 18
        if y < MARGEM + 40:
            tela.showPage()
            tela.setFont("Helvetica", 10)
            y = altura - MARGEM
        tela.drawString(MARGEM, y, dia.strftime("%d/%m/%Y"))
        tela.drawString(MARGEM + 90, y, pessoa[:28])
        tela.drawString(MARGEM + 250, y, descricao[:28])
        tela.drawString(MARGEM + 430, y, dinheiro.formatar_reais(valor))

    tela.setFont("Helvetica-Oblique", 9)
    tela.drawString(MARGEM, MARGEM, "Gerado pelo Me Deve · medeve.atoslogos.com")
    tela.showPage()
    tela.save()

    return esquemas.ArquivoExportado(
        nome=nome_do_arquivo(f"{MESES_POR_EXTENSO[mes - 1]}-{ano}", "pdf"),
        tipo="application/pdf",
        conteudo_base64=base64.b64encode(buffer.getvalue()).decode("ascii"),
        resumo=resumo,
    )


async def historico_em_pdf(
    sessao: AsyncSession, usuario: tabelas.Usuario, devedor_id: uuid.UUID, agora: datetime
) -> tuple[str, bytes]:
    """`11f` — o PDF que a pessoa manda no WhatsApp. Recurso Pro (RN-145)."""
    # A posse vem antes do plano, como no CSV.
    devedor = await repositorio.carregar_devedor(sessao, usuario.id, devedor_id)
    exigir_pro(usuario, agora)

    hoje = agora.date()
    buffer = io.BytesIO()
    tela = canvas.Canvas(buffer, pagesize=A4)
    largura, altura = A4

    tela.setTitle(f"Histórico de {devedor.nome} — Me Deve")
    tela.setFont("Helvetica-Bold", 18)
    tela.drawString(MARGEM, altura - MARGEM, devedor.nome)

    tela.setFont("Helvetica", 10)
    tela.drawString(
        MARGEM,
        altura - MARGEM - 18,
        f"{resumo_do_historico(devedor)} · gerado em {hoje.strftime('%d/%m/%Y')}",
    )

    tela.setFont("Helvetica-Bold", 11)
    tela.drawString(MARGEM, altura - MARGEM - 44, "Emprestado")
    tela.drawString(MARGEM + 130, altura - MARGEM - 44, "Recebido")
    tela.drawString(MARGEM + 260, altura - MARGEM - 44, "Em aberto")
    tela.setFont("Helvetica", 11)
    tela.drawString(MARGEM, altura - MARGEM - 60, dinheiro.formatar_reais(devedor.total_emprestado))
    tela.drawString(MARGEM + 130, altura - MARGEM - 60, dinheiro.formatar_reais(devedor.total_pago))
    tela.drawString(
        MARGEM + 260, altura - MARGEM - 60, dinheiro.formatar_reais(devedor.total_aberto)
    )

    y = altura - MARGEM - 92
    tela.setFont("Helvetica-Bold", 10)
    for texto, x in (("Data", 0), ("O quê", 90), ("Valor", 330), ("Saldo", 430)):
        tela.drawString(MARGEM + x, y, texto)
    y -= 6
    tela.line(MARGEM, y, largura - MARGEM, y)

    tela.setFont("Helvetica", 10)
    for data, descricao, valor, saldo in _linhas_do_historico(devedor):
        y -= 18
        if y < MARGEM + 40:
            # Histórico longo continua na página seguinte, com o mesmo desenho.
            tela.showPage()
            tela.setFont("Helvetica", 10)
            y = altura - MARGEM
        tela.drawString(MARGEM, y, data)
        tela.drawString(MARGEM + 90, y, descricao[:38])
        tela.drawString(MARGEM + 330, y, valor)
        tela.drawString(MARGEM + 430, y, saldo)

    tela.setFont("Helvetica-Oblique", 9)
    tela.drawString(MARGEM, MARGEM, "Gerado pelo Me Deve · medeve.atoslogos.com")
    tela.showPage()
    tela.save()

    return nome_do_arquivo(devedor.nome, "pdf"), buffer.getvalue()


@dataclass(frozen=True)
class Recorte:
    """`25b` — o que a folha de exportação decide: formato, período e quem.

    O formato fica fora daqui de propósito: ele muda o arquivo, não a seleção, e a prévia de
    `25b` precisa contar as mesmas linhas para os dois (RN-177).
    """

    periodo: str = "tudo"
    de: date | None = None
    ate: date | None = None
    pessoas: tuple[uuid.UUID, ...] = ()


#: Os quatro períodos de `25b`, na ordem em que ele os desenha.
PERIODOS = ("tudo", "mes", "ano", "datas")


def _intervalo(recorte: Recorte, hoje: date) -> tuple[date | None, date | None]:
    """O período escolhido virado em duas datas — `None` de um lado é "sem limite"."""
    if recorte.periodo == "mes":
        return date(hoje.year, hoje.month, 1), hoje
    if recorte.periodo == "ano":
        return date(hoje.year, 1, 1), hoje
    if recorte.periodo == "datas":
        return recorte.de, recorte.ate
    return None, None


def validar_recorte(recorte: Recorte) -> None:
    """RN-176 — o recorte precisa fazer sentido antes de virar arquivo."""
    if recorte.periodo not in PERIODOS:
        raise ErroDeRegra("RN-176", "Período que não existe.")
    if recorte.periodo != "datas":
        return
    if recorte.de is None or recorte.ate is None:
        raise ErroDeRegra("RN-176", "Escolha as duas datas.")
    if recorte.de > recorte.ate:
        raise ErroDeRegra("RN-176", "A primeira data vem antes da segunda.")


def _no_periodo(divida: Divida, de: date | None, ate: date | None) -> bool:
    """A dívida teve **alguma coisa** dentro do período: o empréstimo ou um pagamento."""
    datas = [divida.emprestado_em, *[p.pago_em for p in divida.pagamentos if p.vale]]
    return any((de is None or data >= de) and (ate is None or data <= ate) for data in datas)


def selecionar(devedores: Sequence[Devedor], recorte: Recorte, hoje: date) -> list[Devedor]:
    """RN-175 — quem entra no arquivo, com o histórico **inteiro** de cada dívida escolhida.

    O período escolhe as dívidas por atividade — empréstimo ou pagamento dentro dele. Ele não
    corta os pagamentos de dentro de uma dívida escolhida: cortados, a coluna de saldo passaria
    a descer de um número que o arquivo não mostra, e o arquivo é justamente a prova do acerto
    entre duas pessoas.
    """
    de, ate = _intervalo(recorte, hoje)
    escolhidos = []
    for devedor in devedores:
        if recorte.pessoas and devedor.identificador not in recorte.pessoas:
            continue
        dividas = tuple(d for d in devedor.dividas if _no_periodo(d, de, ate))
        if dividas:
            escolhidos.append(replace(devedor, dividas=dividas))
    return escolhidos


def contar(devedores: Sequence[Devedor]) -> tuple[int, int]:
    """(dívidas, pagamentos) do que foi escolhido — os números da frase de `25b`."""
    dividas = sum(len(d.dividas) for d in devedores)
    pagamentos = sum(
        1 for d in devedores for divida in d.dividas for p in divida.pagamentos if p.vale
    )
    return dividas, pagamentos


def _apelido_do_recorte(recorte: Recorte, hoje: date) -> str:
    """O pedaço do nome do arquivo que diz **qual** recorte é este."""
    if recorte.periodo == "mes":
        return f"{hoje.year}-{hoje.month:02d}"
    if recorte.periodo == "ano":
        return str(hoje.year)
    if recorte.periodo == "datas" and recorte.de and recorte.ate:
        return f"{recorte.de.isoformat()}-a-{recorte.ate.isoformat()}"
    return "tudo"


def nome_da_exportacao(recorte: Recorte, hoje: date, extensao: str) -> str:
    """`25c` — "me-deve-tudo-2026-09-04.csv".

    O nome carrega o recorte **e** o dia: dois exports diferentes na mesma pasta não podem se
    sobrescrever, e quem recebe o arquivo meses depois precisa saber o que tem dentro sem abrir
    (RN-178).
    """
    quantas = len(recorte.pessoas)
    pessoas = f"-{quantas}-pessoa{'' if quantas == 1 else 's'}" if quantas else ""
    return f"me-deve-{_apelido_do_recorte(recorte, hoje)}{pessoas}-{hoje.isoformat()}.{extensao}"


def _linhas_de_todos(devedores: Sequence[Devedor]) -> list[list[str]]:
    """As mesmas colunas do CSV de `11f`, agora com todo mundo dentro do mesmo arquivo."""
    linhas: list[list[str]] = []
    for devedor in sorted(devedores, key=lambda d: (d.nome.lower(), str(d.identificador))):
        for divida in sorted(
            devedor.dividas, key=lambda d: (d.emprestado_em, str(d.identificador))
        ):
            base = [
                _celula(devedor.nome),
                _celula(divida.descricao or ""),
                dinheiro.formatar_reais(divida.valor_centavos),
                divida.emprestado_em.isoformat(),
                divida.vence_em.isoformat() if divida.vence_em else "",
            ]
            validos = [p for p in divida.pagamentos if p.vale]
            if not validos:
                linhas.append([*base, "", "", dinheiro.formatar_reais(divida.saldo)])
                continue
            restante = divida.valor_centavos
            for pagamento in sorted(validos, key=lambda p: (p.pago_em, str(p.identificador))):
                restante -= pagamento.valor_centavos
                linhas.append(
                    [
                        *base,
                        dinheiro.formatar_reais(pagamento.valor_centavos),
                        pagamento.pago_em.isoformat(),
                        dinheiro.formatar_reais(restante),
                    ]
                )
    return linhas


#: Onde começa a coluna do saldo em aberto, no cabeçalho de cada pessoa.
_COLUNA_DO_SALDO = 260


def _cabecalho_da_pessoa(
    tela: canvas.Canvas, devedor: Devedor, y: float, recorte: Recorte, *, continuacao: bool = False
) -> None:
    """O nome e o quanto ele ainda deve — **do que está neste arquivo**.

    O rótulo diz "neste recorte" quando o filtro é um período: `selecionar` entrega o devedor só
    com as dívidas escolhidas, e o total sai delas. Sem essa palavra, o PDF de "este mês" de
    quem deve R$ 1.100 anunciava "em aberto R$ 300,00" na linha que a pessoa lê primeiro — e é
    esse arquivo que vai no WhatsApp para o devedor.
    """
    rotulo = "em aberto" if recorte.periodo == "tudo" else "em aberto neste recorte"
    saldo = f"{rotulo} {dinheiro.formatar_reais(devedor.total_aberto)}"

    tela.setFont("Helvetica", 10)
    largura_do_saldo = tela.stringWidth(saldo, "Helvetica", 10)
    tela.drawRightString(A4[0] - MARGEM, y, saldo)

    # O nome cede o que passar da coluna do saldo: RN-002 permite 60 caracteres, e a partir de
    # uns 45 o nome e o valor eram desenhados um por cima do outro.
    tela.setFont("Helvetica-Bold", 12)
    nome = devedor.nome + (" (continuação)" if continuacao else "")
    sobra = A4[0] - 2 * MARGEM - largura_do_saldo - 16
    while tela.stringWidth(nome, "Helvetica-Bold", 12) > sobra and len(nome) > 1:
        nome = nome[:-1]
    tela.drawString(MARGEM, y, nome)


def _titulo_do_recorte(recorte: Recorte, hoje: date) -> str:
    """Como o recorte se apresenta no topo do PDF e na frase de `25b`."""
    if recorte.periodo == "mes":
        return f"{MESES_POR_EXTENSO[hoje.month - 1].capitalize()} de {hoje.year}"
    if recorte.periodo == "ano":
        return f"Ano de {hoje.year}"
    if recorte.periodo == "datas" and recorte.de and recorte.ate:
        return f"De {recorte.de.strftime('%d/%m/%Y')} a {recorte.ate.strftime('%d/%m/%Y')}"
    return "Tudo"


def resumo_da_exportacao(dividas: int, pagamentos: int) -> str:
    """A linha de `25c`: "38 dívidas · 51 pagamentos"."""
    return (
        f"{dividas} {'dívida' if dividas == 1 else 'dívidas'} · "
        f"{pagamentos} {'pagamento' if pagamentos == 1 else 'pagamentos'}"
    )


def _dados_em_csv(devedores: Sequence[Devedor]) -> bytes:
    buffer = io.StringIO()
    escritor = csv.writer(buffer, delimiter=";")
    escritor.writerow(CABECALHO)
    escritor.writerows(_linhas_de_todos(devedores))
    return buffer.getvalue().encode("utf-8")


def _dados_em_pdf(devedores: Sequence[Devedor], recorte: Recorte, hoje: date) -> bytes:
    """O mesmo desenho de `11f`, com uma seção por pessoa."""
    dividas, pagamentos = contar(devedores)
    buffer = io.BytesIO()
    tela = canvas.Canvas(buffer, pagesize=A4)
    largura, altura = A4
    titulo = _titulo_do_recorte(recorte, hoje)

    tela.setTitle(f"Me Deve — {titulo}")
    tela.setFont("Helvetica-Bold", 18)
    tela.drawString(MARGEM, altura - MARGEM, f"Me Deve — {titulo}")
    tela.setFont("Helvetica", 10)
    tela.drawString(
        MARGEM,
        altura - MARGEM - 18,
        f"{resumo_da_exportacao(dividas, pagamentos)} · gerado em {hoje.strftime('%d/%m/%Y')}",
    )

    y = altura - MARGEM - 52
    for devedor in sorted(devedores, key=lambda d: (d.nome.lower(), str(d.identificador))):
        if y < MARGEM + 80:
            tela.showPage()
            y = altura - MARGEM
        _cabecalho_da_pessoa(tela, devedor, y, recorte)
        y -= 8
        tela.line(MARGEM, y, largura - MARGEM, y)
        y -= 16

        for data, descricao, valor, saldo in _linhas_do_historico(devedor):
            if y < MARGEM + 40:
                tela.showPage()
                y = altura - MARGEM
                # O nome volta no alto da página nova: sem ele, uma folha inteira de linhas
                # ficava sem dono, e um arquivo com dez pessoas vira dez páginas anônimas.
                _cabecalho_da_pessoa(tela, devedor, y, recorte, continuacao=True)
                y -= 8
                tela.line(MARGEM, y, largura - MARGEM, y)
                y -= 16
                tela.setFont("Helvetica", 10)
            tela.drawString(MARGEM, y, data)
            # O corte cabe no que sobra da coluna, e preserva o sufixo que diz o que a linha é:
            # cortando a string já montada, uma observação longa comia o "· pagamento" inteiro.
            tela.drawString(MARGEM + 90, y, descricao)
            tela.drawRightString(MARGEM + 400, y, valor)
            tela.drawRightString(largura - MARGEM, y, saldo)
            y -= 16
        y -= 12

    tela.setFont("Helvetica", 9)
    tela.drawString(MARGEM, MARGEM - 20, "Gerado pelo Me Deve · medeve.atoslogos.com")
    tela.showPage()
    tela.save()
    return buffer.getvalue()


async def exportar_dados(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    recorte: Recorte,
    agora: datetime,
    formato: str,
) -> esquemas.ArquivoExportado:
    """`25b` e `25c` — a exportação geral: formato, período e quem, num arquivo só. Pro (RN-145)."""
    validar_recorte(recorte)
    # A posse vem ANTES do plano (RN-091 antes de RN-145), como em `11f`: na ordem inversa, quem
    # pede a exportação de uma pessoa que não é dele aprende, pelo 402, que ela existe.
    devedores = await carregar_do_recorte(sessao, usuario, recorte)
    exigir_pro(usuario, agora)

    hoje = agora.astimezone(FUSO).date()
    escolhidos = selecionar(devedores, recorte, hoje)
    dividas, pagamentos = contar(escolhidos)

    if formato == "pdf":
        conteudo = _dados_em_pdf(escolhidos, recorte, hoje)
        tipo = "application/pdf"
    else:
        conteudo = _dados_em_csv(escolhidos)
        tipo = "text/csv; charset=utf-8"

    return esquemas.ArquivoExportado(
        nome=nome_da_exportacao(recorte, hoje, "pdf" if formato == "pdf" else "csv"),
        tipo=tipo,
        conteudo_base64=base64.b64encode(conteudo).decode("ascii"),
        resumo=resumo_da_exportacao(dividas, pagamentos),
    )


async def carregar_do_recorte(
    sessao: AsyncSession, usuario: tabelas.Usuario, recorte: Recorte
) -> list[Devedor]:
    """Os devedores do recorte — cada pessoa escolhida passa por RN-091 antes de qualquer coisa.

    Quem não é dono recebe 404 na pessoa que pediu, e não um arquivo vazio: silenciar o pedido
    diria que a pessoa não tem dívidas, quando o que houve é que ela não é dele.
    """
    for pessoa in recorte.pessoas:
        await repositorio.carregar_devedor(sessao, usuario.id, pessoa)
    return list(await repositorio.carregar_devedores(sessao, usuario.id))


async def previa(
    sessao: AsyncSession, usuario: tabelas.Usuario, recorte: Recorte, agora: datetime
) -> esquemas.PreviaDaExportacao:
    """RN-177 — a frase de `25b` conta exatamente o que o arquivo vai trazer.

    Ela sai da **mesma** seleção que gera o arquivo: contada por outro caminho, a frase
    prometeria 38 dívidas e o arquivo traria outras tantas, e ninguém confere um número desses
    depois de abrir a planilha.
    """
    validar_recorte(recorte)
    devedores = await carregar_do_recorte(sessao, usuario, recorte)
    exigir_pro(usuario, agora)

    hoje = agora.astimezone(FUSO).date()
    escolhidos = selecionar(devedores, recorte, hoje)
    dividas, pagamentos = contar(escolhidos)
    return esquemas.PreviaDaExportacao(
        dividas=dividas,
        pagamentos=pagamentos,
        pessoas=len(escolhidos),
        titulo=_titulo_do_recorte(recorte, hoje),
    )
