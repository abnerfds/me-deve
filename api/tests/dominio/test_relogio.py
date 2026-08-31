"""Relógio injetado e fuso de referência — RN-060, RN-061, RN-063."""

from __future__ import annotations

from datetime import UTC, date, datetime

import pytest

from app.dominio.relogio import FUSO, RelogioDoSistema, RelogioFixo


def test_relogio_fixo_para_no_instante_dado() -> None:
    """RN-061 — o domínio recebe o tempo, não o lê."""
    relogio = RelogioFixo(datetime(2026, 8, 27, 10, 30, tzinfo=FUSO))
    assert relogio.hoje() == date(2026, 8, 27)
    assert relogio.agora().tzinfo is FUSO


def test_hoje_e_o_dia_civil_de_sao_paulo_nao_o_de_utc() -> None:
    """RN-060 — 28/08 às 02:00 em UTC ainda é 27/08 aqui; o dia do app é o daqui."""
    relogio = RelogioFixo(datetime(2026, 8, 28, 2, 0, tzinfo=UTC))
    assert relogio.hoje() == date(2026, 8, 27)


def test_a_virada_do_dia_acontece_na_meia_noite_de_sao_paulo() -> None:
    """RN-063 — 23:59:59 ainda é o dia anterior; 00:00:00 já é o seguinte."""
    fim = RelogioFixo(datetime(2026, 8, 15, 23, 59, 59, tzinfo=FUSO))
    inicio = RelogioFixo(datetime(2026, 8, 16, 0, 0, 0, tzinfo=FUSO))
    assert fim.hoje() == date(2026, 8, 15)
    assert inicio.hoje() == date(2026, 8, 16)


def test_relogio_do_sistema_marca_o_fuso_do_produto() -> None:
    """RN-060 — o relógio real nunca devolve datetime ingênuo, e é sempre São Paulo."""
    assert RelogioDoSistema().agora().tzinfo is FUSO


def test_hoje_do_sistema_e_a_data_do_instante_que_ele_leu(monkeypatch: pytest.MonkeyPatch) -> None:
    """RN-063 — "hoje" sai de `agora()`, não de uma segunda leitura do relógio da máquina.

    Com o instante congelado nos 30 minutos depois da meia-noite de São Paulo — 3h30 em UTC —,
    um `hoje()` que fosse buscar a data em UTC devolveria o dia seguinte.
    """
    congelado = datetime(2026, 8, 27, 0, 30, tzinfo=FUSO)
    monkeypatch.setattr(RelogioDoSistema, "agora", lambda _: congelado)
    assert RelogioDoSistema().hoje() == date(2026, 8, 27)


def test_relogio_fixo_recusa_datetime_sem_fuso() -> None:
    """RN-060 — datetime ingênuo faria `hoje()` mudar conforme o TZ da máquina do CI."""
    with pytest.raises(ValueError, match="timezone"):
        RelogioFixo(datetime(2026, 8, 27, 0, 30))  # noqa: DTZ001 -- é o ponto do teste
