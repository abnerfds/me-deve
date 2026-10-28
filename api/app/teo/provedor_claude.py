"""O Claude, da Anthropic, como provedor do Téo (RN-170).

Mesma fronteira do Gemini e da OpenAI: o loop não sabe quem está atendendo. Três diferenças de
forma pedem cuidado aqui, e só aqui:

- **O raciocínio volta junto.** No Claude ele não desliga; numa volta com ferramenta, a resposta
  inteira (raciocínio assinado incluído) tem de ser reenviada como veio. Por isso ela viaja no
  `bruto` do turno, que o loop carrega sem abrir.
- **Chamada e resultado se casam por id**, e todos os resultados de uma volta vão numa mensagem
  só de papel `user`.
- **A conversa começa pela pessoa** e não aceita texto vazio: a janela do histórico pode cortar
  numa fala do Téo, e uma fala antiga pode ter ficado sem texto.
"""

from __future__ import annotations

import json
from collections.abc import Sequence
from typing import Any

import anthropic
import httpx2

from app.configuracoes import Configuracoes
from app.teo.provedor import (
    ChamadaDeFerramenta,
    ErroDoProvedor,
    RespostaDoModelo,
    Turno,
)

#: A recusa do modelo principal (`stop_reason: refusal`) é refeita pela própria API num modelo
#: que a aceite, na mesma chamada — o Téo não fica mudo por um falso positivo do filtro.
FALLBACK = "server-side-fallback-2026-07-01"


class ProvedorClaude:
    """Fala com a API de mensagens da Anthropic, com chamada de ferramenta."""

    def __init__(
        self,
        configuracoes: Configuracoes,
        transporte: httpx2.AsyncBaseTransport | None = None,
    ) -> None:
        self._configuracoes = configuracoes
        # Só os testes passam um transporte: a suíte nunca toca a rede.
        self._transporte = transporte

    async def responder(
        self,
        instrucao: str,
        turnos: Sequence[Turno],
        ferramentas: Sequence[dict[str, Any]],
    ) -> RespostaDoModelo:
        pedido: dict[str, Any] = {
            "model": self._configuracoes.anthropic_modelo,
            "max_tokens": 16000,
            "system": instrucao,
            "messages": _mensagens(turnos),
            # O raciocínio não desliga no Claude; `low` é o mais curto. O Téo responde pergunta
            # curta com ferramenta, e cada segundo a mais é conversa que ninguém espera.
            "output_config": {"effort": "low"},
            "betas": [FALLBACK],
            "fallbacks": "default",
        }
        if ferramentas:
            pedido["tools"] = [_ferramenta(f) for f in ferramentas]

        http = httpx2.AsyncClient(transport=self._transporte) if self._transporte else None
        try:
            # Os mesmos 30s dos outros provedores, e sem nova tentativa por baixo: um erro no meio
            # da conversa gasta o comando grátis da pessoa, e 3x30s ninguém espera.
            async with anthropic.AsyncAnthropic(
                api_key=self._configuracoes.anthropic_api_key,
                timeout=30.0,
                max_retries=0,
                http_client=http,
            ) as cliente:
                resposta = await cliente.beta.messages.create(**pedido)
                if resposta.stop_reason == "refusal":
                    # Nem o modelo de reserva aceitou: vira o texto de falha da conversa.
                    raise ErroDoProvedor("o modelo recusou o pedido")
                if resposta.stop_reason == "max_tokens":
                    # Cortada no meio: uma chamada de ferramenta pode ter vindo com o argumento
                    # pela metade, e há ferramenta que age sem confirmação (registrar pagamento).
                    raise ErroDoProvedor("a resposta foi cortada")
                return _ler(resposta.content)
        except anthropic.APIError as erro:
            raise ErroDoProvedor(str(erro)) from erro
        except (ValueError, TypeError, AttributeError, KeyError) as erro:
            # Como no Gemini e na OpenAI: um 200 fora do formato — HTML de proxy, `{}`, um
            # `input` que não é objeto — chega ao loop como falha do provedor, e não como 500.
            raise ErroDoProvedor(f"resposta fora do formato: {type(erro).__name__}") from erro


def _ferramenta(declaracao: dict[str, Any]) -> dict[str, Any]:
    """O catálogo usa `parameters` (Gemini e OpenAI); a Anthropic chama de `input_schema`."""
    return {
        "name": declaracao["name"],
        "description": declaracao["description"],
        "input_schema": declaracao.get("parameters") or {"type": "object", "properties": {}},
    }


def _mensagens(turnos: Sequence[Turno]) -> list[dict[str, Any]]:
    mensagens: list[dict[str, Any]] = []
    # Os ids das chamadas da última volta do modelo, na ordem — o loop devolve um turno de
    # ferramenta por chamada, na mesma ordem em que foram pedidas.
    pendentes: list[tuple[str, str]] = []

    for turno in turnos:
        if turno.papel == "ferramenta":
            nome = turno.ferramenta or ""
            indice = next((i for i, (n, _) in enumerate(pendentes) if n == nome), None)
            if indice is None:
                raise ErroDoProvedor(f"resultado de {nome} sem a chamada correspondente")
            _, identificador = pendentes.pop(indice)
            bloco = {
                "type": "tool_result",
                "tool_use_id": identificador,
                "content": json.dumps(turno.resultado, ensure_ascii=False),
            }
            _juntar(mensagens, "user", [bloco])
            continue

        if turno.papel == "modelo":
            if not mensagens:
                continue
            # Sem `bruto`, é uma fala do histórico guardado — que só tem texto.
            conteudo = list(turno.bruto) or (
                [{"type": "text", "text": turno.texto}] if _tem_texto(turno) else []
            )
            pendentes = [
                (_campo(b, "name"), _campo(b, "id"))
                for b in conteudo
                if _campo(b, "type") == "tool_use"
            ]
            if conteudo:
                _juntar(mensagens, "assistant", conteudo)
            continue

        if _tem_texto(turno):
            _juntar(mensagens, "user", [{"type": "text", "text": turno.texto}])

    return mensagens


def _tem_texto(turno: Turno) -> bool:
    """A API recusa bloco de texto vazio ou só de espaços — e ele voltaria em cada pedido."""
    return bool(turno.texto and turno.texto.strip())


def _juntar(mensagens: list[dict[str, Any]], papel: str, blocos: list[Any]) -> None:
    """Papéis seguidos viram uma mensagem só: os resultados de uma volta vão juntos."""
    if mensagens and mensagens[-1]["role"] == papel:
        mensagens[-1]["content"].extend(blocos)
    else:
        mensagens.append({"role": papel, "content": list(blocos)})


def _campo(bloco: Any, nome: str) -> Any:
    """O bloco é o objeto que o SDK devolveu, ou um `dict` montado aqui."""
    return bloco.get(nome) if isinstance(bloco, dict) else getattr(bloco, nome, None)


def _ler(conteudo: Sequence[Any]) -> RespostaDoModelo:
    textos = [b.text for b in conteudo if b.type == "text"]
    chamadas = tuple(
        ChamadaDeFerramenta(nome=b.name, argumentos=dict(b.input))
        for b in conteudo
        if b.type == "tool_use"
    )
    return RespostaDoModelo(
        texto="".join(textos).strip() or None,
        chamadas=chamadas,
        bruto=tuple(conteudo),
    )
