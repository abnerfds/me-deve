"""As páginas públicas que o app abre no navegador.

O Play exige três coisas fora do aplicativo: os termos, a política de privacidade e um caminho
para excluir a conta sem instalar nada. O suporte é RN-162: "Falar com o suporte" na segunda
falha seguida precisa levar a algum lugar. Os quatro endereços já estavam escritos em
`app/lib/dados/links.dart` e não existiam — o link levava a lugar nenhum.

Elas moram na própria API pelo mesmo motivo da página de `11e`: é uma tela estática cada, e um
site separado seria outro deploy, outro domínio e outro jeito de sair do ar.
"""

from __future__ import annotations

import re
from pathlib import Path
from typing import Annotated

from fastapi import APIRouter, Header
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
<p class="sub">Última atualização: 11 de novembro de 2026.</p>

<h2>O que guardamos</h2>
<ul>
  <li><b>Sua conta</b> — nome, e-mail e a senha, que fica guardada apenas como um resumo
      criptográfico (Argon2id). Ninguém, nem nós, consegue ler a sua senha.</li>
  <li><b>Suas anotações</b> — os nomes que você digitou, os valores, as datas e as observações
      das dívidas e dos pagamentos.</li>
  <li><b>Sua conversa com o Téo</b> — o que você dita ou digita e o que ele respondeu, para a
      conversa continuar de onde parou.</li>
  <li><b>Sua assinatura</b> — se o Pro está ativo e até quando, confirmado com o Google Play.</li>
  <li><b>Convites para acompanhar</b> — quando você convida alguém por e-mail, o endereço que
      você digitou fica guardado enquanto o convite estiver aberto, para que só a conta daquele
      e-mail possa aceitar. Do link do convite guardamos só um resumo criptográfico, nunca o
      link em si.</li>
  <li><b>A confirmação do seu e-mail</b> — se você pedir para ver convites, a data em que provou
      que o e-mail é seu. O código de 6 números é guardado só como resumo e vale 15 minutos.</li>
</ul>

<h2>O que fica só no seu aparelho</h2>
<ul>
  <li><b>Lembretes</b> — os avisos de cobrança são agendados no próprio aparelho.</li>
  <li><b>O cookie da versão web</b> — no navegador, um único cookie mantém você conectado por
      até 60 dias. Ele só vai para as rotas que renovam e encerram a sessão, o código da
      página não consegue lê-lo, e sair da conta o apaga. Não usamos cookie de anúncio nem de
      medição.</li>
</ul>

<h2>Acompanhar dívidas entre duas contas</h2>
<p>Quem emprestou pode convidar a pessoa que deve para acompanhar, no app dela, as dívidas que
anotou. Só acontece se a pessoa aceitar o convite, e qualquer um dos dois pode encerrar quando
quiser.</p>
<ul>
  <li><b>O que a conta que aceitou vê</b> — o nome da conta de quem emprestou, e de cada dívida
      o valor, a data do empréstimo, o prazo, o status, quanto falta e os pagamentos com data e
      valor. Só lê: não anota, não muda e não apaga nada.</li>
  <li><b>O que ela nunca vê</b> — as observações das dívidas, o nome que você deu a ela na sua
      lista e o seu e-mail.</li>
  <li><b>O que quem emprestou vê</b> — o nome da conta que aceitou e desde quando ela
      acompanha. Nunca o e-mail dela.</li>
  <li><b>Quando acaba</b> — por qualquer um dos dois, ou porque uma das contas foi excluída, a
      outra deixa de ver na hora. Quem emprestou continua vendo, na pessoa da lista, o nome da
      conta que acompanhava e quando parou, até fazer um convite novo.</li>
</ul>
<p>As dívidas que você acompanha não entram nos seus lembretes, no Resumo, nas exportações nem
nas conversas com o Téo.</p>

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
  <li><b>Quem fez o seu navegador (reconhecimento de voz da versão web)</b> — no Me Deve pelo
      navegador, o Téo ouve pelo reconhecimento de voz do próprio navegador, e só depois que
      você permite o microfone. Enquanto a escuta está aberta, o áudio vai para o serviço de
      voz de quem fez o navegador — o Google no Chrome, a Apple no Safari, a Microsoft no
      Edge —, que devolve o texto. O Me Deve recebe só o texto: o áudio não passa pelos nossos
      servidores e não é guardado por nós.</li>
  <!--modelo-do-teo-->
  <li><b>Google (AdMob)</b> — mostra os anúncios para quem não assina o Pro. Recebe o
      identificador de publicidade do aparelho, o endereço IP (e a região aproximada que ele
      indica) e dados técnicos (modelo, idioma, versão do Android), usados para escolher e medir
      os anúncios. Você pode zerar ou desligar esse
      identificador nas configurações do Android, em Privacidade &rsaquo; Anúncios. Quem assina
      o Pro não carrega anúncio nenhum.</li>
  <li><b>Resend</b> — envia o e-mail de "esqueci minha senha", o e-mail de convite para
      acompanhar e o código de confirmação do e-mail. O e-mail de convite leva só o nome da
      conta de quem convidou, nunca um valor.</li>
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
próprios dados, mais as dívidas que alguém escolheu compartilhar com ela pelo convite.</p>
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


# ---------------------------------------------------------------------------------------------
# `/convite` — a página do link do convite, fora do app ("Convite Pagina Web"). Só aparece quando
# o app não abre: não instalado, ou o link aberto no computador ou no iPhone. Ela não sabe nada do
# convite: o token vem depois do `#`, que o navegador não manda ao servidor (RN-188), e quem o lê
# é o script, para repassá-lo ao app e à Google Play (Play Install Referrer).
# ---------------------------------------------------------------------------------------------

#: A Play Store do app. O script acrescenta o `referrer` com o token.
LOJA = "https://play.google.com/store/apps/details?id=br.com.medeve.app"

_ESTILO_DO_CONVITE = """
  :root { color-scheme: light; }
  * { box-sizing: border-box; }
  body { margin: 0; background: #fff; color: #202124;
         font-family: Figtree, -apple-system, "Segoe UI", Roboto, sans-serif; }
  main { min-height: 100vh; max-width: 480px; margin: 0 auto; padding: 28px 24px 24px;
         display: flex; flex-direction: column; gap: 22px; }
  .marca { display: flex; align-items: center; gap: 10px; }
  .logo { width: 36px; height: 36px; border-radius: 10px; background: #197A34; position: relative;
          display: flex; align-items: center; justify-content: center; flex: none; }
  .logo span { font: 800 18px/1 Figtree, sans-serif; color: #fff; letter-spacing: -1px;
               margin-left: -2px; }
  .logo i { position: absolute; right: 6px; bottom: 9px; width: 4px; height: 4px;
            border-radius: 50%; background: #6FCB80; }
  .nome { font: 800 20px/1 Figtree, sans-serif; letter-spacing: -.5px; }
  .topo { display: flex; flex-direction: column; gap: 10px; margin-top: 8px; }
  h1 { margin: 0; font: 800 28px/1.2 Figtree, sans-serif; letter-spacing: -.5px; }
  .sub { margin: 0; font: 400 16px/1.5 Figtree, sans-serif; color: #5F6368; }
  .principal { height: 56px; border-radius: 999px; background: #197A34; color: #fff;
               display: flex; align-items: center; justify-content: center;
               font: 800 17px/1 Figtree, sans-serif; text-decoration: none; }
  .passos { display: flex; flex-direction: column; gap: 14px; }
  .passo { display: flex; gap: 14px; align-items: flex-start; font: 400 16px/1.5 Figtree,
           sans-serif; color: #3C4043; }
  .passo b { color: #202124; }
  .numero { width: 32px; height: 32px; border-radius: 50%; background: #E6F4EA; color: #197A34;
            display: flex; align-items: center; justify-content: center;
            font: 800 15px/1 Figtree, sans-serif; flex: none; }
  .seguranca { display: flex; gap: 10px; align-items: flex-start; padding: 12px 14px;
               border-radius: 14px; background: #F1F3F4; font: 500 14px/1.45 Figtree, sans-serif;
               color: #3C4043; }
  .seguranca svg, .android svg { flex: none; margin-top: 1px; }
  .android { display: flex; gap: 12px; align-items: flex-start; padding: 16px; border-radius: 16px;
             border: 1px solid #E8EAED; font: 400 15px/1.5 Figtree, sans-serif; color: #3C4043; }
  .android b { color: #202124; }
  .copiar { display: flex; align-items: center; justify-content: center; gap: 10px; height: 56px;
            border-radius: 999px; border: 1.5px solid #82898A; background: #fff; color: #202124;
            font: 700 17px/1 Figtree, sans-serif; cursor: pointer; width: 100%; }
  .fim { flex: 1; }
  .dica { font: 500 13px/1.5 Figtree, sans-serif; color: #5F6368; text-align: center; margin: 0; }
  .links { display: flex; justify-content: center; gap: 16px;
           font: 600 13px/1.4 Figtree, sans-serif; }
  .links a { color: #5F6368; }
  /* P2 — o computador: barra no topo e o cartão com o código ao lado. */
  body.computador { background: #F8F9FA; }
  .computador main { max-width: none; min-height: 100vh; padding: 0; gap: 0; }
  .computador .barra { padding: 24px 48px; background: #fff; border-bottom: 1px solid #E8EAED; }
  .computador .meio { flex: 1; display: flex; align-items: center; justify-content: center;
                      padding: 40px 48px; }
  .computador .cartao { width: 100%; max-width: 920px; background: #fff; border: 1px solid #E8EAED;
                        border-radius: 28px; padding: 48px; display: flex; gap: 56px;
                        align-items: center; flex-wrap: wrap; }
  .computador .texto { flex: 1 1 380px; min-width: 0; display: flex; flex-direction: column;
                       gap: 22px; }
  .computador h1 { font-size: 34px; line-height: 1.15; letter-spacing: -.6px; }
  .computador .sub { font-size: 17px; line-height: 1.55; }
  .computador .codigo { flex: 0 0 auto; display: flex; flex-direction: column; align-items: center;
                        gap: 14px; margin: 0 auto; }
  .computador .quadro { padding: 16px; border-radius: 24px; border: 1px solid #E8EAED;
                        background: #fff; width: 232px; height: 232px; }
  .computador .quadro img { width: 200px; height: 200px; display: block;
                            image-rendering: pixelated; }
  .computador .legenda { font: 700 14px/1.3 Figtree, sans-serif; }
  .computador .copiar { height: 44px; width: auto; padding: 0 16px; font-size: 14px; gap: 8px; }
  .computador .links { padding: 20px 48px 28px; }
"""

#: O cadeado do aviso de segurança e o ícone de copiar, desenhados aqui: a página não carrega
#: fonte de ícones de outra origem.
_CADEADO = (
    '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#5F6368" '
    'stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'
    '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/></svg>'
)
_COPIAR = (
    '<svg width="20" height="20" viewBox="0 0 24 24" aria-hidden="true"><path fill="#202124" '
    'd="M8 3h10a2 2 0 0 1 2 2v12h-2V5H8V3zM5 7h10a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H5a2 2 0 0 '
    '1-2-2V9a2 2 0 0 1 2-2zm0 2v11h10V9H5z"/></svg>'
)
_CELULAR = (
    '<svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true"><path fill="#197A34" '
    'd="M7 2h10a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zm0 3v13h10V5H7zm4 '
    '14.5h2v1h-2z"/></svg>'
)

_MARCA = (
    '<div class="marca"><div class="logo"><span>md</span><i></i></div>'
    '<span class="nome">Me Deve</span></div>'
)
_SEGURANCA = (
    f'<div class="seguranca">{_CADEADO}<span>Por segurança, esta página não mostra nada do '
    "convite. Você vê de quem é só dentro do app, depois de entrar.</span></div>"
)
_LINKS = (
    '<div class="links"><a href="/termos">Termos de Uso</a><a href="/privacidade">Privacidade</a>'
    f'<a href="mailto:{CONTATO}">Ajuda</a></div>'
)


def _passo(numero: int, forte: str, resto: str) -> str:
    return (
        f'<div class="passo"><div class="numero">{numero}</div>'
        f"<div><b>{forte}</b> {resto}</div></div>"
    )


def _pagina_do_convite(corpo: str, *, classe: str = "") -> str:
    """A moldura do convite, sem o cartão de `_pagina`: o desenho ocupa a tela inteira."""
    atributo = f' class="{classe}"' if classe else ""
    return f"""<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Convite · Me Deve</title>
<style>{_ESTILO_DO_CONVITE}</style>
</head>
<body{atributo}>
<main>
{corpo}
</main>
<script src="/convite.js" defer></script>
</body>
</html>
"""


#: P1 — Android sem o app. Sem o script, o botão leva à loja (sem o convite).
_CONVITE_ANDROID = _pagina_do_convite(
    f"""{_MARCA}
<div class="topo">
<h1>Você recebeu um convite no Me Deve</h1>
<p class="sub">O Me Deve é um app para anotar dinheiro emprestado e os pagamentos. Para ver o
convite, continue no app.</p>
</div>
<a id="continuar" class="principal" href="{LOJA}">Continuar no app Me Deve</a>
<div class="passos">
{_passo(1, "Abra o app.", "Se você ainda não tem, a Google Play abre para instalar. É grátis.")}
{_passo(2, "Entre ou crie sua conta.", "O convite abre logo depois, sem precisar voltar aqui.")}
{_passo(3, "Veja de quem é e decida.", "Se aceitar, você só acompanha: não anota nem muda nada.")}
</div>
{_SEGURANCA}
<div class="fim"></div>
<p class="dica">Instalou e o convite não abriu? Toque de novo no link que você recebeu.</p>
{_LINKS}"""
)

_OU_O_LINK = "Ou abra no celular o link que você recebeu, no e-mail ou na mensagem."
_ABRE_SOZINHO = "Depois de entrar ou criar a conta, o convite abre sozinho."

#: P2 — computador: o código do mesmo link, para abrir no celular.
_CONVITE_COMPUTADOR = _pagina_do_convite(
    f"""<div class="barra">{_MARCA}</div>
<div class="meio"><div class="cartao">
<div class="texto">
<h1>Abra este convite no seu celular Android</h1>
<p class="sub">O Me Deve é um app para anotar dinheiro emprestado e os pagamentos. Por enquanto,
convites só podem ser aceitos no app para Android, e não aqui no computador.</p>
<div class="passos">
{_passo(1, "Aponte a câmera do celular para o código.", _OU_O_LINK)}
{_passo(2, "Abra o app ou instale pela Google Play.", _ABRE_SOZINHO)}
</div>
{_SEGURANCA}
</div>
<div class="codigo">
<div class="quadro"><img id="codigo" alt="Código do convite para a câmera do celular"></div>
<div class="legenda">Aponte a câmera do celular</div>
<button id="copiar" class="copiar" type="button">{_COPIAR}<span>Copiar link</span></button>
</div>
</div></div>
{_LINKS}""",
    classe="computador",
)

#: P3 — iPhone ou iPad: não há app para iOS.
_CONVITE_IPHONE = _pagina_do_convite(
    f"""{_MARCA}
<div class="topo">
<h1>O convite só abre no app para Android</h1>
<p class="sub">O Me Deve é um app para anotar dinheiro emprestado e os pagamentos. Por enquanto,
ele só aceita convites no Android.</p>
</div>
<div class="android">{_CELULAR}<span><b>Tem um celular Android?</b> Abra nele o link que
você recebeu, no e-mail ou na mensagem. Se precisar, copie o link abaixo e mande para você
mesmo.</span></div>
<button id="copiar" class="copiar" type="button">{_COPIAR}<span>Copiar link</span></button>
{_SEGURANCA}
<div class="fim"></div>
{_LINKS}"""
)

#: O gerador de QR (qrcode-generator 1.4.4, MIT, Kazuhiko Arase), servido junto com o script da
#: página: o token não sai do navegador, então o código só pode nascer nele.
_GERADOR_DE_QR = (Path(__file__).parent / "vendor" / "qrcode-generator-1.4.4.js").read_text(
    encoding="utf-8"
)

_SCRIPT_CONVITE = (
    _GERADOR_DE_QR
    + """
;(function () {
  'use strict';
  // RN-188 — o token vem no fragmento, com `e.` na frente quando o link é do e-mail.
  var fragmento = location.hash.slice(1);
  var token = /^(e\\.)?[A-Za-z0-9_-]{20,128}$/.test(fragmento) ? fragmento : '';
  var loja = '"""
    + LOJA
    + """';

  var continuar = document.getElementById('continuar');
  if (continuar && token) {
    // A URL `intent://` usa o `#` para si: o token vai no caminho. Sem o app, o Android abre a
    // loja com o convite no `referrer`, e o app o lê na primeira abertura.
    var naLoja = loja + '&referrer=' + encodeURIComponent('convite=' + token);
    continuar.href = 'intent://' + location.host + '/convite/' + token +
      '#Intent;scheme=https;package=br.com.medeve.app;S.browser_fallback_url=' +
      encodeURIComponent(naLoja) + ';end';
  }

  var codigo = document.getElementById('codigo');
  if (codigo) {
    var qr = qrcode(0, 'M');
    qr.addData(location.href);
    qr.make();
    codigo.src = qr.createDataURL(8, 0);
  }

  var copiar = document.getElementById('copiar');
  if (copiar) {
    copiar.addEventListener('click', function () {
      var rotulo = copiar.querySelector('span');
      navigator.clipboard.writeText(location.href).then(function () {
        rotulo.textContent = 'Link copiado';
      });
    });
  }
})();
"""
)


def _versao_do_convite(navegador: str) -> str:
    """Escolhida pelo user agent, e nada do convite entra nela."""
    if re.search(r"iPhone|iPad|iPod", navegador):
        return _CONVITE_IPHONE
    if "Android" in navegador:
        return _CONVITE_ANDROID
    return _CONVITE_COMPUTADOR


@rotas.get("/convite", response_class=HTMLResponse, include_in_schema=False)
async def convite(user_agent: Annotated[str, Header()] = "") -> HTMLResponse:
    """A página do link do convite, para quando o app não abre."""
    return HTMLResponse(_versao_do_convite(user_agent), headers={"Vary": "User-Agent"})


@rotas.get("/convite.js", include_in_schema=False)
async def script_do_convite() -> Response:
    """O script de `/convite`, com o gerador de QR na frente."""
    return Response(_SCRIPT_CONVITE, media_type="text/javascript")
