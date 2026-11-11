"""Conta e sessão pela API — RN-001 a RN-004, RN-092, RN-100 a RN-105.

As mensagens são comparadas com o texto exato de `11b`, `8b`, `9a` e `9c`.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta

import pytest
from fastapi import FastAPI
from httpx import AsyncClient
from sqlalchemy import func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dependencias import obter_correio_configurado, obter_relogio
from app.dominio.relogio import FUSO, RelogioFixo
from app.infra import tabelas
from app.infra.email import CorreioSilencioso, FalhaAoEnviar
from app.infra.tabelas import Empresa
from tests.api.conftest import Conta, criar_conta, token_do_link
from tests.dominio import cenario

# ---------------------------------------------------------------------------
# Cadastro — `1c` + `8a` + `8b`
# ---------------------------------------------------------------------------


async def test_cadastro_devolve_sessao_e_perfil(cliente: AsyncClient) -> None:
    """Fim do onboarding: o app já entra logado."""
    resposta = await cliente.post(
        "/auth/cadastro",
        json={"nome": "  Marina ", "email": " MARINA@Gmail.com ", "senha": "senha-boa"},
    )
    assert resposta.status_code == 201
    corpo = resposta.json()
    assert corpo["perfil"]["nome"] == "Marina"  # RN-002 — sem espaços nas pontas
    assert corpo["perfil"]["email"] == "marina@gmail.com"  # RN-003 — minúsculas
    assert corpo["perfil"]["pro"] is False
    assert corpo["sessao"]["token_de_acesso"]
    assert corpo["sessao"]["token_de_renovacao"]


async def test_email_repetido_responde_409_com_a_mensagem_de_11b(cliente: AsyncClient) -> None:
    """RN-001."""
    await criar_conta(cliente, "marina@gmail.com")
    resposta = await cliente.post(
        "/auth/cadastro",
        json={"nome": "Outra", "email": "Marina@Gmail.com", "senha": "outra-senha"},
    )
    assert resposta.status_code == 409
    assert resposta.json()["mensagem"] == "Esse e-mail já tem conta · Entrar"
    assert resposta.json()["campo"] == "email"


@pytest.mark.parametrize(
    ("corpo", "campo", "mensagem", "regra"),
    [
        (
            {"nome": "", "email": "marina@gmail.com", "senha": "senha-boa"},
            "nome",
            "Digite seu nome",
            "RN-002",
        ),
        (
            {"nome": "Marina", "email": "marina@gmail", "senha": "senha-boa"},
            "email",
            "Digite um e-mail válido",
            "RN-003",
        ),
        (
            {"nome": "Marina", "email": "marina@gmail.com", "senha": "12345"},
            "senha",
            "A senha precisa ter pelo menos 8 caracteres",
            "RN-004",
        ),
    ],
)
async def test_validacoes_do_cadastro_batem_com_11b(
    cliente: AsyncClient, corpo: dict[str, str], campo: str, mensagem: str, regra: str
) -> None:
    """`11b` — erro embaixo do campo indicado, com a regra que o produziu."""
    resposta = await cliente.post("/auth/cadastro", json=corpo)
    assert resposta.status_code == 422
    assert resposta.json() == {"mensagem": mensagem, "campo": campo, "regra": regra}


# ---------------------------------------------------------------------------
# Login — `8c`
# ---------------------------------------------------------------------------


async def test_login_com_email_em_maiusculas_funciona(cliente: AsyncClient, marina: Conta) -> None:
    """RN-003 — "Marina@Gmail.com" e "marina@gmail.com" são a mesma conta."""
    resposta = await cliente.post(
        "/auth/login", json={"email": "MARINA@GMAIL.COM", "senha": "senha-boa"}
    )
    assert resposta.status_code == 200
    assert resposta.json()["perfil"]["id"] == marina.id


@pytest.mark.parametrize(
    ("email", "senha"),
    [
        ("marina@gmail.com", "senha-errada"),
        ("ninguem@gmail.com", "senha-boa"),
    ],
)
async def test_senha_errada_e_email_inexistente_respondem_igual(
    cliente: AsyncClient, marina: Conta, email: str, senha: str
) -> None:
    """RN-101 — a resposta não revela quais e-mails têm conta."""
    resposta = await cliente.post("/auth/login", json={"email": email, "senha": senha})
    assert resposta.status_code == 401
    assert resposta.json()["mensagem"] == "Senha incorreta · Esqueci minha senha"


# ---------------------------------------------------------------------------
# Sessão — RN-102
# ---------------------------------------------------------------------------


async def test_token_expirado_e_renovado_sem_derrubar_o_usuario(
    cliente: AsyncClient, aplicacao: FastAPI, marina: Conta
) -> None:
    """RN-102 — a jornada "Sessão" da estratégia de testes."""
    depois = RelogioFixo(cenario.RELOGIO.agora() + timedelta(hours=2))
    aplicacao.dependency_overrides[obter_relogio] = lambda: depois

    expirado = await cliente.get("/devedores", headers=marina.cabecalho)
    assert expirado.status_code == 401

    renovada = await cliente.post(
        "/auth/renovar", json={"token_de_renovacao": marina.token_de_renovacao}
    )
    assert renovada.status_code == 200

    novo = {"Authorization": f"Bearer {renovada.json()['token_de_acesso']}"}
    assert (await cliente.get("/devedores", headers=novo)).status_code == 200


async def test_token_de_renovacao_e_de_uso_unico(cliente: AsyncClient, marina: Conta) -> None:
    """RN-100 — renovar revoga o token usado; reapresentá-lo não vale."""
    primeira = await cliente.post(
        "/auth/renovar", json={"token_de_renovacao": marina.token_de_renovacao}
    )
    assert primeira.status_code == 200

    segunda = await cliente.post(
        "/auth/renovar", json={"token_de_renovacao": marina.token_de_renovacao}
    )
    assert segunda.status_code == 401


async def test_renovacao_com_token_desconhecido_responde_401(cliente: AsyncClient) -> None:
    resposta = await cliente.post("/auth/renovar", json={"token_de_renovacao": "nada"})
    assert resposta.status_code == 401


async def test_sair_derruba_a_renovacao_mas_nao_os_dados(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`9b` — "Suas dívidas continuam salvas na nuvem"."""
    assert (await cliente.post("/auth/sair", headers=marina.cabecalho)).status_code == 204
    resposta = await cliente.post(
        "/auth/renovar", json={"token_de_renovacao": marina.token_de_renovacao}
    )
    assert resposta.status_code == 401


@pytest.mark.parametrize(
    "cabecalho",
    [
        {},
        {"Authorization": "Bearer nao-e-um-token"},
        {"Authorization": "Basic marina:senha"},
        {"Authorization": "Bearer "},
    ],
)
async def test_cabecalho_invalido_responde_401(
    cliente: AsyncClient, cabecalho: dict[str, str]
) -> None:
    """RN-102 — nada passa sem um portador válido."""
    assert (await cliente.get("/devedores", headers=cabecalho)).status_code == 401


async def test_token_de_renovacao_nao_serve_como_token_de_acesso(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-100 — os dois tokens têm papéis distintos e não são intercambiáveis."""
    resposta = await cliente.get(
        "/devedores", headers={"Authorization": f"Bearer {marina.token_de_renovacao}"}
    )
    assert resposta.status_code == 401


# ---------------------------------------------------------------------------
# Esqueci a senha — `11e`
# ---------------------------------------------------------------------------


async def test_esqueci_senha_responde_202_para_quem_nao_tem_conta(
    cliente: AsyncClient,
) -> None:
    """RN-103 — a tela sempre vira "Link enviado"; não vaza quem está cadastrado."""
    resposta = await cliente.post("/auth/esqueci-senha", json={"email": "ninguem@gmail.com"})
    assert resposta.status_code == 202


async def test_login_tem_limite_de_tentativas(cliente: AsyncClient, marina: Conta) -> None:
    """RN-165 — força bruta contra senha, não.

    Cada tentativa custa um Argon2 inteiro (RN-101 confere o hash falso mesmo sem conta), então
    sem teto o próprio login vira negação de serviço por CPU.
    """
    corpo = {"email": marina.email, "senha": "chute-errado"}
    codigos = [(await cliente.post("/auth/login", json=corpo)).status_code for _ in range(11)]

    assert codigos[:10] == [401] * 10
    assert codigos[10] == 429

    recusa = await cliente.post("/auth/login", json=corpo)
    assert recusa.json() == {
        "mensagem": "Muitas tentativas. Espere um pouco e tente de novo.",
        "campo": None,
        "regra": "RN-165",
    }

    # E a senha certa também espera: o teto é por origem, não por conta — senão bastaria alternar
    # os e-mails para contornar.
    certa = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert certa.status_code == 429


async def test_o_cadastro_tambem_tem_teto(cliente: AsyncClient) -> None:
    """RN-165 — gerar o hash custa mais CPU que conferi-lo, e a rota é aberta.

    Sem teto, ela derruba a instância inteira e ainda serve de oráculo: 409 para e-mail com
    conta, 201 para o que não tem — o que anula o cuidado de RN-101 e RN-103.
    """
    codigos = []
    for i in range(11):
        resposta = await cliente.post(
            "/auth/cadastro",
            json={
                "nome": "Alguém",
                "email": f"conta-{i}@medeve.atoslogos.com",
                "senha": "senha-boa",
            },
        )
        codigos.append(resposta.status_code)

    assert codigos[:10] == [201] * 10
    assert codigos[10] == 429


async def test_o_429_diz_quanto_esperar(cliente: AsyncClient, marina: Conta) -> None:
    """Sem `Retry-After`, o app reenvia às cegas e gasta as vagas seguintes."""
    corpo = {"email": marina.email, "senha": "chute"}
    for _ in range(11):
        resposta = await cliente.post("/auth/login", json=corpo)

    assert resposta.status_code == 429
    assert resposta.headers["Retry-After"] == "60"


async def test_o_cabecalho_de_proxy_so_vale_de_um_proxy_declarado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-165 — `X-Forwarded-For` de qualquer um apaga o limite.

    Quem quer força bruta manda um endereço diferente por tentativa e nunca é barrado: "liberar
    a si mesmo" é exatamente o ataque. O cabeçalho só é lido quando **quem fala** é um proxy
    declarado em `PROXIES_CONFIAVEIS` — e nesta suíte a lista está vazia, como em qualquer
    instalação que não tenha declarado a sua.
    """
    corpo = {"email": marina.email, "senha": "chute"}
    codigos = [
        (
            await cliente.post(
                "/auth/login", json=corpo, headers={"X-Forwarded-For": f"10.0.0.{i}"}
            )
        ).status_code
        for i in range(12)
    ]

    # O endereço rotativo não abre vaga nenhuma: o que conta é de quem a conexão veio.
    assert codigos[:10] == [401] * 10
    assert codigos[10:] == [429, 429]


async def test_atras_de_um_proxy_declarado_o_teto_e_por_cliente(
    cliente: AsyncClient, marina: Conta, configuracoes: Configuracoes
) -> None:
    """E com o proxy declarado, o teto volta a ser de cada um.

    Sem isso, atrás de um terminador TLS o balde vira um só para o mundo inteiro, e dez
    requisições de qualquer pessoa fechariam o login do app.
    """
    # O cliente do teste chega como `127.0.0.1`; é ele que declaramos como proxy.
    configuracoes.proxies_confiaveis = "127.0.0.1"
    corpo = {"email": marina.email, "senha": "chute"}

    for _ in range(11):
        esgotado = await cliente.post(
            "/auth/login", json=corpo, headers={"X-Forwarded-For": "203.0.113.7"}
        )
    assert esgotado.status_code == 429

    outra = await cliente.post(
        "/auth/login", json=corpo, headers={"X-Forwarded-For": "203.0.113.8"}
    )
    assert outra.status_code == 401


async def test_proxy_declarado_sem_cabecalho_cai_no_ip_da_conexao(
    cliente: AsyncClient, marina: Conta, configuracoes: Configuracoes
) -> None:
    """O proxy está na lista, mas a requisição chegou sem `X-Forwarded-For`.

    Acontece em toda chamada feita direto ao container — health check, curl na VM — e não pode
    virar chave vazia: o balde ficaria compartilhado justamente por quem não passou pelo proxy.
    """
    configuracoes.proxies_confiaveis = "127.0.0.1"
    corpo = {"email": marina.email, "senha": "chute"}

    for _ in range(11):
        esgotado = await cliente.post("/auth/login", json=corpo)

    # Contou por IP da conexão, como sem proxy nenhum: o teto de 10 fechou.
    assert esgotado.status_code == 429


async def test_forjar_o_cabecalho_de_proxy_nao_escapa_do_teto(
    cliente: AsyncClient, marina: Conta, configuracoes: Configuracoes
) -> None:
    """RN-165 — o cliente não escolhe o próprio balde.

    Todo proxy **anexa** o IP de quem falou com ele ao que já veio no cabeçalho, então o primeiro
    elemento da lista é o que o cliente mandou. Lendo por ali, um atacante que inventasse um
    `X-Forwarded-For` diferente a cada requisição ganhava um balde novo a cada tentativa — o teto
    valia só para quem não tentava fugir dele. Medido com nginx de verdade: 14 logins errados,
    nenhum 429.
    """
    configuracoes.proxies_confiaveis = "127.0.0.1"
    corpo = {"email": marina.email, "senha": "chute"}

    for i in range(12):
        # O que o nginx entregaria: o inventado pelo cliente, e depois o IP real dele.
        resposta = await cliente.post(
            "/auth/login",
            json=corpo,
            headers={"X-Forwarded-For": f"203.0.113.{i}, 198.51.100.7"},
        )

    assert resposta.status_code == 429


async def test_a_cadeia_de_proxies_declarados_e_atravessada(
    cliente: AsyncClient, marina: Conta, configuracoes: Configuracoes
) -> None:
    """Com dois proxies nossos na frente, o cliente é o primeiro endereço que não é nosso."""
    configuracoes.proxies_confiaveis = "127.0.0.1, 10.0.0.1"
    corpo = {"email": marina.email, "senha": "chute"}

    for _ in range(11):
        esgotado = await cliente.post(
            "/auth/login", json=corpo, headers={"X-Forwarded-For": "198.51.100.9, 10.0.0.1"}
        )
    assert esgotado.status_code == 429

    outro = await cliente.post(
        "/auth/login", json=corpo, headers={"X-Forwarded-For": "198.51.100.10, 10.0.0.1"}
    )
    assert outro.status_code == 401


async def test_quem_acerta_a_senha_zera_o_proprio_teto(cliente: AsyncClient, marina: Conta) -> None:
    """Um escritório atrás do mesmo IP não pode se trancar fora por alguns enganos."""
    cabecalho = {"X-Forwarded-For": "198.51.100.4"}
    for _ in range(9):
        await cliente.post(
            "/auth/login", json={"email": marina.email, "senha": "chute"}, headers=cabecalho
        )

    certa = await cliente.post(
        "/auth/login", json={"email": marina.email, "senha": "senha-boa"}, headers=cabecalho
    )
    assert certa.status_code == 200

    # As nove tentativas erradas saíram da conta: há dez vagas de novo.
    codigos = [
        (
            await cliente.post(
                "/auth/login", json={"email": marina.email, "senha": "chute"}, headers=cabecalho
            )
        ).status_code
        for _ in range(10)
    ]
    assert codigos == [401] * 10


async def test_entrar_na_propria_conta_nao_perdoa_os_chutes_contra_outra(
    cliente: AsyncClient, marina: Conta, bob: Conta
) -> None:
    """RN-165 — o ataque que zerar o balde inteiro permitia, provado em 2026-11-05.

    Nove chutes na senha da Marina, um login certo na conta do próprio atacante, e de novo:
    45 chutes sem nenhum 429. Agora o login certo só perdoa os erros contra o próprio e-mail.
    """
    chute = {"email": marina.email, "senha": "chute"}
    codigos = []
    for _ in range(3):
        codigos += [(await cliente.post("/auth/login", json=chute)).status_code for _ in range(9)]
        await cliente.post("/auth/login", json={"email": bob.email, "senha": "senha-boa"})

    assert 429 in codigos


async def test_corpo_sem_email_conta_como_tentativa_e_nao_e_perdoado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-165 — o que não traz e-mail entra na conta sem alvo, e nenhum login certo o apaga."""
    for corpo in ("nao e json", "[1, 2]", '{"email": 7}'):
        resposta = await cliente.post(
            "/auth/login", content=corpo, headers={"Content-Type": "application/json"}
        )
        assert resposta.status_code == 422
    for _ in range(6):
        await cliente.post("/auth/login", json={"email": marina.email, "senha": "chute"})
    await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})

    codigos = [
        (await cliente.post("/auth/login", json={"email": "x@y.z", "senha": "c"})).status_code
        for _ in range(8)
    ]
    assert codigos == [401] * 7 + [429]


async def test_o_limite_nao_alcanca_o_resto_da_api(cliente: AsyncClient, marina: Conta) -> None:
    """O teto é das portas de entrada; quem já está dentro não tem por que ser contado."""
    for _ in range(11):
        await cliente.post("/auth/login", json={"email": marina.email, "senha": "chute"})

    assert (await cliente.get("/devedores", headers=marina.cabecalho)).status_code == 200
    assert (await cliente.get("/configuracoes", headers=marina.cabecalho)).status_code == 200


async def test_esqueci_minha_senha_tambem_tem_teto(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """RN-103 responde 202 sempre — o que, sem teto, é uma máquina de mandar e-mail (RN-165)."""
    codigos = [
        (await cliente.post("/auth/esqueci-senha", json={"email": marina.email})).status_code
        for _ in range(6)
    ]

    assert codigos == [202] * 5 + [429]
    # E o sexto e-mail não saiu.
    assert len(correio.enviados) == 5


async def test_pedir_o_link_de_novo_mata_o_anterior(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """RN-104 — o link mais antigo é o que teve mais tempo para vazar; ele morre no pedido novo.

    Sem isto, três cliques em "Esqueci minha senha" deixavam três links válidos ao mesmo tempo,
    cada um por uma hora.
    """
    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    primeiro = token_do_link(correio)

    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    segundo = token_do_link(correio)
    assert primeiro != segundo

    velho = await cliente.post(
        "/auth/redefinir", json={"token": primeiro, "nova_senha": "senha-do-antigo"}
    )
    assert velho.status_code == 401
    assert velho.json()["regra"] == "RN-104"

    novo = await cliente.post(
        "/auth/redefinir", json={"token": segundo, "nova_senha": "senha-do-novo"}
    )
    assert novo.status_code == 204


async def test_fluxo_completo_de_redefinicao(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """`11e` — link do e-mail, senha nova, sessões antigas derrubadas (RN-104, RN-105)."""
    assert (
        await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    ).status_code == 202
    destinatario, link = correio.enviados[-1]
    assert destinatario == marina.email
    assert link.startswith("https://medeve.atoslogos.com/nova-senha#t=")

    resposta = await cliente.post(
        "/auth/redefinir",
        json={"token": token_do_link(correio), "nova_senha": "outra-senha-boa"},
    )
    assert resposta.status_code == 204

    antiga = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert antiga.status_code == 401

    nova = await cliente.post(
        "/auth/login", json={"email": marina.email, "senha": "outra-senha-boa"}
    )
    assert nova.status_code == 200


async def test_redefinir_derruba_as_sessoes_abertas(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """RN-104 — quem redefiniu a senha invalida o que estava aberto em outro aparelho."""
    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    await cliente.post(
        "/auth/redefinir", json={"token": token_do_link(correio), "nova_senha": "abc12345"}
    )
    renovacao = await cliente.post(
        "/auth/renovar", json={"token_de_renovacao": marina.token_de_renovacao}
    )
    assert renovacao.status_code == 401


async def test_link_de_redefinicao_e_de_uso_unico(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """RN-104."""
    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    token = token_do_link(correio)

    assert (
        await cliente.post("/auth/redefinir", json={"token": token, "nova_senha": "abc12345"})
    ).status_code == 204
    repetido = await cliente.post(
        "/auth/redefinir", json={"token": token, "nova_senha": "def45678"}
    )
    assert repetido.status_code == 401
    assert repetido.json()["mensagem"] == "Esse link expirou. Peça um novo."


async def test_link_de_redefinicao_expira_em_uma_hora(
    cliente: AsyncClient, aplicacao: FastAPI, correio: CorreioSilencioso, marina: Conta
) -> None:
    """RN-104 — 60 minutos."""
    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    token = token_do_link(correio)

    depois = RelogioFixo(cenario.RELOGIO.agora() + timedelta(minutes=61))
    aplicacao.dependency_overrides[obter_relogio] = lambda: depois

    resposta = await cliente.post(
        "/auth/redefinir", json={"token": token, "nova_senha": "abc12345"}
    )
    assert resposta.status_code == 401


async def test_trocar_senha_invalida_link_de_redefinicao_pendente(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """RN-104 — trocar a senha por qualquer caminho queima os links pendentes."""
    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    token = token_do_link(correio)

    await cliente.patch(
        "/auth/senha",
        json={"senha_atual": "senha-boa", "nova_senha": "nova-senha"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.post(
        "/auth/redefinir", json={"token": token, "nova_senha": "terceira-senha"}
    )
    assert resposta.status_code == 401


async def test_esqueci_senha_responde_202_mesmo_com_o_correio_fora(
    cliente: AsyncClient, aplicacao: FastAPI, marina: Conta
) -> None:
    """RN-103 — a resposta é a mesma exista ou não a conta, e o fornecedor fora não muda isso.

    Deixar a falha do Resend virar 500 transformaria o endpoint num oráculo de contas: 202 para
    quem não tem conta, 500 para quem tem.
    """

    class CorreioQuebrado:
        async def enviar_link_de_redefinicao(
            self, email: str, link: str, *, nome: str, empresa: object
        ) -> None:
            raise FalhaAoEnviar("o fornecedor recusou")

    aplicacao.dependency_overrides[obter_correio_configurado] = CorreioQuebrado

    existente = await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    inexistente = await cliente.post(
        "/auth/esqueci-senha", json={"email": "ninguem@medeve.atoslogos.com"}
    )

    assert existente.status_code == 202
    assert inexistente.status_code == 202
    # Mesmo corpo, byte a byte: qualquer diferença já seria um sinal de que a conta existe.
    assert existente.content == inexistente.content


async def test_o_email_leva_o_nome_e_a_empresa_que_a_migration_cadastrou(
    cliente: AsyncClient, aplicacao: FastAPI, marina: Conta
) -> None:
    """O rodapé vem da tabela `empresa`: mudar razão social ou endereço é um `UPDATE`."""
    recebidos: list[tuple[str, Empresa | None]] = []

    class CorreioQueGuarda:
        async def enviar_link_de_redefinicao(
            self, email: str, link: str, *, nome: str, empresa: Empresa | None
        ) -> None:
            recebidos.append((nome, empresa))

    aplicacao.dependency_overrides[obter_correio_configurado] = CorreioQueGuarda

    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})

    [(nome, empresa)] = recebidos
    assert nome == "Marina"
    assert empresa is not None
    assert (empresa.razao_social, empresa.cnpj) == ("ABNER FERREIRA DE SOUSA", "62.385.918/0001-53")


async def test_token_de_redefinicao_desconhecido_responde_401(cliente: AsyncClient) -> None:
    resposta = await cliente.post(
        "/auth/redefinir", json={"token": "nao-existe", "nova_senha": "abc12345"}
    )
    assert resposta.status_code == 401


async def test_redefinicao_valida_o_tamanho_da_nova_senha(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """RN-004 vale no link do e-mail também."""
    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    resposta = await cliente.post(
        "/auth/redefinir", json={"token": token_do_link(correio), "nova_senha": "123"}
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "A senha precisa ter pelo menos 8 caracteres"


# ---------------------------------------------------------------------------
# Alterar senha — `9a`
# ---------------------------------------------------------------------------


async def test_alterar_senha_exige_a_atual(cliente: AsyncClient, marina: Conta) -> None:
    """RN-105."""
    resposta = await cliente.patch(
        "/auth/senha",
        json={"senha_atual": "chute", "nova_senha": "nova-senha"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 401
    assert resposta.json()["mensagem"] == "Senha incorreta"
    assert resposta.json()["campo"] == "senha_atual"


async def test_alterar_senha_derruba_as_sessoes(cliente: AsyncClient, marina: Conta) -> None:
    """RN-105 — quem trocou a senha invalida o que estava aberto em outro aparelho."""
    resposta = await cliente.patch(
        "/auth/senha",
        json={"senha_atual": "senha-boa", "nova_senha": "nova-senha"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200

    renovacao = await cliente.post(
        "/auth/renovar", json={"token_de_renovacao": marina.token_de_renovacao}
    )
    assert renovacao.status_code == 401

    login = await cliente.post("/auth/login", json={"email": marina.email, "senha": "nova-senha"})
    assert login.status_code == 200


async def test_sair_derruba_so_o_aparelho_que_pediu(cliente: AsyncClient, marina: Conta) -> None:
    """`9b` — sair no tablet não pode obrigar a digitar a senha de novo no telefone."""
    outro = (
        await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    ).json()["sessao"]

    saiu = await cliente.post("/auth/sair", headers=marina.cabecalho)
    assert saiu.status_code == 204

    # O aparelho que saiu perde o acesso na hora, mesmo com o token ainda dentro da validade.
    assert (await cliente.get("/devedores", headers=marina.cabecalho)).status_code == 401

    # O outro continua dentro.
    ainda = await cliente.get(
        "/devedores", headers={"Authorization": f"Bearer {outro['token_de_acesso']}"}
    )
    assert ainda.status_code == 200


async def test_trocar_a_senha_expulsa_quem_ja_estava_dentro(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-105 — trocar a senha é o que se faz quando alguém entrou no aparelho.

    De nada adiantaria derrubar só os tokens de renovação: o de acesso do invasor continuaria
    valendo por até quinze minutos, e nesse tempo ele lê a lista, registra pagamento e apaga
    dívida.
    """
    invasor = (
        await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    ).json()["sessao"]
    assert (
        await cliente.get(
            "/devedores", headers={"Authorization": f"Bearer {invasor['token_de_acesso']}"}
        )
    ).status_code == 200

    trocada = await cliente.patch(
        "/auth/senha",
        json={"senha_atual": "senha-boa", "nova_senha": "outra-senha-boa"},
        headers=marina.cabecalho,
    )
    assert trocada.status_code == 200

    assert (
        await cliente.get(
            "/devedores", headers={"Authorization": f"Bearer {invasor['token_de_acesso']}"}
        )
    ).status_code == 401


async def test_quem_troca_a_senha_continua_dentro(cliente: AsyncClient, marina: Conta) -> None:
    """RN-105 derruba as sessões, mas não expulsa quem acabou de fazer tudo certo (`9a`).

    Sem o par novo na resposta, o token de acesso ainda valeria por alguns minutos e a primeira
    renovação devolveria a pessoa para `8c` — logo depois de ela trocar a senha.
    """
    resposta = await cliente.patch(
        "/auth/senha",
        json={"senha_atual": "senha-boa", "nova_senha": "nova-senha"},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200
    nova = resposta.json()
    assert nova["token_de_renovacao"] != marina.token_de_renovacao

    # O par novo funciona: alcança a lista e renova.
    lista = await cliente.get(
        "/devedores", headers={"Authorization": f"Bearer {nova['token_de_acesso']}"}
    )
    assert lista.status_code == 200

    renovada = await cliente.post(
        "/auth/renovar", json={"token_de_renovacao": nova["token_de_renovacao"]}
    )
    assert renovada.status_code == 200


# ---------------------------------------------------------------------------
# Excluir conta — `9c`
# ---------------------------------------------------------------------------


async def test_excluir_conta_exige_senha(cliente: AsyncClient, marina: Conta) -> None:
    """`9c` — o único caso que pede senha, por ser sem volta nenhuma (RN-092)."""
    resposta = await cliente.post(
        "/auth/conta/excluir", json={"senha": "chute"}, headers=marina.cabecalho
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Senha incorreta"


async def test_excluir_conta_apaga_tudo_em_cascata(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession
) -> None:
    """RN-092 — "Isso apaga tudo, pra sempre".

    Dois 401 não bastam: linha órfã em `dividas` ou `pagamentos` continuaria no banco, com os
    dados de quem pediu para sumir. A conferência é nas tabelas.
    """
    devedor = (
        await cliente.post(
            "/dividas",
            json={"nome": "Carlos", "valor_centavos": 1000, "emprestado_em": "2026-08-01"},
            headers=marina.cabecalho,
        )
    ).json()
    await cliente.post(
        f"/devedores/{devedor['id']}/pagamentos",
        json={"valor_centavos": 500, "pago_em": "2026-08-02"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.post(
        "/auth/conta/excluir", json={"senha": "senha-boa"}, headers=marina.cabecalho
    )
    assert resposta.status_code == 204

    assert (await cliente.get("/devedores", headers=marina.cabecalho)).status_code == 401
    assert (
        await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    ).status_code == 401

    dono = uuid.UUID(marina.id)
    assert (
        await sessao_da_api.scalar(
            select(func.count()).select_from(tabelas.Usuario).where(tabelas.Usuario.id == dono)
        )
        == 0
    )
    for tabela, coluna in (
        (tabelas.Devedor, tabelas.Devedor.usuario_id),
        (tabelas.Sessao, tabelas.Sessao.usuario_id),
        (tabelas.JournalAcao, tabelas.JournalAcao.usuario_id),
    ):
        sobrou = await sessao_da_api.scalar(
            select(func.count()).select_from(tabela).where(coluna == dono)
        )
        assert sobrou == 0, f"{tabela.__tablename__} ficou com linha órfã"

    # Dívidas e pagamentos não têm `usuario_id`: a cascata chega neles pela cadeia (RN-090). A
    # contagem segue a cadeia em vez de olhar a tabela inteira — o total global responderia por
    # qualquer linha de qualquer outra conta que estivesse no banco.
    dividas_do_dono = (
        select(func.count())
        .select_from(tabelas.Divida)
        .join(tabelas.Devedor, tabelas.Devedor.id == tabelas.Divida.devedor_id)
        .where(tabelas.Devedor.usuario_id == dono)
    )
    pagamentos_do_dono = (
        select(func.count())
        .select_from(tabelas.Pagamento)
        .join(tabelas.Divida, tabelas.Divida.id == tabelas.Pagamento.divida_id)
        .join(tabelas.Devedor, tabelas.Devedor.id == tabelas.Divida.devedor_id)
        .where(tabelas.Devedor.usuario_id == dono)
    )
    assert await sessao_da_api.scalar(dividas_do_dono) == 0
    assert await sessao_da_api.scalar(pagamentos_do_dono) == 0


async def test_excluir_conta_com_pro_ativo_e_permitido(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession
) -> None:
    """RN-093 — assinatura ativa não prende ninguém à conta.

    A API cancela a renovação no Play antes de apagar (`test_assinatura.py`), mas nunca usa a
    assinatura como motivo para recusar a exclusão — seria exatamente o que o Play proíbe.
    """
    await sessao_da_api.execute(
        update(tabelas.Usuario)
        .where(tabelas.Usuario.email == marina.email)
        .values(pro_ate=datetime(2027, 1, 1, tzinfo=FUSO))
    )
    await sessao_da_api.commit()

    resposta = await cliente.post(
        "/auth/conta/excluir", json={"senha": "senha-boa"}, headers=marina.cabecalho
    )
    assert resposta.status_code == 204


# ---------------------------------------------------------------------------
# Configurações — `1l`
# ---------------------------------------------------------------------------


async def test_toggles_de_lembrete_comecam_no_padrao_do_desenho(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`1l` — "Avisar quando alguém atrasar" ligado, "Lembrar todo dia" desligado."""
    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["lembrete_atraso"] is True
    assert perfil["lembrete_diario"] is False


async def test_atualizar_toggles(cliente: AsyncClient, marina: Conta) -> None:
    """`1l`."""
    resposta = await cliente.patch(
        "/configuracoes", json={"lembrete_diario": True}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    assert resposta.json()["perfil"]["lembrete_diario"] is True
    assert resposta.json()["perfil"]["lembrete_atraso"] is True
    assert resposta.json()["journal_id"]  # RN-120 — o toggle é reversível

    vazio = await cliente.patch("/configuracoes", json={}, headers=marina.cabecalho)
    assert vazio.json()["perfil"]["lembrete_diario"] is True
    assert vazio.json()["journal_id"] is None  # nada mudou, nada a desfazer


async def test_desfazer_restaura_os_dois_lembretes_do_mesmo_pedido(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-120 — o "Desfazer" desfaz o pedido inteiro, não a primeira metade dele.

    Um `PATCH` que mexe nos dois interruptores gravava só a primeira mudança no journal; desfazer
    devolvia um e deixava o outro trocado, sem nada dizer.
    """
    resposta = await cliente.patch(
        "/configuracoes",
        json={"lembrete_atraso": False, "lembrete_diario": True},
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 200
    journal_id = resposta.json()["journal_id"]

    desfeito = await cliente.post(f"/journal/{journal_id}/desfazer", headers=marina.cabecalho)
    assert desfeito.status_code == 204

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["lembrete_atraso"] is True
    assert perfil["lembrete_diario"] is False


async def test_desligar_o_aviso_de_atraso_e_reversivel(cliente: AsyncClient, marina: Conta) -> None:
    """RN-120 — é o que permite ao Téo responder "Desfazer" em `4d`."""
    desligado = await cliente.patch(
        "/configuracoes", json={"lembrete_atraso": False}, headers=marina.cabecalho
    )
    assert desligado.json()["perfil"]["lembrete_atraso"] is False

    desfeito = await cliente.post(
        f"/journal/{desligado.json()['journal_id']}/desfazer", headers=marina.cabecalho
    )
    assert desfeito.status_code == 204

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["lembrete_atraso"] is True


async def test_a_aparencia_comeca_seguindo_o_sistema(cliente: AsyncClient, marina: Conta) -> None:
    """RN-149 — `16d` nasce em "Sistema"; quem já escolheu escuro no Android não escolhe de novo."""
    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["tema"] == "sistema"


async def test_a_aparencia_escolhida_volta_em_outro_aparelho(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-149 — o tema mora na conta: entrar de novo devolve a pele escolhida.

    O login é o "outro aparelho": ele monta o perfil do zero, sem nada do cofre local.
    """
    resposta = await cliente.patch(
        "/configuracoes", json={"tema": "escuro"}, headers=marina.cabecalho
    )
    assert resposta.status_code == 200
    assert resposta.json()["perfil"]["tema"] == "escuro"

    entrou = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert entrou.json()["perfil"]["tema"] == "escuro"


async def test_trocar_a_aparencia_nao_entra_no_journal(cliente: AsyncClient, marina: Conta) -> None:
    """RN-149 — desfazer é para o que a pessoa não vê acontecer; o tema ela está olhando."""
    resposta = await cliente.patch(
        "/configuracoes", json={"tema": "claro"}, headers=marina.cabecalho
    )
    assert resposta.json()["journal_id"] is None
    assert resposta.json()["perfil"]["tema"] == "claro"


async def test_aparencia_desconhecida_e_recusada(cliente: AsyncClient, marina: Conta) -> None:
    """RN-149 — um cliente de versão futura não deixa a conta num tema que ninguém sabe pintar."""
    recusado = await cliente.patch(
        "/configuracoes", json={"tema": "contraste-alto"}, headers=marina.cabecalho
    )
    assert recusado.status_code == 422
    assert recusado.json()["regra"] == "RN-149"

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["tema"] == "sistema"


async def test_a_aparencia_muda_junto_com_um_lembrete_no_mesmo_pedido(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-149 com RN-120 — o journal do pedido guarda o lembrete e ignora o tema."""
    resposta = await cliente.patch(
        "/configuracoes",
        json={"tema": "escuro", "lembrete_diario": True},
        headers=marina.cabecalho,
    )
    assert resposta.json()["perfil"]["tema"] == "escuro"
    assert resposta.json()["journal_id"]

    await cliente.post(
        f"/journal/{resposta.json()['journal_id']}/desfazer", headers=marina.cabecalho
    )
    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["lembrete_diario"] is False
    assert perfil["tema"] == "escuro"  # desfazer o lembrete não devolve o tema anterior


async def test_perfil_marca_pro_quando_a_assinatura_esta_viva(
    cliente: AsyncClient, sessao_da_api: object, marina: Conta
) -> None:
    """RN-141 — é Pro enquanto `pro_ate` estiver no futuro (`12b`)."""
    from sqlalchemy import update
    from sqlalchemy.ext.asyncio import AsyncSession

    from app.infra import tabelas

    assert isinstance(sessao_da_api, AsyncSession)
    await sessao_da_api.execute(
        update(tabelas.Usuario)
        .where(tabelas.Usuario.email == marina.email)
        .values(pro_ate=datetime(2026, 9, 27, 12, 0, tzinfo=FUSO))
    )
    await sessao_da_api.commit()

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["pro"] is True
