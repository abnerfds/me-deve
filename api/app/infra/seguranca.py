"""Senhas, tokens e sessões.

Regras que não se negociam:
- senha em claro nunca é persistida nem registrada em log (RN-004);
- login não distingue "e-mail não existe" de "senha errada", nem no corpo nem no tempo (RN-101);
- do token de renovação guardamos só o hash — vazamento do banco não vira sessão viva (RN-164).
"""

from __future__ import annotations

import hashlib
import secrets
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Any
from uuid import UUID

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError

from app.configuracoes import Configuracoes

_hasher = PasswordHasher()

#: Hash descartável usado quando o e-mail não existe, para o tempo de resposta não variar.
_HASH_FALSO = _hasher.hash("me-deve-usuario-inexistente")

ALGORITMO = "HS256"


def gerar_hash_de_senha(senha: str) -> str:
    """Argon2id. O parâmetro nunca aparece em log — nem em exceção."""
    return _hasher.hash(senha)


def conferir_senha(senha: str, hash_guardado: str | None) -> bool:
    """Compara em tempo constante.

    RN-101: quando o usuário não existe, `hash_guardado` vem `None` e ainda assim gastamos o
    mesmo trabalho de CPU, para que o tempo de resposta não revele quais e-mails têm conta.
    """
    alvo = hash_guardado if hash_guardado is not None else _HASH_FALSO
    try:
        _hasher.verify(alvo, senha)
    except (VerifyMismatchError, VerificationError, InvalidHashError):
        return False
    return hash_guardado is not None


def precisa_reprocessar(hash_guardado: str) -> bool:
    """Argon2 sobe os parâmetros com o tempo; regravamos o hash no próximo login bem-sucedido."""
    return _hasher.check_needs_rehash(hash_guardado)


# ---------------------------------------------------------------------------
# Tokens
# ---------------------------------------------------------------------------


@dataclass(frozen=True, slots=True)
class ParDeTokens:
    acesso: str
    renovacao: str
    expira_em: datetime


def gerar_token_de_acesso(
    usuario_id: UUID, agora: datetime, configuracoes: Configuracoes
) -> tuple[str, datetime]:
    """Token curto (RN-100). Carrega só o id do usuário — nada de e-mail nem de nome."""
    expira = agora + timedelta(minutes=configuracoes.minutos_do_token_de_acesso)
    corpo: dict[str, Any] = {
        "sub": str(usuario_id),
        "iat": int(agora.timestamp()),
        "exp": int(expira.timestamp()),
        "tipo": "acesso",
    }
    return jwt.encode(corpo, configuracoes.jwt_segredo, algorithm=ALGORITMO), expira


def ler_token_de_acesso(token: str, configuracoes: Configuracoes, agora: datetime) -> UUID | None:
    """Devolve o id do usuário, ou `None` quando o token é inválido ou expirou (RN-102).

    A expiração é conferida contra o **relógio injetado**, não contra o relógio da máquina
    (RN-061). Deixar a PyJWT olhar o relógio do sistema faria a suíte depender da data em que
    ela roda: um token emitido pelo relógio fixo do cenário canônico nasceria expirado.
    """
    try:
        corpo = jwt.decode(
            token,
            configuracoes.jwt_segredo,
            algorithms=[ALGORITMO],
            options={"verify_exp": False},
        )
    except jwt.PyJWTError:
        return None
    if corpo.get("tipo") != "acesso":
        return None
    try:
        expira = int(corpo["exp"])
        identificador = UUID(str(corpo["sub"]))
    except (KeyError, TypeError, ValueError):
        return None
    if agora.timestamp() >= expira:
        return None
    return identificador


def gerar_token_opaco() -> str:
    """Token de renovação e de redefinição: aleatório, sem estrutura, longo."""
    return secrets.token_urlsafe(48)


def resumir_token(token: str) -> str:
    """SHA-256 hexadecimal — é isto que vai para o banco, nunca o token."""
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def tokens_conferem(informado: str, hash_guardado: str) -> bool:
    """Comparação em tempo constante, para não vazar o prefixo do token."""
    return secrets.compare_digest(resumir_token(informado), hash_guardado)
