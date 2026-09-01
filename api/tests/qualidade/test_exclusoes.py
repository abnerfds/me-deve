"""Exclusão de cobertura é código: tem motivo escrito e passa por revisão.

Este arquivo é o "teste que reprova quem esquecer" da estratégia. Ele não mede cobertura — ele
guarda o **contrato das exclusões**, que é o que impede o gate de 100% de virar decoração:

* toda `# pragma: no cover` do backend diz por quê, na mesma linha;
* todo bloco `// coverage:ignore` do app tem, logo acima, um parágrafo `// Fora da cobertura:`;
* a única forma de ramo dispensada pelo gate do app é a guarda de ciclo de vida do Flutter —
  se alguém tentar esconder outra decisão atrás dela, a forma não bate e o teste reprova;
* o `omit` do backend não cresce sem passar por aqui.
"""

from __future__ import annotations

import importlib.util
import re
import tomllib
from pathlib import Path

import pytest

RAIZ = Path(__file__).resolve().parents[3]
APP = RAIZ / "app" / "lib"
API = RAIZ / "api" / "app"

#: O `omit` do backend, congelado. Crescer exige mudar esta lista — e explicar no PR.
OMIT_ESPERADO = {
    "app/migrations/versions/*",
    "app/migrations/env.py",
}

#: A dispensa de ramo do gate do app, repetida aqui de propósito: se `cobertura_app.py` afrouxar
#: a forma, os dois lados divergem e este teste reprova.
GUARDA_DE_CICLO_DE_VIDA = re.compile(r"^if \(!mounted\) return( [A-Za-z0-9_]+)?;$")

#: A segunda e última dispensa do gate do app: a linha que **declara** um construtor `const`.
#:
#: Ela não tem comportamento — o construtor só amarra parâmetros a campos, e o Dart o avalia em
#: tempo de compilação. Contá-la mediria se o teste escreveu `const` na hora de montar o widget,
#: não se o que ele desenha está verificado.
DECLARACAO_DE_CONSTRUTOR_CONST = re.compile(
    r"^const ([A-Z][A-Za-z0-9_]*)(?:\.[a-z][A-Za-z0-9_]*)?\("
)


def _dart() -> list[Path]:
    return sorted(APP.rglob("*.dart"))


def _python() -> list[Path]:
    return sorted(p for p in API.rglob("*.py") if "migrations" not in p.parts)


def test_pragma_do_backend_sempre_diz_por_que() -> None:
    sem_motivo: list[str] = []
    for arquivo in _python():
        for numero, linha in enumerate(arquivo.read_text(encoding="utf-8").splitlines(), 1):
            if "pragma: no cover" not in linha:
                continue
            # O motivo vem depois de `--`, na mesma linha, e não pode ser uma palavra solta.
            _, _, motivo = linha.partition("pragma: no cover")
            if not motivo.strip().startswith("--") or len(motivo.strip()) < 20:
                sem_motivo.append(f"{arquivo.relative_to(RAIZ)}:{numero}")
    assert not sem_motivo, f"`# pragma: no cover` sem motivo escrito: {sem_motivo}"


def test_bloco_ignorado_do_app_tem_paragrafo_de_justificativa() -> None:
    sem_motivo: list[str] = []
    for arquivo in _dart():
        linhas = arquivo.read_text(encoding="utf-8").splitlines()
        for numero, linha in enumerate(linhas, 1):
            if linha.strip() != "// coverage:ignore-start":
                continue
            # Sobe pelos comentários imediatamente acima procurando a abertura padrão.
            acima = []
            i = numero - 2
            while i >= 0 and linhas[i].strip().startswith("//"):
                acima.append(linhas[i].strip())
                i -= 1
            justificativa = " ".join(reversed(acima))
            if "Fora da cobertura:" not in justificativa or len(justificativa) < 60:
                sem_motivo.append(f"{arquivo.relative_to(RAIZ)}:{numero}")
    assert not sem_motivo, f"bloco excluído sem justificativa acima: {sem_motivo}"


def test_todo_bloco_ignorado_do_app_fecha() -> None:
    desbalanceados: list[str] = []
    for arquivo in _dart():
        texto = arquivo.read_text(encoding="utf-8")
        abre = texto.count("// coverage:ignore-start")
        fecha = texto.count("// coverage:ignore-end")
        if abre != fecha:
            desbalanceados.append(f"{arquivo.relative_to(RAIZ)}: {abre} abre, {fecha} fecha")
    assert not desbalanceados, desbalanceados


def test_a_dispensa_de_ramo_so_alcanca_a_guarda_de_ciclo_de_vida() -> None:
    """Nada além de `if (!mounted) return;` sai da conta de ramos do app.

    A regra mora em `scripts/cobertura_app.py`. Se ela for afrouxada para deixar passar uma
    decisão de verdade — um `if` de negócio, um `??`, um `catch` —, a forma deixa de bater com a
    daqui e o teste reprova antes de o gate mentir.
    """
    do_gate = re.search(
        r'RAMO_DISPENSADO = re\.compile\(r"(.+)"\)',
        (RAIZ / "scripts" / "cobertura_app.py").read_text(encoding="utf-8"),
    )
    assert do_gate, "não achei a forma dispensada em scripts/cobertura_app.py"
    assert do_gate.group(1) == GUARDA_DE_CICLO_DE_VIDA.pattern, (
        "a forma dispensada pelo gate mudou; revise o motivo escrito antes de aceitar"
    )


def test_a_dispensa_de_construtor_const_tem_a_mesma_forma_no_gate() -> None:
    """A segunda dispensa também é congelada aqui: afrouxá-la reprova antes de o gate mentir."""
    do_gate = re.search(
        r'CONSTRUTOR_CONST = re\.compile\(r"(.+)"\)',
        (RAIZ / "scripts" / "cobertura_app.py").read_text(encoding="utf-8"),
    )
    assert do_gate, "não achei a forma do construtor const em scripts/cobertura_app.py"
    assert do_gate.group(1) == DECLARACAO_DE_CONSTRUTOR_CONST.pattern, (
        "a forma dispensada pelo gate mudou; revise o motivo escrito antes de aceitar"
    )


@pytest.mark.parametrize(
    ("linha", "eh_declaracao"),
    [
        ("const CardDeDevedor({required this.nome, super.key});", True),
        ("const BotaoMeDeve.primario({required this.rotulo});", True),
        # O que a forma **não** pode alcançar: chamada de construtor dentro de uma expressão,
        # que é código de verdade rodando numa árvore de widgets.
        ("child: const SizedBox(height: 8),", False),
        ("return const Text('oi');", False),
        ("const _tetoDeValor = 99999999;", False),
        ("final x = const Duration(seconds: 1);", False),
    ],
    ids=lambda v: v if isinstance(v, str) else "",
)
def test_a_forma_do_construtor_const_nao_alcanca_chamada(linha: str, eh_declaracao: bool) -> None:
    """A dispensa vale para a declaração; a chamada continua sendo linha executada."""
    assert bool(DECLARACAO_DE_CONSTRUTOR_CONST.match(linha)) is eh_declaracao


@pytest.mark.parametrize(
    ("linha", "dispensada"),
    [
        ("if (!mounted) return;", True),
        ("if (!mounted) return null;", True),
        # As formas que a dispensa **não** pode alcançar: toda decisão além da guarda continua
        # valendo ramo, e é isto que impede o gate de 100% de virar decoração.
        ("if (!mounted) return; salvar();", False),
        ("if (mounted) return;", False),
        ("if (!carregando) return;", False),
        ("if (!mounted || vazio) return;", False),
        ("if (!mounted) { salvar(); return; }", False),
        ("return;", False),
    ],
    ids=lambda v: v if isinstance(v, str) else "",
)
def test_a_forma_dispensada_nao_alcanca_outra_decisao(linha: str, dispensada: bool) -> None:
    """Sem estes casos, a única saída do gate de 100% ficaria sem prova nenhuma."""
    assert bool(GUARDA_DE_CICLO_DE_VIDA.match(linha)) is dispensada


def test_todo_sheet_do_app_abre_pelo_helper() -> None:
    """`12f` — véu `#202124` a 55% e subida de 240ms, em toda abertura.

    `showModalBottomSheet` cru dá o véu preto do Material e 250ms: parecido o bastante para
    ninguém notar num print, e diferente o bastante para o app não ser o desenho. `abrirSheet`
    é o único lugar autorizado a chamá-lo.
    """
    fora_do_helper: list[str] = []
    for arquivo in _dart():
        if arquivo.name == "sheet.dart":
            continue
        for numero, linha in enumerate(arquivo.read_text(encoding="utf-8").splitlines(), 1):
            if "showModalBottomSheet" in linha:
                fora_do_helper.append(f"{arquivo.relative_to(RAIZ)}:{numero}")
    assert not fora_do_helper, (
        f"abra pelo `abrirSheet` de design/componentes/sheet.dart: {fora_do_helper}"
    )


def test_omit_do_backend_nao_cresceu() -> None:
    config = tomllib.loads((RAIZ / "api" / "pyproject.toml").read_text(encoding="utf-8"))
    omit = set(config["tool"]["coverage"]["run"]["omit"])
    assert omit == OMIT_ESPERADO, (
        "o `omit` da cobertura mudou: cada entrada tira um arquivo inteiro da conta"
    )


def test_toda_exclusao_do_omit_aponta_para_algo_que_existe() -> None:
    """Exclusão que não exclui nada esconde que a lista não é conferida contra o disco.

    `app/__main__.py` ficou aqui depois de o arquivo sumir — e ninguém percebeu, porque o
    congelamento só comparava a lista com ela mesma.
    """
    for padrao in OMIT_ESPERADO:
        assert list((RAIZ / "api").glob(padrao)), f"{padrao} não casa com arquivo nenhum"


def test_a_exclusao_do_app_tambem_e_congelada() -> None:
    """O gate do app tem duas listas que tiram arquivo inteiro da conta.

    Nenhuma pode crescer sem passar por aqui, como já acontece com o `omit` do backend.
    """
    caminho = RAIZ / "scripts" / "cobertura_app.py"
    especificacao = importlib.util.spec_from_file_location("cobertura_app", caminho)
    assert especificacao is not None and especificacao.loader is not None
    gate = importlib.util.module_from_spec(especificacao)
    especificacao.loader.exec_module(gate)

    assert set(gate.EXCLUIDOS) == {
        "*/pacotes/medeve_api/*",
        "*.g.dart",
        "*.freezed.dart",
        "lib/main.dart",
    }
    assert set(gate.SO_CONSTANTES) == {
        "lib/design/cores.dart",
        "lib/design/medidas.dart",
    }
