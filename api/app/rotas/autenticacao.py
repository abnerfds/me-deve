"""Rotas de conta e sessão."""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Cookie, Response, status

from app.configuracoes import Configuracoes
from app.dependencias import (
    Agora,
    Config,
    CorreioAtual,
    PortadorAtual,
    Sessao,
    UsuarioAtual,
    VerificadorAtual,
)
from app.esquemas import assinatura as esquemas_assinatura
from app.esquemas import autenticacao as esquemas
from app.servicos import assinatura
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


#: RN-106 — o token de renovação da web. Preso a `/auth/web`: o navegador só o manda para as
#: rotas que renovam e encerram a sessão, nunca para o resto da API.
COOKIE_DE_RENOVACAO = "medeve_renovacao"
CAMINHO_DO_COOKIE = "/auth/web"

RenovacaoNoCookie = Annotated[str | None, Cookie(alias=COOKIE_DE_RENOVACAO)]


def _cookie(resposta: Response, token: str, cfg: Configuracoes) -> None:
    """`HttpOnly` tira o token do alcance de um XSS; `SameSite=Strict`, de outro site (CSRF)."""
    resposta.set_cookie(
        COOKIE_DE_RENOVACAO,
        token,
        max_age=cfg.dias_do_token_de_renovacao * 24 * 60 * 60,
        path=CAMINHO_DO_COOKIE,
        secure=True,
        httponly=True,
        samesite="strict",
    )


def _na_web(
    conta: esquemas.ContaCriada, resposta: Response, cfg: Configuracoes
) -> esquemas.ContaNaWeb:
    _cookie(resposta, conta.sessao.token_de_renovacao, cfg)
    return esquemas.ContaNaWeb(
        sessao=esquemas.SessaoDaWeb(
            token_de_acesso=conta.sessao.token_de_acesso, expira_em=conta.sessao.expira_em
        ),
        perfil=conta.perfil,
    )


@rotas.post("/auth/web/cadastro", status_code=status.HTTP_201_CREATED)
async def cadastrar_na_web(
    pedido: esquemas.PedidoDeCadastro,
    sessao: Sessao,
    relogio: Agora,
    cfg: Config,
    resposta: Response,
) -> esquemas.ContaNaWeb:
    """Criar conta pela web — RN-106."""
    conta = await servico.cadastrar(sessao, pedido, relogio, cfg)
    await sessao.commit()
    return _na_web(conta, resposta, cfg)


@rotas.post("/auth/web/login")
async def entrar_na_web(
    pedido: esquemas.PedidoDeLogin,
    sessao: Sessao,
    relogio: Agora,
    cfg: Config,
    resposta: Response,
) -> esquemas.ContaNaWeb:
    """Entrar pela web — RN-106."""
    conta = await servico.entrar(sessao, pedido, relogio, cfg)
    await sessao.commit()
    return _na_web(conta, resposta, cfg)


@rotas.post("/auth/web/renovar")
async def renovar_na_web(
    sessao: Sessao,
    relogio: Agora,
    cfg: Config,
    resposta: Response,
    renovacao: RenovacaoNoCookie = None,
) -> esquemas.SessaoDaWeb:
    """RN-102 + RN-106 — a aba recarregada volta logada sem ver o token de renovação."""
    # Sem cookie, o token vazio não casa com sessão nenhuma e cai no mesmo 401 de RN-101.
    nova = await servico.renovar(sessao, renovacao or "", relogio, cfg)
    await sessao.commit()
    _cookie(resposta, nova.token_de_renovacao, cfg)
    return esquemas.SessaoDaWeb(token_de_acesso=nova.token_de_acesso, expira_em=nova.expira_em)


@rotas.post("/auth/web/sair", status_code=status.HTTP_204_NO_CONTENT)
async def sair_na_web(
    sessao: Sessao, relogio: Agora, renovacao: RenovacaoNoCookie = None
) -> Response:
    """`9b` na web — derruba a sessão do cookie e apaga o cookie, mesmo com o acesso vencido."""
    await servico.sair_pelo_token(sessao, renovacao or "", relogio.agora())
    await sessao.commit()
    resposta = Response(status_code=status.HTTP_204_NO_CONTENT)
    resposta.delete_cookie(
        COOKIE_DE_RENOVACAO, path=CAMINHO_DO_COOKIE, secure=True, httponly=True, samesite="strict"
    )
    return resposta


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


@rotas.patch("/auth/senha")
async def trocar_senha(
    pedido: esquemas.PedidoDeTrocaDeSenha,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
) -> esquemas.Sessao:
    """`9a` — RN-105. Devolve o par novo: a troca derruba todas as sessões, inclusive esta."""
    nova = await servico.trocar_senha(sessao, usuario, pedido, relogio, cfg)
    await sessao.commit()
    return nova


@rotas.post("/auth/sair", status_code=status.HTTP_204_NO_CONTENT)
async def sair(sessao: Sessao, portador: PortadorAtual, relogio: Agora) -> Response:
    """`9b` — os dados ficam na nuvem, e só este aparelho sai."""
    await servico.sair(sessao, portador.sessao_id, relogio.agora())
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.post("/auth/conta/excluir", status_code=status.HTTP_204_NO_CONTENT)
async def excluir_conta(
    pedido: esquemas.PedidoDeExclusaoDeConta,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    verificador: VerificadorAtual,
) -> Response:
    """`9c` — RN-092. Exigência do Google Play; RN-093 cancela a renovação antes."""
    await servico.excluir_conta(sessao, usuario, pedido.senha, relogio.agora(), verificador)
    await sessao.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@rotas.get("/configuracoes")
async def ler_configuracoes(
    sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.Perfil:
    """`1l` — o card de conta e o estado do Pro, com a carência de `12b` (RN-143)."""
    return await servico.perfil_da_conta(sessao, usuario, relogio.agora())


@rotas.post("/assinatura/validar")
async def validar_assinatura(
    pedido: esquemas_assinatura.PedidoDeCompra,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    verificador: VerificadorAtual,
) -> esquemas.Perfil:
    """RN-140 — o token da compra é conferido no Google, nunca no aparelho."""
    perfil = await assinatura.validar(sessao, usuario, pedido, relogio, verificador)
    await sessao.commit()
    return perfil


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
