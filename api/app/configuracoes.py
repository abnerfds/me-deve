"""Configuração da aplicação, lida do ambiente.

Nenhum segredo tem valor padrão utilizável: faltando a variável, a aplicação não sobe. É de
propósito — chave com padrão silencioso é chave que vai para produção sem ninguém perceber.
"""

from __future__ import annotations

import json
from functools import lru_cache
from ipaddress import IPv4Network, IPv6Network, ip_address, ip_network

from pydantic import Field, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

#: Schema exclusivo do Me Deve. O Postgres é compartilhado com outra aplicação do usuário —
#: nada aqui pode tocar fora deste schema.
SCHEMA = "medeve"

#: O contato que aparece nas páginas de texto e no rodapé dos e-mails — o mesmo que responde o
#: suporte. Provisório, decisão do dono: o Me Deve ainda não tem caixa de e-mail própria no domínio.
CONTATO = "abnerferreira84@gmail.com"


class Configuracoes(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    banco_url: str = Field(description="DSN async do Postgres (postgresql+asyncpg://...)")
    jwt_segredo: str = Field(min_length=32, description="Chave de assinatura dos tokens")

    minutos_do_token_de_acesso: int = 15
    dias_do_token_de_renovacao: int = 60
    minutos_do_token_de_redefinicao: int = 60
    minutos_para_desfazer: int = 5

    #: Qual provedor atende o Téo: `gemini`, `openai` ou `claude`.
    #:
    #: A fronteira é a mesma para os dois (RN-170) — o loop e as ferramentas não sabem quem
    #: está atendendo. Trocar é esta linha no `.env`, sem tocar em código.
    teo_provedor: str = "gemini"

    gemini_api_key: str = ""
    #: `gemini-2.0-flash` saiu do ar em setembro de 2026 — a API responde 404 pedindo migração.
    #:
    #: `2.5-flash` e não `3.6-flash`, medindo os dois com a chave de verdade: o 3.6 devolveu 503
    #: em 30s e recusa desligar o raciocínio (400), enquanto o 2.5 responde em 9s com ele
    #: desligado. O Téo é conversa — latência é a diferença entre útil e abandonado.
    gemini_modelo: str = "gemini-2.5-flash"
    openai_api_key: str = ""
    #: O modelo barato da casa, para conversa curta com ferramenta.
    openai_modelo: str = "gpt-5.6-luna"
    anthropic_api_key: str = ""
    #: O Haiku: medido com a chave de verdade, responde a volta com ferramenta em ~1,5s e custa
    #: ~40x menos que o Opus por mensagem (~US$ 0,0005 contra ~US$ 0,019). Trocar por
    #: `claude-sonnet-5-5` ou `claude-opus-5-5` é esta variável, sem tocar em código.
    anthropic_modelo: str = "claude-haiku-5-5"

    #: RTDN — o push do Pub/Sub chega com um token OIDC desta audiência (a URL configurada na
    #: assinatura do Pub/Sub) e desta conta de serviço. Vazios, a rota recusa todo aviso.
    rtdn_audiencia: str = ""
    rtdn_conta: str = ""

    resend_api_key: str = ""
    resend_remetente: str = "Me Deve <ola@medeve.atoslogos.com>"
    url_do_app: str = "https://medeve.atoslogos.com"

    #: App Links do convite (`49a`): as digitais SHA-256 dos certificados que assinam o app,
    #: separadas por vírgula. A que vale para quem instala pela loja é a da **chave de assinatura
    #: do Play** (Console → Integridade do app), não a da chave de upload. Vazio, o Android não
    #: verifica o domínio e o link abre no navegador, na página `/convite`.
    assetlinks_sha256: str = ""

    #: Os IPs dos proxies que podem falar por outra origem (RN-165).
    #:
    #: Vazio de propósito: sem proxy declarado, `X-Forwarded-For` é ignorado. Aceitá-lo de
    #: qualquer um anula o teto — quem quiser força bruta manda um endereço diferente por
    #: tentativa e nunca é barrado. Em produção, o IP do terminador TLS entra aqui.
    proxies_confiaveis: str = ""

    #: Origens que podem chamar a API de dentro de um navegador, separadas por vírgula.
    #:
    #: Quem lê é o middleware, direto do ambiente — `criar_app()` monta a aplicação e não valida
    #: configuração; passar por aqui antecipava para a montagem o erro que é do `lifespan`.
    #:
    #: Vazio por padrão, e é assim que a VM roda: o app é Android e fala com a API direto, sem
    #: navegador no meio — CORS aberto só daria a qualquer página da internet o direito de
    #: chamar esta API com o cookie de quem estivesse logado. Preenchido apenas para rodar
    #: `flutter run -d chrome` em desenvolvimento.
    cors_origens: str = ""

    comandos_gratis_do_teo_por_dia: int = 3
    #: RN-153 — o teto de quem assina. Cada mensagem é uma chamada ao modelo, paga por nós: sem
    #: teto, uma conta automatizada esvaziava a conta do Gemini. Uso real fica bem abaixo.
    comandos_do_teo_pro_por_dia: int = 100
    dias_de_carencia_da_assinatura: int = 7

    #: Pacote publicado e a conta de serviço que consulta a compra (RN-140). Sem a credencial,
    #: a validação recusa — nunca concede Pro por omissão.
    play_pacote: str = "br.com.medeve.app"
    play_conta_de_servico: str = ""

    #: Ligado no compose de produção. A chave obrigatória é a do provedor escolhido, e o compose
    #: não sabe dizer "a chave de quem `TEO_PROVEDOR` escolheu" — exigir a do Gemini fixa obrigava
    #: quem usa o Claude a manter uma chave que não serve para nada.
    teo_exigir_chave: bool = False

    @model_validator(mode="after")
    def _chave_do_teo_presente(self) -> Configuracoes:
        if self.teo_exigir_chave and not self.chave_do_teo:
            variavel = {"openai": "OPENAI_API_KEY", "claude": "ANTHROPIC_API_KEY"}.get(
                self.teo_provedor, "GEMINI_API_KEY"
            )
            raise ValueError(
                f"defina {variavel} no ENV_PRODUCAO (secret do GitHub) — "
                f"o Téo de produção é o {self.teo_provedor}"
            )
        return self

    @property
    def chave_do_teo(self) -> str:
        """A chave do provedor que `teo_provedor` escolhe — o Gemini quando o nome é outro."""
        return {"openai": self.openai_api_key, "claude": self.anthropic_api_key}.get(
            self.teo_provedor, self.gemini_api_key
        )

    @property
    def proxies(self) -> ProxiesConfiaveis:
        """Os endereços de `proxies_confiaveis`, um por vírgula — endereço solto ou faixa."""
        return ProxiesConfiaveis(self.proxies_confiaveis)

    @property
    def conta_de_servico_do_play(self) -> dict[str, str]:
        """A credencial vem como JSON numa variável de ambiente, não como arquivo no disco."""
        return dict(json.loads(self.play_conta_de_servico))


class ProxiesConfiaveis:
    """De quem o `X-Forwarded-For` é aceito como origem do cliente (RN-165).

    Aceita endereço solto (`10.77.0.2`) e **faixa** (`10.77.0.0/24`). A faixa existe porque o
    endereço de um container é escolhido pelo Docker na subida: um `docker compose down && up`,
    ou a recriação do container do proxy, muda o IP. Com só o endereço exato, a partir daí a API
    deixaria de confiar no proxy e passaria a usar o IP **dele** como origem de todo mundo — um
    balde único para o mundo inteiro, e dez senhas erradas de qualquer pessoa trancando o login
    de todos. Que é o oposto do que a variável existe para fazer.

    Texto que não é endereço nem faixa é ignorado em silêncio, e não vira exceção na subida: um
    `.env` com um espaço a mais não pode derrubar a API.
    """

    def __init__(self, bruto: str) -> None:
        self._enderecos: set[str] = set()
        self._faixas: list[IPv4Network | IPv6Network] = []
        for parte in bruto.split(","):
            texto = parte.strip()
            if not texto:
                continue
            try:
                self._faixas.append(ip_network(texto, strict=False))
            except ValueError:
                self._enderecos.add(texto)

    def __contains__(self, candidato: object) -> bool:
        if not isinstance(candidato, str):
            return False
        if candidato in self._enderecos:
            return True
        try:
            endereco = ip_address(candidato)
        except ValueError:
            return False
        return any(endereco in faixa for faixa in self._faixas)


@lru_cache(maxsize=1)
def obter_configuracoes() -> Configuracoes:
    """Instância única, resolvida na primeira chamada."""
    return Configuracoes()
