"""A única página web do produto: criar uma nova senha (`11e`).

O e-mail de "esqueci minha senha" precisa levar a algum lugar. Sem esta página, `POST
/auth/redefinir` existia, era testado e não tinha como ser alcançado por ninguém — o link do
e-mail apontava para um endereço que não respondia.

É uma página só, servida pela própria API, sem framework de template nem arquivo estático: o
formulário chama a rota que já existe. As cores e a tipografia são as do desenho; o resto é o
mínimo para funcionar em qualquer navegador, inclusive sem JavaScript ativo — nesse caso o
`<noscript>` explica que dá para trocar a senha pelo app.
"""

from __future__ import annotations

import json

from fastapi import APIRouter
from fastapi.responses import HTMLResponse

rotas = APIRouter()

#: A página inteira. `{token}` é o único ponto de interpolação, e entra escapado.
_PAGINA = """<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Criar nova senha · Me Deve</title>
<style>
  :root {{ color-scheme: light; }}
  body {{
    margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center;
    background: #F8F9FA; color: #202124; padding: 24px;
    font-family: Figtree, -apple-system, "Segoe UI", Roboto, sans-serif;
  }}
  main {{
    background: #fff; border-radius: 28px; padding: 28px 24px;
    width: 100%; max-width: 412px;
  }}
  h1 {{ font-size: 22px; font-weight: 800; margin: 0 0 8px; }}
  p {{ font-size: 15px; color: #5F6368; line-height: 1.5; margin: 0 0 20px; }}
  label {{ display: block; font-size: 13px; font-weight: 600; color: #5F6368; margin-bottom: 6px; }}
  input {{
    width: 100%; box-sizing: border-box; border: 1.5px solid #82898A; border-radius: 16px;
    padding: 15px 16px; font-size: 17px; font-family: inherit; color: #202124; background: #fff;
  }}
  input:focus {{ outline: none; border: 2px solid #197A34; padding: 14.5px 15.5px; }}
  button {{
    width: 100%; height: 56px; margin-top: 20px; border: 0; border-radius: 999px;
    background: #197A34; color: #fff; font-size: 17px; font-weight: 700; font-family: inherit;
    cursor: pointer;
  }}
  button:disabled {{ background: #E8EAED; color: #6B7570; cursor: default; }}
  #aviso {{ font-size: 13px; font-weight: 700; margin-top: 12px; min-height: 18px; }}
  .erro {{ color: #C5221F; }}
  .certo {{ color: #197A34; }}
</style>
</head>
<body>
<main>
  <h1>Criar nova senha</h1>
  <p>Escolha a senha que você vai usar para entrar no Me Deve. Pelo menos 6 caracteres.</p>

  <form id="formulario">
    <label for="senha">Nova senha</label>
    <input id="senha" name="senha" type="password" autocomplete="new-password" minlength="6"
           required>
    <button id="botao" type="submit">Salvar nova senha</button>
  </form>

  <div id="aviso" role="status"></div>
  <noscript>
    <p class="erro">Esta página precisa de JavaScript. Você também pode trocar a senha pelo
    aplicativo, em Ajustes &rsaquo; Alterar senha.</p>
  </noscript>
</main>

<script>
  const token = {token};
  const formulario = document.getElementById('formulario');
  const botao = document.getElementById('botao');
  const aviso = document.getElementById('aviso');

  formulario.addEventListener('submit', async (evento) => {{
    evento.preventDefault();
    botao.disabled = true;
    aviso.className = '';
    aviso.textContent = 'Salvando…';

    try {{
      const resposta = await fetch('/auth/redefinir', {{
        method: 'POST',
        headers: {{ 'content-type': 'application/json' }},
        body: JSON.stringify({{ token, nova_senha: document.getElementById('senha').value }}),
      }});

      if (resposta.ok) {{
        formulario.hidden = true;
        aviso.className = 'certo';
        aviso.textContent = 'Senha alterada. Agora é só entrar no aplicativo.';
        return;
      }}

      const corpo = await resposta.json().catch(() => ({{}}));
      aviso.className = 'erro';
      aviso.textContent = corpo.mensagem || 'Não foi possível salvar. Tente pelo aplicativo.';
      botao.disabled = false;
    }} catch (erro) {{
      aviso.className = 'erro';
      aviso.textContent = 'Sem conexão. Tente de novo.';
      botao.disabled = false;
    }}
  }});
</script>
</body>
</html>
"""


@rotas.get("/nova-senha", response_class=HTMLResponse, include_in_schema=False)
async def nova_senha(t: str = "") -> HTMLResponse:
    """`11e` — o destino do link que sai no e-mail.

    O token vem na query e volta para dentro da página como **literal JSON**, que é a forma
    segura de pôr texto de fora dentro de um `<script>`: `json.dumps` escapa aspas, barras
    invertidas e controles. O `</` vira `<\\/` porque só isso impede que um token forjado feche
    a tag e execute o que vier depois. A página não mostra o token em lugar nenhum.

    Fica fora do OpenAPI (`include_in_schema=False`): é página, não contrato — e entrar no
    esquema faria o gerador criar um método no client Dart para algo que o app nunca chama.
    """
    literal = json.dumps(t).replace("</", "<\\/")
    return HTMLResponse(_PAGINA.format(token=literal))
