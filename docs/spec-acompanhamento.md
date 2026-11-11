# Spec — acompanhamento pelos dois lados (app)

Quem deve acompanha, só para ler, as dívidas e os pagamentos que quem emprestou anota. As regras
estão em `regras-de-negocio.md` (RN-185 a RN-199), e a API já está pronta. Esta spec cobre **o
que falta no app**, dividido em fatias. Cada fatia é entregue e testada no aparelho antes de a
próxima começar.

## Desenho congelado

Vale a versão **`1794268024-4d73`** do artifact `UGBAL7i6X2tJbV6KbzhS4g`
(`project/Me Deve App 3.dc.html`). O que o Claude Design mudar depois dela entra como item da
próxima versão. Nada muda dentro de uma fatia em andamento.

## Critério de pronto (vale para toda fatia)

1. **Desenho.** Cada tela da fatia segue o artboard da versão congelada, no claro. O escuro sai
   dos tokens (`16e`).
2. **Testes.** Cada tela tem teste de widget e golden. Os gates de 100% da API e do app ficam
   verdes.
3. **Revisão.** Os dois revisores rodam **uma vez** por fatia. Corrijo só o que quebra um item
   desta spec, ou o que for de segurança ou perda de dado. O resto vai para o backlog
   (`revisao-adversarial.md`) e não reabre a fatia.
4. **Claude Design.** Só recebe a pergunta que impede cumprir um item desta spec. Vai no máximo
   um prompt por fatia, com tudo junto, enviado depois que os dois revisores terminarem.
5. **Aparelho.** O cenário da fatia roda no A25 contra a API local.
6. **Entrega.** Commit local. O push espera o "pode".

## Fora do escopo desta versão

- Push (FCM): as notificações são lidas ao abrir o app.
- "Avisei que paguei".
- O "Eu devo" anotado pela própria pessoa (t51, item 14).
- Username.
- A versão web.

## Fatia 1 — quem emprestou convida (`47c` a `47i`)

Já feito: a linha de acompanhamento no detalhe (`47a`, `47b`, `47j`).

| Tela | O que entra |
|---|---|
| `47c` | Sheet "Convidar": o que a pessoa vai ver; convidar por e-mail ou pelo link |
| `47i` | Limite diário de e-mails atingido; o link continua disponível |
| `47d` | E-mail enviado: a resposta é a mesma exista conta ou não (RN-187) |
| `47e` | Convite pendente: reenviar, refazer o link ou cancelar |
| `47f` | Já acompanha: quem é a conta, e como parar |
| `47g` | Parar de compartilhar: confirmação |
| `47h` | Menu ⋯ do detalhe com o mesmo atalho |
| `47k` | Convidar com um convite já pendente: faixa com como foi e até quando vale; título fixo |
| `47l` | Menu ⋯: o subtítulo de cada estado |
| `47m` | "Também acompanha" com mais de uma pessoa |

`47k`, `47l` e `47m` são a resposta ao prompt único da fatia, na versão `1794272065-1f13`. O
resto dessa versão vale a partir da Fatia 2.

**Cenário no A25:** A convida pelo link e pelo e-mail, vê o convite pendente, reenvia e cancela.
Com B vinculado (pela API), vê "Já acompanha" e para de compartilhar.

## Fatia 2 — abrir o convite (`49a` a `49d`)

| Peça | O que entra |
|---|---|
| `49a` | O convite: de quem é, quantas dívidas, aceitar ou recusar |
| `49b` | Link aberto sem login: entrar |
| `49c` | Sem conta: cadastro com o convite guardado (armazenamento seguro), que reabre sozinho |
| `49d` | Convite que não funciona: uma tela só para os cinco motivos (RN-191) |
| Deep link | App Links para `medeve.atoslogos.com/convite` (`autoVerify`), `assetlinks.json` servido pela API e página de fallback que lê o fragmento e leva ao Play com o `referrer` |

**Cenário no A25:** o link aberto com conta leva a aceitar. Sem conta, leva ao cadastro, e o
convite abre em seguida. Um link usado ou expirado cai na `49d`.

## Fatia 3 — notificações e prova do e-mail (`48a` a `48e`)

| Tela | O que entra |
|---|---|
| `48a` | Início: sino com ponto âmbar no topo verde (a troca "Me devem · Eu devo" foi para a Fatia 4) |
| `48b` | Notificações com convite |
| `48c` | E-mail ainda não confirmado: a tela não diz se existe convite |
| `48d` | Provar o e-mail: código de 6 dígitos (RN-190) |
| `48e` | Notificações vazia |

**Cenário no A25:** B confirma o e-mail pelo código, vê o convite de A no sino e aceita.

`48f` (os estados do código: contagem, zero, erro e muitas tentativas) e `48g` (voltar antes de
um minuto) são a resposta ao prompt da fatia, na versão `1794357892-9292`, junto com o âmbar do
ponto (#F9AB00 com anel branco) e as linhas de "Antes" do `48b`. O quinto erro já derruba o código
na API, que responde sem `campo` quando não há o que redigitar.

## Fatia 4 — o lado de quem deve (`50a` a `50j`)

| Tela | O que entra |
|---|---|
| `50a` | "Eu devo": as dívidas anotadas por outras pessoas, agrupadas por quem emprestou (RN-199), e a troca "Me devem · Eu devo" do `48a`, que só tem para onde levar com o "Eu devo" pronto |
| `50b` | Detalhe só para ver: sem observação e sem apelido (RN-192) |
| `50c` | Sair do acompanhamento: confirmação |
| `50e` | "Eu devo" vazio |
| `50f` | Só dívidas quitadas |
| `50g` | O acompanhamento acabou do outro lado: faixa que aparece uma vez |
| `50h` | Detalhe aberto quando o acompanhamento acaba |
| `50i` | Quitadas, com dívidas ainda em aberto |
| `50j` | "Eu devo" para quem não é Pro, com o anúncio |

**Cenário no A25:** B vê as dívidas de A sem observação e sem apelido, vê um pagamento que A
anotou, sai do acompanhamento, e A vê a faixa do fim (`50g` do outro lado).

A resposta ao prompt da fatia, na mesma versão `1794357892-9292`: o `50b` vira o detalhe do
`27b`/`7b` peça por peça, o menu ⋯ ganha o `50d`, a lupa busca nesta metade (e some no `50e`), e
as quitadas do `50f` sempre contam os pagamentos.

## Fatia 5 — política e Play

A seção de privacidade em `/privacidade` e a Segurança dos dados no Play, cobrindo o que o
acompanhamento compartilha.

**Feita em 2026-11-10:** a seção "Acompanhar dívidas entre duas contas" em `/privacidade` (e o
Resend com o convite e o código), e o roteiro das três respostas da Segurança dos dados em
`lancamento.md` §1, passo 7. O preenchimento no Console é do dono.
