"""Exportação do histórico — recurso do Me Deve Pro (`11f`, `2a`).

RN-145: sem assinatura, responde 402 e o app abre o convite do plano (`4f`).

Dois formatos: CSV para quem vai abrir numa planilha e PDF para mandar no WhatsApp — que é o
caso do desenho de `11f`, onde o arquivo é a prova do acerto entre duas pessoas.
"""

from __future__ import annotations

import asyncio
import base64
import calendar
import csv
import io
import re
import uuid
from collections.abc import Sequence
from dataclasses import dataclass, replace
from datetime import date, datetime

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio import dinheiro
from app.dominio.erros import ErroDeRegra, PrecisaSerPro
from app.dominio.modelos import Devedor, Divida, StatusDivida
from app.dominio.relogio import FUSO
from app.esquemas import devedores as esquemas
from app.infra import repositorio, tabelas
from app.servicos import relatorio_pdf

# Reexportado: o card de `4d` (`app.teo.ferramentas`) lê o mês por extenso daqui.
from app.servicos.relatorio_pdf import MESES_POR_EXTENSO as MESES_POR_EXTENSO
from app.servicos.resumo import NOMES_DOS_MESES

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
    "Data",
    "Pessoa",
    "Dívida",
    "Tipo",
    "Valor",
    "Saldo da dívida",
    "Vencimento",
    "Situação",
)

#: A situação da dívida no dia da exportação, como a coluna "Situação" escreve.
_SITUACAO = {
    StatusDivida.ATRASADA: "Atrasado",
    StatusDivida.EM_DIA: "Em dia",
    StatusDivida.QUITADA: "Quitado",
}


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
        nome, bytes_do_arquivo = await historico_em_csv(sessao, usuario, devedor_id, agora)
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
) -> tuple[str, bytes]:
    """Devolve (nome do arquivo, conteúdo). O nome segue o de `11f`: `Carlos-Silva-historico`."""
    # A posse vem ANTES do plano (RN-091 antes de RN-145): quem não é dono recebe 404 seja
    # assinante ou não. Na ordem inversa, um invasor sem Pro recebia 402 e aprendia que a rota
    # existe — e um invasor com Pro receberia 404 só por acidente da ordem das checagens.
    devedor = await repositorio.carregar_devedor(sessao, usuario.id, devedor_id)
    exigir_pro(usuario, agora)
    hoje = agora.astimezone(FUSO).date()
    return nome_do_arquivo(devedor.nome, "csv"), _planilha([devedor], hoje, None, None)


def resumo_do_historico(devedor: Devedor) -> str:
    """A linha do sheet de `11f`: "2 dívidas · 3 pagamentos"."""
    pagamentos = sum(1 for d in devedor.dividas for p in d.pagamentos if p.vale)
    dividas = len(devedor.dividas)
    return (
        f"{dividas} {'dívida' if dividas == 1 else 'dívidas'} · "
        f"{pagamentos} {'pagamento' if pagamentos == 1 else 'pagamentos'}"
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


async def _devedores_do_mes(
    sessao: AsyncSession, usuario: tabelas.Usuario, ano: int, mes: int, agora: datetime
) -> Sequence[Devedor]:
    _mes_valido(ano, mes)
    exigir_pro(usuario, agora)
    return await repositorio.carregar_devedores(sessao, usuario.id)


async def resumo_do_mes_exportado(
    sessao: AsyncSession, usuario: tabelas.Usuario, ano: int, mes: int, agora: datetime
) -> str:
    """`4d` — só a linha do card, com as mesmas recusas do arquivo (RN-145, RN-146).

    O Téo mostra o card e o app busca o PDF quando a pessoa toca em "Compartilhar": desenhar o
    arquivo aqui para jogá-lo fora gastava segundos do único worker da API.
    """
    devedores = await _devedores_do_mes(sessao, usuario, ano, mes, agora)
    return resumo_do_mes(_pagamentos_do_mes(devedores, ano, mes))


async def exportar_mes(
    sessao: AsyncSession, usuario: tabelas.Usuario, ano: int, mes: int, agora: datetime
) -> esquemas.ArquivoExportado:
    """`4d` — o PDF dos pagamentos de um mês, pronto para mandar no WhatsApp. Pro (RN-145)."""
    devedores = await _devedores_do_mes(sessao, usuario, ano, mes, agora)
    # O mês é o caso "por período" do relatório: do dia 1 ao último dia, com todo mundo.
    ultimo = calendar.monthrange(ano, mes)[1]
    recorte = Recorte(periodo="datas", de=date(ano, mes, 1), ate=date(ano, mes, ultimo))
    conteudo = await _relatorio_fora_do_loop(devedores, recorte, agora)

    return esquemas.ArquivoExportado(
        nome=nome_do_arquivo(f"{MESES_POR_EXTENSO[mes - 1]}-{ano}", "pdf"),
        tipo="application/pdf",
        conteudo_base64=base64.b64encode(conteudo).decode("ascii"),
        resumo=resumo_do_mes(_pagamentos_do_mes(devedores, ano, mes)),
    )


async def historico_em_pdf(
    sessao: AsyncSession, usuario: tabelas.Usuario, devedor_id: uuid.UUID, agora: datetime
) -> tuple[str, bytes]:
    """`11f` — o PDF que a pessoa manda no WhatsApp. Recurso Pro (RN-145)."""
    # A posse vem antes do plano, como no CSV.
    devedor = await repositorio.carregar_devedor(sessao, usuario.id, devedor_id)
    exigir_pro(usuario, agora)

    # O caso "por pessoas" do relatório, com uma pessoa só.
    recorte = Recorte(pessoas=(devedor.identificador,))
    conteudo = await _relatorio_fora_do_loop([devedor], recorte, agora)
    return nome_do_arquivo(devedor.nome, "pdf"), conteudo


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


def _entre(dia: date, de: date | None, ate: date | None) -> bool:
    return (de is None or dia >= de) and (ate is None or dia <= ate)


def _no_periodo(divida: Divida, de: date | None, ate: date | None) -> bool:
    """A dívida teve **alguma coisa** dentro do período: o empréstimo ou um pagamento."""
    datas = [divida.emprestado_em, *[p.pago_em for p in divida.pagamentos if p.vale]]
    return any(_entre(data, de, ate) for data in datas)


def _aberta_no_inicio(divida: Divida, de: date | None) -> bool:
    """A dívida vinha de antes do período e ainda devia algo no primeiro dia dele."""
    return (
        de is not None and divida.emprestado_em < de and relatorio_pdf.saldo_antes(divida, de) > 0
    )


def selecionar(devedores: Sequence[Devedor], recorte: Recorte, hoje: date) -> list[Devedor]:
    """RN-175 — quem entra no arquivo, e com que dívidas. A prévia conta isto (RN-177).

    A pessoa entra pela **atividade** — empréstimo ou pagamento dentro do período. Entrando, vêm
    as dívidas com atividade e também as que estavam abertas no primeiro dia: no PDF elas abrem
    com o "Saldo anterior", e sem elas o atraso e o "Falta" da pessoa falariam de dívida que não
    está no papel. Pagamento de dentro de uma dívida escolhida não é cortado aqui; o PDF mostra
    só o período, e o CSV o histórico inteiro.
    """
    de, ate = _intervalo(recorte, hoje)
    escolhidos = []
    for devedor in devedores:
        if recorte.pessoas and devedor.identificador not in recorte.pessoas:
            continue
        if not any(_no_periodo(d, de, ate) for d in devedor.dividas):
            continue
        dividas = tuple(
            d for d in devedor.dividas if _no_periodo(d, de, ate) or _aberta_no_inicio(d, de)
        )
        escolhidos.append(replace(devedor, dividas=dividas))
    return escolhidos


def contar(devedores: Sequence[Devedor], recorte: Recorte, hoje: date) -> tuple[int, int]:
    """(dívidas, pagamentos) do que foi escolhido — os números da frase de `25b`.

    Pagamento só conta se é do período: o PDF e a planilha mostram só os de dentro dele.
    """
    de, ate = _intervalo(recorte, hoje)
    dividas = sum(len(d.dividas) for d in devedores)
    pagamentos = sum(
        1
        for d in devedores
        for divida in d.dividas
        for p in divida.pagamentos
        if p.vale and _entre(p.pago_em, de, ate)
    )
    return dividas, pagamentos


def _apelido_do_recorte(recorte: Recorte, hoje: date) -> str:
    """O pedaço do nome do arquivo que diz **qual** recorte é este."""
    if recorte.periodo == "mes":
        # Sem acento: "março" vira "marco", e o nome atravessa qualquer sistema de arquivos.
        return f"{NOMES_DOS_MESES[hoje.month - 1].replace('ç', 'c')}-{hoje.year}"
    if recorte.periodo == "ano":
        return str(hoje.year)
    if recorte.periodo == "datas" and recorte.de and recorte.ate:
        return f"{recorte.de.isoformat()}_a_{recorte.ate.isoformat()}"
    return hoje.isoformat()


def nome_da_exportacao(recorte: Recorte, hoje: date, extensao: str) -> str:
    """`25c` — "me-deve_2026-10-30.csv", "me-deve_outubro-2026.csv" (RN-178).

    O nome diz o que tem dentro sem abrir: o recorte de pessoas e o período, ou o dia da
    exportação quando o período é tudo.
    """
    quantas = len(recorte.pessoas)
    pessoas = f"_{quantas}-pessoa{'' if quantas == 1 else 's'}" if quantas else ""
    return f"me-deve{pessoas}_{_apelido_do_recorte(recorte, hoje)}.{extensao}"


def _reais(centavos: int) -> str:
    """ "982654,32" — sem "R$" e sem ponto de milhar, para a planilha somar."""
    return f"{centavos // 100},{centavos % 100:02d}"


def _linhas(
    devedores: Sequence[Devedor], hoje: date, de: date | None, ate: date | None
) -> list[list[str]]:
    """Uma linha por movimentação do período, a mais antiga primeiro.

    O saldo é o da dívida logo depois da movimentação, contado sobre o histórico inteiro: fora
    do período a linha some, mas o pagamento dela continua descontado.

    A dívida que já estava aberta no primeiro dia abre com uma linha "Saldo anterior", como no
    PDF. Sem ela, a dívida antiga sem movimento no período entrava na prévia e no PDF e sumia da
    planilha: "2 dívidas" na folha, uma só no arquivo.
    """
    linhas: list[tuple[date, list[str]]] = []
    for devedor in sorted(devedores, key=lambda d: (d.nome.lower(), str(d.identificador))):
        for divida in sorted(devedor.dividas, key=lambda d: d.chave_de_antiguidade()):
            fatos: list[tuple[date, str, int, int]] = []
            if de is not None and _aberta_no_inicio(divida, de):
                anterior = relatorio_pdf.saldo_antes(divida, de)
                fatos.append((de, "Saldo anterior", anterior, anterior))
            saldo = divida.valor_centavos
            movimentos = [(divida.emprestado_em, "Empréstimo", saldo, saldo)]
            for pagamento in relatorio_pdf.validos(divida):
                saldo -= pagamento.valor_centavos
                movimentos.append((pagamento.pago_em, "Pagamento", pagamento.valor_centavos, saldo))
            fatos += [fato for fato in movimentos if _entre(fato[0], de, ate)]
            linhas += [
                (
                    dia,
                    [
                        f"{dia:%d/%m/%Y}",
                        _celula(devedor.nome),
                        _celula(divida.descricao or ""),
                        tipo,
                        _reais(valor),
                        _reais(saldo_depois),
                        f"{divida.vence_em:%d/%m/%Y}" if divida.vence_em else "",
                        _SITUACAO[divida.status(hoje)],
                    ],
                )
                for dia, tipo, valor, saldo_depois in fatos
            ]
    # Ordenação estável: no mesmo dia, o empréstimo continua antes do pagamento da mesma dívida.
    return [linha for _, linha in sorted(linhas, key=lambda item: item[0])]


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


def _planilha(devedores: Sequence[Devedor], hoje: date, de: date | None, ate: date | None) -> bytes:
    """O CSV de `design/Relatorio CSV.dc.html`: ";" e UTF-8 com BOM, como o Excel em português
    abre sem assistente e sem quebrar os acentos."""
    buffer = io.StringIO()
    escritor = csv.writer(buffer, delimiter=";")
    escritor.writerow(CABECALHO)
    escritor.writerows(_linhas(devedores, hoje, de, ate))
    return buffer.getvalue().encode("utf-8-sig")


def _relatorio_em_pdf(devedores: Sequence[Devedor], recorte: Recorte, agora: datetime) -> bytes:
    """O relatório de `design/Relatorio PDF Template.dc.html` — um só para `25b`, `11f` e `4d`.

    Cada entrada só escolhe o recorte; a seleção é a mesma de `selecionar`, que é a que a prévia
    conta (RN-177).
    """
    hoje = agora.astimezone(FUSO).date()
    de, ate = _intervalo(recorte, hoje)
    todos = [d for d in devedores if not recorte.pessoas or d.identificador in recorte.pessoas]
    return relatorio_pdf.gerar(
        todos,
        selecionar(todos, recorte, hoje),
        periodo=(de, ate) if de is not None and ate is not None else None,
        escolhidas=bool(recorte.pessoas),
        agora=agora,
    )


async def _relatorio_fora_do_loop(
    devedores: Sequence[Devedor], recorte: Recorte, agora: datetime
) -> bytes:
    """Desenhar o PDF é CPU pura, e um relatório longo leva segundos. Em produção roda um worker
    só: dentro do loop, esse tempo parava todas as outras requisições junto."""
    return await asyncio.to_thread(_relatorio_em_pdf, devedores, recorte, agora)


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
    dividas, pagamentos = contar(escolhidos, recorte, hoje)

    if formato == "pdf":
        conteudo = await _relatorio_fora_do_loop(devedores, recorte, agora)
        tipo = "application/pdf"
    else:
        conteudo = _planilha(escolhidos, hoje, *_intervalo(recorte, hoje))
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

    Não exige Pro (RN-145): a frase só conta o que a pessoa já vê na própria lista, e é ela que
    mostra a quem não assina o que o Pro geraria.
    """
    validar_recorte(recorte)
    devedores = await carregar_do_recorte(sessao, usuario, recorte)

    hoje = agora.astimezone(FUSO).date()
    escolhidos = selecionar(devedores, recorte, hoje)
    dividas, pagamentos = contar(escolhidos, recorte, hoje)
    return esquemas.PreviaDaExportacao(
        dividas=dividas,
        pagamentos=pagamentos,
        pessoas=len(escolhidos),
        titulo=_titulo_do_recorte(recorte, hoje),
    )
