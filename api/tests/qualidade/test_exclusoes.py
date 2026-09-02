"""Exclusão de cobertura é código: tem motivo escrito e passa por revisão.

Este arquivo é o "teste que reprova quem esquecer" da estratégia. Ele não mede cobertura — ele
guarda o **contrato das exclusões**, que é o que impede o gate de 100% de virar decoração:

* toda `# pragma: no cover` do backend diz por quê, na mesma linha;
* todo bloco `// coverage:ignore` do app tem, logo acima, um parágrafo `// Fora da cobertura:`;
* as **duas** formas dispensadas pelo gate do app — a guarda de ciclo de vida do Flutter e a
  linha que declara um construtor `const` — estão congeladas aqui, forma e alcance: se alguém
  afrouxar qualquer uma para esconder uma decisão de verdade, o teste reprova;
* o `omit` do backend não cresce sem passar por aqui.
"""

from __future__ import annotations

import importlib.util
import re
import tomllib
from pathlib import Path
from typing import Any

import pytest

RAIZ = Path(__file__).resolve().parents[3]
APP = RAIZ / "app" / "lib"
API = RAIZ / "api" / "app"

#: O `omit` do backend, congelado. Crescer exige mudar esta lista — e explicar no PR.
OMIT_ESPERADO = {
    "app/migrations/versions/*",
    "app/migrations/env.py",
}

#: O `exclude_also` do backend, congelado pelo mesmo motivo do `omit` — e com mais razão: ele
#: derruba **formas de linha**, sem `# pragma` que o outro teste possa ler. As quatro entradas
#: são estruturais (bloco de tipagem, sobrecarga, protocolo e método que existe para ser
#: sobrescrito): nenhuma delas esconde comportamento que rode em produção.
EXCLUDE_ALSO_ESPERADO = {
    "if TYPE_CHECKING:",
    "@(typing\\.)?overload",
    "class .*\\(Protocol\\):",
    "raise NotImplementedError",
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
    """A guarda de `mounted` é a única **decisão** dispensada do gate do app.

    A outra dispensa — a linha que declara um construtor `const` — não é decisão nenhuma e tem
    o próprio par de testes logo abaixo.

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


def _gate_do_app() -> Any:
    """Importa `scripts/cobertura_app.py` para conferir o comportamento, não só o texto."""
    caminho = RAIZ / "scripts" / "cobertura_app.py"
    especificacao = importlib.util.spec_from_file_location("cobertura_app", caminho)
    assert especificacao is not None and especificacao.loader is not None
    modulo = importlib.util.module_from_spec(especificacao)
    especificacao.loader.exec_module(modulo)
    return modulo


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
    """A dispensa vale para a declaração; a chamada continua sendo linha executada.

    O gate compara a linha **já aparada** (`strip()`), então os casos vêm aparados: alimentar a
    regex com o prefixo (`child: const SizedBox(...)`) a faria parecer mais apertada do que é.
    """
    assert bool(DECLARACAO_DE_CONSTRUTOR_CONST.match(linha)) is eh_declaracao


def test_a_dispensa_de_construtor_const_exige_o_nome_da_classe() -> None:
    """A regex sozinha casa `const SizedBox(height: 8),` — o que aperta é a busca da classe.

    `_construtor_const` sobe até o `class` mais próximo e só dispensa quando o nome bate. Sem
    isso, toda chamada de construtor `const` numa lista de widgets sairia da conta — e são
    dezenas, todas linhas que executam de verdade.
    """
    gate = _gate_do_app()

    fonte = [
        "class CardDeDevedor extends StatelessWidget {",
        "  const CardDeDevedor({required this.nome});",  # 2 — declaração
        "  Widget build(BuildContext context) => Column(children: const [",
        "    SizedBox(height: 8),",
        "  ]);",
        "}",
        "class Outra {",
        "  const SizedBox(height: 8),",  # 8 — chamada com o nome de outra classe
        "}",
    ]
    gate._cache["fake.dart"] = fonte

    assert gate._construtor_const("fake.dart", 2) is True
    assert gate._construtor_const("fake.dart", 8) is False
    assert gate._construtor_const("fake.dart", 4) is False


# O teste que ficava aqui — varrer o lcov e conferir cada dispensa contra as duas formas — era
# tautológico: a condição do `if` era a própria asserção, porque `_dispensado` **é**
# `RAMO_DISPENSADO.match` e `_construtor_const` **é** `CONSTRUTOR_CONST.match`. Nenhuma entrada o
# fazia falhar, e ainda pulava sem `app/coverage/lcov.info`, que no CI nunca existe no job que o
# executava. O que ele deveria provar está partido em dois lugares que rodam sempre: a **forma**
# de cada dispensa, congelada nos testes acima, e o **tamanho**, no `TETO_DE_DISPENSAS` de
# `scripts/cobertura_app.py` — gate do job do app, com teste em
# `test_o_gate_reprova_quando_a_dispensa_passa_do_teto`.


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
    excluidas = set(config["tool"]["coverage"]["report"]["exclude_also"])
    assert excluidas == EXCLUDE_ALSO_ESPERADO, (
        "o `exclude_also` do backend mudou; ele derruba formas de linha inteiras, sem `pragma` "
        "que apareça em revisão — explique a entrada nova no PR antes de acrescentá-la aqui"
    )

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
    # `cores.dart` saiu da lista quando a paleta virou `ThemeExtension` (`16e`): ela ganhou
    # `lerp` e `copyWith`, que são código e têm teste como qualquer outro.
    assert set(gate.SO_CONSTANTES) == {"lib/design/medidas.dart"}


def test_o_gate_reprova_quando_a_dispensa_passa_do_teto(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    """A metade da prova que precisa do lcov, e por isso mora em `cobertura_app.py`.

    A **forma** de cada dispensa é congelada acima e conferida sempre. O que faltava era o
    tamanho: as duas dispensas são a única saída do gate de 100%, e uma saída sem número é uma
    porta — dá para levar código não testado para dentro delas aos poucos. O teto reprova o
    crescimento; subi-lo é um commit que alguém revisa.
    """
    gate = _gate_do_app()

    fonte = tmp_path / "lib" / "falso.dart"
    fonte.parent.mkdir()
    fonte.write_text(
        "class Falso extends StatelessWidget {\n"
        "  const Falso({super.key});\n"
        "  Future<void> salvar() async {\n"
        "    if (!mounted) return;\n"
        "  }\n"
        "}\n",
        encoding="utf-8",
    )
    lcov = tmp_path / "lcov.info"
    lcov.write_text(f"SF:{fonte}\nDA:2,0\nBRDA:4,0,0,-\nend_of_record\n", encoding="utf-8")

    gate.ARQUIVO = lcov
    gate.RAIZ = tmp_path
    gate._cache.clear()

    # Com teto zero, as duas dispensas — o construtor `const` da linha 2 e a guarda de `mounted`
    # da linha 4 — passam do limite e o gate reprova nomeando cada uma.
    gate.TETO_DE_DISPENSAS = 0
    assert gate.main() == 1
    erro = capsys.readouterr().err
    assert "2 linhas e ramos saíram da conta" in erro
    assert "const Falso({super.key});" in erro
    assert "if (!mounted) return;" in erro


def test_o_contador_de_linhas_ignoradas_conta_as_duas_formas(tmp_path: Path) -> None:
    """O teto das linhas ignoradas era o único sem teste — e um contador quebrado é silencioso.

    Um erro de digitação no marcador faria a conta cair de 236 para zero, e nada no repositório
    veria diferença entre "nenhum bloco ignorado" e "o contador parou de contar". Aqui a fonte é
    sintética e o número é conferido nas duas formas que somem do lcov: o bloco e a linha solta.
    """
    gate = _gate_do_app()

    fonte = tmp_path / "app" / "lib" / "falso.dart"
    fonte.parent.mkdir(parents=True)
    fonte.write_text(
        "int soma(int a, int b) {\n"
        "  // Fora da cobertura: canal nativo.\n"
        "  // coverage:ignore-start\n"
        "  if (a < 0) return 0;\n"
        "  final total = a + b;\n"
        "  // um comentário aqui dentro não conta\n"
        "  return total;\n"
        "  // coverage:ignore-end\n"
        "}\n"
        "int dobro(int a) => a * 2; // coverage:ignore-line\n"
        "int triplo(int a) => a * 3;\n",
        encoding="utf-8",
    )

    assert gate._linhas_ignoradas(tmp_path) == [("app/lib/falso.dart", 4)]


def test_o_teto_de_linhas_ignoradas_reprova_quando_estourado(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    """E o teto de fato reprova: é a metade do par que guarda o **tamanho** desta dispensa."""
    gate = _gate_do_app()

    fonte = tmp_path / "app" / "lib" / "falso.dart"
    fonte.parent.mkdir(parents=True)
    fonte.write_text(
        "// coverage:ignore-start\nint a() => 1;\nint b() => 2;\n// coverage:ignore-end\n",
        encoding="utf-8",
    )
    lcov = tmp_path / "lcov.info"
    lcov.write_text(f"SF:{fonte}\nDA:2,1\nend_of_record\n", encoding="utf-8")

    gate.ARQUIVO = lcov
    gate.RAIZ = tmp_path
    gate.TETO_DE_LINHAS_IGNORADAS = 1
    gate._cache.clear()

    assert gate.main() == 1
    assert "2 linhas de código estão dentro de blocos" in capsys.readouterr().err
