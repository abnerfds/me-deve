"""O e-mail com o código que prova o e-mail da conta, como saiu do Claude Design.

"Codigo Email Template". Os `[[campo]]` são preenchidos por `email.montar_codigo` (RN-190).
"""

MODELO = """<!DOCTYPE html>
<html lang="pt-BR" xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="x-apple-disable-message-reformatting">
<meta name="color-scheme" content="only light">
<meta name="supported-color-schemes" content="light">
<title>Seu código do Me Deve</title>
<!--[if mso]><xml><o:OfficeDocumentSettings><o:AllowPNG/><o:PixelsPerInch>96</o:PixelsPerInch></o:OfficeDocumentSettings></xml><style>table,td,a{font-family:Arial,sans-serif !important}</style><![endif]-->
<style>:root,body{color-scheme:only light !important}table,td{border-collapse:collapse;mso-table-lspace:0pt;mso-table-rspace:0pt}@media (max-width:480px){td[style*="70px"]{padding-left:20px !important;padding-right:20px !important}}</style>
</head>
<body style="margin:0;padding:0;background:#F8F8F8">
<span style="display:none;font-size:1px;color:#F8F8F8;line-height:1px;max-height:0;max-width:0;opacity:0;overflow:hidden;mso-hide:all">Seu código do Me Deve: [[codigo]]. Vale por 15 minutos. Não passe para ninguém.</span>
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
          <td align="center" bgcolor="#197A34" style="background:#197A34;padding:40px 40px 60px;font-family:Helvetica,Arial,sans-serif;font-size:30px;font-weight:bold;line-height:34px;mso-line-height-rule:exactly;color:#FFFFFF;text-align:center">Seu código para confirmar o e-mail</td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:40px 70px 0;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000;text-align:left">
            <strong>Olá!</strong><br><br>Pediram, no app Me Deve, para confirmar que <strong style="word-break:break-all">[[email]]</strong> é seu. Se foi você, digite este código no app:
          </td>
        </tr>
        <tr>
          <td align="center" bgcolor="#FFFFFF" style="background:#FFFFFF;padding:30px 40px 0">
            <table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center" style="margin:0 auto;border-collapse:separate">
              <tr>
                <td align="center" bgcolor="#F1F3F4" style="background:#F1F3F4;border-radius:16px;padding:22px 34px;font-family:'Courier New',Courier,monospace;font-size:40px;font-weight:bold;line-height:44px;mso-line-height-rule:exactly;letter-spacing:10px;color:#000000">[[codigo]]</td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td align="center" bgcolor="#FFFFFF" style="background:#FFFFFF;padding:16px 40px 40px;font-family:Helvetica,Arial,sans-serif;font-size:15px;line-height:20px;mso-line-height-rule:exactly;color:#5F6368;text-align:center">Vale por <strong style="color:#000000">15 minutos</strong> e só funciona uma vez.</td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:0 40px 50px">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#FFF8E1" style="width:100%;background:#FFF8E1;border-radius:16px">
              <tr>
                <td style="padding:24px 30px;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000;text-align:left">
                  <strong>Não pediu este código?</strong><br>Alguém pode ter criado uma conta no Me Deve com o seu e-mail, por engano ou não. <strong>Não passe o código para ninguém</strong> e pode ignorar este e-mail. Sem o código, essa conta não recebe nada que seja enviado para o seu endereço.
                </td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td bgcolor="#191919" style="background:#191919;padding:60px 34px 30px;font-family:Helvetica,Arial,sans-serif;font-size:25px;font-weight:bold;line-height:35px;mso-line-height-rule:exactly;color:#EFEFEF;text-align:left">Abraços,<br>Equipe Me Deve</td>
        </tr>
        <tr>
          <td bgcolor="#191919" style="background:#191919;padding:0 34px 60px;font-family:Helvetica,Arial,sans-serif;font-size:15px;font-weight:bold;line-height:20px;mso-line-height-rule:exactly;color:#EFEFEF;text-align:left">
            Dúvidas? Escreva para <a href="mailto:[[contato]]" style="color:#EFEFEF;text-decoration:underline">[[contato]]</a>.<br><br>A gente nunca pede este código, nem sua senha, por e-mail, telefone ou mensagem.[[empresa]]
          </td>
        </tr>
      </table>
    </td>
  </tr>
</table>
</body>
</html>
"""
