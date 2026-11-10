"""`49a` — as peças Android que levam o link do convite ao app.

Nenhuma quebra a compilação nem a suíte do app: os testes de widget trocam o canal por um falso
(`EntradaAnotada`), e o que falta só aparece no aparelho, como um link que abre o navegador em vez
do app, ou um convite que se perde depois de instalar pela loja.
"""

from __future__ import annotations

import re
import xml.etree.ElementTree as ET
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
ANDROID = RAIZ / "app" / "android" / "app"
A = "{http://schemas.android.com/apk/res/android}"
ATIVIDADE = (
    ANDROID / "src" / "main" / "kotlin" / "br" / "com" / "medeve" / "app" / "MainActivity.kt"
)
DART = RAIZ / "app" / "lib" / "dados" / "convite.dart"


def _atividade() -> ET.Element:
    manifest = ET.parse(ANDROID / "src" / "main" / "AndroidManifest.xml").getroot()
    (atividade,) = [a for a in manifest.iter("activity") if a.get(f"{A}name") == ".MainActivity"]
    return atividade


def test_o_link_do_convite_abre_o_app_com_verificacao_do_dominio() -> None:
    """App Link: `https`, o domínio do convite, `/convite` (fragmento e caminho) e `autoVerify`."""
    filtros = [
        f
        for f in _atividade().iter("intent-filter")
        if "android.intent.action.VIEW" in {a.get(f"{A}name") for a in f.iter("action")}
    ]
    (filtro,) = filtros
    assert filtro.get(f"{A}autoVerify") == "true"
    categorias = {c.get(f"{A}name") for c in filtro.iter("category")}
    assert {"android.intent.category.DEFAULT", "android.intent.category.BROWSABLE"} <= categorias
    (dado,) = list(filtro.iter("data"))
    assert dado.get(f"{A}scheme") == "https"
    assert dado.get(f"{A}host") == "medeve.atoslogos.com"
    assert dado.get(f"{A}pathPrefix") == "/convite"


def test_o_link_vai_pelo_canal_e_nao_pelo_deep_linking_do_flutter() -> None:
    """Com o deep linking do Flutter ligado, o link virava uma rota nomeada que o app não tem."""
    metas = {m.get(f"{A}name"): m.get(f"{A}value") for m in _atividade().iter("meta-data")}
    assert metas.get("flutter_deeplinking_enabled") == "false"


def test_o_canal_tem_os_mesmos_nomes_dos_dois_lados() -> None:
    """Um nome trocado de um lado só não quebra nada até o aparelho: o link some em silêncio."""
    kotlin = ATIVIDADE.read_text(encoding="utf-8")
    dart = DART.read_text(encoding="utf-8")
    assert 'MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "medeve/convite")' in kotlin
    assert "MethodChannel('medeve/convite')" in dart
    for metodo in ("linkInicial", "referrer"):
        assert f'"{metodo}" ->' in kotlin
        assert f"invokeMethod<String>('{metodo}')" in dart
    assert 'invokeMethod("link", it)' in kotlin
    # Reaberto pelos Recentes, o Android reentrega o link original: não é convite novo.
    assert "FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY" in kotlin
    assert "intent?.takeUnless(::reabertoDosRecentes)?.dataString" in kotlin
    assert "chamada.method == 'link'" in dart
    # O link novo chega com o app aberto: `singleTop` entrega por `onNewIntent`, sem outra tela.
    assert _atividade().get(f"{A}launchMode") == "singleTop"
    assert "override fun onNewIntent" in kotlin


def test_o_referrer_da_loja_e_lido_pela_biblioteca_do_google() -> None:
    gradle = (ANDROID / "build.gradle.kts").read_text(encoding="utf-8")
    assert re.search(
        r'implementation\("com\.android\.installreferrer:installreferrer:[\d.]+"\)', gradle
    )
