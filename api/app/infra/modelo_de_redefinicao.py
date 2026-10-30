"""O e-mail de `11e` como saiu do Claude Design ("Reset Password Email.html").

Num módulo, e não num `.html`: nenhum HTML mora solto em disco para ser servido
(`test_html_so_nasce_nos_modulos_de_pagina`). Os `[[campo]]` são preenchidos por
`email.montar_redefinicao`.
"""

MODELO = """<!DOCTYPE html>
<html lang="pt-BR" xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="x-apple-disable-message-reformatting">
<meta name="color-scheme" content="only light">
<meta name="supported-color-schemes" content="light">
<title>Pedido para criar uma senha nova — Me Deve</title>
<!--[if mso]><xml><o:OfficeDocumentSettings><o:AllowPNG/><o:PixelsPerInch>96</o:PixelsPerInch></o:OfficeDocumentSettings></xml><style>table,td,a{font-family:Arial,sans-serif !important}</style><![endif]-->
<style>:root,body{color-scheme:only light !important}table,td{border-collapse:collapse;mso-table-lspace:0pt;mso-table-rspace:0pt}@media (max-width:480px){td[style*="70px"]{padding-left:20px !important;padding-right:20px !important}}</style>
</head>
<body style="margin:0;padding:0;background:#F8F8F8">
<span style="display:none;font-size:1px;color:#F8F8F8;line-height:1px;max-height:0;max-width:0;opacity:0;overflow:hidden;mso-hide:all">Toque no botão para criar uma senha nova. O link vale por 1 hora.</span>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#F8F8F8" style="background:#F8F8F8;width:100%">
  <tr>
    <td align="center" style="padding:0">
      <table role="presentation" width="600" cellpadding="0" cellspacing="0" border="0" style="width:100%;max-width:600px">
        <tr>
          <td align="center" bgcolor="#197A34" style="background:#197A34;padding:60px 20px 0">
            <table role="presentation" cellpadding="0" cellspacing="0" border="0">
              <tr>
                <td width="79" height="79" align="center" valign="middle" bgcolor="#FFFFFF" style="width:79px;height:79px;background:#FFFFFF;border-radius:18px;font-family:Helvetica,Arial,sans-serif;font-size:38px;font-weight:800;line-height:79px;mso-line-height-rule:exactly;color:#197A34;letter-spacing:-2.4px">md<span style="display:inline-block;width:9px;height:9px;margin-left:2px;border-radius:5px;background:#6FCB80"></span></td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td align="center" bgcolor="#197A34" style="background:#197A34;padding:40px 40px 60px;font-family:Helvetica,Arial,sans-serif;font-size:30px;font-weight:bold;line-height:34px;mso-line-height-rule:exactly;color:#FFFFFF;text-align:center">Pedido para criar uma senha nova</td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:40px 70px 0;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000;text-align:left">
            <strong>Olá, [[nome]].</strong><br><br>Recebemos um pedido para trocar a senha da sua conta Me Deve, ligada ao e-mail <strong style="word-break:break-all">[[email]]</strong>.<br><br>Para criar uma senha nova, toque no botão abaixo. O link vale por 1 hora e só funciona uma vez.<br><br><strong>Algumas dicas para a senha nova:</strong>
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:20px 40px 0">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width:100%">
              <tr>
                <td width="78" align="center" valign="middle" style="width:78px">
                  <table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td width="50" height="50" align="center" valign="middle" bgcolor="#E6F4EA" style="width:50px;height:50px;background:#E6F4EA;border-radius:25px;font-family:Helvetica,Arial,sans-serif;font-size:20px;font-weight:bold;line-height:50px;mso-line-height-rule:exactly;color:#197A34">1</td></tr></table>
                </td>
                <td valign="middle" style="padding:10px;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000"><strong>Use pelo menos 8 caracteres</strong>, misturando letras e números.</td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:20px 40px 0">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width:100%">
              <tr>
                <td width="78" align="center" valign="middle" style="width:78px">
                  <table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td width="50" height="50" align="center" valign="middle" bgcolor="#E6F4EA" style="width:50px;height:50px;background:#E6F4EA;border-radius:25px;font-family:Helvetica,Arial,sans-serif;font-size:20px;font-weight:bold;line-height:50px;mso-line-height-rule:exactly;color:#197A34">2</td></tr></table>
                </td>
                <td valign="middle" style="padding:10px;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000"><strong>Não repita uma senha</strong> que você já usa em outro app ou site.</td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td align="center" bgcolor="#FFFFFF" style="background:#FFFFFF;padding:40px 20px">
            <table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center" style="margin:0 auto;border-collapse:separate">
              <tr>
                <td align="center" bgcolor="#197A34" style="background:#197A34;border-radius:100px;padding:18px 30px;mso-padding-alt:18px 30px">
                  <a href="[[link]]" target="_blank" style="display:inline-block;font-family:Helvetica,Arial,sans-serif;font-size:18px;font-weight:bold;line-height:120%;color:#FFFFFF;text-decoration:none">Criar nova senha&nbsp;&nbsp;➔</a>
                </td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:0 70px 40px;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000;text-align:left">
            <strong>Não foi você?</strong><br>Pode ignorar este e-mail. Sua senha continua a mesma, e ninguém entra na sua conta sem ela.
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:0 70px 50px;font-family:Helvetica,Arial,sans-serif;font-size:14px;line-height:20px;mso-line-height-rule:exactly;color:#5F6368;text-align:left">
            O botão não funcionou? Copie este endereço no navegador:<br><a href="[[link]]" target="_blank" style="color:#197A34;text-decoration:underline;word-break:break-all">[[link]]</a>
          </td>
        </tr>
        <tr>
          <td bgcolor="#191919" style="background:#191919;padding:60px 34px 30px;font-family:Helvetica,Arial,sans-serif;font-size:25px;font-weight:bold;line-height:35px;mso-line-height-rule:exactly;color:#EFEFEF;text-align:left">Abraços,<br>Equipe Me Deve</td>
        </tr>
        <tr>
          <td bgcolor="#191919" style="background:#191919;padding:0 34px 60px;font-family:Helvetica,Arial,sans-serif;font-size:15px;font-weight:bold;line-height:20px;mso-line-height-rule:exactly;color:#EFEFEF;text-align:left">
            Dúvidas? Escreva para <a href="mailto:[[contato]]" style="color:#EFEFEF;text-decoration:underline">[[contato]]</a>.<br><br>A gente nunca pede sua senha por e-mail, telefone ou mensagem.[[empresa]]
          </td>
        </tr>
      </table>
    </td>
  </tr>
</table>
</body>
</html>
"""
