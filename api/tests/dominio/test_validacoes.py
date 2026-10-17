"""Validações dos formulários — seção 9 de `docs/regras-de-negocio.md`.

As mensagens são comparadas com o texto exato do design, acentuação inclusa: uma mudança de
copy no app sem mudança aqui reprova.
"""

from __future__ import annotations

from datetime import date, datetime
from uuid import UUID

import pytest

from app.dominio import validacoes
from app.dominio.erros import ErroDeRegra
from app.dominio.modelos import Divida, Pagamento
from app.dominio.relogio import FUSO
from tests.dominio import cenario

# ---------------------------------------------------------------------------
# Nome — RN-002
# ---------------------------------------------------------------------------


def test_nome_perde_os_espacos_das_pontas() -> None:
    """RN-002."""
    assert validacoes.exigir_nome("  Marina  ") == "Marina"


@pytest.mark.parametrize("vazio", ["", "   ", "\t\n"])
def test_nome_vazio_e_recusado(vazio: str) -> None:
    """RN-002 — a mensagem de `1c`."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_nome(vazio)
    assert erro.value.regra == "RN-002"
    assert erro.value.mensagem == "Digite seu nome"


def test_nome_de_devedor_tem_mensagem_propria() -> None:
    """RN-002 aplicada ao campo "Quem pegou emprestado?" de `1g`."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_nome("", "nome", "Digite o nome de quem pegou emprestado")
    assert erro.value.mensagem == "Digite o nome de quem pegou emprestado"


def test_nome_longo_demais_e_recusado() -> None:
    """RN-002 — teto de 60 caracteres."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_nome("a" * 61)
    assert erro.value.regra == "RN-002"


# ---------------------------------------------------------------------------
# E-mail — RN-003
# ---------------------------------------------------------------------------


def test_email_e_normalizado_para_minusculas() -> None:
    """RN-003 — "Marina@Gmail.com" e "marina@gmail.com" são a mesma conta."""
    assert validacoes.normalizar_email("  Marina@Gmail.COM ") == "marina@gmail.com"
    assert validacoes.exigir_email(" MARINA@gmail.com ") == "marina@gmail.com"


@pytest.mark.parametrize(
    "invalido",
    ["marina@gmail", "marina", "@gmail.com", "marina@", "ma rina@gmail.com", "marina@@gmail.com"],
)
def test_email_invalido_tem_a_mensagem_de_11b(invalido: str) -> None:
    """RN-003 — "marina@gmail" é justamente o exemplo desenhado em `11b`."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_email(invalido)
    assert erro.value.mensagem == "Digite um e-mail válido"
    assert erro.value.campo == "email"


# ---------------------------------------------------------------------------
# Senha — RN-004
# ---------------------------------------------------------------------------


@pytest.mark.parametrize("curta", ["", "12345", "abcdefg"])
def test_senha_curta_tem_a_mensagem_de_8b(curta: str) -> None:
    """RN-004."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_senha(curta)
    assert erro.value.mensagem == "A senha precisa ter pelo menos 8 caracteres"


def test_senha_de_oito_caracteres_e_aceita() -> None:
    """RN-004 — "Pelo menos 8 caracteres" é inclusivo; sete, não (`abcdefg` acima)."""
    assert validacoes.exigir_senha("12345678") == "12345678"


def test_senha_longa_demais_e_recusada() -> None:
    """RN-004 — teto de 128 para limitar o custo do Argon2."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_senha("x" * 129)
    assert erro.value.regra == "RN-004"


# ---------------------------------------------------------------------------
# Observação
# ---------------------------------------------------------------------------


def test_observacao_vazia_vira_nulo() -> None:
    """`1g` — sem conteúdo, o campo volta a ser o link "+ Adicionar observação"."""
    assert validacoes.exigir_descricao(None) is None
    assert validacoes.exigir_descricao("   ") is None


def test_observacao_perde_espacos_das_pontas() -> None:
    assert validacoes.exigir_descricao("  Conserto do carro ") == "Conserto do carro"


def test_observacao_longa_demais_e_recusada() -> None:
    """RN-024 — o limite tem regra própria; carregar "RN-020" (dinheiro) era id falso."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_descricao("a" * 121)
    assert erro.value.regra == "RN-024"
    assert erro.value.campo == "descricao"


def test_nome_de_devedor_normalizado_reconhece_a_mesma_pessoa() -> None:
    """RN-011 — é o que faz `7a` dizer "O Carlos já te deve..." em vez de criar outro card."""
    normalizar = validacoes.normalizar_nome_para_comparacao
    assert normalizar("  Carlos  Silva ") == normalizar("carlos silva")
    assert normalizar("CARLOS SILVA") == normalizar("Carlos Silva")
    assert normalizar("Carlos") != normalizar("Carlos Silva")


# ---------------------------------------------------------------------------
# Datas da dívida — RN-022, RN-023
# ---------------------------------------------------------------------------


def test_emprestimo_hoje_e_valido() -> None:
    """RN-022 — "Hoje, 27/08" é o padrão da tela `1g`."""
    validacoes.exigir_datas_da_divida(cenario.HOJE, None, cenario.HOJE)


def test_emprestimo_no_futuro_e_recusado() -> None:
    """RN-022."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_datas_da_divida(date(2026, 8, 28), None, cenario.HOJE)
    assert erro.value.mensagem == "A data não pode estar no futuro"
    assert erro.value.campo == "emprestado_em"


def test_vencimento_antes_do_emprestimo_e_recusado() -> None:
    """RN-023."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_datas_da_divida(date(2026, 8, 10), date(2026, 8, 9), cenario.HOJE)
    assert erro.value.mensagem == "A data de pagamento não pode ser antes do empréstimo"
    assert erro.value.campo == "vence_em"


def test_vencimento_no_mesmo_dia_do_emprestimo_e_valido() -> None:
    """RN-023 — "maior ou igual"."""
    validacoes.exigir_datas_da_divida(date(2026, 8, 10), date(2026, 8, 10), cenario.HOJE)


# ---------------------------------------------------------------------------
# Data do pagamento — RN-031
# ---------------------------------------------------------------------------


def test_pagamento_no_futuro_e_recusado() -> None:
    """RN-031."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_data_de_pagamento(
            date(2026, 8, 28), cenario.CARLOS.dividas[0], cenario.HOJE
        )
    assert erro.value.mensagem == "A data não pode estar no futuro"


def test_pagamento_antes_do_emprestimo_e_recusado() -> None:
    """RN-031 — ninguém paga antes de pegar emprestado."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_data_de_pagamento(
            date(2026, 6, 1), cenario.CARLOS.dividas[0], cenario.HOJE
        )
    assert erro.value.mensagem == "O pagamento não pode ser anterior ao empréstimo"


def test_pagamento_hoje_e_valido() -> None:
    """RN-031 — "Quando? Hoje, 27/08" de `1i`."""
    validacoes.exigir_data_de_pagamento(cenario.HOJE, cenario.CARLOS.dividas[0], cenario.HOJE)


# ---------------------------------------------------------------------------
# Edição da dívida — RN-110
# ---------------------------------------------------------------------------


def test_editar_para_menos_do_que_ja_foi_pago_e_recusado() -> None:
    """RN-110 — a mensagem exata de `11d`."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_novo_valor_da_divida(cenario.CARLOS.dividas[0], 14999)
    assert erro.value.regra == "RN-110"
    assert erro.value.mensagem == "Já recebeu R$ 150,00 desta dívida"
    assert erro.value.campo == "valor"


def test_editar_para_exatamente_o_que_foi_pago_quita_a_divida() -> None:
    """RN-110 — igual é aceito e a dívida passa a quitada."""
    divida = cenario.CARLOS.dividas[0]
    assert validacoes.exigir_novo_valor_da_divida(divida, 15000) == 15000
    quitada = Divida(
        identificador=divida.identificador,
        valor_centavos=15000,
        emprestado_em=divida.emprestado_em,
        pagamentos=divida.pagamentos,
    )
    assert quitada.quitada


def test_editar_para_valor_invalido_e_recusado() -> None:
    """RN-021 vale também na edição."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_novo_valor_da_divida(cenario.CARLOS.dividas[0], 0)
    assert erro.value.regra == "RN-021"


def test_divida_sem_pagamento_aceita_qualquer_valor_positivo() -> None:
    """RN-110 — sem histórico não há piso."""
    nova = Divida(UUID(int=1), 1000, date(2026, 8, 1), pagamentos=())
    assert validacoes.exigir_novo_valor_da_divida(nova, 1) == 1


def test_pagamento_desfeito_nao_forma_piso_para_edicao() -> None:
    """RN-032 + RN-110 — o que foi desfeito não conta como recebido."""
    divida = Divida(
        UUID(int=2),
        50000,
        date(2026, 8, 1),
        pagamentos=(
            Pagamento(
                UUID(int=3),
                40000,
                date(2026, 8, 2),
                desfeito_em=datetime(2026, 8, 3, 9, 0, tzinfo=FUSO),
            ),
        ),
    )
    assert validacoes.exigir_novo_valor_da_divida(divida, 100) == 100


def test_aparencia_aceita_as_tres_do_desenho() -> None:
    """RN-149 — `16d` oferece Claro, Escuro e Sistema, e nada além disso."""
    assert [validacoes.exigir_aparencia(p) for p in ("sistema", "claro", "escuro")] == [
        "sistema",
        "claro",
        "escuro",
    ]


def test_aparencia_desconhecida_e_recusada() -> None:
    """RN-149 — o valor que o app não sabe pintar não chega ao banco."""
    with pytest.raises(ErroDeRegra) as erro:
        validacoes.exigir_aparencia("Escuro")
    assert erro.value.regra == "RN-149"
    assert erro.value.campo == "tema"
