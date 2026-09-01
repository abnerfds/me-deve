"""A OpenAI como provedor do Téo (RN-170).

Mesma fronteira do Gemini: o loop não sabe qual dos dois está atendendo. O que muda é a forma do
corpo — a OpenAI recebe a instrução como uma mensagem de papel `system` e as ferramentas em
`tools`, com o esquema dentro de `function` —, e a leitura da resposta, que vem em `tool_calls`
com os argumentos como **texto** JSON, não como objeto.
"""

from __future__ import annotations

import json
from collections.abc import Sequence
from typing import Any

import httpx

from app.configuracoes import Configuracoes
from app.teo.provedor import (
    ChamadaDeFerramenta,
    ErroDoProvedor,
    RespostaDoModelo,
    Turno,
)

URL_DA_OPENAI = "https://api.openai.com/v1/chat/completions"


class ProvedorOpenAI:
    """Fala com a API de chat da OpenAI, com chamada de ferramenta."""

    def __init__(self, configuracoes: Configuracoes) -> None:
        self._configuracoes = configuracoes

    async def responder(
        self,
        instrucao: str,
        turnos: Sequence[Turno],
        ferramentas: Sequence[dict[str, Any]],
    ) -> RespostaDoModelo:
        corpo: dict[str, Any] = {
            "model": self._configuracoes.openai_modelo,
            "messages": [{"role": "system", "content": instrucao}]
            + [m for turno in turnos for m in _mensagens(turno)],
        }
        if ferramentas:
            corpo["tools"] = [{"type": "function", "function": f} for f in ferramentas]
            # A própria API recusa a combinação e diz o porquê: "Function tools with
            # reasoning_effort are not supported for gpt-5.6-luna in /v1/chat/completions".
            # Desligar o raciocínio é o que o Téo quer de qualquer forma — ele responde pergunta
            # curta com ferramenta, e cada segundo a mais é conversa que ninguém espera.
            corpo["reasoning_effort"] = "none"

        cabecalhos = {"authorization": f"Bearer {self._configuracoes.openai_api_key}"}
        try:
            # Os mesmos 30s do Gemini: um erro no meio da conversa gasta o comando grátis da
            # pessoa sem devolver nada.
            async with httpx.AsyncClient(timeout=30.0) as cliente:
                resposta = await cliente.post(URL_DA_OPENAI, json=corpo, headers=cabecalhos)
                resposta.raise_for_status()
                return _ler(resposta.json())
        except httpx.HTTPError as erro:
            raise ErroDoProvedor(str(erro)) from erro
        except (ValueError, TypeError, AttributeError, KeyError) as erro:
            # Um 200 com corpo fora do formato — HTML de proxy, `arguments` que não é JSON —
            # precisa chegar ao loop como falha do provedor, e não como exceção de parsing.
            raise ErroDoProvedor(f"resposta fora do formato: {type(erro).__name__}") from erro


def _mensagens(turno: Turno) -> list[dict[str, Any]]:
    """Um turno da conversa vira uma ou mais mensagens no formato da OpenAI."""
    if turno.papel == "ferramenta":
        # O resultado da ferramenta volta amarrado ao `tool_call_id` que o modelo gerou. Como o
        # nosso `Turno` guarda o nome, e não o id, o id é derivado dele — a API só exige que
        # case com o da chamada anterior.
        return [
            {
                "role": "tool",
                "tool_call_id": _identificador(turno.ferramenta or ""),
                "content": json.dumps(turno.resultado, ensure_ascii=False),
            }
        ]

    if turno.chamadas:
        return [
            {
                "role": "assistant",
                "content": turno.texto,
                "tool_calls": [
                    {
                        "id": _identificador(chamada.nome),
                        "type": "function",
                        "function": {
                            "name": chamada.nome,
                            "arguments": json.dumps(chamada.argumentos, ensure_ascii=False),
                        },
                    }
                    for chamada in turno.chamadas
                ],
            }
        ]

    papel = "assistant" if turno.papel == "modelo" else "user"
    return [{"role": papel, "content": turno.texto or ""}]


def _identificador(nome: str) -> str:
    """Id estável a partir do nome da ferramenta, para casar chamada e resultado."""
    return f"call_{nome}"


def _ler(dados: dict[str, Any]) -> RespostaDoModelo:
    escolhas = dados.get("choices") or []
    if not escolhas:
        raise ErroDoProvedor("resposta sem escolha")

    mensagem = escolhas[0].get("message") or {}
    chamadas = tuple(
        ChamadaDeFerramenta(
            nome=str(c["function"]["name"]),
            # `arguments` vem como **texto** JSON, ao contrário do Gemini. Vazio quando a
            # ferramenta não recebe parâmetro.
            argumentos=json.loads(c["function"].get("arguments") or "{}"),
        )
        for c in mensagem.get("tool_calls") or []
    )
    texto = mensagem.get("content")
    return RespostaDoModelo(texto=texto or None, chamadas=chamadas)
