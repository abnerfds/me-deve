"""Rotas de conta e sessão."""

from __future__ import annotations

from fastapi import APIRouter, Response, status

from app.dependencias import Agora, Config, CorreioAtual, Sessao, UsuarioAtual
from app.esquemas import autenticacao as esquemas
from app.servicos import autenticacao as servico

rotas = APIRouter(tags=["conta"])


@rotas.post("/auth/cadastro", status_code=status.HTTP_201_CREATED)
async def cadastrar(
    pedido: esquemas.PedidoDeCadastro, sessao: Sessao, relogio: Agora, cfg: Config
) -> esquemas.ContaCriada:
    """Fim do onboarding — `1c` + `8a` + `8b`."""
    conta = await servico.cadastrar(sessao, pedido, relogio, cfg)
    await sessao.commit()
    return conta


@rotas.post("/auth/login")
async def entrar(
    pedido: esquemas.PedidoDeLogin, sessao: Sessao, relogio: Agora, cfg: Config
) -> esquemas.ContaCriada:
    """`8c` — "Bom te ver de novo"."""
    conta = await servico.entrar(sessao, pedido, relogio, cfg)
    await sessao.commit()
    return conta


@rotas.post("/auth/renovar")
async def renovar(
    pedido: esquemas.PedidoDeRenovacao, sessao: Sessao, relogio: Agora, cfg: Config
) -> esquemas.Sessao:
    """RN-102 — renova sem derrubar o usuário."""
    nova = await servico.renovar(sessao, pedido.token_de_renovacao, relogio, cfg)
    await sessao.commit()
    return nova


@rotas.post("/auth/esqueci-senha", status_code=status.HTTP_202_ACCEPTED)
async def esquecer_senha(
    pedido: esquemas.PedidoDeEsquecimento,
    sessao: Sessao,
    relogio: Agora,
    cfg: Config,
    correio: CorreioAtual,
) -> Response:
    """`11e` — RN-103: 202 sempre, exista ou não a conta."""
    await servico.esquecer_senha(sessao, pedido.email, relogio, cfg, correio)
    await sessao.commit()
    return Response(status_code=status.HTTP_202_ACCEPTED)


@rotas.post("/auth/redefinir", status_code=status.HTTP_204_NO_CONTENT)
async def redefinir(
    pedido: esquemas.PedidoDeRedefinicao, sessao: Sessao, relogio: Agora
) -> Response:
    """Link do e-mail — RN-104."""
    await servico.redefinir_senha(sessao, pedido, relogio)
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.patch("/auth/senha", status_code=status.HTTP_204_NO_CONTENT)
async def trocar_senha(
    pedido: esquemas.PedidoDeTrocaDeSenha,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
) -> Response:
    """`9a` — RN-105."""
    await servico.trocar_senha(sessao, usuario, pedido, relogio)
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.post("/auth/sair", status_code=status.HTTP_204_NO_CONTENT)
async def sair(sessao: Sessao, usuario: UsuarioAtual, relogio: Agora) -> Response:
    """`9b` — os dados ficam na nuvem."""
    await servico.sair(sessao, usuario.id, relogio.agora())
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.post("/auth/conta/excluir", status_code=status.HTTP_204_NO_CONTENT)
async def excluir_conta(
    pedido: esquemas.PedidoDeExclusaoDeConta, sessao: Sessao, usuario: UsuarioAtual
) -> Response:
    """`9c` — RN-092. Exigência do Google Play."""
    await servico.excluir_conta(sessao, usuario, pedido.senha)
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.get("/configuracoes")
async def ler_configuracoes(usuario: UsuarioAtual, relogio: Agora) -> esquemas.Perfil:
    """`1l` — o card de conta e o estado do Pro."""
    return servico.montar_perfil(usuario, relogio.agora())


@rotas.patch("/configuracoes")
async def atualizar_configuracoes(
    pedido: esquemas.PedidoDeConfiguracoes,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
) -> esquemas.ConfiguracoesAtualizadas:
    """`1l` — os toggles de lembrete."""
    atualizadas = await servico.atualizar_configuracoes(sessao, usuario, pedido, relogio)
    await sessao.commit()
    return atualizadas
