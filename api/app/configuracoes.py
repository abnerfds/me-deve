"""Configuração da aplicação, lida do ambiente.

Nenhum segredo tem valor padrão utilizável: faltando a variável, a aplicação não sobe. É de
propósito — chave com padrão silencioso é chave que vai para produção sem ninguém perceber.
"""

from __future__ import annotations

import json
from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict

#: Schema exclusivo do Me Deve. O Postgres é compartilhado com outra aplicação do usuário —
#: nada aqui pode tocar fora deste schema.
SCHEMA = "medeve"


class Configuracoes(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    banco_url: str = Field(description="DSN async do Postgres (postgresql+asyncpg://...)")
    jwt_segredo: str = Field(min_length=32, description="Chave de assinatura dos tokens")

    minutos_do_token_de_acesso: int = 15
    dias_do_token_de_renovacao: int = 60
    minutos_do_token_de_redefinicao: int = 60
    minutos_para_desfazer: int = 5

    gemini_api_key: str = ""
    #: `gemini-2.0-flash` saiu do ar em setembro de 2026 — a API responde 404 pedindo migração.
    #:
    #: `2.5-flash` e não `3.6-flash`, medindo os dois com a chave de verdade: o 3.6 devolveu 503
    #: em 30s e recusa desligar o raciocínio (400), enquanto o 2.5 responde em 9s com ele
    #: desligado. O Téo é conversa — latência é a diferença entre útil e abandonado.
    gemini_modelo: str = "gemini-2.5-flash"
    resend_api_key: str = ""
    resend_remetente: str = "Me Deve <ola@medeve.app>"
    url_do_app: str = "https://medeve.app"

    #: Os IPs dos proxies que podem falar por outra origem (RN-165).
    #:
    #: Vazio de propósito: sem proxy declarado, `X-Forwarded-For` é ignorado. Aceitá-lo de
    #: qualquer um anula o teto — quem quiser força bruta manda um endereço diferente por
    #: tentativa e nunca é barrado. Em produção, o IP do terminador TLS entra aqui.
    proxies_confiaveis: str = ""

    comandos_gratis_do_teo_por_dia: int = 3
    dias_de_carencia_da_assinatura: int = 7

    #: Pacote publicado e a conta de serviço que consulta a compra (RN-140). Sem a credencial,
    #: a validação recusa — nunca concede Pro por omissão.
    play_pacote: str = "br.com.medeve.app"
    play_conta_de_servico: str = ""

    @property
    def proxies(self) -> frozenset[str]:
        """Os endereços de `proxies_confiaveis`, um por vírgula."""
        return frozenset(p.strip() for p in self.proxies_confiaveis.split(",") if p.strip())

    @property
    def conta_de_servico_do_play(self) -> dict[str, str]:
        """A credencial vem como JSON numa variável de ambiente, não como arquivo no disco."""
        return dict(json.loads(self.play_conta_de_servico))


@lru_cache(maxsize=1)
def obter_configuracoes() -> Configuracoes:
    """Instância única, resolvida na primeira chamada."""
    return Configuracoes()
