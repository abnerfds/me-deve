"""Gera a marca do app — ícone, splash e os assets da ficha do Play.

O ícone é o monograma de `30e`: "md" em Figtree 800 bem apertado, branco sobre grafite, com o
ponto verde encostado no "d" — o ponto final da dívida. Ele é desenhado com as medidas do
desenho (um quadro de 148) e a mesma fonte que o app carrega.

O splash continua sendo o Téo: `t30` diz que o ícone do splash é sempre ele. O script desenha o
**repouso** do orbe — dois anéis concêntricos, núcleo e os olhos de barra — com a mesma
geometria que `orbe_do_teo.dart` pinta na tela, num quadro de 100.

Rodar depois de mexer na paleta ou na geometria:

    python3 scripts/marca.py

O resultado é versionado. Nada aqui é decidido em tempo de execução — o ícone precisa ser
idêntico entre builds, e um gerador não determinístico deixaria o diff sujo a cada rodada.
"""

from __future__ import annotations

import pathlib

from PIL import Image, ImageDraw, ImageFont

RAIZ = pathlib.Path(__file__).resolve().parent.parent
ANDROID = RAIZ / "app/android/app/src/main/res"
LOJA = RAIZ / "app/marca"

#: Os tokens de `1b`. O verde de ação é a cor da marca; o container é o fundo do ícone.
ACAO = (25, 122, 52)
CONTAINER = (230, 244, 234)
BRANCO = (255, 255, 255)
#: O fundo claro do app (`1b`), que é o do splash de dia.
FUNDO_CLARO = (248, 249, 250)
#: O escuro de `16e`, para o fundo do splash noturno.
FUNDO_ESCURO = (18, 20, 23)
VERDE_NOITE = (111, 203, 128)
OLHO_NOITE = (11, 38, 18)

#: `30e`: o grafite do fundo, o verde do ponto e o fundo escuro da assinatura.
GRAFITE = (32, 33, 36)
PONTO = VERDE_NOITE
FUNDO_DA_ASSINATURA = (18, 20, 23)
TEXTO_DA_ASSINATURA = (232, 234, 237)
TEXTO_SECUNDARIO = (154, 160, 166)
FONTES = RAIZ / "app/assets/fontes"

#: O ícone grande de `30e`, num quadro de 148: "md" a 78 com espaçamento -5 e recuo de -6; o
#: ponto de 18, a 28 da direita e a 34 de baixo; o canto, raio 33.
QUADRO = 148.0
CORPO = 78.0
ESPACAMENTO = -5.0
RECUO = -6.0
PONTO_LADO, PONTO_DIREITA, PONTO_BAIXO = 18.0, 28.0, 34.0
CANTO = 33.0

#: No adaptativo, o quadro do desenho ocupa 62% dos 108: o "md" fica dentro do círculo de 66
#: do meio, que é o que todo launcher mostra.
QUADRO_ADAPTATIVO = 0.62

#: Geometria do orbe em `orbe_do_teo.dart`, num quadro de 100.
NUCLEO = 23.0
ANEL_INTERNO = (32.0, 4.0, 0.55)
ANEL_EXTERNO = (42.0, 4.0, 0.30)

#: Densidades do Android e o lado do ícone legado em cada uma.
DENSIDADES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}

#: Quanto do quadro o orbe ocupa em cada peça.
#:
#: No ícone adaptativo o sistema recorta 108 para mostrar 72, e ainda anima o recorte: tudo que
#: importa tem de caber nos 66 do meio. O orbe de 88 de diâmetro entra a 0,52 do lado.
OCUPACAO_ADAPTATIVO = 0.52
OCUPACAO_LEGADO = 0.78


def _mistura(
    frente: tuple[int, int, int], fundo: tuple[int, int, int], alfa: float
) -> tuple[int, int, int]:
    """Opacidade resolvida na hora de desenhar.

    Os anéis são o mesmo verde a 30% e 55%. Desenhar com canal alfa exigiria compor camadas;
    como o fundo de cada peça é chapado e conhecido, a mistura sai daqui e o PNG fica sem
    translucidez nenhuma — que é o que o ícone adaptativo pede da camada de trás.
    """
    return tuple(round(f * alfa + b * (1 - alfa)) for f, b in zip(frente, fundo, strict=True))  # type: ignore[return-value]


def _orbe(
    desenho: ImageDraw.ImageDraw,
    centro: float,
    escala: float,
    *,
    tinta: tuple[int, int, int],
    fundo: tuple[int, int, int],
    olho: tuple[int, int, int],
) -> None:
    """O Téo em repouso, do jeito que `15a` o desenha."""

    def circulo(raio: float, largura: float | None, cor: tuple[int, int, int]) -> None:
        r = raio * escala
        caixa = (centro - r, centro - r, centro + r, centro + r)
        if largura is None:
            desenho.ellipse(caixa, fill=cor)
        else:
            desenho.ellipse(caixa, outline=cor, width=max(1, round(largura * escala)))

    for raio, traco, opacidade in (ANEL_EXTERNO, ANEL_INTERNO):
        circulo(raio, traco, _mistura(tinta, fundo, opacidade))
    circulo(NUCLEO, None, tinta)

    # Os olhos de barra, com a mesma medida de `_olhosDeBarra`: 5 de largura por 14 de altura,
    # raio 2,5, a 6,5 do centro.
    for lado in (-1, 1):
        x = centro + lado * 6.5 * escala
        meia_largura = 2.5 * escala
        meia_altura = 7.0 * escala
        desenho.rounded_rectangle(
            (x - meia_largura, centro - meia_altura, x + meia_largura, centro + meia_altura),
            radius=2.5 * escala,
            fill=olho,
        )


def _peca(
    lado: int,
    ocupacao: float,
    *,
    fundo: tuple[int, int, int] | None,
    tinta: tuple[int, int, int],
    olho: tuple[int, int, int],
    atras: tuple[int, int, int] | None = None,
) -> Image.Image:
    """Uma peça quadrada com o orbe no meio.

    `fundo` é o que a peça **pinta**; `atras` é o que vai ficar atrás dela quando o PNG é
    transparente — o fundo do tema, no splash, e a cor chapada do ícone adaptativo. Os dois
    precisam ser dizíveis separadamente: os anéis são o mesmo verde a 30% e 55%, e a mistura
    tem de ser contra a cor que estará mesmo ali. Misturando sempre contra o container claro, o
    splash noturno saía com dois anéis verde-menta berrantes sobre um fundo quase preto.
    """
    imagem = Image.new("RGBA", (lado, lado), (*fundo, 255) if fundo else (0, 0, 0, 0))
    # O orbe mede 88 de diâmetro no quadro de 100; a escala parte disso para a ocupação pedida.
    _orbe(
        ImageDraw.Draw(imagem),
        lado / 2,
        lado * ocupacao / 88,
        tinta=tinta,
        fundo=atras or fundo or CONTAINER,
        olho=olho,
    )
    return imagem


def _monocromatico(lado: int, ocupacao: float) -> Image.Image:
    """A camada que o Android 13+ tinge, para o ícone acompanhar o papel de parede.

    Ela é lida pelo **canal alfa**: o sistema pinta tudo com a cor do tema e usa só a opacidade
    de cada pixel. Reaproveitar a frente colorida não serve — lá a forma está na cor, e o alfa é
    255 em tudo, inclusive nos olhos: o ícone temático virava um disco chapado sem rosto. Aqui a
    forma está no alfa: núcleo cheio, anéis a 30% e 55%, olhos recortados.
    """
    imagem = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    desenho = ImageDraw.Draw(imagem)
    centro = lado / 2
    escala = lado * ocupacao / 88

    def circulo(raio: float, largura: float | None, alfa: int) -> None:
        r = raio * escala
        caixa = (centro - r, centro - r, centro + r, centro + r)
        if largura is None:
            desenho.ellipse(caixa, fill=(0, 0, 0, alfa))
        else:
            desenho.ellipse(caixa, outline=(0, 0, 0, alfa), width=max(1, round(largura * escala)))

    for raio, traco, opacidade in (ANEL_EXTERNO, ANEL_INTERNO):
        circulo(raio, traco, round(255 * opacidade))
    circulo(NUCLEO, None, 255)

    # Os olhos são **furos** no núcleo: alfa zero, para o tema aparecer através deles.
    for lado_do_olho in (-1, 1):
        x = centro + lado_do_olho * 6.5 * escala
        meia_largura = 2.5 * escala
        meia_altura = 7.0 * escala
        desenho.rounded_rectangle(
            (x - meia_largura, centro - meia_altura, x + meia_largura, centro + meia_altura),
            radius=2.5 * escala,
            fill=(0, 0, 0, 0),
        )
    return imagem


def _texto_css(
    desenho: ImageDraw.ImageDraw,
    texto: str,
    *,
    caixa_x: float,
    caixa_largura: float,
    centro_y: float,
    corpo: float,
    espacamento: float,
    recuo: float,
    fonte: pathlib.Path,
    cor: tuple[int, int, int, int],
) -> tuple[float, float]:
    """Põe o texto onde o navegador poria, com `line-height: 1` e `letter-spacing`.

    O espaçamento entra depois de cada letra, a última inclusive, e a caixa de uma linha é
    centralizada pelo flex. A linha base fica a `ascender` do topo da área de conteúdo, que sai
    centrada na caixa de altura `corpo`. Devolve a borda direita da última letra e a linha base.
    """
    letra = ImageFont.truetype(str(fonte), round(corpo))
    ascender, descender = letra.getmetrics()
    largura = sum(letra.getlength(c) + espacamento for c in texto)
    # O flex centraliza a caixa **com** a margem: só metade do recuo sobra como deslocamento.
    x = caixa_x + (caixa_largura - (largura + recuo)) / 2 + recuo
    base = centro_y - corpo / 2 + (corpo - (ascender + descender)) / 2 + ascender
    for c in texto:
        desenho.text((x, base), c, font=letra, fill=cor, anchor="ls")
        x += letra.getlength(c) + espacamento
    return x - espacamento, base


def _monograma(
    lado: int, quadro: float, *, fundo: tuple[int, int, int] | None, canto: bool, forma: bool
) -> Image.Image:
    """O "md" com o ponto, num quadro de `quadro` px centrado na peça de `lado`.

    `forma` desenha só a silhueta, em preto opaco sobre transparente — é a camada monocromática,
    que o Android 13+ lê pelo alfa e tinge com a cor do tema.
    """
    imagem = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    desenho = ImageDraw.Draw(imagem)
    escala = quadro / QUADRO
    origem = (lado - quadro) / 2
    if fundo:
        desenho.rounded_rectangle(
            (0, 0, lado - 1, lado - 1),
            radius=CANTO * escala if canto else 0,
            fill=(*fundo, 255),
        )
    tinta = (0, 0, 0, 255) if forma else (*BRANCO, 255)
    _texto_css(
        desenho,
        "md",
        caixa_x=origem,
        caixa_largura=quadro,
        centro_y=lado / 2,
        corpo=CORPO * escala,
        espacamento=ESPACAMENTO * escala,
        recuo=RECUO * escala,
        fonte=FONTES / "Figtree-ExtraBold.ttf",
        cor=tinta,
    )
    diametro = PONTO_LADO * escala
    x = origem + quadro - PONTO_DIREITA * escala - diametro
    y = origem + quadro - PONTO_BAIXO * escala - diametro
    desenho.ellipse(
        (x, y, x + diametro, y + diametro), fill=(0, 0, 0, 255) if forma else (*PONTO, 255)
    )
    return imagem


def _destaque() -> Image.Image:
    """A assinatura escura de `30e` — "Me Deve" e o ponto — com a frase de `1b` embaixo."""
    imagem = Image.new("RGBA", (1024, 500), (*FUNDO_DA_ASSINATURA, 255))
    desenho = ImageDraw.Draw(imagem)
    corpo, ponto, folga = 112.0, 37.0, 13.0
    nome = ImageFont.truetype(str(FONTES / "Figtree-ExtraBold.ttf"), round(corpo))
    largura_nome = sum(nome.getlength(c) - 3 for c in "Me Deve")
    centro_nome = 1024 / 2 - (ponto + folga) / 2
    fim, _ = _texto_css(
        desenho,
        "Me Deve",
        caixa_x=centro_nome - largura_nome / 2,
        caixa_largura=largura_nome,
        centro_y=218.6,
        corpo=corpo,
        espacamento=-3,
        recuo=0,
        fonte=FONTES / "Figtree-ExtraBold.ttf",
        cor=(*TEXTO_DA_ASSINATURA, 255),
    )
    # Como no flex do desenho: o ponto vem depois da caixa do nome (que já inclui o espaçamento
    # negativo da última letra) e do vão, centrado na linha com `margin-top` de 52.
    x = fim - 3 + folga
    y = 218.6 - corpo / 2 + (corpo - (ponto + 52)) / 2 + 52
    desenho.ellipse((x, y, x + ponto, y + ponto), fill=(*PONTO, 255))
    _texto_css(
        desenho,
        "Lembre quem te deve, sem constrangimento.",
        caixa_x=0,
        caixa_largura=1024,
        centro_y=317,
        corpo=34,
        espacamento=-0.3,
        recuo=0,
        fonte=FONTES / "Figtree-Medium.ttf",
        cor=(*TEXTO_SECUNDARIO, 255),
    )
    return imagem


def _gravar(imagem: Image.Image, destino: pathlib.Path) -> None:
    destino.parent.mkdir(parents=True, exist_ok=True)
    imagem.save(destino, "PNG", optimize=True)
    print(f"  {destino.relative_to(RAIZ)}")


def main() -> None:
    print("ícone legado — o quadro de `30e` com o canto do desenho")
    for densidade, lado in DENSIDADES.items():
        _gravar(
            _monograma(lado, lado, fundo=GRAFITE, canto=True, forma=False),
            ANDROID / f"mipmap-{densidade}/ic_launcher.png",
        )

    print("ícone adaptativo — a frente, sobre o fundo chapado de `fundo_do_icone` (o grafite)")
    for densidade, lado in DENSIDADES.items():
        # O adaptativo é sempre 108 unidades; o lado legado da densidade vezes 108/48.
        adaptativo = round(lado * 108 / 48)
        quadro = adaptativo * QUADRO_ADAPTATIVO
        _gravar(
            _monograma(adaptativo, quadro, fundo=None, canto=False, forma=False),
            ANDROID / f"mipmap-{densidade}/ic_launcher_foreground.png",
        )
        _gravar(
            _monograma(adaptativo, quadro, fundo=None, canto=False, forma=True),
            ANDROID / f"mipmap-{densidade}/ic_launcher_monochrome.png",
        )

    print("splash — o Téo, cada peça misturada contra o fundo que vai estar mesmo atrás dela")
    for densidade, lado in DENSIDADES.items():
        tamanho = round(lado * 2)
        _gravar(
            _peca(tamanho, 0.7, fundo=None, atras=FUNDO_CLARO, tinta=ACAO, olho=BRANCO),
            ANDROID / f"drawable-{densidade}/marca.png",
        )
        _gravar(
            _peca(tamanho, 0.7, fundo=None, atras=FUNDO_ESCURO, tinta=VERDE_NOITE, olho=OLHO_NOITE),
            ANDROID / f"drawable-night-{densidade}/marca.png",
        )

    print("ficha do Play")
    # Sem canto: o Play aplica a própria máscara, e um canto desenhado viraria borda dupla.
    _gravar(
        _monograma(512, 512, fundo=GRAFITE, canto=False, forma=False),
        LOJA / "icone-512.png",
    )
    _gravar(_destaque().convert("RGB"), LOJA / "destaque-1024x500.png")

    print("fundo escuro do splash, para conferência")
    _gravar(
        _peca(512, 0.7, fundo=FUNDO_ESCURO, tinta=VERDE_NOITE, olho=OLHO_NOITE),
        LOJA / "splash-escuro.png",
    )


if __name__ == "__main__":
    main()
