"""RN-165 — a contagem de tentativas, sem HTTP nenhum.

A janela é deslizante: o que interessa é quantas tentativas cabem nos últimos N segundos, não
quantas houve desde que a API subiu.
"""

from __future__ import annotations

from app.infra.limite import Limitador, Teto

TRES_POR_MINUTO = Teto(tentativas=3, janela_em_segundos=60)


def test_as_primeiras_cabem_e_a_seguinte_nao() -> None:
    limitador = Limitador()

    assert [limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0) for _ in range(3)] == [
        True,
        True,
        True,
    ]
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0) is False


def test_a_janela_desliza() -> None:
    """Passado o tempo, as tentativas antigas saem da conta — o limite não é banimento."""
    limitador = Limitador()
    for segundo in (0.0, 1.0, 2.0):
        assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, segundo) is True

    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 30.0) is False
    # Em 61 as tentativas de 0 e de 1 já saíram da janela: sobra a de 2, e há duas vagas.
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 61.0) is True
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 61.5) is True
    # A terceira fecha de novo — a de 2 segundos ainda conta até o segundo 62.
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 61.9) is False


def test_a_tentativa_recusada_nao_prolonga_o_bloqueio() -> None:
    """Quem insiste sem parar não pode empurrar a própria janela para sempre."""
    limitador = Limitador()
    for segundo in (0.0, 0.1, 0.2):
        limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, segundo)

    for segundo in (10.0, 20.0, 30.0, 40.0, 50.0):
        assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, segundo) is False

    # 61 segundos depois da **primeira aceita** — e não da última recusada — a vaga volta.
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 61.0) is True


def test_cada_chave_conta_sozinha() -> None:
    """Um IP esgotado não fecha a porta para os outros, nem para a outra rota."""
    limitador = Limitador()
    for _ in range(3):
        limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0)

    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0) is False
    assert limitador.permitir("login|5.6.7.8", TRES_POR_MINUTO, 0.0) is True
    assert limitador.permitir("esqueci|1.2.3.4", TRES_POR_MINUTO, 0.0) is True


def test_as_chaves_mortas_saem_da_memoria() -> None:
    """Uma entrada por origem e nada que apague é vazamento lento — e alvo.

    Basta rotacionar endereços IPv6 para encher a memória do processo de propósito. Quem enche
    nunca volta, então limpar só a própria chave na visita seguinte não resolveria nada: a poda
    varre as outras.
    """
    limitador = Limitador()
    for i in range(300):
        assert limitador.permitir(f"login|2001:db8::{i:x}", TRES_POR_MINUTO, 0.0) is True
    assert limitador.quantas_chaves() == 300

    # Uma origem qualquer volta muito depois: a varredura descarta as 300 que morreram.
    for _ in range(300):
        limitador.permitir("login|198.51.100.1", TRES_POR_MINUTO, 5000.0)

    assert limitador.quantas_chaves() == 1


def test_a_poda_nao_descarta_contagem_que_ainda_vale() -> None:
    """Perder a contagem de quem está dentro da janela seria o limite deixando de existir."""
    limitador = Limitador()
    for _ in range(3):
        limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0)
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 10.0) is False

    # Tráfego de outras origens dispara a poda; a janela de 1.2.3.4 ainda está viva.
    for i in range(300):
        limitador.permitir(f"login|10.0.0.{i % 250}", TRES_POR_MINUTO, 10.0)

    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 10.0) is False


def test_perdoar_tira_so_as_tentativas_contra_o_alvo() -> None:
    """RN-165 — acertar a própria senha não apaga os chutes contra a senha de outra pessoa."""
    limitador = Limitador()
    limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0, "marina@gmail.com")
    limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0, "bob@gmail.com")
    limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0, "bob@gmail.com")
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0) is False

    limitador.perdoar("login|1.2.3.4", "bob@gmail.com")
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0) is True
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0) is True
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0) is False


def test_perdoar_chave_que_nao_existe_nao_faz_nada() -> None:
    limitador = Limitador()
    limitador.perdoar("login|1.2.3.4", "bob@gmail.com")
    assert limitador.quantas_chaves() == 0


def test_a_memoria_tem_teto_mesmo_com_as_chaves_todas_vivas() -> None:
    """A poda por tempo não basta: quem enche a memória manda tráfego, não espera.

    Dentro da janela nada é liberado, então sem teto de chaves basta manter o ritmo. Cheio, o
    balde descarta a contagem mais antiga — a de quem menos recentemente tentou.
    """
    from app.infra.limite import _CHAVES_MAXIMAS

    limitador = Limitador()
    for i in range(_CHAVES_MAXIMAS + 500):
        limitador.permitir(f"login|10.0.{i // 256}.{i % 256}", TRES_POR_MINUTO, 0.0)

    assert limitador.quantas_chaves() == _CHAVES_MAXIMAS


def test_quem_esta_martelando_agora_continua_contado() -> None:
    """Descartar por antiguidade não pode abrir vaga para quem está no meio do ataque."""
    from app.infra.limite import _CHAVES_MAXIMAS

    limitador = Limitador()
    for _ in range(3):
        limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 0.0)
    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 1.0) is False

    # Enchendo o balde com outras origens, mas o atacante segue tentando no meio.
    for i in range(_CHAVES_MAXIMAS + 500):
        limitador.permitir(f"login|10.0.{i // 256}.{i % 256}", TRES_POR_MINUTO, 1.0)
        if i % 100 == 0:
            assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 1.0) is False

    assert limitador.permitir("login|1.2.3.4", TRES_POR_MINUTO, 1.0) is False
