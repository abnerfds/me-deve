"""Dinheiro em centavos inteiros (RN-020).

`float` não aparece em lugar nenhum deste módulo. O único ponto onde há divisão é o percentual,
e ele é calculado só com inteiros, com arredondamento meio-para-cima explícito (RN-042).
"""

from __future__ import annotations

from app.dominio.erros import ErroDeRegra

#: R$ 999.999,99 — teto de uma dívida (RN-021).
VALOR_MAXIMO_CENTAVOS = 99_999_999


def formatar_reais(centavos: int) -> str:
    """Formata em pt-BR sempre com os centavos: 124000 vira "R$ 1.240,00"."""
    sinal = "-" if centavos < 0 else ""
    inteiros, resto = divmod(abs(centavos), 100)
    return f"{sinal}R$ {inteiros:,}".replace(",", ".") + f",{resto:02d}"


def formatar_reais_compacto(centavos: int) -> str:
    """Omite os centavos quando são zero: 76000 vira "R$ 760"; 799 vira "R$ 7,99".

    É a forma usada nos textos corridos do design — "R$ 760 recebido", "pagou R$ 150 (25%)".
    """
    if centavos % 100 == 0:
        sinal = "-" if centavos < 0 else ""
        return f"{sinal}R$ {abs(centavos) // 100:,}".replace(",", ".")
    return formatar_reais(centavos)


def percentual(parte_centavos: int, total_centavos: int) -> int:
    """Percentual inteiro de `parte` sobre `total`, meio-para-cima (RN-042).

    140 de 300 dá 47 (46,67% arredondado para cima), que é o número do card da Mariana em `5a`.
    """
    if total_centavos <= 0:  # RN-043: valor de dívida é sempre positivo, então isto é invariante.
        raise ErroDeRegra("RN-043", "Percentual exige um total maior que zero.")
    if parte_centavos < 0:
        # A fórmula abaixo é floor(x + 1/2), que arredonda para +infinito. Isso só coincide com
        # ROUND_HALF_UP no domínio não-negativo — e é o único domínio que existe aqui, porque
        # "quanto já foi pago" nunca é negativo. Recusar é melhor que devolver -12 onde
        # ROUND_HALF_UP daria -13.
        raise ErroDeRegra("RN-042", "Percentual exige uma parte não negativa.")
    return (2 * parte_centavos * 100 + total_centavos) // (2 * total_centavos)


def exigir_valor_valido(centavos: int, campo: str = "valor") -> int:
    """Valida um valor monetário de entrada (RN-021)."""
    if centavos <= 0:
        raise ErroDeRegra("RN-021", "Digite um valor maior que zero", campo)
    if centavos > VALOR_MAXIMO_CENTAVOS:
        raise ErroDeRegra(
            "RN-021", f"O valor máximo é {formatar_reais(VALOR_MAXIMO_CENTAVOS)}", campo
        )
    return centavos
