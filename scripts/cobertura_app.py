#!/usr/bin/env python3
"""Confere a cobertura do app e reprova abaixo de 100%.

Lê o `lcov.info` que o `flutter test --coverage` gera. Não usa o `lcov` do sistema de propósito:
é uma dependência a mais para instalar em toda máquina e no CI, e o formato é simples o bastante
para ler aqui — o que também deixa a lista de exclusões visível no repositório, em vez de
escondida numa linha de comando.
"""

from __future__ import annotations

import fnmatch
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ARQUIVO = RAIZ / "app" / "coverage" / "lcov.info"

#: Fora da medição. Código gerado e ponto de entrada não são código que a gente escreveu, e
#: deixá-los dentro infla o número e esconde o que ficou descoberto de verdade.
EXCLUIDOS = (
    "*/pacotes/medeve_api/*",
    "*.g.dart",
    "*.freezed.dart",
    "lib/main.dart",
)

#: Arquivos que são só constantes. Não entram na conta porque não têm o que executar — e o gate
#: **prova** isso: se um deles passar a emitir linha no lcov, ganhou lógica e precisa de teste,
#: em vez de sair da medição por causa do nome do arquivo. Os valores em si são verificados em
#: `test/design/tokens_test.dart`.
SO_CONSTANTES = (
    # `cores.dart` saiu daqui quando a paleta virou `ThemeExtension` (`16e`): ela passou a ter
    # `lerp` e `copyWith`, que são código e têm teste como qualquer outro.
    "lib/design/medidas.dart",
)

MINIMO = 100.0

#: A única forma de ramo dispensada da conta, e o motivo.
#:
#: `if (!mounted) return;` é a guarda de ciclo de vida do Flutter: depois de um `await`, o widget
#: pode ter saído da árvore, e tocar em `setState` ou `context` aí estoura. O lado verdadeiro só
#: acontece se a rota for descartada no meio exato da chamada — provocá-lo exigiria encenar essa
#: corrida em cada um dos pontos de espera do app, e o que o teste verificaria seria a encenação,
#: não o comportamento. A guarda continua obrigatória: é o que impede o estouro.
#:
#: A forma é conferida por `api/tests/qualidade/test_exclusoes.py`, que reprova qualquer linha
#: dispensada que não seja exatamente esta guarda — nenhuma outra decisão entra por aqui.
RAMO_DISPENSADO = re.compile(r"^if \(!mounted\) return( [A-Za-z0-9_]+)?;$")

#: Declaração de construtor `const` — a segunda e última coisa que sai da conta, e por quê.
#:
#: Um construtor `const` não tem corpo: ele só amarra parâmetros a campos. O Dart o avalia em
#: tempo de compilação, então a linha "executa" ou não conforme quem constrói escreva `const` ou
#: não — e um widget usado sempre com `const` na produção aparece como não coberto mesmo tendo
#: teste de tudo o que ele desenha. Cobrir isso é escrever `Foo()` sem `const` no teste, o que
#: prova a existência do construtor e nada mais.
#:
#: A forma é apertada de propósito: só casa quando o nome do construtor é o **da classe em que
#: ele está**, o que separa a declaração de uma chamada como `const SizedBox(height: 8),`.
CONSTRUTOR_CONST = re.compile(r"^const ([A-Z][A-Za-z0-9_]*)(?:\.[a-z][A-Za-z0-9_]*)?\(")
_CLASSE = re.compile(r"^(?:abstract |final |sealed |base )*class ([A-Za-z0-9_]+)")


#: Quantas linhas e ramos podem sair da conta pelas duas formas dispensadas.
#:
#: O teto existe porque as duas dispensas são a única saída do gate de 100%, e uma saída sem
#: número é uma porta: dá para levar código não testado para dentro de uma delas aos poucos, sem
#: que nada acuse. Crescer é permitido — no mesmo commit que sobe este número, sob revisão.
#:
#: O teste que congela a **forma** de cada dispensa mora em `api/tests/qualidade/test_exclusoes.py`
#: e roda sempre; este teto é a metade que precisa do lcov, e por isso vive aqui, onde o CI o
#: executa.
#:
#: 230 → 232: o Início verde (`36b` a `39f`) trocou o topo, os chips e o cartão antigos por
#: componentes novos; são construtores `const` a mais, e nenhum ramo.
#:
#: 232 → 233: a abertura `29c`, um construtor `const`.
#:
#: 233 → 239: o Resumo novo (`45a`) entra com dez componentes e o antigo (`1k`) sai com quatro;
#: são construtores `const`, e nenhum ramo.
#:
#: 239 → 240: o `if (!mounted) return;` de `_mudarLembretes`, depois da permissão de notificação
#: — o diálogo do sistema pode durar o bastante para a pessoa trocar de aba.
#:
#: 240 → 241: a permissão passou a ser pedida antes de salvar, e o `if (!mounted) return;` de
#: depois do diálogo ganhou um irmão: o que guarda `reagendarLembretes` depois da rede.
#:
#: 241 → 242: o construtor `const` de `LinhaDeAcompanhamento` (`47b`), a forma dispensada.
#:
#: 242 → 243: o `if (!mounted) return;` de `_aplicarQuandoChegar` — a linha de `47a` chega depois
#: do detalhe numa recarga, e a pessoa pode ter saído da tela nesse meio-tempo.
#:
#: 243 → 244: o `if (!mounted) return;` de `_aoMudarForaDoDetalhe` na casca — o "Desfazer" do
#: toast pode chegar depois de a pessoa sair da conta.
#:
#: 244 → 246 → 244: os dois `if (!mounted) return;` de `_desfazerNaTela` saíram com ele — eram
#: justamente as guardas que descartavam o desfazer quando a pessoa saía da tela no meio.
#:
#: 244 → 243: o `if (!mounted) return;` de `_aoMudarForaDoDetalhe` saiu com ela — a casca passou a
#: ouvir o sinal `dadosMudaramProvider` em vez de receber o aviso do detalhe.
#:
#: 243 → 244: o construtor `const` de `PilulaDeAcao` (`52c`), a forma dispensada.
#:
#: 244 → 245: o `if (!mounted) return;` de `_tirarODesfazer` (`52c`): o toast de uma tela já
#: fechada chama por ele, e esse caminho não tem como ser tocado pela tela (o "Pagamento desfeito"
#: toma o lugar do toast).
#:
#: 245 → 247: os construtores `const` de `FaixaDoDesfazer` (agora pública, usada também pelo cartão)
#: e de `CartaoDaQuitacao` (`52h`).
#:
#: 247 → 249: os dois `if (!mounted) return;` do desfazer da quitação em Quitados (`52k`): a
#: releitura depois do desfazer, e o cartão que some quando a janela fecha.
#:
#: 249 → 263: a Fatia 1 do acompanhamento (`47c` a `47h`). Oito construtores `const` das folhas
#: do convite; os dois `if (!mounted) return;` da folha de convidar depois da rede; e quatro no
#: detalhe: depois do convite, do convite pendente, da resposta única e de parar de compartilhar.
#:
#: 263 → 267: a revisão da Fatia 1. O `if (!mounted) return;` da trava de `47e` (uma ação por
#: vez); o `if (!mounted) return null;` de `_nomeDaConta`, que relê o perfil; e os dois de
#: `_convidar` e `_convitePendente` depois dele.
#:
#: 267 → 277: a Fatia 2 (`49a` a `49d`). Os construtores `const` de `ConviteAberto`,
#: `FaixaDoConvite`, `FluxoDoConvite`, `TelaDoConvite` e `TelaDoConviteIndisponivel`; e os cinco
#: `if (!mounted) return;` da tela do convite, depois da prévia, do aceite e da recusa.
#:
#: 277 → 288: a Fatia 3 (`48a` a `48e`). Os construtores `const` de `FluxoDasNotificacoes`,
#: `TelaDasNotificacoes`, `FluxoDoCodigo` e `TelaDoCodigo`; os seis `if (!mounted) return;` das
#: notificações e do código, depois da rede; e o do sino no Início, depois de ler as notificações.
#:
#: 288 → 303: a Fatia 4 ("Eu devo", `50a` a `50j`). Os construtores `const` de `TrocaDasMetades`,
#: `SinoNoVerde` (virou público para o topo de "Eu devo"), `FluxoDoEuDevo`, `TelaEuDevo` e o
#: `.carregando`, `FluxoDoAcompanhado`, `TelaDoAcompanhado`, `TelaDoAcompanhamentoEncerrado` e
#: `TelaQuitadasDoEuDevo`; e os seis `if (!mounted) return;` de "Eu devo" e do detalhe, depois da
#: rede e da confirmação de parar.
#:
#: 303 → 304: a revisão da Fatia 4. O `if (!mounted) return;` da falha ao parar de acompanhar,
#: antes de reler a lista (o vínculo pode ter acabado do outro lado e virar `50h`).
#:
#: 304 → 306: a resposta do Claude Design à Fatia 4. Os construtores `const` de `BuscaNoVerde` e
#: `LinhaDaBusca`, que ficaram públicos para a lupa de "Eu devo" (`50a`).
TETO_DE_DISPENSAS = 306

#: Quantas linhas de código podem estar dentro de blocos `// coverage:ignore-start/end`.
#:
#: Essa é a **terceira** saída do gate de 100%, e era a única sem número: o `package:coverage`
#: apaga a linha ignorada antes de escrever o lcov, então nada aqui a via passar. Um bloco a mais
#: engolia código não testado sem mexer em nenhum contador. A forma já exige um parágrafo
#: `// Fora da cobertura:` acima (`api/tests/qualidade/test_exclusoes.py`); o tamanho é este teto,
#: que se sobe no mesmo commit, sob revisão.
#:
#: 245 → 205: a `LojaDoPlay` saiu do bloco. Ela é testada com um plugin falso, porque é nela
#: que se decide qual item vai para a compra — e testar só a decisão, sem a ligação, deixava
#: passar a volta de `itens.first`, que cobrava sem o mês grátis.
#:
#: 205 → 222: o `AnunciosDoAdMob` passou a ter uma faixa por tela e a tentar de novo a que não
#: veio. As linhas a mais só falam com o `BannerAd`, que não existe fora do aparelho; a decisão
#: que é do app — qual tela pede qual faixa — tem teste em `casca_test.dart`.
#:
#: 222 → 230: `LembretesDoAndroid` ganhou o `initialize` sob demanda, a checagem de notificação
#: bloqueada e o ícone. Tudo fala só com o plugin; a decisão — quem agenda, quando e o quê — tem
#: teste em `casca_test.dart` e `adaptadores_test.dart`, e as peças Android que o plugin exige,
#: em `api/tests/qualidade/test_lembretes_android.py`. A prova de ponta a ponta é no emulador.
#:
#: 230 → 235: `LembretesDoAndroid.bloqueadas`, que só repassa o `areNotificationsEnabled` do
#: plugin. O que Ajustes faz com a resposta — interruptor desligado, aviso, releitura na volta
#: ao app — tem teste em `casca_test.dart`.
#:
#: 235 → 241: `AnunciosDoAdMob.mostrarIntersticial` passou a esperar o anúncio **fechar**
#: (`52a`), com o `Completer` ligado aos dois callbacks do SDK. O que a tela faz com a espera —
#: o toast do pagamento só depois do anúncio — tem teste em `casca_test.dart`.
#:
#: 241 → 246: `SaidasDoAndroid.compartilharTexto` (`47c`), que só repassa o texto ao `share_plus`.
#: O que o detalhe manda compartilhar — o link do convite, novo ou refeito — tem teste em
#: `casca_test.dart`, pelas `SaidasAnotadas`.
#:
#: 246 → 261: `EntradaDoAndroid` (`49a`), que só repassa o canal `medeve/convite` da
#: `MainActivity`. O que o app faz com o link e o `referrer` tem teste em `convite_test.dart`,
#: `fluxo_test.dart` e `casca_test.dart`, pela `EntradaAnotada`; o canal dos dois lados, em
#: `api/tests/qualidade/test_convite_android.py`.
TETO_DE_LINHAS_IGNORADAS = 261


def _linhas_ignoradas(raiz: Path | None = None) -> list[tuple[str, int]]:
    """As linhas de código que saem da conta por comentário, por arquivo do `lib/`.

    Conta as duas formas, porque as duas somem do lcov antes de o gate ver qualquer coisa: o
    bloco `ignore-start`/`ignore-end` e a linha solta `// coverage:ignore-line`. Só o bloco
    estava sendo contado, e a linha solta seguia sendo saída livre — seis delas escondiam uma
    função inteira com decisão dentro sem mexer em nenhum contador.
    """
    base = raiz or RAIZ
    contagem: list[tuple[str, int]] = []
    for arquivo in sorted((base / "app" / "lib").rglob("*.dart")):
        dentro = False
        linhas = 0
        for linha in arquivo.read_text(encoding="utf-8").splitlines():
            texto = linha.strip()
            if texto == "// coverage:ignore-start":
                dentro = True
            elif texto == "// coverage:ignore-end":
                dentro = False
            # As duas saídas contam igual: a linha solta marcada, e a linha de código de
            # dentro de um bloco. Comentário e linha em branco dentro do bloco não contam —
            # eles não são código dispensado, são texto.
            elif "// coverage:ignore-line" in texto or (
                dentro and texto and not texto.startswith("//")
            ):
                linhas += 1
        if linhas:
            contagem.append((str(arquivo.relative_to(base)), linhas))
    return contagem


def _excluido(caminho: str) -> bool:
    return any(fnmatch.fnmatch(caminho, padrao) for padrao in EXCLUIDOS)


def _so_constantes(caminho: str) -> bool:
    return any(fnmatch.fnmatch(caminho, padrao) for padrao in SO_CONSTANTES)


def _dispensado(caminho: str, numero: int) -> bool:
    """A linha é a guarda de `mounted` — a única forma de **decisão** que sai da conta."""
    fonte = _linhas_de(caminho)
    if not 1 <= numero <= len(fonte):
        return False
    return bool(RAMO_DISPENSADO.match(fonte[numero - 1].strip()))


def _construtor_const(caminho: str, numero: int) -> bool:
    """A linha declara o construtor `const` da própria classe — não há comportamento nela."""
    fonte = _linhas_de(caminho)
    if not 1 <= numero <= len(fonte):
        return False
    casou = CONSTRUTOR_CONST.match(fonte[numero - 1].strip())
    if casou is None:
        return False

    for anterior in reversed(fonte[: numero - 1]):
        classe = _CLASSE.match(anterior.strip())
        if classe is not None:
            return classe.group(1) == casou.group(1)
    return False


_cache: dict[str, list[str]] = {}


def _linhas_de(caminho: str) -> list[str]:
    if caminho not in _cache:
        arquivo = RAIZ / "app" / caminho
        _cache[caminho] = (
            arquivo.read_text(encoding="utf-8").splitlines() if arquivo.exists() else []
        )
    return _cache[caminho]


def _fontes_esperadas() -> set[str]:
    """Todo `.dart` sob `app/lib` que não está excluído.

    O `lcov.info` só lista arquivos que **algum teste importou**. Um arquivo sem nenhum teste
    simplesmente não aparece — e a conta daria 100% ignorando o que ninguém testou. Comparar
    contra o disco fecha esse buraco.
    """
    lib = RAIZ / "app" / "lib"
    encontrados = set()
    for caminho in lib.rglob("*.dart"):
        relativo = caminho.relative_to(RAIZ / "app").as_posix()
        if not _excluido(relativo) and not _so_constantes(relativo):
            encontrados.add(relativo)
    return encontrados


def main() -> int:
    if not ARQUIVO.exists():
        print(f"não achei {ARQUIVO}. Rode: cd app && flutter test --coverage", file=sys.stderr)
        return 1

    arquivo_atual = ""
    guardar = False
    medidos: set[str] = set()
    constantes_com_codigo: set[str] = set()
    linhas_totais = 0
    linhas_cobertas = 0
    ramos_totais = 0
    ramos_cobertos = 0
    ramos_dispensados = 0
    construtores_dispensados = 0
    # Cada dispensa é anotada para ser conferida no fim contra as duas formas congeladas. Essa
    # conferência existia só num teste do pytest da API, que pulava quando `app/coverage` não
    # estava lá — e no CI ele nunca estava, porque o job da API não roda `flutter test`. A única
    # saída do gate de 100% ficava sem prova justamente no lugar que decide o merge.
    # Conjunto, não lista: a mesma linha aparece como `DA:` e como um ou mais `BRDA:`, e contar
    # a repetição faria o teto medir o formato do lcov em vez do tamanho da dispensa.
    dispensadas: set[tuple[str, int, str]] = set()
    descobertos: dict[str, list[int]] = {}
    ramos_descobertos: dict[str, list[int]] = {}

    for linha in ARQUIVO.read_text(encoding="utf-8").splitlines():
        if linha.startswith("SF:"):
            arquivo_atual = linha[3:].strip()
            guardar = not _excluido(arquivo_atual) and not _so_constantes(arquivo_atual)
            if guardar:
                medidos.add(arquivo_atual)
        elif linha.startswith("DA:") and _so_constantes(arquivo_atual):
            constantes_com_codigo.add(arquivo_atual)
        elif guardar and linha.startswith("DA:"):
            numero, execucoes = linha[3:].split(",")[:2]
            if _construtor_const(arquivo_atual, int(numero)):
                construtores_dispensados += 1
                dispensadas.add(
                    (arquivo_atual, int(numero), _linhas_de(arquivo_atual)[int(numero) - 1].strip())
                )
                continue
            linhas_totais += 1
            if int(execucoes) > 0:
                linhas_cobertas += 1
            else:
                descobertos.setdefault(arquivo_atual, []).append(int(numero))
        elif guardar and linha.startswith("BRDA:"):
            # BRDA:<linha>,<bloco>,<ramo>,<execuções | "-">. O traço quer dizer que o bloco
            # inteiro nunca rodou, e conta como ramo descoberto igual.
            campos = linha[5:].split(",")
            numero, execucoes = campos[0], campos[3]
            if _dispensado(arquivo_atual, int(numero)) or _construtor_const(
                arquivo_atual, int(numero)
            ):
                ramos_dispensados += 1
                dispensadas.add(
                    (arquivo_atual, int(numero), _linhas_de(arquivo_atual)[int(numero) - 1].strip())
                )
                continue
            ramos_totais += 1
            if execucoes != "-" and int(execucoes) > 0:
                ramos_cobertos += 1
            else:
                ramos_descobertos.setdefault(arquivo_atual, []).append(int(numero))

    ignoradas = _linhas_ignoradas()
    total_ignorado = sum(linhas for _, linhas in ignoradas)
    if total_ignorado > TETO_DE_LINHAS_IGNORADAS:
        print(
            f"\n{total_ignorado} linhas de código estão dentro de blocos "
            f"`// coverage:ignore-start`, e o teto é {TETO_DE_LINHAS_IGNORADAS}. Cada bloco "
            "precisa do parágrafo `// Fora da cobertura:` acima — e o teto sobe no mesmo commit "
            "que o justifica:",
            file=sys.stderr,
        )
        for caminho, linhas in ignoradas:
            print(f"  {caminho}: {linhas}", file=sys.stderr)
        return 1

    if len(dispensadas) > TETO_DE_DISPENSAS:
        print(
            f"\n{len(dispensadas)} linhas e ramos saíram da conta, e o teto é "
            f"{TETO_DE_DISPENSAS}. Confira a lista e, se cada uma for mesmo uma das duas formas "
            "dispensadas, suba o teto no mesmo commit:",
            file=sys.stderr,
        )
        for caminho, dispensada, texto in sorted(dispensadas):
            print(f"  {caminho}:{dispensada} — {texto}", file=sys.stderr)
        return 1

    if constantes_com_codigo:
        print(
            "\nestes arquivos deveriam ser só constantes e agora têm código executável:",
            file=sys.stderr,
        )
        for caminho in sorted(constantes_com_codigo):
            print(f"  {caminho} — tire de SO_CONSTANTES e escreva o teste", file=sys.stderr)
        return 1

    ausentes = _fontes_esperadas() - set(medidos)
    if ausentes:
        print("\narquivos sem teste nenhum — não aparecem no lcov:", file=sys.stderr)
        for caminho in sorted(ausentes):
            print(f"  {caminho}", file=sys.stderr)
        return 1

    if linhas_totais == 0:
        print("nenhuma linha medida — o filtro excluiu tudo?", file=sys.stderr)
        return 1

    percentual = linhas_cobertas * 100 / linhas_totais
    print(f"cobertura do app: {percentual:.2f}% ({linhas_cobertas}/{linhas_totais} linhas)")

    if ramos_totais:
        ramo_percentual = ramos_cobertos * 100 / ramos_totais
        dispensa = f" · {ramos_dispensados} guardas de `mounted` e construtores `const` dispensados"
        print(
            f"ramos do app: {ramo_percentual:.2f}% "
            f"({ramos_cobertos}/{ramos_totais} ramos){dispensa}"
        )
    else:
        # O `flutter test --coverage` sozinho não emite `BRDA:`. Sem `--branch-coverage` o gate
        # mediria metade do que promete, e passaria calado — daí reprovar.
        print(
            "nenhum ramo medido: rode com --branch-coverage, como o CI faz",
            file=sys.stderr,
        )
        return 1

    falhou = False
    if percentual < MINIMO:
        falhou = True
        print(f"\nabaixo do mínimo de {MINIMO:.0f}%. Linhas sem teste:", file=sys.stderr)
        _listar(descobertos)

    if ramo_percentual < MINIMO:
        falhou = True
        print(f"\nabaixo do mínimo de {MINIMO:.0f}%. Ramos sem teste:", file=sys.stderr)
        _listar(ramos_descobertos)

    return 1 if falhou else 0


def _listar(por_arquivo: dict[str, list[int]]) -> None:
    for arquivo, numeros in sorted(por_arquivo.items()):
        unicos = sorted(set(numeros))
        resumo = ", ".join(str(n) for n in unicos[:12])
        reticencias = " …" if len(unicos) > 12 else ""
        print(f"  {arquivo}: {resumo}{reticencias}", file=sys.stderr)


if __name__ == "__main__":
    raise SystemExit(main())
