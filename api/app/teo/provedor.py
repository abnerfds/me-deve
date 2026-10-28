"""A fronteira com o modelo de linguagem (RN-170).

O loop conversa com este protocolo, nunca com o Gemini direto: trocar de provedor é escrever
outra classe, e o teste roteiriza as respostas sem tocar a rede. A chave vive só aqui, no
servidor — o app nunca a vê.
"""

from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass, field
from typing import Any, Protocol

import httpx

from app.configuracoes import Configuracoes

URL_DO_GEMINI = "https://generativelanguage.googleapis.com/v1beta/models"


@dataclass(frozen=True, slots=True)
class ChamadaDeFerramenta:
    """O modelo pediu uma ferramenta. Quem decide se ela roda é o loop, não o modelo."""

    nome: str
    argumentos: dict[str, Any]


@dataclass(frozen=True, slots=True)
class RespostaDoModelo:
    texto: str | None = None
    chamadas: tuple[ChamadaDeFerramenta, ...] = ()
    #: A resposta como o provedor a devolveu, para ele mesmo reenviar na volta seguinte. Só o
    #: Claude precisa: o raciocínio dele tem de voltar intacto junto da chamada de ferramenta.
    #: O loop carrega sem olhar dentro.
    bruto: tuple[Any, ...] = ()


@dataclass(frozen=True, slots=True)
class Turno:
    """Uma linha da conversa como o provedor a enxerga.

    `papel` é `usuario`, `modelo` ou `ferramenta`. O turno de ferramenta carrega o nome e o que
    a execução devolveu — é assim que o modelo vê o resultado sem nunca ter tocado o banco.
    """

    papel: str
    texto: str | None = None
    chamadas: tuple[ChamadaDeFerramenta, ...] = ()
    ferramenta: str | None = None
    resultado: dict[str, Any] = field(default_factory=dict)
    bruto: tuple[Any, ...] = ()


class ProvedorDeModelo(Protocol):
    """Fronteira do agente. O serviço depende disto, não do Gemini."""

    async def responder(
        self,
        instrucao: str,
        turnos: Sequence[Turno],
        ferramentas: Sequence[dict[str, Any]],
    ) -> RespostaDoModelo:
        """Devolve texto, chamadas de ferramenta, ou os dois."""


class ErroDoProvedor(Exception):
    """O modelo não respondeu. Vira o texto de erro da conversa, nunca um traceback na tela."""


class ProvedorGemini:
    def __init__(self, configuracoes: Configuracoes) -> None:
        self._configuracoes = configuracoes

    async def responder(
        self,
        instrucao: str,
        turnos: Sequence[Turno],
        ferramentas: Sequence[dict[str, Any]],
    ) -> RespostaDoModelo:
        corpo: dict[str, Any] = {
            "system_instruction": {"parts": [{"text": instrucao}]},
            "contents": [_conteudo(turno) for turno in turnos],
            # `thinkingBudget: 0` desliga o raciocínio interno do modelo. Medido com a chave de
            # verdade: a mesma pergunta leva 23s com ele e 9s sem — e o Téo é conversa, onde a
            # espera decide se a pessoa usa de novo. O que ele precisa decidir já está na
            # instrução e nas ferramentas.
            "generationConfig": {"temperature": 0.2, "thinkingConfig": {"thinkingBudget": 0}},
        }
        if ferramentas:
            corpo["tools"] = [{"function_declarations": list(ferramentas)}]

        url = f"{URL_DO_GEMINI}/{self._configuracoes.gemini_modelo}:generateContent"
        cabecalhos = {"x-goog-api-key": self._configuracoes.gemini_api_key}
        try:
            # 30s, e não 20: o modelo responde em torno de 9s com o raciocínio desligado, mas a
            # margem existe porque um 503 do Google no meio de uma conversa gasta o comando
            # grátis da pessoa sem devolver nada.
            async with httpx.AsyncClient(timeout=30.0) as cliente:
                resposta = await cliente.post(url, json=corpo, headers=cabecalhos)
                resposta.raise_for_status()
                return _ler(resposta.json())
        except httpx.HTTPError as erro:
            raise ErroDoProvedor(str(erro)) from erro
        except (ValueError, TypeError, AttributeError, KeyError) as erro:
            # Um 200 com corpo que não é o esperado — HTML de um proxy no caminho, `args` que
            # veio como lista em vez de objeto, resposta que é um array — escapava daqui e virava
            # 500. O loop do Téo promete degradar para o texto de falha; para isso a falha
            # precisa chegar como `ErroDoProvedor`, e não como exceção de parsing.
            raise ErroDoProvedor(f"resposta fora do formato: {type(erro).__name__}") from erro


def _conteudo(turno: Turno) -> dict[str, Any]:
    if turno.papel == "ferramenta":
        return {
            "role": "user",
            "parts": [
                {
                    "functionResponse": {
                        "name": turno.ferramenta,
                        "response": turno.resultado,
                    }
                }
            ],
        }

    partes: list[dict[str, Any]] = []
    if turno.texto:
        partes.append({"text": turno.texto})
    for chamada in turno.chamadas:
        partes.append({"functionCall": {"name": chamada.nome, "args": chamada.argumentos}})
    return {"role": "model" if turno.papel == "modelo" else "user", "parts": partes}


def _ler(dados: dict[str, Any]) -> RespostaDoModelo:
    candidatos = dados.get("candidates") or []
    if not candidatos:
        raise ErroDoProvedor("resposta sem candidatos")

    partes = candidatos[0].get("content", {}).get("parts") or []
    textos: list[str] = []
    chamadas: list[ChamadaDeFerramenta] = []
    for parte in partes:
        if "text" in parte:
            textos.append(str(parte["text"]))
        chamada = parte.get("functionCall")
        if chamada:
            chamadas.append(
                ChamadaDeFerramenta(str(chamada.get("name", "")), dict(chamada.get("args") or {}))
            )

    return RespostaDoModelo(
        texto="".join(textos).strip() or None,
        chamadas=tuple(chamadas),
    )
