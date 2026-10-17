"""Validações de entrada — seção 9 de `docs/regras-de-negocio.md`.

O backend é a autoridade: tudo que o app valida na tela é revalidado aqui. As mensagens são as
mesmas do design, com a acentuação exata.
"""

from __future__ import annotations

import re
from datetime import date
from uuid import UUID

from app.dominio import dinheiro
from app.dominio.erros import ErroDeRegra
from app.dominio.modelos import Divida

TAMANHO_MAXIMO_NOME = 60
#: O que a coluna guarda. O formato já era conferido; o tamanho não era, e um e-mail de 411
#: caracteres chegava ao `INSERT` — 500 anônimo, com o hash da senha no log junto do SQL.
TAMANHO_MAXIMO_EMAIL = 320
#: `nome_normalizado` tem 120 na tabela porque `casefold` dobra ("ß" vira "ss"). Só que ele
#: **triplica** em ligaduras como "ﬃ" e em "ΐ": um nome de 60 caracteres, válido por RN-002,
#: virava 180 e estourava a coluna.
TAMANHO_MAXIMO_NOME_NORMALIZADO = 120
TAMANHO_MAXIMO_DESCRICAO = 120
#: As três opções de `16d`. Em português como o resto do domínio; o app traduz para o
#: `ThemeMode` do Flutter na borda.
APARENCIAS = frozenset({"sistema", "claro", "escuro"})
TAMANHO_MINIMO_SENHA = 8
TAMANHO_MAXIMO_SENHA = 128

_EMAIL = re.compile(r"^[^@\s]+@[^@\s.]+(\.[^@\s.]+)+$")


def _guardavel(bruto: str, campo: str, regra: str) -> None:
    """O texto cabe no banco — em bytes, não só em caracteres.

    Duas coisas que o Postgres recusa e que o `asyncpg` só descobria com a linha já montada: o
    byte `\x00` e o *surrogate* solitário (`U+D800`), que o JSON aceita e o UTF-8 não
    codifica. Nos dois casos a exceção subia, virava 500 sem corpo de contrato e o texto do erro
    levava o SQL **com os parâmetros** para o log: em `/auth/cadastro`, o hash Argon2id da senha
    ia junto, provocável por um POST anônimo.

    A conferência é a própria codificação: se não vira bytes UTF-8, não entra no banco.
    """
    if "\x00" in bruto:
        raise ErroDeRegra(regra, "Esse texto tem um caractere que não dá para guardar", campo)
    try:
        bruto.encode("utf-8")
    except UnicodeEncodeError as erro:
        raise ErroDeRegra(
            regra, "Esse texto tem um caractere que não dá para guardar", campo
        ) from erro


def normalizar_nome_para_comparacao(nome: str) -> str:
    """RN-011 — a forma usada para decidir se duas pessoas são a mesma.

    `casefold` e não `lower`: "MARIA" e "maria" já casam com `lower`, mas só `casefold` trata
    corretamente casos como "ß" e "SS".
    """
    return " ".join(nome.split()).casefold()


def exigir_nome(bruto: str, campo: str = "nome", mensagem: str = "Digite seu nome") -> str:
    """RN-002 — 1 a 60 caracteres depois de tirar os espaços das pontas."""
    _guardavel(bruto, campo, "RN-002")
    nome = bruto.strip()
    if not nome:
        raise ErroDeRegra("RN-002", mensagem, campo)
    if len(nome) > TAMANHO_MAXIMO_NOME:
        raise ErroDeRegra(
            "RN-002", f"O nome pode ter no máximo {TAMANHO_MAXIMO_NOME} caracteres", campo
        )
    # A forma normalizada é o que vai para a coluna que compara duas pessoas, e ela pode crescer
    # três vezes: só o tamanho do nome não garante que ela caiba.
    if len(normalizar_nome_para_comparacao(nome)) > TAMANHO_MAXIMO_NOME_NORMALIZADO:
        raise ErroDeRegra(
            "RN-002", f"O nome pode ter no máximo {TAMANHO_MAXIMO_NOME} caracteres", campo
        )
    return nome


def normalizar_email(bruto: str, campo: str = "email") -> str:
    """RN-003 — minúsculas e sem espaços nas pontas, para gravar e para comparar no login.

    O byte nulo é recusado aqui, e não só em `exigir_email`: o login e a redefinição comparam o
    e-mail sem passar pelo formato, e era por essas portas que o `\x00` chegava ao banco.
    """
    _guardavel(bruto, campo, "RN-003")
    return bruto.strip().lower()


def exigir_email(bruto: str, campo: str = "email") -> str:
    """RN-003 — formato válido. A mensagem é a de `11b`."""
    _guardavel(bruto, campo, "RN-003")
    email = normalizar_email(bruto)
    if not _EMAIL.match(email) or len(email) > TAMANHO_MAXIMO_EMAIL:
        raise ErroDeRegra("RN-003", "Digite um e-mail válido", campo)
    return email


def exigir_senha(bruta: str, campo: str = "senha") -> str:
    """RN-004 — mínimo de 8 caracteres (`8b`, `9a`), máximo de 128 para limitar o custo do hash.

    Oito, e não seis: o limite de tentativas é por IP (RN-165), e um ataque espalhado por muitos
    IPs não esbarra nele. O limite por conta, que conteria esse ataque, abria outro — trancar a
    vítima para sempre sabendo só o e-mail. A senha maior encarece a adivinhação sem trancar
    ninguém.
    """
    if len(bruta) < TAMANHO_MINIMO_SENHA:
        raise ErroDeRegra(
            "RN-004", f"A senha precisa ter pelo menos {TAMANHO_MINIMO_SENHA} caracteres", campo
        )
    if len(bruta) > TAMANHO_MAXIMO_SENHA:
        raise ErroDeRegra(
            "RN-004", f"A senha pode ter no máximo {TAMANHO_MAXIMO_SENHA} caracteres", campo
        )
    return bruta


def exigir_descricao(bruta: str | None) -> str | None:
    """A observação de `1g` — opcional, até 120 caracteres."""
    if bruta is None:
        return None
    _guardavel(bruta, "descricao", "RN-024")
    descricao = bruta.strip()
    if not descricao:
        return None
    if len(descricao) > TAMANHO_MAXIMO_DESCRICAO:
        raise ErroDeRegra(
            "RN-024",
            f"A observação pode ter no máximo {TAMANHO_MAXIMO_DESCRICAO} caracteres",
            "descricao",
        )
    return descricao


def exigir_datas_da_divida(emprestado_em: date, vence_em: date | None, hoje: date) -> None:
    """RN-022 e RN-023."""
    if emprestado_em > hoje:
        raise ErroDeRegra("RN-022", "A data não pode estar no futuro", "emprestado_em")
    if vence_em is not None and vence_em < emprestado_em:
        raise ErroDeRegra(
            "RN-023", "A data de pagamento não pode ser antes do empréstimo", "vence_em"
        )


def exigir_emprestimo_antes_dos_pagamentos(divida: Divida, emprestado_em: date) -> None:
    """RN-031 pelo outro lado: editar (`11d`) não pode deixar pagamento antes do empréstimo."""
    primeiro = min((p.pago_em for p in divida.pagamentos if p.vale), default=None)
    if primeiro is not None and emprestado_em > primeiro:
        raise ErroDeRegra(
            "RN-031",
            f"Já há pagamento em {primeiro.strftime('%d/%m/%Y')} nesta dívida",
            "emprestado_em",
        )


def exigir_data_de_pagamento(pago_em: date, divida: Divida, hoje: date) -> None:
    """RN-031 — nem no futuro, nem antes do empréstimo."""
    if pago_em > hoje:
        raise ErroDeRegra("RN-031", "A data não pode estar no futuro", "pago_em")
    if pago_em < divida.emprestado_em:
        raise ErroDeRegra("RN-031", "O pagamento não pode ser anterior ao empréstimo", "pago_em")


def exigir_total_pago_dentro_da_divida(
    divida: Divida, novo_valor_centavos: int, mudanca: tuple[UUID, int] | None
) -> None:
    """RN-110 e RN-113 sobre o conjunto que `11d` confirma de uma vez.

    [mudanca] é o pagamento que muda de valor, se algum. A conta é feita com os números **como
    eles vão ficar**: julgar um contra o estado antigo do outro recusava as duas combinações
    legítimas da tela — subir a dívida e o pagamento juntos, e baixar os dois juntos.
    """
    dinheiro.exigir_valor_valido(novo_valor_centavos)
    pago = sum(
        (mudanca[1] if mudanca is not None and p.identificador == mudanca[0] else p.valor_centavos)
        for p in divida.pagamentos
        if p.vale
    )
    if pago > novo_valor_centavos:
        # Quem mexeu no pagamento leva a mensagem do pagamento; quem só baixou a dívida, a dela.
        if mudanca is not None:
            raise ErroDeRegra("RN-113", "Isso passa do total da dívida", "valor")
        raise ErroDeRegra(
            "RN-110",
            f"Já recebeu {dinheiro.formatar_reais(pago)} desta dívida",
            "valor",
        )


def exigir_novo_valor_do_pagamento(divida: Divida, pagamento_id: UUID, novo_centavos: int) -> int:
    """RN-113 — o pagamento editado (`11d`) não pode passar do total da dívida.

    O teto é medido **sem** o próprio pagamento: contá-lo faria "de R$ 30 para R$ 40" ser
    recusado pelos R$ 30 que a linha já tinha, e corrigir um valor para mais seria impossível.
    """
    dinheiro.exigir_valor_valido(novo_centavos)
    dos_outros = sum(
        p.valor_centavos for p in divida.pagamentos if p.vale and p.identificador != pagamento_id
    )
    if dos_outros + novo_centavos > divida.valor_centavos:
        raise ErroDeRegra(
            "RN-113",
            "Isso passa do total da dívida",
            "valor",
        )
    return novo_centavos


def exigir_novo_valor_da_divida(divida: Divida, novo_valor_centavos: int) -> int:
    """RN-110 — editar (`11d`) para menos do que já foi pago é recusado.

    Igual ao total pago é aceito: a dívida passa a quitada.
    """
    dinheiro.exigir_valor_valido(novo_valor_centavos)
    if novo_valor_centavos < divida.total_pago:
        raise ErroDeRegra(
            "RN-110",
            f"Já recebeu {dinheiro.formatar_reais(divida.total_pago)} desta dívida",
            "valor",
        )
    return novo_valor_centavos


def exigir_aparencia(bruta: str) -> str:
    """RN-149 — a aparência escolhida em `16d` é uma das três, e vive na conta.

    Recusar o desconhecido é o que impede o app de gravar um valor que ele mesmo não sabe pintar:
    um cliente de versão futura mandando `"contraste-alto"` deixaria a conta num estado que as
    versões instaladas leem como nada.
    """
    if bruta not in APARENCIAS:
        raise ErroDeRegra("RN-149", "Essa aparência não existe", "tema")
    return bruta
