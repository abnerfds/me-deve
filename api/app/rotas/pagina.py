"""A página web de criar uma nova senha (`11e`). As outras quatro moram em `paginas.py`.

O e-mail de "esqueci minha senha" precisa levar a algum lugar. Sem esta página, `POST
/auth/redefinir` existia, era testado e não tinha como ser alcançado por ninguém — o link do
e-mail apontava para um endereço que não respondia.

É uma página só, servida pela própria API, sem framework de template: o formulário chama a rota
que já existe. O script vem num arquivo à parte (`/nova-senha.js`), porque a CSP do Caddy recusa
script inline. Sem JavaScript, o botão fica desligado e o `<noscript>` explica que dá para trocar
a senha pelo app.
"""

from __future__ import annotations

from fastapi import APIRouter
from fastapi.responses import HTMLResponse, Response

rotas = APIRouter()

#: A página inteira, **literal**: não há interpolação nenhuma, porque o token nunca passa pelo
#: servidor. As chaves do CSS vão simples — elas só precisavam ser dobradas
#: enquanto isto era um molde de `.format()`, e ficaram duplicadas no HTML servido quando o
#: molde saiu, deixando a página sem estilo e sem script.
_PAGINA = """<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Criar nova senha · Me Deve</title>
<style>
  :root { color-scheme: light; }
  body {
    margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center;
    background: #F8F9FA; color: #202124; padding: 24px;
    font-family: Figtree, -apple-system, "Segoe UI", Roboto, sans-serif;
  }
  main {
    background: #fff; border-radius: 28px; padding: 28px 24px;
    width: 100%; max-width: 412px;
  }
  h1 { font-size: 22px; font-weight: 800; margin: 0 0 8px; }
  p { font-size: 15px; color: #5F6368; line-height: 1.5; margin: 0 0 20px; }
  label { display: block; font-size: 13px; font-weight: 600; color: #5F6368; margin-bottom: 6px; }
  input {
    width: 100%; box-sizing: border-box; border: 1.5px solid #82898A; border-radius: 16px;
    padding: 15px 16px; font-size: 17px; font-family: inherit; color: #202124; background: #fff;
  }
  input:focus { outline: none; border: 2px solid #197A34; padding: 14.5px 15.5px; }
  button {
    width: 100%; height: 56px; margin-top: 20px; border: 0; border-radius: 999px;
    background: #197A34; color: #fff; font-size: 17px; font-weight: 700; font-family: inherit;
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
</style>
</head>
<body>
<main>
  <h1>Criar nova senha</h1>
  <p>Escolha a senha que você vai usar para entrar no Me Deve. Pelo menos 6 caracteres.</p>

  <form id="formulario" method="post">
    <label for="senha">Nova senha</label>
    <input id="senha" type="password" autocomplete="new-password" minlength="6"
           required>
    <button id="botao" type="submit" disabled>Salvar nova senha</button>
  </form>

  <div id="aviso" class="atrasado" role="status">Se o botão continuar cinza, recarregue a página
  ou use o aplicativo.</div>
  <noscript>
    <p class="erro">Esta página precisa de JavaScript. Você também pode trocar a senha pelo
    aplicativo, em Ajustes &rsaquo; Alterar senha.</p>
  </noscript>
</main>

<script src="/nova-senha.js" defer></script>
</body>
</html>
"""


#: O script da página, servido como arquivo próprio: a CSP do Caddy (`default-src 'self'`)
#: recusa todo `<script>` escrito dentro do HTML, e com ele inline o botão não fazia nada.
_SCRIPT = """
  // O token vem no **fragmento** (`#t=…`), que o navegador não manda para o servidor: na query
  // ele apareceria no log de acesso do uvicorn em texto puro, e quem lê o log redefiniria a
  // senha de qualquer conta cujo dono tivesse clicado no link na última hora. Guardar só o
  // SHA-256 no banco (RN-164) não adiantaria nada com o original no log.
  const token = new URLSearchParams(location.hash.slice(1)).get('t') || '';
  // E some da barra de endereço: sem isto ele fica no histórico do navegador e em qualquer
  // captura de tela da página.
  history.replaceState(null, '', location.pathname);
  const formulario = document.getElementById('formulario');
  const botao = document.getElementById('botao');
  const aviso = document.getElementById('aviso');
  // O botão nasce desligado no HTML: antes deste arquivo chegar, o Enter não envia nada. E o
  // aviso nasce dizendo o que fazer se este arquivo não chegar — senão a tela ficava muda.
  botao.disabled = false;
  aviso.textContent = '';
  aviso.className = '';

  formulario.addEventListener('submit', async (evento) => {
    evento.preventDefault();
    botao.disabled = true;
    aviso.className = '';
    aviso.textContent = 'Salvando…';

    try {
      const resposta = await fetch('/auth/redefinir', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ token, nova_senha: document.getElementById('senha').value }),
      });

      if (resposta.ok) {
        formulario.hidden = true;
        aviso.className = 'certo';
        aviso.textContent = 'Senha alterada. Agora é só entrar no aplicativo.';
        return;
      }

      const corpo = await resposta.json().catch(() => ({}));
      aviso.className = 'erro';
      aviso.textContent = corpo.mensagem || 'Não foi possível salvar. Tente pelo aplicativo.';
      botao.disabled = false;
    } catch (erro) {
      aviso.className = 'erro';
      aviso.textContent = 'Sem conexão. Tente de novo.';
      botao.disabled = false;
    }
  });
"""


@rotas.get("/nova-senha", response_class=HTMLResponse, include_in_schema=False)
async def nova_senha() -> HTMLResponse:
    """`11e` — o destino do link que sai no e-mail.

    A página é estática: o token viaja no fragmento da URL (`#t=…`), que o navegador guarda para
    si e nunca envia ao servidor. Assim ele não entra no log de acesso, não aparece em referer e
    não chega a nenhum intermediário — e o servidor não tem como vazá-lo, porque não o recebe.
    Quem o lê é o JavaScript da própria página, que o apaga da barra de endereço em seguida.

    Fica fora do OpenAPI (`include_in_schema=False`): é página, não contrato — e entrar no
    esquema faria o gerador criar um método no client Dart para algo que o app nunca chama.
    """
    return HTMLResponse(_PAGINA)


@rotas.get("/nova-senha.js", include_in_schema=False)
async def script_de_nova_senha() -> Response:
    """O script de `/nova-senha`. Com `text/javascript`: o Caddy manda `nosniff`."""
    return Response(_SCRIPT, media_type="text/javascript")
