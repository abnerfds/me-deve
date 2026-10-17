"""Os avisos do Google Play (RTDN), entregues pelo Pub/Sub por push."""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Header, Request, Response, status
from fastapi.responses import JSONResponse

from app.dependencias import Agora, ConferenteAtual, Config, Sessao, VerificadorAtual
from app.dominio.erros import ServicoIndisponivel
from app.infra.play import PlayIndisponivel
from app.infra.rtdn import EmpurraoRecusado, ler_aviso
from app.servicos import assinatura

rotas = APIRouter()


@rotas.post("/play/notificacoes", status_code=status.HTTP_204_NO_CONTENT, include_in_schema=False)
async def receber_aviso(
    pedido: Request,
    sessao: Sessao,
    relogio: Agora,
    cfg: Config,
    verificador: VerificadorAtual,
    conferente: ConferenteAtual,
    authorization: Annotated[str | None, Header()] = None,
) -> Response:
    """RTDN — renovação, carência, cancelamento, reembolso: o servidor fica sabendo na hora.

    204 para o que foi tratado **e** para o que não há o que tratar: o Pub/Sub reenvia tudo que
    não recebe 2xx, e uma mensagem que nunca vai dar certo seria reenviada para sempre. Só o que
    pode dar certo depois — o Google fora do ar — volta 503.
    """
    try:
        await conferente.conferir(authorization)
    except EmpurraoRecusado:
        return JSONResponse(status_code=status.HTTP_401_UNAUTHORIZED, content={})
    except PlayIndisponivel as erro:
        raise ServicoIndisponivel from erro

    try:
        corpo = await pedido.json()
    except ValueError:
        corpo = None
    aviso = ler_aviso(corpo, cfg.play_pacote)
    if aviso is not None:
        try:
            await assinatura.aplicar_aviso(sessao, aviso, relogio.agora(), verificador)
        except PlayIndisponivel as erro:
            raise ServicoIndisponivel from erro
        await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
