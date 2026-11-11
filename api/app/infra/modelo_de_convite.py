"""O e-mail de convite para acompanhar, como saiu do Claude Design ("Convite Email Template").

Num módulo, e não num `.html`, pela mesma razão do e-mail de redefinição. Os `[[campo]]` são
preenchidos por `email.montar_convite`, que também desarma o nome de quem convidou (RN-189).
"""

MODELO = """<!DOCTYPE html>
<html lang="pt-BR" xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="x-apple-disable-message-reformatting">
<meta name="color-scheme" content="only light">
<meta name="supported-color-schemes" content="light">
<title>Você recebeu um convite no Me Deve</title>
<!--[if mso]><xml><o:OfficeDocumentSettings><o:AllowPNG/><o:PixelsPerInch>96</o:PixelsPerInch></o:OfficeDocumentSettings></xml><style>table,td,a{font-family:Arial,sans-serif !important}</style><![endif]-->
<style>:root,body{color-scheme:only light !important}table,td{border-collapse:collapse;mso-table-lspace:0pt;mso-table-rspace:0pt}@media (max-width:480px){td[style*="70px"]{padding-left:20px !important;padding-right:20px !important}}</style>
</head>
<body style="margin:0;padding:0;background:#F8F8F8">
<span style="display:none;font-size:1px;color:#F8F8F8;line-height:1px;max-height:0;max-width:0;opacity:0;overflow:hidden;mso-hide:all">Alguém que usa o Me Deve te convidou. Por segurança, o e-mail não mostra nada do convite. O link vale 7 dias.</span>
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
          <td align="center" bgcolor="#197A34" style="background:#197A34;padding:40px 40px 60px;font-family:Helvetica,Arial,sans-serif;font-size:30px;font-weight:bold;line-height:34px;mso-line-height-rule:exactly;color:#FFFFFF;text-align:center">Você recebeu um convite no Me Deve</td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:40px 70px 0;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000;text-align:left">
            <strong>Olá!</strong><br><br>O Me Deve é um app para anotar dinheiro emprestado e os pagamentos. Uma pessoa que usa o app te convidou para acompanhar, no seu celular, o que foi anotado entre vocês.
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:24px 40px 0">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#F1F3F4" style="width:100%;background:#F1F3F4;border-radius:16px;table-layout:fixed">
              <tr>
                <td style="padding:20px 30px 6px;font-family:Helvetica,Arial,sans-serif;font-size:13px;font-weight:bold;line-height:16px;mso-line-height-rule:exactly;letter-spacing:.5px;color:#5F6368;text-align:left">QUEM CONVIDOU</td>
              </tr>
              <tr>
                <td style="padding:0 30px;font-family:Helvetica,Arial,sans-serif;font-size:20px;font-weight:bold;line-height:26px;mso-line-height-rule:exactly;color:#000000;text-align:left;word-wrap:break-word;overflow-wrap:anywhere;word-break:break-word">[[nome_quem_convidou]]</td>
              </tr>
              <tr>
                <td style="padding:8px 30px 20px;font-family:Helvetica,Arial,sans-serif;font-size:14px;line-height:20px;mso-line-height-rule:exactly;color:#5F6368;text-align:left">É o nome que a pessoa escreveu na conta dela. O Me Deve não confere esse nome.</td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:24px 70px 0;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000;text-align:left">
            Por segurança, este e-mail não mostra nenhum valor nem detalhe. Você só vê o convite depois de entrar no app.<br><br><strong>Como funciona:</strong>
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:20px 40px 0">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width:100%">
              <tr>
                <td width="78" align="center" valign="middle" style="width:78px">
                  <table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td width="50" height="50" align="center" valign="middle" bgcolor="#E6F4EA" style="width:50px;height:50px;background:#E6F4EA;border-radius:25px;font-family:Helvetica,Arial,sans-serif;font-size:20px;font-weight:bold;line-height:50px;mso-line-height-rule:exactly;color:#197A34">1</td></tr></table>
                </td>
                <td valign="middle" style="padding:10px;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000"><strong>Toque no botão pelo celular Android.</strong> Ele abre o app Me Deve ou, se você ainda não tiver o app, a Google Play.</td>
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
                <td valign="middle" style="padding:10px;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000"><strong>Entre ou crie sua conta com este e-mail</strong>, <span style="word-break:break-all">[[email_convidado]]</span>. Só a conta deste e-mail pode aceitar. O convite abre logo depois, sem precisar voltar aqui.</td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:20px 40px 0">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="width:100%">
              <tr>
                <td width="78" align="center" valign="middle" style="width:78px">
                  <table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td width="50" height="50" align="center" valign="middle" bgcolor="#E6F4EA" style="width:50px;height:50px;background:#E6F4EA;border-radius:25px;font-family:Helvetica,Arial,sans-serif;font-size:20px;font-weight:bold;line-height:50px;mso-line-height-rule:exactly;color:#197A34">3</td></tr></table>
                </td>
                <td valign="middle" style="padding:10px;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000"><strong>Veja o convite e decida.</strong> Se aceitar, você só acompanha: não anota nem muda nada, e pode sair quando quiser.</td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td align="center" bgcolor="#FFFFFF" style="background:#FFFFFF;padding:40px 20px 16px">
            <table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center" style="margin:0 auto;border-collapse:separate">
              <tr>
                <td align="center" bgcolor="#197A34" style="background:#197A34;border-radius:100px;padding:18px 30px;mso-padding-alt:18px 30px">
                  <a href="[[link]]" target="_blank" style="display:inline-block;font-family:Helvetica,Arial,sans-serif;font-size:18px;font-weight:bold;line-height:120%;color:#FFFFFF;text-decoration:none">Ver o convite no app&nbsp;&nbsp;➔</a>
                </td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td align="center" bgcolor="#FFFFFF" style="background:#FFFFFF;padding:0 40px 40px;font-family:Helvetica,Arial,sans-serif;font-size:15px;line-height:20px;mso-line-height-rule:exactly;color:#5F6368;text-align:center">O link vale até <strong style="color:#000000">[[data_validade]]</strong> e só funciona uma vez.<br>Por enquanto, o convite só pode ser aceito no app para Android.</td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:0 70px 40px;font-family:Helvetica,Arial,sans-serif;font-size:18px;line-height:24px;mso-line-height-rule:exactly;color:#000000;text-align:left">
            <strong>Não esperava este convite?</strong><br>O endereço pode ter sido digitado errado. Pode ignorar este e-mail: nada acontece se você não abrir o link, e o convite expira sozinho.<br><br>O Me Deve nunca pede senha, código, dados de banco ou pagamento por convite. Se o nome em "Quem convidou" falar de banco, bloqueio ou cobrança, não é do Me Deve: ignore.
          </td>
        </tr>
        <tr>
          <td bgcolor="#FFFFFF" style="background:#FFFFFF;padding:0 70px 50px;font-family:Helvetica,Arial,sans-serif;font-size:14px;line-height:20px;mso-line-height-rule:exactly;color:#5F6368;text-align:left">
            O botão não funcionou? Abra este endereço no seu celular Android:<br><a href="[[link]]" target="_blank" style="color:#197A34;text-decoration:underline;word-break:break-all">[[link]]</a>
          </td>
        </tr>
        <tr>
          <td bgcolor="#191919" style="background:#191919;padding:60px 34px 30px;font-family:Helvetica,Arial,sans-serif;font-size:25px;font-weight:bold;line-height:35px;mso-line-height-rule:exactly;color:#EFEFEF;text-align:left">Abraços,<br>Equipe Me Deve</td>
        </tr>
        <tr>
          <td bgcolor="#191919" style="background:#191919;padding:0 34px 60px;font-family:Helvetica,Arial,sans-serif;font-size:15px;font-weight:bold;line-height:20px;mso-line-height-rule:exactly;color:#EFEFEF;text-align:left">
            Você recebeu este e-mail porque alguém digitou este endereço no Me Deve. Ele não te inscreve em nada.<br><br>Dúvidas? Escreva para <a href="mailto:[[contato]]" style="color:#EFEFEF;text-decoration:underline">[[contato]]</a>.<br><br>A gente nunca pede sua senha nem códigos por e-mail, telefone ou mensagem.[[empresa]]
          </td>
        </tr>
      </table>
    </td>
  </tr>
</table>
</body>
</html>
"""
