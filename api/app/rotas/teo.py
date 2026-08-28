"""Rotas da conversa com o Téo.

Duas fases (RN-171): `POST /teo/mensagens` fala com o modelo; `POST /teo/propostas/{id}/confirmar`
executa o que a pessoa confirmou, sem passar pelo modelo.
"""

from __future__ import annotations

import uuid

from fastapi import APIRouter

from app.dependencias import Agora, Config, ProvedorAtual, Sessao, UsuarioAtual
from app.esquemas import teo as esquemas
from app.servicos import teo as servico

rotas = APIRouter(tags=["teo"], prefix="/teo")


@rotas.get("/mensagens")
async def historico(
    sessao: Sessao, usuario: UsuarioAtual, relogio: Agora, cfg: Config
) -> esquemas.HistoricoDoTeo:
    """`3b` ao abrir — e o contador de `12c` no cabeçalho."""
    return await servico.conversa(sessao, usuario, relogio, cfg)


@rotas.post("/mensagens")
async def falar(
    pedido: esquemas.PedidoDeMensagem,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
    provedor: ProvedorAtual,
) -> esquemas.RespostaDoTeo:
    """Sem Pro e sem comando grátis sobrando, responde 402 e o app abre `4f` (RN-144)."""
    resposta = await servico.responder(sessao, usuario, pedido, relogio, cfg, provedor)
    await sessao.commit()
    return resposta


@rotas.post("/propostas/{proposta_id}/confirmar")
async def confirmar(
    proposta_id: uuid.UUID,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
) -> esquemas.RespostaDoTeo:
    """O toque no card de `4b`/`4c`. Não passa pelo modelo — é o que sustenta RN-172."""
    resposta = await servico.confirmar(sessao, usuario, proposta_id, relogio, cfg)
    await sessao.commit()
    return resposta
