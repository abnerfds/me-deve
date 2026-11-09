"""Rotas da lista, do detalhe, das dívidas, dos pagamentos e do desfazer."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Response, status

from app.dependencias import Agora, Config, Sessao, UsuarioAtual
from app.esquemas import devedores as esquemas
from app.esquemas import resumo as esquemas_resumo
from app.infra import repositorio
from app.servicos import devedores as servico
from app.servicos import exportacao, journal
from app.servicos import resumo as servico_resumo

rotas = APIRouter(tags=["devedores"])


@rotas.get("/devedores")
async def listar(
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cursor: str | None = None,
    busca: str = "",
    filtro: str = "",
) -> esquemas.PaginaDeDevedores:
    """`5a` — Início. `1f` é esta rota devolvendo lista vazia.

    `27a` acrescentou a busca do topo e os dois chips que filtram (`atrasados`, `em_dia`).
    """
    return await servico.listar(sessao, usuario.id, cursor, relogio.hoje(), busca, filtro)


@rotas.get("/devedores/quitados")
async def listar_quitados(
    sessao: Sessao, usuario: UsuarioAtual, relogio: Agora, cfg: Config
) -> esquemas.ListaDeQuitados:
    """`11c`, agora sob o desenho de `27e`; com o cartão do `52k`."""
    return await servico.listar_quitados(sessao, usuario.id, relogio, cfg)


@rotas.get("/devedores/{devedor_id}")
async def detalhar(
    devedor_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora, cfg: Config
) -> esquemas.DetalheDoDevedor:
    """`1h` e `7b`."""
    return await servico.detalhar(sessao, usuario.id, devedor_id, relogio, cfg)


@rotas.patch("/devedores/{devedor_id}")
async def renomear_devedor(
    devedor_id: uuid.UUID,
    pedido: esquemas.PedidoDeRenomeacao,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
) -> esquemas.DetalheDoDevedor:
    """`4e` — "Renomear pessoa" (RN-112)."""
    detalhe = await servico.renomear_devedor(sessao, usuario.id, devedor_id, pedido, relogio)
    await sessao.commit()
    return detalhe


@rotas.patch("/pagamentos/{pagamento_id}")
async def editar_pagamento(
    pagamento_id: uuid.UUID,
    pedido: esquemas.PedidoDeEdicaoDePagamento,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
) -> esquemas.DetalheDoDevedor:
    """`11d` — a linha do pagamento, editada onde ela está (RN-113)."""
    detalhe = await servico.editar_pagamento(sessao, usuario.id, pagamento_id, pedido, relogio)
    await sessao.commit()
    return detalhe


@rotas.delete("/pagamentos/{pagamento_id}")
async def apagar_pagamento(
    pagamento_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.DetalheDoDevedor:
    """`11d` — "Remover" tira a linha do histórico (RN-114)."""
    detalhe = await servico.apagar_pagamento(sessao, usuario.id, pagamento_id, relogio)
    await sessao.commit()
    return detalhe


@rotas.delete("/devedores/{devedor_id}", status_code=status.HTTP_204_NO_CONTENT)
async def apagar_devedor(devedor_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual) -> Response:
    """RN-123 — sem volta."""
    await servico.apagar_devedor(sessao, usuario.id, devedor_id)
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.post("/devedores/{devedor_id}/pagamentos", status_code=status.HTTP_201_CREATED)
async def registrar_pagamento(
    devedor_id: uuid.UUID,
    pedido: esquemas.PedidoDePagamento,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
) -> esquemas.PagamentoRegistrado:
    """`1i` e `7c`."""
    registro = await servico.registrar_pagamento(
        sessao, usuario.id, devedor_id, pedido, relogio, cfg
    )
    await sessao.commit()
    return registro


@rotas.post("/devedores/{devedor_id}/quitar", status_code=status.HTTP_201_CREATED)
async def quitar_tudo(
    devedor_id: uuid.UUID,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
) -> esquemas.PagamentoRegistrado:
    """`7b` — "Marcar tudo como quitado" (RN-056), numa transação só."""
    registro = await servico.quitar(sessao, usuario.id, devedor_id, None, relogio, cfg)
    await sessao.commit()
    return registro


@rotas.post("/dividas", status_code=status.HTTP_201_CREATED)
async def criar_divida(
    pedido: esquemas.PedidoDeDivida,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    resposta: Response,
) -> esquemas.DetalheDoDevedor:
    """`1g` e `7a`.

    O cabeçalho `X-Devedor-Ja-Existia` diz ao app se deve mostrar o aviso de `7a` ("O Carlos já
    te deve...") e trocar o rótulo do botão para "Adicionar às dívidas".
    """
    criada = await servico.criar_divida(sessao, usuario.id, pedido, relogio)
    await sessao.commit()
    resposta.headers["X-Devedor-Ja-Existia"] = "1" if criada.devedor_ja_existia else "0"
    return criada.detalhe


@rotas.patch("/dividas/{divida_id}")
async def editar_divida(
    divida_id: uuid.UUID,
    pedido: esquemas.PedidoDeEdicaoDeDivida,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
) -> esquemas.DividaEditada:
    """`11d`."""
    editada = await servico.editar_divida(sessao, usuario.id, divida_id, pedido, relogio, cfg)
    await sessao.commit()
    return editada


@rotas.delete("/dividas/{divida_id}", status_code=status.HTTP_204_NO_CONTENT)
async def apagar_divida(divida_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual) -> Response:
    """Item "Apagar dívida" do menu `4e`. RN-123."""
    await servico.apagar_divida(sessao, usuario.id, divida_id)
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.post("/dividas/{divida_id}/quitar", status_code=status.HTTP_201_CREATED)
async def quitar_divida(
    divida_id: uuid.UUID,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
) -> esquemas.PagamentoRegistrado:
    """ "Marcar como quitada" do menu `4e` — RN-055."""
    linha = await repositorio.buscar_linha_da_divida(sessao, usuario.id, divida_id)
    registro = await servico.quitar(sessao, usuario.id, linha.devedor_id, divida_id, relogio, cfg)
    await sessao.commit()
    return registro


@rotas.post("/journal/{journal_id}/desfazer", status_code=status.HTTP_204_NO_CONTENT)
async def desfazer(
    journal_id: uuid.UUID,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
) -> Response:
    """O "Desfazer" do toast e da conversa do Téo — RN-120 a RN-122."""
    await journal.desfazer(sessao, usuario.id, journal_id, relogio.agora(), cfg)
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.get("/resumo")
async def resumo(sessao: Sessao, usuario: UsuarioAtual, relogio: Agora) -> esquemas_resumo.Resumo:
    """`1k`."""
    return await servico_resumo.calcular(sessao, usuario.id, relogio.hoje())


@rotas.get("/resumo/extrato")
async def extrato(sessao: Sessao, usuario: UsuarioAtual, relogio: Agora) -> esquemas_resumo.Extrato:
    """`45a` — o Resumo novo: total, atraso e o extrato mês a mês."""
    return await servico_resumo.extrato(sessao, usuario.id, relogio.hoje())


@rotas.get("/exportacoes/mensal.pdf")
async def exportar_mes_em_pdf(
    ano: int, mes: int, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.ArquivoExportado:
    """`4d` — "Me manda o PDF de agosto". Recurso Pro (RN-145).

    Vem antes das rotas por devedor: `mensal` não é um UUID, e com a ordem invertida o
    roteador tentava casar `{devedor_id}.pdf` primeiro e respondia 422.
    """
    agora = relogio.agora()
    arquivo = await exportacao.exportar_mes(sessao, usuario, ano, mes, agora)
    await exportacao.registrar(sessao, usuario, "pdf", agora)
    await sessao.commit()
    return arquivo


def _recorte(
    periodo: str = "tudo",
    de: date | None = None,
    ate: date | None = None,
    pessoas: Annotated[list[uuid.UUID] | None, Query()] = None,
) -> exportacao.Recorte:
    """`25b` — os três controles da folha viram um recorte só, igual nas três rotas."""
    return exportacao.Recorte(periodo=periodo, de=de, ate=ate, pessoas=tuple(pessoas or ()))


Do = Annotated[exportacao.Recorte, Depends(_recorte)]


@rotas.get("/exportacoes/previa")
async def previa_da_exportacao(
    recorte: Do, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.PreviaDaExportacao:
    """`25b` — a frase acima do botão. Não gera arquivo e não conta relatório (RN-177)."""
    return await exportacao.previa(sessao, usuario, recorte, relogio.agora())


@rotas.get("/exportacoes/dados.csv")
async def exportar_dados_em_csv(
    recorte: Do, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.ArquivoExportado:
    """`25b` — "Gerar planilha". Recurso Pro (RN-145)."""
    agora = relogio.agora()
    arquivo = await exportacao.exportar_dados(sessao, usuario, recorte, agora, "csv")
    await exportacao.registrar(sessao, usuario, "csv", agora)
    await sessao.commit()
    return arquivo


@rotas.get("/exportacoes/dados.pdf")
async def exportar_dados_em_pdf(
    recorte: Do, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.ArquivoExportado:
    """`25b` — "Gerar relatório". Recurso Pro (RN-145)."""
    agora = relogio.agora()
    arquivo = await exportacao.exportar_dados(sessao, usuario, recorte, agora, "pdf")
    await exportacao.registrar(sessao, usuario, "pdf", agora)
    await sessao.commit()
    return arquivo


@rotas.get("/exportacoes/{devedor_id}.csv")
async def exportar_historico(
    devedor_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.ArquivoExportado:
    """`11f` — "Compartilhar histórico" em CSV. Recurso Pro (RN-145)."""
    agora = relogio.agora()
    arquivo = await exportacao.exportar(sessao, usuario, devedor_id, agora, "csv")
    await exportacao.registrar(sessao, usuario, "csv", agora)
    await sessao.commit()
    return arquivo


@rotas.get("/exportacoes/{devedor_id}.pdf")
async def exportar_historico_em_pdf(
    devedor_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.ArquivoExportado:
    """`11f` — o PDF que vai no WhatsApp. Recurso Pro (RN-145)."""
    agora = relogio.agora()
    arquivo = await exportacao.exportar(sessao, usuario, devedor_id, agora, "pdf")
    await exportacao.registrar(sessao, usuario, "pdf", agora)
    await sessao.commit()
    return arquivo
