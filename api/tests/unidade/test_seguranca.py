"""Senhas e tokens — RN-004, RN-100 a RN-102, RN-164.

Camada sem banco e sem rede: só criptografia e codificação.
"""

from __future__ import annotations

import uuid
from datetime import timedelta

import jwt
import pytest
from argon2 import PasswordHasher

from app.configuracoes import Configuracoes
from app.infra import seguranca
from tests.dominio import cenario

AGORA = cenario.RELOGIO.agora()


@pytest.fixture
def cfg() -> Configuracoes:
    return Configuracoes(
        banco_url="postgresql+asyncpg://nao-usado/nao-usado",
        jwt_segredo="segredo-de-teste-que-nao-vai-para-lugar-nenhum",
    )


# ---------------------------------------------------------------------------
# Senha
# ---------------------------------------------------------------------------


def test_hash_nao_contem_a_senha() -> None:
    """RN-164 — a senha em claro nunca é persistida."""
    hash_gerado = seguranca.gerar_hash_de_senha("senha-secreta")
    assert "senha-secreta" not in hash_gerado
    assert hash_gerado.startswith("$argon2")


def test_hashes_da_mesma_senha_sao_diferentes() -> None:
    """Argon2 usa sal aleatório: dois usuários com a mesma senha não se denunciam."""
    assert seguranca.gerar_hash_de_senha("igual") != seguranca.gerar_hash_de_senha("igual")


def test_confere_senha_certa_e_recusa_errada() -> None:
    guardado = seguranca.gerar_hash_de_senha("senha-boa")
    assert seguranca.conferir_senha("senha-boa", guardado) is True
    assert seguranca.conferir_senha("senha-ruim", guardado) is False


def test_usuario_inexistente_gasta_o_mesmo_trabalho_e_recusa(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """RN-101 — sem hash guardado, ainda calculamos, para o tempo não revelar quem tem conta.

    Só recusar não basta: um `return False` antes do Argon2 passaria igual, e é justamente esse
    atalho que devolve a resposta rápido demais e denuncia quem não tem conta. O espião fica no
    `verify` do argon2 — biblioteca de fora, não código nosso — e continua chamando o de verdade,
    para o teste ver o hash que foi conferido sem trocar o que acontece.
    """
    conferidos: list[str] = []
    verdadeiro = seguranca._hasher

    class Espiao:
        """Delega tudo ao Argon2 de verdade; só anota qual hash foi conferido.

        O `PasswordHasher` tem `__slots__`, então o jeito de espiar é trocar o objeto, não o
        método dele.
        """

        def verify(self, alvo: str, senha: str) -> bool:
            conferidos.append(alvo)
            return verdadeiro.verify(alvo, senha)

        def __getattr__(self, nome: str) -> object:
            return getattr(verdadeiro, nome)

    monkeypatch.setattr(seguranca, "_hasher", Espiao())

    assert seguranca.conferir_senha("qualquer", None) is False
    assert conferidos == [seguranca._HASH_FALSO]
    monkeypatch.undo()
    # E o hash falso é um Argon2id de verdade, com os mesmos parâmetros: um valor curto qualquer
    # estouraria antes de gastar CPU nenhuma, e o tempo voltaria a diferenciar.
    assert seguranca._HASH_FALSO.startswith("$argon2id$")
    assert seguranca.precisa_reprocessar(seguranca._HASH_FALSO) is False


def test_hash_corrompido_nao_estoura() -> None:
    """Dado inválido no banco vira "senha errada", não 500."""
    assert seguranca.conferir_senha("qualquer", "isto-nao-e-um-hash") is False


def test_reprocessa_hash_gerado_com_parametros_fracos() -> None:
    """Argon2 sobe os parâmetros com o tempo; o hash é regravado no próximo login."""
    fraco = PasswordHasher(time_cost=1, memory_cost=8, parallelism=1).hash("senha-boa")
    assert seguranca.precisa_reprocessar(fraco) is True
    assert seguranca.precisa_reprocessar(seguranca.gerar_hash_de_senha("senha-boa")) is False


# ---------------------------------------------------------------------------
# Token de acesso
# ---------------------------------------------------------------------------


def test_token_valido_devolve_o_usuario_e_a_sessao(cfg: Configuracoes) -> None:
    """RN-100 — e o `sid`, que é o que permite revogar de verdade."""
    identificador = cenario.CARLOS.identificador
    da_sessao = uuid.uuid4()
    token, expira = seguranca.gerar_token_de_acesso(identificador, da_sessao, AGORA, cfg)
    assert expira == AGORA + timedelta(minutes=cfg.minutos_do_token_de_acesso)
    assert seguranca.ler_token_de_acesso(token, cfg, AGORA) == (identificador, da_sessao)


def test_token_sem_sessao_e_recusado(cfg: Configuracoes) -> None:
    """Um token antigo, emitido antes de o `sid` existir, não vale mais como credencial."""
    corpo = {
        "sub": str(cenario.CARLOS.identificador),
        "exp": int((AGORA + timedelta(hours=1)).timestamp()),
        "tipo": "acesso",
    }
    token = jwt.encode(corpo, cfg.jwt_segredo, algorithm=seguranca.ALGORITMO)
    assert seguranca.ler_token_de_acesso(token, cfg, AGORA) is None


def test_token_carrega_so_o_id(cfg: Configuracoes) -> None:
    """RN-164 — nada de e-mail nem de nome dentro do token."""
    token, _ = seguranca.gerar_token_de_acesso(
        cenario.CARLOS.identificador, uuid.uuid4(), AGORA, cfg
    )
    corpo = jwt.decode(
        token,
        cfg.jwt_segredo,
        algorithms=[seguranca.ALGORITMO],
        options={"verify_exp": False},  # o relógio do cenário canônico está no passado real
    )
    assert set(corpo) == {"sub", "sid", "iat", "exp", "tipo"}


def test_token_expirado_e_recusado_pelo_relogio_injetado(cfg: Configuracoes) -> None:
    """RN-061 e RN-102 — a expiração é medida pelo relógio do domínio."""
    token, _ = seguranca.gerar_token_de_acesso(
        cenario.CARLOS.identificador, uuid.uuid4(), AGORA, cfg
    )
    depois = AGORA + timedelta(minutes=cfg.minutos_do_token_de_acesso + 1)
    assert seguranca.ler_token_de_acesso(token, cfg, depois) is None


def test_token_assinado_com_outro_segredo_e_recusado(cfg: Configuracoes) -> None:
    outro = Configuracoes(banco_url=cfg.banco_url, jwt_segredo="outro-segredo-de-32-caracteres!!")
    token, _ = seguranca.gerar_token_de_acesso(
        cenario.CARLOS.identificador, uuid.uuid4(), AGORA, outro
    )
    assert seguranca.ler_token_de_acesso(token, cfg, AGORA) is None


def test_token_de_outro_tipo_e_recusado(cfg: Configuracoes) -> None:
    """RN-100 — um token de propósito diferente não vira credencial de acesso."""
    corpo = {
        "sub": str(cenario.CARLOS.identificador),
        "exp": int((AGORA + timedelta(hours=1)).timestamp()),
        "tipo": "outra-coisa",
    }
    token = jwt.encode(corpo, cfg.jwt_segredo, algorithm=seguranca.ALGORITMO)
    assert seguranca.ler_token_de_acesso(token, cfg, AGORA) is None


@pytest.mark.parametrize(
    "corpo",
    [
        {"tipo": "acesso", "exp": 99999999999},  # sem `sub`
        {"tipo": "acesso", "sub": "nao-e-uuid", "exp": 99999999999},
        {"tipo": "acesso", "sub": "00000000-0000-0000-0000-000000000001"},  # sem `exp`
    ],
)
def test_token_malformado_e_recusado(cfg: Configuracoes, corpo: dict[str, object]) -> None:
    """Token forjado com o segredo certo mas conteúdo errado não passa."""
    token = jwt.encode(corpo, cfg.jwt_segredo, algorithm=seguranca.ALGORITMO)
    assert seguranca.ler_token_de_acesso(token, cfg, AGORA) is None


def test_texto_qualquer_nao_e_token(cfg: Configuracoes) -> None:
    assert seguranca.ler_token_de_acesso("nao-e-um-token", cfg, AGORA) is None


# ---------------------------------------------------------------------------
# Token opaco
# ---------------------------------------------------------------------------


def test_token_opaco_e_longo_e_nunca_se_repete() -> None:
    tokens = {seguranca.gerar_token_opaco() for _ in range(100)}
    assert len(tokens) == 100
    assert all(len(t) >= 60 for t in tokens)


def test_resumo_e_estavel_e_nao_contem_o_token() -> None:
    """RN-164 — do token de renovação guardamos só o hash."""
    token = seguranca.gerar_token_opaco()
    assert seguranca.resumir_token(token) == seguranca.resumir_token(token)
    assert token not in seguranca.resumir_token(token)
    assert len(seguranca.resumir_token(token)) == 64
