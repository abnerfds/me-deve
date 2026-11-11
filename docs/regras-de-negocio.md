# Regras de negócio — Me Deve

Especificação oficial. Derivada de `design/Me Deve.dc.html` e de `docs/estrategia-de-testes.html`.
Toda regra tem identificador `RN-xxx` e **pelo menos um teste automatizado que a referencia pelo id**.

O backend é a autoridade: valida tudo. O app espelha as validações apenas para dar boa experiência —
nenhuma regra vive só no frontend.

---

## 1. Entidades

### 1.1 Usuário

| Campo | Tipo | Limites |
|---|---|---|
| `id` | UUID | gerado pelo servidor |
| `nome` | texto | 1–60 caracteres após `strip`; não pode ficar vazio |
| `email` | texto | formato válido, normalizado para minúsculas, único |
| `senha_hash` | texto | Argon2id; a senha em claro nunca é persistida nem registrada em log |
| `lembrete_atraso` | booleano | padrão `true` |
| `lembrete_diario` | booleano | padrão `false` |
| `tema` | texto | `sistema` · `claro` · `escuro`; padrão `sistema` |
| `criado_em` | timestamptz | |

**RN-001** — `email` é único entre usuários não excluídos. Cadastro com e-mail já existente
responde `409` e o app mostra "Esse e-mail já tem conta · Entrar" (tela `11b`).

**RN-002** — `nome` é obrigatório, 1–60 caracteres depois de remover espaços das pontas.

**RN-003** — `email` é normalizado para minúsculas e sem espaços nas pontas antes de gravar e antes
de comparar no login. `Marina@Gmail.com` e `marina@gmail.com` são a mesma conta.

**RN-004** — senha tem no mínimo 8 caracteres (telas `8b`, `9a`). Máximo de 128, para limitar o custo
do hash. Hash com Argon2id; comparação sempre em tempo constante.

### 1.2 Devedor

| Campo | Tipo | Limites |
|---|---|---|
| `id` | UUID | |
| `usuario_id` | UUID | dono |
| `nome` | texto | 1–60 caracteres após `strip` |
| `criado_em` | timestamptz | |

**RN-010** — um card na lista é uma pessoa, não uma dívida (`7a`, `7b`). Todas as dívidas da mesma
pessoa ficam sob o mesmo devedor.

**RN-011** — o nome do devedor é único por usuário. A comparação usa `casefold` sobre o nome com
os espaços colapsados (`normalizar_nome_para_comparacao`): "  Carlos  Silva " e "carlos silva" são
a mesma pessoa. Criar dívida para um nome que já existe anexa ao devedor existente e o app
mostra o aviso de `7a` ("O Carlos já te deve...").

### 1.3 Dívida

| Campo | Tipo | Limites |
|---|---|---|
| `id` | UUID | |
| `devedor_id` | UUID | |
| `valor_centavos` | inteiro | `> 0`, máximo 99_999_999 (R$ 999.999,99) |
| `descricao` | texto \| nulo | 0–120 caracteres; o campo "Observação" de `1g` |
| `criada_em` | timestamptz | desempata a ordem do rateio (RN-081) |
| `emprestado_em` | date | não pode ser futura |
| `vence_em` | date \| nulo | opcional ("Vai pagar até"); se presente, `>= emprestado_em` |
| `quitada_em` | date \| nulo | derivada do último pagamento válido |

**RN-020** — **dinheiro é sempre inteiro em centavos**, do Postgres ao Dart. `float` é proibido em
qualquer camada. Entrada do usuário em reais é convertida na fronteira e nunca circula como decimal.

**RN-021** — `valor_centavos` é estritamente positivo. Zero e negativo são rejeitados com `422`.

**RN-022** — `emprestado_em` não pode estar no futuro (não se empresta amanhã). Data de hoje é
válida — é o padrão da tela `1g` ("Hoje, 27/08").

**RN-023** — quando `vence_em` existe, precisa ser maior ou igual a `emprestado_em`.

**RN-024** — a observação tem no máximo 120 caracteres. Vazia ou só com espaços é gravada como
nula, e o campo volta a ser o link "+ Adicionar observação" de `1g`.

### 1.4 Pagamento

| Campo | Tipo | Limites |
|---|---|---|
| `id` | UUID | |
| `divida_id` | UUID | |
| `valor_centavos` | inteiro | `> 0` |
| `pago_em` | date | não pode ser futura, nem anterior a `emprestado_em` da dívida |
| `criado_em` | timestamptz | |
| `desfeito_em` | timestamptz \| nulo | pagamento desfeito não conta em nenhum cálculo |

**RN-030** — um pagamento nunca pode exceder o saldo em aberto da dívida. Excesso responde `422` com
a mensagem de `12d`: "Maior que os R$ {saldo} em aberto — confere o valor?".

**RN-031** — `pago_em` não pode ser futura nem anterior ao `emprestado_em` da dívida.

**RN-032** — pagamento desfeito (`desfeito_em` preenchido) é ignorado em todo cálculo de saldo,
total recebido, percentual e status. Não é apagado: o histórico permanece auditável.

---

## 2. Cálculos

Todos operam sobre inteiros. Divisão só aparece no cálculo de percentual, com regra de arredondamento
explícita.

**RN-040** — `total_pago(divida)` = soma de `valor_centavos` dos pagamentos com `desfeito_em IS NULL`.

**RN-041** — `saldo(divida)` = `valor_centavos - total_pago(divida)`. Invariante:
`0 <= saldo <= valor_centavos`, **verificado na construção do modelo**. Uma dívida sobrepaga não
pode ser montada: sem essa trava ela ficaria com saldo negativo, nunca quitada (RN-050 compara com
zero) e eternamente atrasada na lista.

**RN-042** — `percentual_pago(divida)` = `round(total_pago * 100 / valor_centavos)` com
**arredondamento meio-para-cima** (`ROUND_HALF_UP`), calculado em inteiros. Nunca `float`.
O domínio é **não negativo** — "quanto já foi pago" nunca é negativo. A fórmula inteira usada é
`floor(x + 1/2)`, que só coincide com `ROUND_HALF_UP` aí; parte negativa é recusada em vez de
devolver um número errado em silêncio.
Confere com o cenário canônico: 140 de 300 = 46,67% exibido como **47%**.

**RN-043** — quando `valor_centavos` é zero o percentual é indefinido; como RN-021 proíbe zero,
esse caso não pode existir e é testado como invariante.

**RN-044** — para um devedor: `total_emprestado` = soma dos `valor_centavos` de todas as dívidas;
`total_pago` = soma dos pagamentos válidos; `total_aberto` = soma dos saldos das dívidas **não quitadas**.

**RN-045** — "Ainda tenho a receber" do Início (`5a`) = soma de `total_aberto` de todos os devedores
do usuário. No cenário canônico: R$ 1.240,00.

**RN-046** — o valor grande à direita do card (`5b`) é o **saldo**, não o valor emprestado. O
percentual e o "Pago: R$ X" referem-se ao **valor original**. Carlos: emprestou 600, pagou 150,
o card mostra R$ 450,00 e "Pago: R$ 150,00 (25%)".

---

## 3. Máquina de estados da dívida

Estados: `em_dia`, `atrasada`, `quitada`.

**RN-050** — `quitada` quando `saldo == 0`. É o único estado terminal por valor.

**RN-051** — não quitada e (`vence_em` é nulo **ou** `vence_em >= hoje`) ⇒ `em_dia`.

**RN-052** — não quitada e `vence_em < hoje` ⇒ `atrasada`.

**RN-053** — dívida sem `vence_em` **nunca** fica atrasada, por mais antiga que seja.

### Transições

| De | Para | Disparo |
|---|---|---|
| `em_dia` | `atrasada` | passagem do tempo (`hoje` ultrapassa `vence_em`) |
| `em_dia` | `quitada` | pagamento que zera o saldo, ou "Marcar como quitado" |
| `atrasada` | `quitada` | idem |
| `atrasada` | `em_dia` | edição que adia `vence_em` para hoje ou depois |
| `quitada` | `em_dia` / `atrasada` | desfazer o pagamento que quitou, ou aumentar o valor da dívida |

**RN-054** — a transição para `atrasada` é derivada da data corrente na leitura, **nunca** gravada por
um job. Não existe estado persistido que possa ficar defasado.

**RN-055** — "Marcar como quitado" (`1h`) encerra a dívida com o que já foi pago: cria um pagamento
de ajuste no valor exato do saldo (`valor_para_quitar`), com `pago_em = hoje`. Isso mantém RN-041 verdadeiro e deixa o
encerramento visível no histórico. Desfazer esse pagamento reabre a dívida.

**RN-056** — "Marcar tudo como quitado" (`7b`) aplica RN-055 a cada dívida aberta do devedor,
em uma única transação: ou todas encerram, ou nenhuma.

---

## 4. Datas e tempo

**RN-060** — o fuso de referência é **America/São_Paulo**. "Hoje" é o dia civil nesse fuso, não UTC.

**RN-061** — o tempo é **injetado** no domínio (um relógio como dependência). `datetime.now()` é
proibido fora da fronteira de composição.

**RN-062** — `dias_de_atraso(divida, hoje)` = `(hoje - vence_em).days` quando o estado é `atrasada`,
senão `0`. Carlos, vencimento 15/08 e hoje 27/08, dá **12 dias** — o número de `5a` e `1h`.

**RN-063** — o dia vira à meia-noite de São Paulo. Uma dívida que vence em 15/08 está `em_dia`
até 23:59:59 de 15/08 e `atrasada` a partir de 00:00:00 de 16/08.

---

## 5. Ordenação e paginação da lista

**RN-070** — a lista do Início traz **só devedores com saldo em aberto**. Quem zerou vai para
"Quitados" (`11c`).

**RN-071** — ordem: **atrasados primeiro**, depois por data do próximo vencimento crescente.
Devedores sem nenhum vencimento definido vêm por último. Entre iguais, ordena pela data do
**empréstimo aberto mais antigo** — é o que o card mostra, então é o que o usuário consegue
prever —, depois por `criado_em` e por `id`, para que a ordem seja total e estável entre
requisições. No cenário canônico isso produz exatamente a ordem desenhada em `5a`:
Carlos (atrasado), Ana (14/07), João (20/07), Mariana (10/08).

**RN-072** — página de **30 devedores**, com paginação por cursor ao chegar no fim (`12f`).
O cursor guarda a **chave de ordenação inteira**, não o id. Cursor por id tem um buraco silencioso:
se aquele devedor sair da lista entre duas páginas (quitou, RN-070), a paginação encerraria sem
avisar e esconderia todo o resto.

---

## 6. Rateio de pagamento entre dívidas

**RN-080** — quando o devedor tem uma única dívida aberta, o pagamento vai inteiro para ela e a tela
é o modal simples de `1i`.

**RN-081** — com 2 ou mais dívidas abertas, a tela `7c` oferece escolha. O padrão pré-selecionado é
**"mais antiga primeiro"**: ordena as dívidas abertas pela chave `(emprestado_em, criada_em, id)`
— total e estável — e consome o saldo de cada uma até esgotar o valor pago.

**RN-082** — o rateio gera **um pagamento por dívida atingida**, não um pagamento agregado. Cada um
respeita RN-030 individualmente.

**RN-083** — o total rateado é exatamente o valor informado: `soma(pagamentos gerados) == valor_pago`.
É o invariante central da propriedade testada com Hypothesis.

**RN-084** — pagamento maior que o total em aberto do devedor é rejeitado com `422` (RN-030 aplicada
ao agregado).

**RN-085** — quando o usuário escolhe uma dívida específica, o valor vai inteiro para ela e RN-030
vale contra o saldo daquela dívida.

---

## 7. Propriedade e permissão

**RN-090** — todo recurso pertence a exatamente um usuário, pela cadeia
`pagamento → dívida → devedor → usuário`.

**RN-091** — acessar recurso de outro usuário responde **404, nunca 403**. `403` confirmaria que o
recurso existe. Vale para toda rota que recebe id de recurso, sem exceção.

**RN-092** — excluir a conta (`9c`) apaga em cascata devedores, dívidas, pagamentos, conversas com o
Téo e sessões. É irreversível e exige a senha atual no mesmo pedido.

**RN-093** — a exclusão de conta é permitida mesmo com assinatura Pro ativa, e a API cancela a
renovação no Google Play **antes** de apagar — sem a conta, ninguém mais saberia da assinatura e o
Google seguiria cobrando. Vale para toda assinatura que o Google não deu por encerrada, vencida ou
não: a suspensa por falta de pagamento volta a cobrar. Google fora do ar responde 503 e nada é
apagado; recusa do Google ao cancelar só libera a exclusão se ele confirmar que a compra acabou
ou que a renovação já está desligada (`9c`, `/excluir-conta`).

---

## 8. Autenticação e sessão

**RN-100** — login responde com par de tokens: acesso (curto, 15 minutos) e renovação (longo, 60 dias).

**RN-101** — credencial inválida responde `401` com a mesma mensagem para e-mail inexistente e para
senha errada. O tempo de resposta não distingue os dois casos (hash é calculado mesmo quando o
usuário não existe), para não vazar quais e-mails têm conta.

**RN-102** — token de acesso expirado responde `401`; o app renova com o token de renovação sem
derrubar o usuário (jornada "Sessão" da estratégia de testes).

**RN-103** — "Esqueci minha senha" (`11e`) responde **sempre `202`**, exista ou não a conta — a tela
sempre vira "Link enviado". Não vaza quais e-mails estão cadastrados.

**RN-104** — o token de redefinição vale por 60 minutos, é de uso único e é invalidado quando a senha
muda por qualquer caminho.

**RN-105** — alterar a senha (`9a`) exige a senha atual e invalida todos os tokens de renovação
existentes.

**RN-106** — na web, o token de renovação nunca chega ao JavaScript: vai num cookie `HttpOnly`,
`Secure`, `SameSite=Strict`, preso a `/auth/web`, e nunca no corpo da resposta. O de acesso fica só
na memória da aba. As portas de entrada da web dividem o teto de tentativas com as do app (RN-165).

---

## 9. Validação dos formulários

Erro aparece **embaixo do campo, no envio — nunca enquanto digita** (`11b`).

| Tela | Campo | Regra | Mensagem |
|---|---|---|---|
| `1c` | nome | RN-002 | "Digite seu nome" |
| `8a` | e-mail | formato | "Digite um e-mail válido" |
| `8a` | e-mail | RN-001 | "Esse e-mail já tem conta · Entrar" |
| `8b` | senha | RN-004 | "A senha precisa ter pelo menos 8 caracteres" |
| `8c` | senha | RN-101 | "Senha incorreta · Esqueci minha senha" |
| `1g` | nome | RN-002 | "Digite o nome de quem pegou emprestado" |
| `1g` | valor | RN-021 | "Digite um valor maior que zero" |
| `1g` | emprestado em | RN-022 | "A data não pode estar no futuro" |
| `1g` | vai pagar até | RN-023 | "A data de pagamento não pode ser antes do empréstimo" |
| `1i`/`7c` | valor | RN-030 | "Maior que os R$ {saldo} em aberto — confere o valor?" |
| `11d` | valor | RN-110 | "Já recebeu R$ {pago} desta dívida" |
| `9a` | senha atual | RN-105 | "Senha incorreta" |
| `9c` | senha | RN-092 | "Senha incorreta" |

**RN-110** — editar uma dívida (`11d`) para um valor **menor que o total já pago** é rejeitado com
`422` e a mensagem "Já recebeu R$ {pago} desta dívida". Igual ao total pago é aceito: a dívida passa
a `quitada`.

**RN-111** — a dívida pode mudar de pessoa (`11d`: "Trocar"). A dívida vai inteira, com os
pagamentos dela; a pessoa de destino é conferida contra a conta de quem pede, como qualquer outro
recurso (RN-090). Levar a **última** dívida de alguém apaga a pessoa de origem junto — sem isso
ela ficaria fora da lista e fora dos quitados, sem caminho nenhum para ser removida, já que o
único jeito de apagar uma pessoa é apagar a última dívida dela.

**RN-112** — renomear a pessoa (`4e`: "corrige o nome em todas as dívidas dela") muda o nome num
lugar só, e vale para tudo que é dela. Renomear para um nome que já é de outra pessoa da mesma
conta é recusado com `422` e "Você já tem uma pessoa chamada {nome}" — juntar duas pessoas apagaria
a fronteira entre duas histórias de dívida sem ninguém ter pedido.

**RN-113** — editar um pagamento (`11d`, na própria linha) para um valor que passe do total da
dívida é recusado com `422` e "Isso passa do total da dívida". As datas seguem RN-031.

A conta é feita sobre o **conjunto** que a tela confirma de uma vez: `11d` tem um ponto de
confirmação só, e o pagamento vai no mesmo pedido da dívida (`PATCH /dividas/{id}`, campo
`pagamento`). Julgar cada um contra o estado que o outro ainda não mudou recusava as duas
combinações legítimas da tela — subir a dívida e o pagamento juntos, e baixar os dois juntos. Por
isso RN-110 e RN-113 são conferidas na mesma passagem, com os números como eles vão ficar, e
**antes** de escrever: gravar primeiro deixaria a dívida um instante fora de RN-041.

**RN-114** — remover um pagamento (`11d`: "Remover") apaga a linha do histórico, sem volta. É
diferente de desfazer (RN-032), que marca e mantém: aqui a pessoa está dizendo que o pagamento
nunca existiu, e um registro errado no histórico é pior que um a menos.

**RN-115** — todo pagamento guarda quem o registrou: `manual` ou `teo`. `11d` escreve "pelo Téo"
na linha do que veio da voz, porque um valor que a pessoa não reconhece é diferente de um que o Téo
ouviu errado. O que ela mesma lançou não leva marca: "à mão" em toda linha era o padrão escrito, e
empurrava a data para fora da largura ("05/05…") — o dado que se vem conferir ali (`28a`).

---

## 10. Desfazer

**RN-120** — ações reversíveis executam direto e ficam desfazíveis por **5 minutos** (`12f`):
registrar pagamento, marcar como quitada, editar vencimento, ligar/desligar lembrete.

**RN-121** — cada ação reversível grava uma entrada de journal com o que é preciso para reverter.
Desfazer depois de 5 minutos responde `410`.

**RN-122** — desfazer é idempotente: a segunda chamada sobre a mesma entrada responde `410`.

**RN-200** — editar o valor ou a data de um pagamento ainda desfazível **encerra** o desfazer dele
(`52f`): a edição já é a correção, e "desfazer" ficaria ambíguo — a edição ou o pagamento? Remover
o pagamento (RN-114) também encerra: não sobra o que desfazer. Encerra a
entrada inteira (um pagamento rateado entre duas dívidas, ou a quitação, não se desfaz pela metade),
e o desfazer dela passa a responder `410`. Salvar sem mudar nada não encerra.

**RN-201** — a quitação ("Marcar como quitado", ou uma dívida só pelo ⋯) é **uma** ação e se desfaz
inteira, por um cartão no detalhe da pessoa (`52h`, `52i`). Os pagamentos que ela cria ficam
marcados como de quitação ("09/11 · quitação") e não ganham o desfazer de pagamento (`52c`): um
desfazer por bloco faria parecer que desfaz só aquele valor. Em Quitados, o cartão só aparece
quando a quitação fez a pessoa entrar lá (`52k`); duas quitações da mesma pessoa dentro da janela
têm um cartão só, o da mais recente.

**RN-123** — apagar dívida e excluir conta **não** são desfazíveis; exigem a confirmação destrutiva
que nomeia a perda (`4c`, `9c`).

---

## 11. Resumo (`1k`, refeito em `26a`)

**RN-130** — "Recebi em {mês}" = soma dos pagamentos válidos com `pago_em` dentro do mês corrente
em São Paulo. Cenário canônico: R$ 320 em agosto.

**RN-131** — "melhor mês" é verdadeiro quando o mês corrente tem o maior total recebido de toda a
série. Empate conta como melhor mês.

**RN-132** — "Devedores ativos" = devedores com saldo em aberto. "N atrasado" = quantos deles têm
ao menos uma dívida atrasada.

**RN-133** — "% recebido" = `round(total_recebido * 100 / total_emprestado)`, mesma regra de RN-042.
Cenário canônico: 760 de 2.000 = **38%**.

**RN-134** — o gráfico "Recebi por mês" mostra os **6 últimos meses**, incluindo o corrente, com
meses sem recebimento aparecendo com zero.

**RN-135** — na visão geral do Resumo (`26a`) o **centavo não aparece**: "R$ 1.008.800", e não
"R$ 1.008.800,00". Vale para os três valores da legenda da rosca, para o valor de cada atrasado e
para o número em cima de cada barra. O corte é para baixo — a tela nunca mostra mais dinheiro do
que existe —, e o centavo exato continua no detalhe da pessoa, que é onde ele importa. A razão é
de espaço: com o rótulo na mesma linha, um valor de sete dígitos era truncado ("R$ 1.008.8…"), e
o centavo sozinho devolve três caracteres.

Com uma faixa de exceção: entre um centavo e noventa e nove, o corte devolveria "R$ 0" — e aí a
tela passa a mostrar **menos** do que existe, que é o mesmo defeito pelo outro lado. Quem deve
R$ 0,99 e está 122 dias atrasado apareceria com "R$ 0" na linha em negrito do card de atrasados.
Abaixo de um real o valor sai inteiro, e ele cabe justamente por ser curto.

**RN-136** — no Resumo (`45a`), só é tocável o que leva a algum lugar: a linha vermelha de atraso
abre o Início já no chip "Atrasados"; cada linha do extrato abre a dívida da pessoa; os chips de
mês e as barras do gráfico escolhem o mês. O total e os números do mês ficam **sem toque**: bloco
que parece tocável e não faz nada é pior que bloco parado.

---

## 12. Assinatura Pro

**RN-140** — a validação do token de compra do Google Play acontece **só no servidor**. O cliente
nunca decide se é Pro. A compra é aberta em nome da conta do Me Deve (`obfuscatedAccountId`), e o
servidor a recusa para qualquer outra (`campo: "conta"`) — a recusa que o app não confirma ao
Play, para quem pagou continuar com o reembolso automático.

**RN-141** — `pro_ate` guarda o fim do período pago. É Pro quando `pro_ate > agora`. Vencido o
período (ou em carência, RN-143), o servidor pergunta de novo ao Google — que renova e cobra no
vencimento — antes de responder qualquer rota autenticada: a cada minuto na primeira hora depois
do vencimento, a cada 15 minutos depois disso, e nunca para a assinatura que o Google deu por
encerrada (expirada, ou 410). Pedidos simultâneos: um reserva a pergunta, os outros respondem com
o que o servidor já sabia.

**RN-142** — cancelou? O Pro segue até o fim do período já pago (`12b`). O servidor guarda o
cancelamento que o Google informa, e `12b` troca "Próxima cobrança DD/MM · cancele quando quiser"
por "Pro até DD/MM · não renova". Reativar no Play volta ao texto da cobrança.

**RN-143** — estado de carência (cobrança falhou): benefícios seguem ativos por até 7 dias, com a
faixa âmbar de `12b`.

**RN-144** — sem Pro, o Téo dá **3 comandos grátis por dia**, contados no fuso de São Paulo, com o
contador zerando à meia-noite. O 4º comando responde `402` e o app abre o convite de `4f`.

**RN-145** — exportar PDF/CSV é recurso Pro. Sem Pro responde `402`. A prévia (RN-177) não: ela
só conta o que a pessoa já vê na lista, e é ela que mostra a quem não assina o que sairia. Cada
exportação que **terminou** é registrada, e `12b` mostra quantas saíram no mês corrente, no fuso de São Paulo —
o desenho pede ali um dado real da conta, e não uma frase fixa. Uma exportação que falhou no meio
não conta: o número na tela desmentiria o que a pessoa recebeu.

**RN-146** — os dois interruptores de `1l` valem juntos: sem "avisar quando alguém atrasar" não
há lembrete nenhum; com ele e sem "lembrar todo dia", o aviso sai uma vez e não se repete.

**RN-147** — o lembrete só existe se houver alguém atrasado, e sai às 9h no fuso de São Paulo.
Com uma pessoa, o texto traz o primeiro nome; com mais de uma, só a contagem — a tela de bloqueio
é pública, e nome de devedor ali é constrangimento.

**RN-148** — enquanto não houver FCM, o lembrete é **local**, reagendado a cada abertura a partir
da lista. O servidor é quem sabe quem atrasou a qualquer hora; com o projeto do Firebase, o
lembrete passa a vir de lá.

Ligar um dos dois interruptores pede a permissão de notificação **antes** de salvar: recusada,
nada muda e o aviso de `1l` diz onde liberar. Com a notificação bloqueada no celular, os
interruptores aparecem desligados, mesmo com a conta pedindo lembrete.

**RN-149** — a aparência de `16d` (`sistema`, `claro`, `escuro`) vive **na conta**, não no
aparelho: entrar em outro aparelho traz a pele escolhida, e reinstalar o app não devolve o tema do
sistema. Valor fora dos três é recusado, no servidor e no banco. Trocar de tema **não** entra no
journal: desfazer existe para o que a pessoa não vê acontecer, e o tema muda a tela inteira na
hora.

---

## 13. Anúncios

**RN-150** — anúncios só em Início e Resumo. Nunca em cadastro, pagamento, estado vazio, erro ou
detalhe.

**RN-151** — o intersticial aparece no máximo a cada **3 pagamentos** registrados, **depois** de
confirmar, nunca antes de uma ação e nunca no primeiro uso. O contador é local ao aparelho.

**RN-152** — assinante Pro não vê nenhum anúncio.

**RN-153** — assinante Pro também tem teto no Téo: **100 mensagens por dia** (ajustável em
`COMANDOS_DO_TEO_PRO_POR_DIA`, na VM), no mesmo contador diário de RN-144. Cada mensagem é uma
chamada paga ao modelo. Passado o teto, a resposta é `422` com a regra RN-153 — e não a RN-144,
que abriria o convite para assinar a quem já assina —, e o app a mostra como fala do Téo.

**RN-154** — o Play avisa o servidor na hora (RTDN, via Pub/Sub). Reembolso com corte de acesso
(`SUBSCRIPTION_REVOKED`, ou compra de assinatura anulada) acaba com o Pro **no momento do aviso**
e encerra a assinatura. Qualquer outro aviso faz o servidor reconferir a compra com o Google. Só
avisos com o token OIDC da conta de serviço e da audiência configuradas são aceitos.

---

## 14. Comportamento de erro

**RN-160** — falha de servidor mostra `1m`: "Não conseguimos falar com a nuvem agora. Suas anotações
estão salvas lá — nada se perdeu."

**RN-161** — **sem internet é diferente de servidor fora**: "Você está sem internet. Suas anotações
continuam salvas — a gente sincroniza quando voltar." (`12f`)

**RN-162** — "Falar com o suporte" aparece a partir da **2ª falha seguida** (`1m`).

**RN-163** — toda tela que lê dado da nuvem tem estado de carregamento (`11a`). Ações em botão
mostram spinner ao lado do rótulo, nunca tela cheia.

**RN-164** — nenhuma resposta de erro da API inclui senha, hash, token ou dado de outro usuário.
O token de redefinição viaja no **fragmento** da URL (`#t=…`), que o navegador não envia ao
servidor: na query ele apareceria em texto puro no log de acesso.

**RN-165** — tentar entrar, pedir link de senha ou redefinir tem limite por origem: passando do
teto na janela, a API responde `429` com "Muitas tentativas. Espere um pouco e tente de novo."
Senha curta (RN-004) sem limite é senha adivinhada, e cada tentativa custa um Argon2
inteiro de CPU — o que faz do próprio login um alvo de negação de serviço. Entrar com a senha
certa tira da conta só as tentativas feitas contra aquele e-mail; as feitas contra outros e-mails
continuam contando.

---

## 15. Téo (agente)

**RN-170** — o loop de tool-use roda **no servidor**. A chave do provedor nunca chega ao cliente.

**RN-171** — padrão de duas fases: para criar, editar e apagar, a tool devolve apenas uma **proposta
estruturada**. A execução acontece quando o usuário toca no card de confirmação, por uma chamada
REST comum que não passa pelo modelo (`4b`, `4c`). Editar (valor, data do empréstimo, observação)
entra aqui porque, ao contrário do vencimento, não tem "Desfazer". A confirmação fica no histórico
marcada como feita: o modelo precisa saber que a dívida existe, ou "corrige" uma dívida anotada
criando outra igual.

**RN-172** — consequência de RN-171: nenhuma sequência de texto — inclusive um nome de devedor
malicioso — consegue apagar dados. É a defesa contra injeção de prompt.

**RN-173** — ações reversíveis do Téo executam direto e aparecem com "Desfazer" na conversa (RN-120).

**RN-174** — o Téo enxerga apenas os dados do usuário autenticado. Toda tool aplica RN-091.

**RN-175** — a exportação de `25b` é **geral**: sai de Ajustes, cobre todo mundo e o filtro
"Escolher pessoas" é que a estreita para uma pessoa só. O período escolhe as pessoas pela
**atividade** — empréstimo ou pagamento dentro dele. De quem entra, vêm as dívidas com atividade e
também as que estavam abertas no primeiro dia do período; a prévia, o PDF e a planilha contam
essa mesma seleção (RN-177). No **PDF**, cada dívida mostra só as
movimentações do período, e a que vem de antes abre com uma linha "Saldo anterior" no primeiro dia:
a coluna de saldo parte sempre de um número que o arquivo mostra, e o arquivo é a prova do acerto
entre duas pessoas. "Emprestado" e "Pago" contam o período; "Falta" e a situação são de hoje. A
**planilha (CSV)** segue `design/Relatorio CSV.dc.html`: uma linha por movimentação do período (Data,
Pessoa, Dívida, Tipo, Valor, Saldo da dívida, Vencimento, Situação), a mais antiga primeiro, com
valores sem "R$" para a planilha somar, ";" e UTF-8 com BOM. O "Saldo da dívida" desconta também o
que foi pago antes do período. A dívida aberta no primeiro dia abre, como no PDF, com uma linha de
Tipo "Saldo anterior" nesse dia: sem ela, a que não teve movimento entrava na prévia e sumia da
planilha.

**RN-176** — o recorte é validado antes de virar arquivo: período fora dos quatro de `25b`, "datas"
sem as duas datas, ou intervalo invertido são recusados com 422. Sem isso, um intervalo de trás
para frente devolveria um arquivo vazio, que se lê como "não há nada" em vez de "o pedido estava
errado".

**RN-177** — a frase de `25b` ("vai sair 1 planilha com 38 dívidas e 51 pagamentos") sai da
**mesma** seleção que gera o arquivo. E a prévia não conta relatório: ela é chamada a cada toque
nos filtros, e contada como exportação faria o "N relatórios gerados este mês" de `12b` subir
sozinho enquanto a pessoa ainda decidia o formato.

**RN-179** — dinheiro de **uma pessoa** sempre aparece com o centavo: lista, detalhe, formulário
e pagamento. "R$ 982.654,32" arredondado vira conta errada na cobrança. Um total somado — o herói
do Resumo, o "já recebi" do topo — não leva centavo: ali o número é grandeza, e o centavo de uma
soma de 36 dívidas não significa nada. A exceção é o valor abaixo de mil reais, que mantém o
centavo: sem ela "Recebi em setembro R$ 2,22" viraria "R$ 2" (`t27`).

**RN-180** — nome de pessoa e dinheiro nunca dividem a mesma linha. O nome ocupa a linha inteira e
o valor vai na de baixo, onde pode ser grande. Quem trunca é só o nome, e só quando passa da
largura toda: nenhum dado — valor, data, contagem — é cortado em lugar nenhum do app. Se faltar
largura, encurta-se o rótulo ou desce-se o valor de linha (`t27`, `28a`).

**RN-181** — o valor grande tem escada de tamanho: até seis dígitos 40, sete 34, oito ou mais 28,
com os centavos a 60% do tamanho, na mesma linha e sem quebra. A largura da tela não cresce, então
quem cede é o corpo do número — nunca a linha, que partiria o valor em dois (`t27`).

**RN-182** — os dois chips do topo do Início (`27a`) filtram a lista, e as contagens deles saem
sempre da lista **inteira**. Contadas sobre o recorte, mudariam a cada toque — "19 atrasados"
viraria "1 atrasado" depois de filtrar por atrasados, e a pessoa perderia a referência do que
tem. Filtro fora dos dois conhecidos é recusado: devolver a lista inteira faria a tela mentir
sobre o que está mostrando.

**RN-183** — o total do topo de Quitados (`27e`) sai **com** o centavo, e é somado sobre a lista
inteira. É a exceção declarada de RN-179: os outros totais somados são grandeza de leitura rápida
("já recebi R$ 19.498"), e este é conferência — a pessoa abre a tela para bater o que voltou
contra o que ela lembra ter recebido, e vinte centavos a menos ali viram uma pergunta. Quem soma e
quem escreve o número é o servidor: dinheiro tem uma formatação só (`t27`).

**RN-184** — o cartão de quem quitou não tem barra de progresso. Cem por cento em toda linha da
lista não informa nada, e o espaço vai para a observação, que ganha a linha inteira embaixo do
nome — é o único jeito de ela caber, porque o valor sempre compete pela direita. O avatar traz o
✓ no lugar da inicial e o valor sai em verde: verde é dinheiro que voltou, e esta é a única lista
em que **todo** valor é isso (`27e`).

**RN-178** — o nome do arquivo diz o recorte: `me-deve_2026-10-30.csv` (tudo, com o dia da
exportação), `me-deve_outubro-2026.csv`, `me-deve_2026.csv`, `me-deve_2026-09-01_a_2026-10-30.csv`,
e `me-deve_3-pessoas_…` quando há pessoas escolhidas. Quem recebe o arquivo meses depois sabe o que
tem dentro sem abrir.

---

## 16. Acompanhamento pelos dois lados

Quem emprestou anota tudo, como sempre. Quem deve passa a ver, no app dele, as dívidas e os
pagamentos que foram anotados para ele, sem registrar nada. Decidido pelo dono em 2026-11-09.

**RN-185** — o vínculo é por **devedor** (a pessoa, RN-010), não por dívida: vale para todas as
dívidas daquele devedor, inclusive as criadas depois. Um devedor tem no máximo uma conta
acompanhando; uma conta pode acompanhar devedores de várias pessoas.

**RN-186** — o convite sai por dois caminhos, que convivem:
- **por e-mail**: quem emprestou digita o e-mail exato de quem deve. Se existe conta com ele, o
  convite aparece nas notificações do app dessa conta; o e-mail com o link sai sempre, tenha conta
  ou não;
- **por link**: quem emprestou copia o link e manda por onde quiser.

Não há busca nem sugestão enquanto se digita, e não existe nome de usuário nesta versão.

**RN-187** — quem emprestou recebe **a mesma resposta** ao convidar por e-mail, exista conta com
ele ou não, e o estado do vínculo fica `convidado` até alguém aceitar: nem "não tem conta", nem
"recusou". Resposta diferente diria a qualquer um quais e-mails usam o Me Deve, o que RN-101 e
RN-103 escondem. Recusar some com o convite só para quem recusou; para quem emprestou, ele expira.

**RN-188** — o convite tem token de 32 bytes aleatórios, e o banco guarda só o hash sha256, como
o da redefinição de senha. Vale 7 dias e é de uso único. Cada devedor tem no máximo um convite
aberto: gerar outro invalida o anterior, e desvincular também. Como o servidor não guarda o
token, reenviar o e-mail ou compartilhar de novo gera um token novo, com a **mesma** validade, e o
link anterior para de funcionar onde quer que esteja (`47e`). O token viaja no **fragmento** da URL
(`#`), que não chega ao servidor nem ao log do nginx. O link do e-mail leva `e.` antes do token,
para o app saber, antes do login, que o convite veio por e-mail (`49c`); a API aceita o token com
ou sem a marca. Na página do link (`/convite`), o botão abre o app com o token no caminho
(`/convite/<token>`), porque a URL `intent://` usa o `#` para si.

**RN-189** — antes de aceitar, a pessoa vê só o nome da conta de quem convidou e quantas dívidas
são; nem o e-mail nem a notificação trazem valor, porque um e-mail digitado errado chega a um
estranho. O link aberto sem login não mostra nada. Quem não tem conta cria uma, e o convite espera
no aparelho até ela entrar.

**RN-190** — o convite por e-mail é **preso ao e-mail**: só a conta com aquele e-mail aceita. Como
o cadastro não verifica o e-mail, a conta precisa provar que o e-mail é dela antes de ver convites
nas notificações; quem aceita tocando no link do próprio e-mail já provou, e não refaz o passo. O
convite por link aceita qualquer conta logada. O código de confirmação tem 6 números, vale 15
minutos, é de uso único e morre depois de 5 erros (`48d`). Sai no máximo um por minuto e cinco por
dia por conta: como o cadastro não confere o e-mail, uma conta com o endereço de outra pessoa
mandaria um código por minuto para ela, assinado pelo Me Deve. Quem cria a conta pelo link do convite
por e-mail, com aquele mesmo e-mail, já sai com o e-mail confirmado (`49c`).

**RN-191** — o aceite é recusado com **a mesma resposta** quando o convite é expirado, já usado,
de devedor apagado, de outro e-mail ou do próprio usuário (quem emprestou não acompanha a si
mesmo). Prévia e aceite contam no teto de tentativas de RN-165. Convite por e-mail tem teto diário
por usuário, e reenviar conta nele; o link não manda e-mail e não conta. O app não mostra o
número do teto (`47i`): o Me Deve não pode virar disparador de e-mail.

**RN-192** — quem deve vê valor, data do empréstimo, prazo, status, saldo, percentual e os
pagamentos válidos. Pagamento desfeito não aparece (RN-032). **Não vê a observação nem o nome que
quem emprestou deu a ele**: os dois foram escritos como anotação particular. No lugar do nome vai
o nome da conta de quem emprestou. O e-mail não aparece para nenhum dos dois lados. A resposta de
quem deve tem esquema próprio, sem reaproveitar o do dono, para nenhum campo esquecido vazar.
Quem emprestou fica sabendo, antes de convidar, o que vai e o que não vai ser compartilhado.

**RN-193** — quem emprestou vê o estado do vínculo: `nenhum`, `convidado` ou `ativo`. Quando
ativo, vê também o nome da conta que aceitou, para perceber se o link caiu na mão errada. Quando o
convite expira, ou quando o vínculo acaba porque quem deve saiu ou excluiu a conta, o estado volta
a `nenhum` com a lembrança do que houve ("O último convite expirou em 16/11", "Carlos Henrique
Souza não acompanha mais desde 12/11"): o nome da conta fica guardado no devedor, porque a conta
pode não existir mais.

**RN-194** — só quem emprestou registra, edita, apaga ou desfaz. Para quem deve, toda rota de
escrita sobre aquela dívida continua respondendo **404** (RN-091). A leitura de quem deve sai de
rotas próprias (`/acompanhando`); nenhuma consulta do dono ganha um "ou quem acompanha", e a
cadeia de RN-090 não muda.

**RN-199** — do lado de quem deve, as dívidas se agrupam por **quem emprestou**, pelo nome da
conta dele. Se quem emprestou ligou a mesma conta a duas pessoas da lista dele, quem deve vê uma
linha só, com as dívidas das duas; do lado de quem emprestou, os dois vínculos seguem separados
(`47f`, `50a`). Quando quem deve sai, encerra **todos** os vínculos com aquela conta, porque ele
só vê uma linha (`50c`). Quando quem emprestou encerra só um, a linha fica e as dívidas daquela
pessoa somem sem aviso; o aviso de fim (RN-196) só sai quando não sobra vínculo nenhum (`50g`).

**RN-195** — os dois lados podem desvincular a qualquer momento. Desvincular não entra no journal
(RN-123) e não muda nenhum dado de quem emprestou.

**RN-196** — apagar o devedor, ou a conta de quem emprestou, faz o acompanhamento sumir para quem
deve. Quando quem deve exclui a conta, o vínculo volta a `nenhum` e as dívidas de quem emprestou
ficam intactas. Estende RN-092. Levar a última dívida da pessoa para outra ("Trocar", RN-111) também apaga a
pessoa, e conta igual. Quem deve fica sabendo do fim uma vez, na abertura seguinte, com o mesmo
texto para os três motivos (`50g`); a API informa os vínculos encerrados desde a última leitura.
Uma dívida apagada sozinha some sem aviso. Voltar a acompanhar quem emprestou tira a faixa dele.

**RN-197** — as notificações do app são lidas ao abrir; sem FCM, não há push. Nesta versão elas
só trazem convites. A dívida acompanhada não entra nos lembretes (RN-147), no Resumo, no CSV, no
PDF nem no Téo de quem deve.

**RN-198** — o acompanhamento é grátis para os dois lados. O convite é o que traz conta nova, e
cobrar por ele fecharia essa porta. "Eu devo" é parte do Início: sem Pro, leva a mesma faixa de
anúncio (RN-150, `50j`), e o estado vazio não leva.
