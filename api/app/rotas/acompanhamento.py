"""Rotas do acompanhamento pelos dois lados (RN-185 a RN-199).

As de quem emprestou ficam sob `/devedores/{devedor_id}` e passam pela cadeia de RN-090. As de
quem deve são próprias (`/acompanhando`, `/convites`, `/notificacoes`, `/conta/email`) e só
leem — nenhuma rota de escrita do dono passou a aceitar quem acompanha (RN-194).
"""

from __future__ import annotations

import uuid

from fastapi import APIRouter, Response, status

from app.dependencias import Agora, Config, CorreioAtual, Sessao, UsuarioAtual
from app.dominio.erros import ErroDeRegra
from app.esquemas import acompanhamento as esquemas
from app.servicos import acompanhamento as servico

rotas = APIRouter(tags=["acompanhamento"])

_SEM_CORPO = status.HTTP_204_NO_CONTENT


@rotas.get("/.well-known/assetlinks.json", include_in_schema=False)
async def ligacoes_do_app(cfg: Config) -> list[dict[str, object]]:
    """`49a` — o Android confere aqui que o app pode abrir `medeve.atoslogos.com/convite` direto
    (App Links, `autoVerify`). Sem digital configurada, a lista vai vazia e o link abre a página."""
    digitais = [d.strip() for d in cfg.assetlinks_sha256.split(",") if d.strip()]
    if not digitais:
        return []
    return [
        {
            "relation": ["delegate_permission/common.handle_all_urls"],
            "target": {
                "namespace": "android_app",
                "package_name": "br.com.medeve.app",
                "sha256_cert_fingerprints": digitais,
            },
        }
    ]


@rotas.get("/devedores/{devedor_id}/acompanhamento")
async def ler_acompanhamento(
    devedor_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.EstadoDoAcompanhamento:
    """`47a`/`47b` — a linha de acompanhamento no detalhe da pessoa."""
    return await servico.estado(sessao, usuario.id, devedor_id, relogio.agora())


@rotas.post("/devedores/{devedor_id}/convite", status_code=status.HTTP_201_CREATED)
async def convidar(
    devedor_id: uuid.UUID,
    pedido: esquemas.PedidoDeConvite,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
    correio: CorreioAtual,
) -> esquemas.ConviteCriado:
    """`47c` → `47d` — por e-mail ou por link (RN-186)."""
    criado = await servico.convidar(
        sessao, usuario, devedor_id, pedido, relogio.agora(), cfg, correio
    )
    await sessao.commit()
    return criado


@rotas.post("/devedores/{devedor_id}/convite/reenviar", status_code=status.HTTP_201_CREATED)
async def reenviar_convite(
    devedor_id: uuid.UUID,
    sessao: Sessao,
    usuario: UsuarioAtual,
    relogio: Agora,
    cfg: Config,
    correio: CorreioAtual,
) -> esquemas.ConviteCriado:
    """`47e` — link novo, mesma validade; o anterior para de valer (RN-188)."""
    criado = await servico.reenviar(sessao, usuario, devedor_id, relogio.agora(), cfg, correio)
    await sessao.commit()
    return criado


@rotas.delete("/devedores/{devedor_id}/convite", status_code=_SEM_CORPO)
async def cancelar_convite(
    devedor_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> Response:
    """`47e` — "Cancelar convite"."""
    await servico.cancelar_convite(sessao, usuario.id, devedor_id, relogio.agora())
    await sessao.commit()
    return Response(status_code=_SEM_CORPO)


@rotas.delete("/devedores/{devedor_id}/acompanhamento", status_code=_SEM_CORPO)
async def parar_de_compartilhar(
    devedor_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> Response:
    """`47g` — "Parar de compartilhar" (RN-195)."""
    await servico.parar_de_compartilhar(sessao, usuario, devedor_id, relogio.agora())
    await sessao.commit()
    return Response(status_code=_SEM_CORPO)


@rotas.post("/convites/previa")
async def ver_convite(
    pedido: esquemas.PedidoSobreConvite, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.PreviaDoConvite:
    """`49a` — só depois do login, e sem valor nenhum (RN-189)."""
    return await servico.previa(sessao, usuario, pedido, relogio.agora())


@rotas.post("/convites/aceitar")
async def aceitar_convite(
    pedido: esquemas.PedidoSobreConvite, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.ConviteAceito:
    """`49a` — "Aceitar e ver as dívidas"."""
    aceito = await servico.aceitar(sessao, usuario, pedido, relogio.agora())
    await sessao.commit()
    return aceito


@rotas.post("/convites/recusar", status_code=_SEM_CORPO)
async def recusar_convite(
    pedido: esquemas.PedidoSobreConvite, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> Response:
    """`49a` — "Recusar". Quem emprestou nunca fica sabendo (RN-187)."""
    await servico.recusar(sessao, usuario, pedido, relogio.agora())
    await sessao.commit()
    return Response(status_code=_SEM_CORPO)


@rotas.get("/acompanhando")
async def listar_acompanhamentos(
    sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.Acompanhamentos:
    """ "Eu devo" — `50a`, `50b`, `50f`, `50g` e `50i`."""
    return await servico.listar(sessao, usuario, relogio.agora())


@rotas.delete("/acompanhando/avisos/{aviso_id}", status_code=_SEM_CORPO)
async def dispensar_aviso(aviso_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual) -> Response:
    """O ✕ da faixa de `50g`."""
    await servico.dispensar_aviso(sessao, usuario.id, aviso_id)
    await sessao.commit()
    return Response(status_code=_SEM_CORPO)


@rotas.delete("/acompanhando/{quem_emprestou_id}", status_code=_SEM_CORPO)
async def parar_de_acompanhar(
    quem_emprestou_id: uuid.UUID, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> Response:
    """`50c` — encerra todos os vínculos com quem emprestou (RN-199)."""
    await servico.parar_de_acompanhar(sessao, usuario, quem_emprestou_id, relogio.agora())
    await sessao.commit()
    return Response(status_code=_SEM_CORPO)


@rotas.get("/notificacoes")
async def ler_notificacoes(
    sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> esquemas.Notificacoes:
    """`48b`, `48c` e `48e`, e o ponto do sino de `48a`."""
    return await servico.notificacoes(sessao, usuario, relogio.agora())


@rotas.post("/notificacoes/vistas", status_code=_SEM_CORPO)
async def marcar_notificacoes_vistas(
    sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> Response:
    """`48a` — o ponto do sino some quando Notificações abre."""
    await servico.marcar_vistas(sessao, usuario, relogio.agora())
    await sessao.commit()
    return Response(status_code=_SEM_CORPO)


@rotas.post("/conta/email/codigo", status_code=_SEM_CORPO)
async def pedir_codigo(
    sessao: Sessao, usuario: UsuarioAtual, relogio: Agora, correio: CorreioAtual
) -> Response:
    """`48c` → `48d` — manda o código de 6 números (RN-190)."""
    await servico.pedir_codigo(sessao, usuario, relogio.agora(), correio)
    await sessao.commit()
    return Response(status_code=_SEM_CORPO)


@rotas.post("/conta/email/confirmar", status_code=_SEM_CORPO)
async def confirmar_email(
    pedido: esquemas.PedidoDeConfirmacao, sessao: Sessao, usuario: UsuarioAtual, relogio: Agora
) -> Response:
    """`48d` — o código certo prova o e-mail (RN-190)."""
    try:
        await servico.confirmar_email(sessao, usuario, pedido.codigo, relogio.agora())
    except ErroDeRegra:
        # O erro conta: sem o commit, o quinto chute errado nunca travaria o código.
        await sessao.commit()
        raise
    await sessao.commit()
    return Response(status_code=_SEM_CORPO)
