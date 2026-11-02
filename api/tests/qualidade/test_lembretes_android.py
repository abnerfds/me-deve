"""RN-146 a RN-148 — as peças Android de que o lembrete local depende para aparecer.

Nenhuma delas quebra a compilação nem a suíte do app: os testes de widget trocam o plugin por um
falso, e o que falta só aparece no aparelho, às 9h, como uma notificação que não chega. Foi
assim que o lembrete passou da v1.0 para a loja sem nunca ter funcionado.
"""

from __future__ import annotations

import re
import xml.etree.ElementTree as ET
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
ANDROID = RAIZ / "app" / "android" / "app"
RES = ANDROID / "src" / "main" / "res"
NOME = "{http://schemas.android.com/apk/res/android}name"
PLUGIN = "com.dexterous.flutterlocalnotifications"


def _receivers() -> dict[str, ET.Element]:
    manifest = ET.parse(ANDROID / "src" / "main" / "AndroidManifest.xml").getroot()
    return {r.get(NOME, ""): r for r in manifest.iter("receiver")}


def test_o_receiver_que_mostra_a_notificacao_esta_declarado() -> None:
    """Sem ele, o alarme das 9h dispara e não há quem mostre a notificação."""
    assert f"{PLUGIN}.ScheduledNotificationReceiver" in _receivers()


def test_o_agendamento_volta_depois_de_reiniciar_e_de_atualizar() -> None:
    """Reiniciar o aparelho e atualizar o app pelo Play apagam todos os alarmes do app."""
    boot = _receivers().get(f"{PLUGIN}.ScheduledNotificationBootReceiver")
    assert boot is not None
    acoes = {a.get(NOME) for a in boot.iter("action")}
    assert {
        "android.intent.action.BOOT_COMPLETED",
        "android.intent.action.MY_PACKAGE_REPLACED",
    } <= acoes


def test_o_icone_da_notificacao_existe_em_toda_densidade_e_sobrevive_ao_encolhimento() -> None:
    """O plugin procura o ícone pelo nome; o release encolhe recursos que nenhum código cita.

    O nome em `lembretes.dart`, os PNGs e o `keep.xml` precisam concordar: qualquer um fora do
    lugar e a notificação sai sem ícone — ou não sai.
    """
    codigo = (RAIZ / "app" / "lib" / "dados" / "lembretes.dart").read_text(encoding="utf-8")
    nomes = set(re.findall(r"(?:icon: |AndroidInitializationSettings\()'([a-z_]+)'", codigo))
    assert nomes == {"ic_notificacao"}

    for densidade in ("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"):
        assert (RES / f"drawable-{densidade}" / "ic_notificacao.png").is_file(), densidade

    keep = ET.parse(RES / "raw" / "keep.xml").getroot()
    mantidos = keep.get("{http://schemas.android.com/tools}keep", "").split(",")
    assert "@drawable/ic_notificacao" in [m.strip() for m in mantidos]


def test_o_r8_nao_renomeia_o_plugin_que_guarda_o_agendamento() -> None:
    """O plugin grava o agendamento com Gson e o relê no boot: classe renomeada não volta."""
    regras = (ANDROID / "proguard-rules.pro").read_text(encoding="utf-8")
    assert "-keep class com.dexterous.** { *; }" in regras
