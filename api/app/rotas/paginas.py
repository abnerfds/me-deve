"""As páginas públicas que o app abre no navegador.

O Play exige três coisas fora do aplicativo: os termos, a política de privacidade e um caminho
para excluir a conta sem instalar nada. O suporte é RN-162: "Falar com o suporte" na segunda
falha seguida precisa levar a algum lugar. Os quatro endereços já estavam escritos em
`app/lib/dados/links.dart` e não existiam — o link levava a lugar nenhum.

Elas moram na própria API pelo mesmo motivo da página de `11e`: é uma tela estática cada, e um
site separado seria outro deploy, outro domínio e outro jeito de sair do ar.
"""

from __future__ import annotations

from fastapi import APIRouter
from fastapi.responses import HTMLResponse, Response

from app.configuracoes import CONTATO
from app.dependencias import Config

rotas = APIRouter()

_ESTILO = """
  :root { color-scheme: light; }
  body {
    margin: 0; background: #F8F9FA; color: #202124; padding: 24px;
    font-family: Figtree, -apple-system, "Segoe UI", Roboto, sans-serif;
  }
  main { background: #fff; border-radius: 28px; padding: 28px 24px; max-width: 680px;
         margin: 0 auto; }
  h1 { font-size: 24px; font-weight: 800; margin: 0 0 4px; }
  .sub { font-size: 13px; color: #6B7570; margin: 0 0 24px; }
  h2 { font-size: 17px; font-weight: 800; margin: 24px 0 8px; }
  p, li { font-size: 15px; color: #5F6368; line-height: 1.6; }
  ul { margin: 0 0 0 20px; padding: 0; }
  a { color: #197A34; font-weight: 700; }
  .rodape { margin-top: 28px; font-size: 13px; color: #6B7570; }
  label { display: block; font-size: 13px; font-weight: 600; color: #5F6368; margin: 16px 0 6px; }
  input {
    width: 100%; box-sizing: border-box; border: 1.5px solid #82898A; border-radius: 16px;
    padding: 15px 16px; font-size: 17px; font-family: inherit; color: #202124; background: #fff;
  }
  input:focus { outline: none; border: 2px solid #197A34; padding: 14.5px 15.5px; }
  button {
    width: 100%; height: 56px; margin-top: 20px; border: 0; border-radius: 999px;
    background: #B3261E; color: #fff; font-size: 17px; font-weight: 700; font-family: inherit;
    cursor: pointer;
  }
  button:disabled { background: #E8EAED; color: #6B7570; cursor: default; }
  #aviso { font-size: 13px; font-weight: 700; margin-top: 12px; min-height: 18px; }
  /* O aviso de quando o script não chega só aparece depois de 4 s: quem o apaga é o script, ao
     carregar, e numa visita normal ele não pode piscar na tela. */
  .atrasado { animation: atrasado 4s step-end; }
  @keyframes atrasado { from { visibility: hidden; } }
  .erro { color: #C5221F; }
  .certo { color: #197A34; }
"""


def _pagina(titulo: str, corpo: str, *, script: str = "") -> str:
    """A moldura das quatro: mesmo tipo, mesmas cores e o mesmo cartão branco do app.

    `script` é o **caminho** do arquivo, nunca o código: a CSP da API recusa script inline.
    """
    carregar = f'<script src="{script}" defer></script>' if script else ""
    return f"""<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{titulo} · Me Deve</title>
<style>{_ESTILO}</style>
</head>
<body>
<main>
{corpo}
<p class="rodape">Me Deve · <a href="mailto:{CONTATO}">{CONTATO}</a></p>
</main>
{carregar}
</body>
</html>
"""


_TERMOS = _pagina(
    "Termos de Uso",
    """
<h1>Termos de Uso</h1>
<p class="sub">Última atualização: 31 de agosto de 2026.</p>

<h2>O que o Me Deve é</h2>
<p>O Me Deve é um aplicativo para você anotar quanto as pessoas te devem e o que já pagaram. As
anotações são suas: o app não empresta dinheiro, não cobra ninguém por você e não repassa nada a
serviço de cobrança ou de proteção ao crédito.</p>

<h2>Sua conta</h2>
<p>Você precisa de uma conta com e-mail e senha para que suas anotações fiquem salvas na nuvem e
apareçam em qualquer aparelho. Guarde a senha: é ela que abre suas dívidas. Você pode encerrar a
conta quando quiser, pelo próprio aplicativo (Ajustes → Excluir conta) ou por
<a href="/excluir-conta">esta página</a>.</p>

<h2>O que você anota é responsabilidade sua</h2>
<p>Os nomes, valores e observações são digitados por você. Anote apenas o que você tem o direito
de anotar, e trate o dado de outra pessoa com o cuidado que gostaria que tivessem com o seu.</p>

<h2>Me Deve Pro</h2>
<p>A assinatura é mensal, cobrada pelo Google Play, com o primeiro mês grátis para quem ainda não
usou o período de teste. Ela dá acesso ao
Téo (o assistente de voz), tira os anúncios e libera a exportação em PDF e CSV. Cancelar acontece
no Google Play, e o Pro continua até o fim do período já pago.</p>

<h2>O Téo</h2>
<p>O Téo entende o que você diz e propõe a ação; quem confirma é você, tocando no card. Ele pode
errar a interpretação — por isso nada que crie ou apague dívida acontece sem a sua confirmação.</p>

<h2>Interrupções</h2>
<p>O serviço pode ficar indisponível para manutenção ou por falha. Suas anotações continuam
salvas; o que muda é o acesso enquanto durar a interrupção.</p>
""",
)


_PRIVACIDADE = _pagina(
    "Política de Privacidade",
    f"""
<h1>Política de Privacidade</h1>
<p class="sub">Última atualização: 28 de outubro de 2026.</p>

<h2>O que guardamos</h2>
<ul>
  <li><b>Sua conta</b> — nome, e-mail e a senha, que fica guardada apenas como um resumo
      criptográfico (Argon2id). Ninguém, nem nós, consegue ler a sua senha.</li>
  <li><b>Suas anotações</b> — os nomes que você digitou, os valores, as datas e as observações
      das dívidas e dos pagamentos.</li>
  <li><b>Sua conversa com o Téo</b> — o que você dita ou digita e o que ele respondeu, para a
      conversa continuar de onde parou.</li>
  <li><b>Sua assinatura</b> — se o Pro está ativo e até quando, confirmado com o Google Play.</li>
</ul>

<h2>O que fica só no seu aparelho</h2>
<ul>
  <li><b>Lembretes</b> — os avisos de cobrança são agendados no próprio aparelho.</li>
</ul>

<h2>Registros técnicos</h2>
<p>O servidor registra cada acesso — endereço IP, horário e o tipo de aparelho — para segurança
e para achar defeitos. Esses registros não levam o conteúdo das suas anotações e são apagados em
rodízio, conforme novos entram.</p>

<h2>O que não guardamos</h2>
<p>Não pedimos documento, telefone, endereço nem dado bancário. Não lemos sua agenda: quando você
escolhe um contato, o nome vem do seletor do próprio Android e só o nome entra no app.</p>

<h2>Com quem os dados são compartilhados</h2>
<ul>
  <li><b>Google Play</b> — para confirmar a assinatura.</li>
  <li><b>Google (reconhecimento de voz do Android)</b> — enquanto a escuta do Téo está aberta na
      tela, o áudio do que você fala vai para o serviço de voz do Android, que devolve o texto.
      O Me Deve recebe só o texto: o áudio não passa pelos nossos servidores e não é guardado
      por nós.</li>
  <!--modelo-do-teo-->
  <li><b>Google (AdMob)</b> — mostra os anúncios para quem não assina o Pro. Recebe o
      identificador de publicidade do aparelho, o endereço IP (e a região aproximada que ele
      indica) e dados técnicos (modelo, idioma, versão do Android), usados para escolher e medir
      os anúncios. Você pode zerar ou desligar esse
      identificador nas configurações do Android, em Privacidade &rsaquo; Anúncios. Quem assina
      o Pro não carrega anúncio nenhum.</li>
  <li><b>Resend</b> — envia o e-mail de "esqueci minha senha".</li>
</ul>
<p>Não vendemos dado nenhum, e a rede de anúncios não tem acesso às suas anotações: nomes,
valores e conversas nunca vão para o AdMob.</p>

<h2>Por quanto tempo</h2>
<p>Enquanto a sua conta existir. Ao excluir a conta, tudo é apagado do banco na hora — dívidas,
pagamentos, conversas com o Téo e o registro da assinatura. As cópias de segurança diárias do
banco, cifradas, guardam esses dados por até 30 dias, e depois são apagadas; nenhuma é usada
para outra coisa além de recuperar o serviço.</p>

<h2>Seus direitos</h2>
<p>Você pode ver tudo o que anotou dentro do app, exportar o histórico em PDF ou CSV (Pro), e
apagar a conta inteira a qualquer momento — pelo app ou por <a href="/excluir-conta">esta
página</a>. Para qualquer outro pedido, escreva para <a href="mailto:{CONTATO}">{CONTATO}</a>.</p>

<h2>Segurança</h2>
<p>O tráfego é criptografado, a senha é guardada só como resumo, e cada conta enxerga apenas os
próprios dados.</p>
""",
)


#: A página da Play Store. É também o site que a ficha da loja declara, e por isso a raiz precisa
#: existir: é nela que o AdMob e os anunciantes vão procurar o `app-ads.txt`.
LOJA = "https://play.google.com/store/apps/details?id=br.com.medeve.app"

_INICIO = _pagina(
    "Anote quem te deve",
    f"""
<h1>Me Deve</h1>
<p class="sub">Lembre quem te deve, sem constrangimento.</p>

<p>Anote empréstimos para amigos e família, acompanhe os pagamentos e cobre pelo WhatsApp com
uma mensagem pronta. E, se preferir, é só falar: o Téo anota para você.</p>

<p><a href="{LOJA}">Baixar no Google Play</a></p>

<h2>Mais</h2>
<ul>
  <li><a href="/suporte">Suporte</a></li>
  <li><a href="/termos">Termos de Uso</a></li>
  <li><a href="/privacidade">Política de Privacidade</a></li>
  <li><a href="/excluir-conta">Excluir a sua conta</a></li>
</ul>
""",
)

#: Quem pode vender os anúncios do app: só a conta do AdMob do dono, direto (IAB app-ads.txt).
#: O AdMob lê este arquivo na raiz do site que a ficha da Play Store declara; sem ele a entrega
#: continua, mas parte dos anunciantes não compra. `f08c47fec0942fa0` é o identificador fixo do
#: Google; o `pub-` é o mesmo do `APPLICATION_ID` do `AndroidManifest.xml`.
APP_ADS = "google.com, pub-3678564207241079, DIRECT, f08c47fec0942fa0\n"


_SUPORTE = _pagina(
    "Suporte",
    f"""
<h1>Suporte</h1>
<p class="sub">Alguma coisa não funcionou como devia?</p>

<p>Escreva para <a href="mailto:{CONTATO}">{CONTATO}</a>. Para a resposta ser rápida, conte:</p>
<ul>
  <li>o que você estava fazendo quando deu errado;</li>
  <li>o que apareceu na tela (uma captura ajuda muito);</li>
  <li>a versão do app — está no rodapé da tela de Ajustes.</li>
</ul>

<h2>Coisas que costumam resolver na hora</h2>
<ul>
  <li><b>"Sem internet"</b> mesmo com internet: feche e abra o app; a sessão é renovada
      sozinha.</li>
  <li><b>Esqueci a senha</b>: na tela de entrar, toque em "Esqueci minha senha" — o link chega
      por e-mail e vale por uma hora.</li>
  <li><b>Paguei o Pro e o app não reconheceu</b>: feche e abra o app — a compra é conferida
      com o Google Play sozinha. Pagamento por boleto ou Pix só vale depois que o Google
      aprova.</li>
</ul>
""",
)


_EXCLUIR = _pagina(
    "Excluir conta",
    """
<h1>Excluir a sua conta</h1>
<p class="sub">Isso apaga tudo, para sempre.</p>

<ul>
  <li>Todas as dívidas e pagamentos anotados</li>
  <li>Seu histórico com o Téo</li>
  <li>A assinatura Pro é cancelada no Google Play</li>
</ul>
<p>Nada fica guardado na conta. As cópias de segurança diárias do banco, cifradas, ainda guardam
esses dados por até 30 dias, só para recuperar o serviço, e depois são apagadas.</p>
<p>Entre com o e-mail e a senha da conta para confirmar. Não há como desfazer.</p>

<form id="formulario" method="post">
  <label for="email">Seu e-mail</label>
  <input id="email" type="email" autocomplete="email" required>
  <label for="senha">Sua senha</label>
  <input id="senha" type="password" autocomplete="current-password" required>
  <button id="botao" type="submit" disabled>Excluir minha conta</button>
</form>
<p id="aviso" class="atrasado" role="status">Se o botão continuar cinza, recarregue a página ou
use o aplicativo.</p>
<noscript>
  <p class="erro">Esta página precisa de JavaScript. Você também pode excluir a conta pelo
  aplicativo, em Ajustes &rsaquo; Excluir conta.</p>
</noscript>
""",
    script="/excluir-conta.js",
)


#: O script de `/excluir-conta`, servido como arquivo próprio — mesma razão de `/nova-senha.js`.
_SCRIPT_EXCLUIR = """
  const formulario = document.getElementById('formulario');
  const botao = document.getElementById('botao');
  const aviso = document.getElementById('aviso');
  // O botão nasce desligado no HTML: antes deste arquivo chegar, o Enter não envia nada. E o
  // aviso nasce dizendo o que fazer se este arquivo não chegar — senão a tela ficava muda.
  botao.disabled = false;
  aviso.textContent = '';
  aviso.className = '';

  // Entrar para excluir abre uma sessão de 60 dias. Se a exclusão não acontecer, ela não pode
  // ficar de pé: o dono não a vê em tela nenhuma e não teria como revogá-la.
  async function encerrarSessao(token) {
    try {
      await fetch('/auth/sair', {
        method: 'POST',
        headers: { authorization: 'Bearer ' + token },
      });
    } catch (erro) {
      // Sem conexão, não há o que fazer daqui — e a sessão expira sozinha.
    }
  }

  formulario.addEventListener('submit', async (evento) => {
    evento.preventDefault();
    botao.disabled = true;
    aviso.className = '';
    aviso.textContent = 'Excluindo…';

    // Declarado **fora** do `try`: `const` é escopado ao bloco, e a versão anterior desta página
    // lia `sessao` no `catch`, onde ela não existe. A linha estourava `ReferenceError` antes de
    // encerrar a sessão — e antes de reabilitar o botão, deixando a página travada até
    // recarregar.
    let sessao = null;

    const email = document.getElementById('email').value;
    const senha = document.getElementById('senha').value;
    try {
      // A senha é conferida duas vezes: no login, que dá o token, e na própria exclusão
      // (RN-092). É a mesma exigência da tela `9c` dentro do app.
      const entrada = await fetch('/auth/login', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ email, senha }),
      });
      if (!entrada.ok) {
        const corpo = await entrada.json().catch(() => ({}));
        aviso.className = 'erro';
        aviso.textContent = corpo.mensagem || 'Não foi possível entrar.';
        botao.disabled = false;
        return;
      }

      sessao = await entrada.json();
      const resposta = await fetch('/auth/conta/excluir', {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          authorization: 'Bearer ' + sessao.sessao.token_de_acesso,
        },
        body: JSON.stringify({ senha }),
      });
      if (resposta.status === 204) {
        formulario.remove();
        aviso.className = 'certo';
        aviso.textContent = 'Conta excluída. Não guardamos mais nada sobre você.';
        return;
      }

      const corpo = await resposta.json().catch(() => ({}));
      aviso.className = 'erro';
      aviso.textContent = corpo.mensagem || 'Não foi possível excluir. Tente pelo aplicativo.';
      await encerrarSessao(sessao.sessao.token_de_acesso);
      botao.disabled = false;
    } catch (erro) {
      aviso.className = 'erro';
      aviso.textContent = 'Sem conexão. Tente de novo.';
      // A sessão que esta página criou para conferir a senha morre aqui também: caindo a rede
      // depois do login, ela ficava de pé por 60 dias — um token vivo num navegador que pode
      // não ser o da pessoa. A rede pode ter caído **antes** do login, e aí não há o que
      // encerrar.
      if (sessao) await encerrarSessao(sessao.sessao.token_de_acesso);
      botao.disabled = false;
    }
  });
"""


@rotas.get("/", response_class=HTMLResponse, include_in_schema=False)
async def inicio() -> HTMLResponse:
    """A raiz do site: o que é o app, onde baixar e as outras páginas."""
    return HTMLResponse(_INICIO)


@rotas.head("/app-ads.txt", include_in_schema=False)
@rotas.get("/app-ads.txt", include_in_schema=False)
async def app_ads() -> Response:
    """O `app-ads.txt` do AdMob. Texto puro: o robô recusa HTML.

    Também responde a HEAD: robô costuma perguntar antes de baixar, e o 405 que a rota só de GET
    devolvia deixava o AdMob sem verificar o app ("We couldn't verify").
    """
    return Response(APP_ADS, media_type="text/plain")


@rotas.get("/termos", response_class=HTMLResponse, include_in_schema=False)
async def termos() -> HTMLResponse:
    """Linkada no rodapé de `8b` e de `1l` — exigência do Play."""
    return HTMLResponse(_TERMOS)


#: Quem recebe o texto do Téo é quem `TEO_PROVEDOR` escolhe — e a política nomeia esse, e só
#: esse. Fixa, ela continuaria dizendo "Google" depois de o Téo passar a falar com outro.
_MODELO_DO_TEO = {
    "gemini": ("Google (Gemini)", "O Google", "da API do Gemini"),
    "openai": ("OpenAI", "A OpenAI", "da API da OpenAI"),
    "claude": ("Anthropic (Claude)", "A Anthropic", "comerciais da API da Anthropic"),
}


def _modelo_do_teo(provedor: str) -> str:
    nome, quem, termos = _MODELO_DO_TEO.get(provedor, _MODELO_DO_TEO["gemini"])
    return f"""<li><b>{nome}</b> — recebe o texto do que você diz ao Téo, as últimas mensagens da
      conversa e os dados das suas anotações que ele precisa para responder (nomes, valores,
      datas, atrasos). {quem} pode guardar esse conteúdo por um período limitado, conforme os
      termos {termos}. Quem não usa o Téo não envia nada.</li>"""


@rotas.get("/privacidade", response_class=HTMLResponse, include_in_schema=False)
async def privacidade(cfg: Config) -> HTMLResponse:
    """Idem. O Play recusa a publicação sem uma política acessível fora do app."""
    return HTMLResponse(
        _PRIVACIDADE.replace("<!--modelo-do-teo-->", _modelo_do_teo(cfg.teo_provedor))
    )


@rotas.get("/suporte", response_class=HTMLResponse, include_in_schema=False)
async def suporte() -> HTMLResponse:
    """RN-162 — "Falar com o suporte" precisa levar a algum lugar."""
    return HTMLResponse(_SUPORTE)


@rotas.get("/excluir-conta", response_class=HTMLResponse, include_in_schema=False)
async def excluir_conta() -> HTMLResponse:
    """RN-092 e `12f` — o Play exige excluir a conta sem instalar o aplicativo.

    A página não tem rota própria no servidor: ela usa `/auth/login` e `/auth/conta/excluir`, as
    mesmas que o app usa, com a senha conferida dos dois lados.
    """
    return HTMLResponse(_EXCLUIR)


@rotas.get("/excluir-conta.js", include_in_schema=False)
async def script_de_excluir_conta() -> Response:
    """O script de `/excluir-conta`. Com `text/javascript`: a API manda `nosniff`."""
    return Response(_SCRIPT_EXCLUIR, media_type="text/javascript")
