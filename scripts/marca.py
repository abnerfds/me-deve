"""Gera a marca do app a partir do orbe do Téo — ícone, splash e os assets da ficha do Play.

O desenho não tem um ícone de app: `t13`/`t22` desenham o Téo, e ele é a única forma que o
produto tem. Este script desenha o **repouso** dele — dois anéis concêntricos, núcleo e os olhos
de barra — com a mesma geometria que `orbe_do_teo.dart` pinta na tela, num quadro de 100.

Rodar depois de mexer na paleta ou na geometria:

    python3 scripts/marca.py

O resultado é versionado. Nada aqui é decidido em tempo de execução — o ícone precisa ser
idêntico entre builds, e um gerador não determinístico deixaria o diff sujo a cada rodada.
"""

from __future__ import annotations

import pathlib

from PIL import Image, ImageDraw

RAIZ = pathlib.Path(__file__).resolve().parent.parent
ANDROID = RAIZ / "app/android/app/src/main/res"
LOJA = RAIZ / "app/marca"

#: Os tokens de `1b`. O verde de ação é a cor da marca; o container é o fundo do ícone.
ACAO = (25, 122, 52)
CONTAINER = (230, 244, 234)
BRANCO = (255, 255, 255)
#: O escuro de `16e`, para o fundo do splash noturno.
FUNDO_ESCURO = (18, 20, 23)
VERDE_NOITE = (111, 203, 128)
OLHO_NOITE = (11, 38, 18)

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
) -> Image.Image:
    imagem = Image.new("RGBA", (lado, lado), (*fundo, 255) if fundo else (0, 0, 0, 0))
    # O orbe mede 88 de diâmetro no quadro de 100; a escala parte disso para a ocupação pedida.
    _orbe(
        ImageDraw.Draw(imagem),
        lado / 2,
        lado * ocupacao / 88,
        tinta=tinta,
        fundo=fundo or CONTAINER,
        olho=olho,
    )
    return imagem


def _gravar(imagem: Image.Image, destino: pathlib.Path) -> None:
    destino.parent.mkdir(parents=True, exist_ok=True)
    imagem.save(destino, "PNG", optimize=True)
    print(f"  {destino.relative_to(RAIZ)}")


def main() -> None:
    print("ícone legado")
    for densidade, lado in DENSIDADES.items():
        _gravar(
            _peca(lado, OCUPACAO_LEGADO, fundo=CONTAINER, tinta=ACAO, olho=BRANCO),
            ANDROID / f"mipmap-{densidade}/ic_launcher.png",
        )

    print("ícone adaptativo — a frente, sobre o fundo chapado de `ic_launcher_background`")
    for densidade, lado in DENSIDADES.items():
        # O adaptativo é sempre 108 unidades; o lado legado da densidade vezes 108/48.
        adaptativo = round(lado * 108 / 48)
        _gravar(
            _peca(adaptativo, OCUPACAO_ADAPTATIVO, fundo=None, tinta=ACAO, olho=BRANCO),
            ANDROID / f"mipmap-{densidade}/ic_launcher_foreground.png",
        )

    print("splash")
    for densidade, lado in DENSIDADES.items():
        tamanho = round(lado * 2)
        _gravar(
            _peca(tamanho, 0.7, fundo=None, tinta=ACAO, olho=BRANCO),
            ANDROID / f"drawable-{densidade}/marca.png",
        )
        _gravar(
            _peca(tamanho, 0.7, fundo=None, tinta=VERDE_NOITE, olho=OLHO_NOITE),
            ANDROID / f"drawable-night-{densidade}/marca.png",
        )

    print("ficha do Play")
    _gravar(
        _peca(512, OCUPACAO_LEGADO, fundo=CONTAINER, tinta=ACAO, olho=BRANCO),
        LOJA / "icone-512.png",
    )
    destaque = Image.new("RGBA", (1024, 500), (*CONTAINER, 255))
    orbe = _peca(360, 0.86, fundo=None, tinta=ACAO, olho=BRANCO)
    destaque.alpha_composite(orbe, (332, 70))
    _gravar(destaque, LOJA / "destaque-1024x500.png")

    print("fundo escuro do splash, para conferência")
    _gravar(
        _peca(512, 0.7, fundo=FUNDO_ESCURO, tinta=VERDE_NOITE, olho=OLHO_NOITE),
        LOJA / "splash-escuro.png",
    )


if __name__ == "__main__":
    main()
