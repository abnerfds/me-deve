# Decisões

Tudo que foi decidido fora do que os documentos-fonte já diziam. Cada item traz o motivo, para
que dê para discordar com informação — e não só descobrir depois.

Fontes-mãe: `design/Me Deve.dc.html` (layout), `docs/estrategia-de-testes.html` (testes),
`docs/regras-de-negocio.md` (regras derivadas dos dois).

---

## Produto e plataforma

**Nome do pacote Android: `br.com.medeve.app`.** É permanente depois da primeira publicação na
Play Store. `br.com.medeve` é o domínio do produto; `app` separa o aplicativo de um eventual
serviço futuro no mesmo domínio.

**Tema escuro fora do v1.** Era decisão consciente registrada em `12f`, e **caiu** quando o
desenho ganhou o turno `t16` — veja "Tema escuro: a decisão anterior caiu", mais abaixo. Fica
aqui porque o registro é da decisão, não do estado.

**Fonte Figtree empacotada, não baixada em tempo de execução.** Cinco pesos estáticos (400, 500,
600, 700, 800) em `app/assets/fontes`. Baixar do Google Fonts na primeira abertura deixaria o
texto pular de fonte na tela e tornaria o golden test dependente de rede.

---

## Backend

**Python 3.13 fixado em `.python-version`.** O `uv` escolheria a versão mais nova disponível na
máquina; com o arquivo, CI e desenvolvimento rodam a mesma.

**Postgres `18.3-alpine3.23` nos testes.** É a mesma imagem que roda na VM do usuário,
confirmada por ele em 2026-08-28. O Testcontainers sobe um container próprio e descartável a
cada sessão de teste — nada encosta no banco compartilhado. Testar numa major e rodar em outra
devolveria exatamente a classe de bug que a suíte existe para pegar.

**Migrations escritas à mão, sem `--autogenerate`.** O Postgres é compartilhado com outra
aplicação e o usuário de banco restrito ao schema `medeve` ainda não existe. Enquanto não
existir, `--autogenerate` fica proibido — ele emite `DROP TABLE` para tudo que não reconhece.
O `compare_metadata` continua sendo usado **em leitura** no teste de deriva, que é seguro.

**A ordenação da lista acontece em Python, não em SQL.** O status da dívida é derivado da data
corrente (RN-054), o que tornaria a ordenação em SQL difícil de manter em sincronia com o
domínio. Um usuário tem dezenas de devedores, não milhões: carregar tudo e ordenar no domínio
mantém a regra num lugar só e testável sem banco.

**A ordem da lista usa a data do empréstimo antes de `criado_em`.** RN-071 dizia só `criado_em`.
Entre duas pessoas sem data combinada, o que o usuário vê no card é a data do empréstimo — então
é por ela que ele consegue prever a ordem. Também é o que reproduz exatamente `5a`.

**Formato único de erro (`ErroDaApi`).** O `HTTPValidationError` do FastAPI tem `loc` como
`anyOf[string, integer]`, e o gerador de client Dart produz código que não compila para esse
tipo. Em vez de contornar no cliente, unificamos: erro de payload sai com a mesma forma de erro
de regra. O app ganha um caminho só de tratamento e o contrato passa a dizer a verdade.

**Respostas sem corpo não declaram corpo.** Uma rota que devolve `Response` aparecia com
`schema: {}`, que o gerador traduz como `Object` — e o client não sabe desserializar isso. O
sintoma era cruel: um 202 bem-sucedido de "esqueci minha senha" virava erro na tela.

**`operationId` é o nome da função.** Sem isso o client Dart teria métodos como
`renovarAuthRenovarPost`. Com isso, `conta.renovar(...)`.

**Exportação em CSV e PDF, com ReportLab.** `2a` e `1l` prometem "CSV e PDF ilimitados"; `11f`
desenha o PDF, e `4d` o pede por voz. O PDF é montado com ReportLab, e não com WeasyPrint: sem
navegador headless nem dependência de sistema, ele cabe na mesma imagem enxuta que roda a API na
VM. São três saídas: o histórico de uma pessoa em CSV, o mesmo em PDF e os pagamentos de um mês
em PDF.

---

## App

**Riverpod e navegação por estado, sem roteador declarativo.** A navegação de `1a` é achatada —
tudo a no máximo dois toques do Início — e o fluxo de conta é linear. As abas existem (`casca.dart`
troca o corpo com `IndexedStack`, sem empilhar rota), e mesmo assim não apareceu o que um roteador
resolveria: não há URL para restaurar, deep link só existe para a página web de `11e` (que é do
servidor, não do app) e nenhuma tela precisa ser endereçável de fora. O gatilho passa a ser
concreto: link direto para uma tela de dentro do app, ou navegação que precise sobreviver a
recriação do processo.

**A conta só nasce no último passo do onboarding.** Os passos 2 a 4 guardam o rascunho em
memória; nada vai à rede antes de `8b`. É o que permite voltar e corrigir o e-mail sem deixar
conta pela metade no banco.

**5xx e falha de conexão viram "servidor fora", não erro de campo.** Não há campo culpado num
500, e a mensagem vazia embaixo de um campo é pior que nenhuma mensagem.

---

## Testes

**`concurrency = ["thread", "greenlet"]` no coverage.** SQLAlchemy async atravessa um greenlet a
cada `await` de banco. Sem isso, tudo que roda depois da primeira consulta fica fora da medição —
a cobertura marcava 85% onde havia 100%, e mentia de forma **seletiva**, que é o pior tipo.

**O gate de cobertura do app confere a lista de arquivos, não só o percentual.** O `lcov.info` só
lista arquivos que algum teste importou: um arquivo sem nenhum teste simplesmente não aparece, e
a conta daria 100% ignorando-o. `scripts/cobertura_app.py` compara o relatório com o disco.

**`scripts/cobertura_app.py` no lugar do `lcov`.** O `lcov` não está instalado nesta máquina e
seria mais uma dependência de sistema no CI. O formato é simples o bastante para ler em Python, e
assim a lista de exclusões fica visível no repositório em vez de escondida numa linha de comando.

**A expiração do token é conferida contra o relógio injetado, não o do sistema.** Deixar a PyJWT
olhar o relógio da máquina faria a suíte depender da data em que ela roda: todo token emitido
pelo relógio fixo do cenário canônico nasceria expirado.

**Loop de evento de sessão único no pytest.** `asyncio_default_test_loop_scope = "session"`: o
engine é criado uma vez por sessão e uma conexão asyncpg não atravessa loops.

**Exclusões de cobertura declaradas.** No backend: `migrations/versions/*` e `migrations/env.py`
— gerado e executado dentro do Alembic. No app: o client gerado, `main.dart` e os dois arquivos
só de constantes, cujos valores são verificados em `test/design/tokens_test.dart` e cuja ausência
de código executável o próprio gate confere.

Fora isso, o app tem **sete** blocos `coverage:ignore` — todos adaptadores sobre plugin de
plataforma, cada um com o parágrafo que explica por quê: `dados/agenda.dart`,
`dados/anuncios_do_dispositivo.dart`, `dados/escuta.dart`, `dados/lembretes.dart`,
`dados/links.dart`, `dados/loja.dart` e o `CofreSeguro` de `estado/provedores.dart`. Cobrir
qualquer um exigiria simular o canal nativo, o que testaria o simulador. O que é **decisão** do
app saiu de dentro deles e tem teste: o agendamento e o fuso do lembrete, o filtro da compra, a
URL do WhatsApp. `api/tests/qualidade/test_exclusoes.py` reprova bloco sem justificativa e as
duas listas do gate do app são congeladas como o `omit` do backend.

**O contador do intersticial zera para quem é Pro.** RN-151 diz "a cada 3 pagamentos" e RN-152
diz que assinante não vê anúncio, mas nenhuma das duas diz o que acontece com o contador enquanto
a assinatura está ativa. Se ele continuasse subindo, quem cancelasse levaria um anúncio no
primeiro pagamento seguinte. Zerando, ex-assinante recebe os mesmos 3 pagamentos de folga de quem
está começando.

**O "✕" do intersticial funciona desde o primeiro segundo.** O desenho de `1j` mostra o contador
"fecha em 5s" e o "✕" juntos. Os 5 segundos são o fechamento automático, não uma espera imposta:
o botão nunca fica inerte.

**O preço de `2a` e `12b` é parâmetro, não constante.** Valor e moeda vêm do Play e mudam por
país; o app só exibe o que a loja informa. R$ 7,99 é o padrão do desenho.

**O intersticial é a tela da rede, não uma tela nossa.** `1j` desenha o que o AdMob mostra —
contador, "✕" e o criativo. O SDK apresenta isso na própria activity, e um intersticial não é um
widget que dê para embutir. O app ficou com a única parte que é dele: a frequência de RN-151. A
tela local que existia foi removida: mostrar um "anúncio" falso quando a rede não tem nada para
entregar seria pior do que não mostrar nada.

**A faixa só é pedida depois de saber quem é a pessoa.** RN-152 diz que assinante não vê
anúncio; pedir o anúncio antes de o perfil chegar gastaria requisição para quem nunca veria
nenhum — e é fácil isso virar "assinante viu por meio segundo".

**Identificadores de teste do AdMob no repositório.** Os oficiais do Google, publicados por
eles. Sem conta do Play não há como ter os reais, e uma build de desenvolvimento pedindo anúncio
de verdade gera impressão inválida, que derruba a conta antes mesmo de ela existir.

**O FAB de `1f` segue a regra, não os 12px do mock.** O desenho posiciona o botão em
`bottom:196` (`5a`), `158` (`1f`) e `146` (`12a`). Os dois últimos têm a mesma pilha de barras —
sem faixa de anúncio, que RN-150 proíbe no estado vazio —, então deveriam coincidir; e a própria
nota de `12a` diz "FAB e barra do Téo descem 50dp", que dá exatamente 196 − 50 = 146. Tratamos
196/146 como a regra e os 158 de `1f` como imprecisão do mock.

**Os cinco glifos do desenho viram forma desenhada.** `▲ ● ○ ✓ ✕` aparecem como texto no HTML do
desenho, o que só funciona porque o navegador empresta o glifo de outra fonte. A leitura da
`cmap` das cinco Figtree embarcadas confirma que nenhuma delas tem qualquer um dos cinco. Eles
passaram a ser desenhados (`design/componentes/marcas.dart`) ou ícones do set, com o mesmo
tamanho e cor. Junto, o campo `inicial` da API deixou de carregar o `✓`: glifo é decisão de
tela, e mandá-lo pronto obrigava o app a escrever um caractere que ele não tem.

**O PDF do mês não viaja dentro da conversa.** `4d` responde "Me manda o PDF de agosto" com um
card verde que tem "Compartilhar". A conversa fica guardada no banco, e um base64 de arquivo em
cada mensagem inflaria o histórico sem limite. O bloco leva só `{ano, mes}`; o toque busca o
arquivo em `GET /exportacoes/mensal.pdf`. A rota é declarada **antes** das irmãs por devedor:
`mensal` não é UUID, e na ordem inversa o roteador casava `{devedor_id}.pdf` primeiro e
respondia 422.

**A validação local do app é limite, não regra duplicada.** `1i` recusa na hora um valor maior
que o saldo, e `11d` recusa um valor abaixo do que já foi pago. Nos dois casos o app decide com
o número que a **API mandou** — `total_aberto_centavos`, `total_pago_centavos` —, não com uma
segunda implementação do rateio ou do status. É a diferença entre "não deixar confirmar o que já
se sabe que o servidor recusaria" e "calcular de novo o que o servidor calcula": o primeiro é
resposta imediata, o segundo é uma verdade paralela. O servidor continua sendo a autoridade, e
cada uma dessas regras tem teste dos dois lados — o 422 da API e a recusa local da tela.

**O alvo de 48dp vale para o nó de acessibilidade, não só para o desenho.** A auditoria do
desenho (`t11`) diz que "o que é menor visualmente ganha hit area de 48dp na implementação".
`androidTapTargetGuideline` mede o nó de semântica, então três alvos que pareciam grandes eram
pequenos por dentro: o campo transparente do valor em `1i`/`7c` (39), o campo denso da barra do
Téo (26) e o "Esqueci minha senha" de `8c` (38). Onde havia folga no container, o campo cresceu
até 48; no valor do sheet, um `OverflowBox` dá os 48 de toque sem empurrar o layout — a área a
mais cai sobre o padding que já era do próprio campo. `app/test/design/alvos_de_toque_test.dart`
varre as catorze telas e reprova o primeiro alvo menor que 48.

**A cota de comandos grátis do Téo vem do servidor.** `RN-144` fixa três por dia, mas o número
mora em `Configuracoes.comandos_gratis_do_teo_por_dia`. O app escrevia "3" em três lugares e
mentiria no dia em que a configuração mudasse; o contrato ganhou `comandos_gratis_por_dia`, e a
tela conta com o que recebeu.

**O acerto do Téo tem linha de base versionada.** `api/acerto-do-teo-base.txt` guarda a taxa da
avaliação contra o modelo real, e `scripts/acerto_do_teo.py` acusa a queda com 10 pontos de
folga — o modelo não é determinístico, e um ponto a menos é ruído, não regressão. Continua sendo
sinal noturno: não bloqueia merge nenhum.

**A ação do card verde do Téo tem 48dp de altura, e o card cresce junto.** O HTML de `4b`/`4c`
compensa o padding de 14 com margem negativa: a área de toque cresce, o card não. Dentro de uma
`Row` do Flutter isso não tem equivalente estável — `OverflowBox` exige largura fechada e margem
negativa não é posicionada —, e a escolha foi ficar com o padding de verdade. O alvo de 48dp que
`1u` exige vence os poucos dp a mais de altura.

**O gráfico do Resumo tem 6 meses, e não os 5 do mock.** O desenho de `1k` desenha cinco colunas
(abr a ago); RN-134 escreve seis. Onde o mock e a regra escrita divergem, vale a regra: ela é o
documento que os dois lados citam nos testes, e seis meses é o que a API calcula.

**As quatro páginas públicas moram na própria API.** Termos, privacidade, suporte e exclusão pela
web já tinham endereço escrito no app (`links.dart`) e não existiam. São quatro telas estáticas:
um site à parte seria outro deploy, outro domínio e outro jeito de sair do ar. A de exclusão não
ganhou rota nova — ela chama `/auth/login` e `/auth/conta/excluir`, as mesmas do aplicativo, com a
senha conferida nos dois passos (RN-092).

**A instrumentação de pós-deploy é uma linha de JSON por evento, no logger `medeve`.** A
estratégia pede quatro pontos; três são do servidor — taxa de erro por endpoint, falha de
ferramenta do Téo e latência do loop — e saem como evento estruturado, com a rota em forma de
molde (`/devedores/{devedor_id}`) e sem nada do usuário dentro. Quem calcula desvio e alerta é o
painel: número fixo dentro do código envelheceria na primeira mudança de tráfego. O quarto ponto é
o crash do app, ligado em `main.dart` nas duas pontas por onde uma falha escapa no Flutter e
carimbado com a versão instalada — o relator é uma interface, e trocar o log pelo Crashlytics é
mudar o provedor quando o projeto Firebase existir.

**O gate de cobertura do app dispensa a linha que declara um construtor `const`.** Ela não tem
comportamento: o Dart avalia o construtor em tempo de compilação, e a linha "executa" ou não
conforme o teste escreva `const` na hora de montar o widget. Contá-la media o estilo do teste, não
o que o widget faz — e a única forma de cobri-la é escrever `Foo()` sem `const`, o que prova a
existência do construtor e nada mais. É a segunda e última dispensa do gate, com a forma congelada
em `api/tests/qualidade/test_exclusoes.py` como a guarda de `mounted`.

---

## O que depende de credencial ou conta que só o usuário cria

Não é escolha de escopo. Entram com identificadores de teste e variável de ambiente:

- projeto Firebase para FCM — notificações locais até existir;
- IDs reais de AdMob e o fluxo de compra real no Play Console;
- chaves de Gemini e Resend em produção;
- usuário Postgres restrito ao schema `medeve` no banco compartilhado;
- segredo de deploy na VM;
- dump anonimizado de produção para o CI aplicar as migrations em cima (`ci.yml` já tem o job,
  condicionado ao segredo `DUMP_ANONIMIZADO_URL`): enquanto não houver produção, não há dado
  real para provar nada.

## Escala de fonte do sistema limitada a 1,3×

**Decisão.** O app respeita a escala de fonte dos ajustes do Android até **1,3×** e ignora o que
passar disso (`MediaQuery.withClampedTextScaling` em `app/lib/app.dart`).

**Por quê.** 1,3 é o maior passo que a tela "Tamanho da fonte" do Android oferece, e é até onde as
telas foram medidas sem estouro — a varredura de `app/test/design/alvos_de_toque_test.dart` roda
as 30 telas nessa escala e reprova qualquer `RenderFlex` que transborde. Acima dela, cinco telas
quebravam, e em `1h` o "Marcar como quitado" ficava inteiro abaixo da borda da tela, sem rolagem
que o alcançasse: quem usa fonte grande perdia a ação de quitar (RN-055).

**O que isso custa.** Quem usa a escala de acessibilidade do Android (que vai além de 1,3) vê o
texto do app parar de crescer nesse ponto. É uma troca consciente: um layout que cabe, e não um
botão fora da tela. Subir o limite é possível — exige medir as telas na escala nova e mexer no
gate no mesmo commit.

**O que o desenho diz.** Nada: `design/Me Deve.dc.html` não fala de escala de fonte. Esta é uma
das decisões que o silêncio do desenho deixou para quem implementa.

## Só retrato

**Decisão.** O app trava a orientação em retrato (`SystemChrome.setPreferredOrientations` em
`app/lib/main.dart`).

**Por quê.** O desenho inteiro é retrato: os 45 frames de `design/Me Deve.dc.html` são 412×880, e
não existe layout de paisagem para nenhuma tela. Sem travar, `5a` estoura 34dp e `1f` estoura
179dp deitadas — e desenhar paisagem seria inventar o que a fonte de verdade não diz.

**O que isso custa.** Quem usa o aparelho preso na horizontal (num suporte de carro, por exemplo)
vê o app de lado. É a troca consciente: nenhuma tela quebrada, em vez de 45 telas improvisadas.

## Barra de status e navegação com estilo declarado

**Decisão.** `SystemUiOverlayStyle` fixo: ícones escuros na barra de status, barra de navegação
branca com ícones escuros.

**Por quê.** O app desenha sob a barra de status, e o cabeçalho de todas as telas é claro
(`Cores.superficie`). Sem declarar, o Android mantém os ícones claros e eles somem no branco. O
desenho não fala das barras do sistema — elas não existem nos frames —, então a regra vem do
fundo que o próprio desenho define.

## A faixa de anúncio pede o tamanho que o desenho reserva

**Decisão.** O banner é pedido como `AdSize(width: largura da tela, height: 50)`, e a faixa que o
desenha **clipa** o que vier maior.

**Por quê.** `12f` reserva "largura da tela × 50dp". O tamanho adaptativo "large" do AdMob pede
até 15% da altura da tela — num aparelho de 851dp, mais que o dobro da faixa: o anúncio saía
espremido e o FAB, que é posicionado a partir dessa altura, ficava no lugar errado.

## Tema escuro: a decisão anterior caiu

Este documento registrava "tema escuro fora do v1", com o motivo certo para a época: o desenho
não tinha paleta escura, e implementar seria inventar o que a fonte de verdade não dizia.

**Isso mudou.** O desenho ganhou o turno `t16` — "Modo escuro — Verde Noite" —, com as quatro
telas principais no escuro (`16a` a `16d`), a tabela de tokens claro → escuro com contraste
medido (`16e`) e os estados do Téo recoloridos (`16f`). Não é mais invenção: é implementação.

As regras que o desenho fixou, e que valem mais que a lista de cores:

- **Não é inversão, é outro material.** A mesma hierarquia, em superfícies diferentes.
- **Fundo cinza-grafite, nunca preto puro** — `#121417`. Preto puro causa *smearing* em OLED e
  halo nas bordas dos cards.
- **Elevação vem de superfície mais clara, não de sombra.** No escuro a sombra some no fundo:
  FAB, barra do Téo e sheet se destacam por serem mais claros, e perdem a sombra.
- **O verde troca de papel.** `#6FCB80` para texto, ícone e botão cheio — com texto escuro por
  cima (`#0B2612`) —, e o `#197A34` sai de cena.
- **O vermelho de atraso suaviza** para `#F28B82`: o saturado vibra no escuro.
- **Layout, medidas e raios são idênticos ao claro.** Só a paleta muda.
- **Segue o sistema por padrão**, com escolha manual em Ajustes (`16d`).

**Onde a escolha mora — mudou depois.** A primeira implementação guardou a escolha no cofre do
aparelho, que era o armazenamento que já existia. Dois defeitos que só aparecem fora do aparelho
de teste: quem entra na conta noutro aparelho escolhe de novo, e reinstalar devolve o tema do
sistema — o cofre seguro do Android não sobrevive à desinstalação. A escolha passou para a conta
(RN-149), e o cofre virou **cache**: ele existe para pintar a pele certa no primeiro quadro, antes
de o perfil chegar do servidor, e nada mais.

O contraste de cada par foi medido no desenho contra o card `#1E2124`, que é o pior caso — os
mesmos tokens contra o fundo `#121417` dão razões maiores. O texto principal fica em 13,6:1 e
nenhum par declarado cai abaixo de 4,5:1.

## O espaçamento de letra é do desenho, não do Material

**Decisão.** `Tipos._base` fixa `letterSpacing: 0`. Só três tokens trazem espaçamento próprio: os
dois números-herói de `1b`/`5a` (−1) e o "TÉO ESTÁ OUVINDO…" de `3c` (0,5).

**Por quê.** O `Text` do Flutter **mescla** o estilo do tema por baixo do que a tela passa, e a
tipografia do Material traz `letterSpacing: 0.3`. Sem um zero explícito, esse 0,3 entrava por
baixo de **todo** token do desenho: 0,3 por caractere, em toda linha do app. Numa manchete de 45
caracteres são 13,5dp.

**Como apareceu.** Em `12b`. A linha "tudo liberado desde 27/08" ocupa 370,5 de 372 no desenho —
uma folga de um pixel e meio. Com o 0,3 herdado ela passava a 376,8, quebrava numa terceira
linha, e empurrava tudo abaixo dela em 35dp. Foi o usuário quem viu; nenhum teste podia ver,
porque não havia retrato de `12b` e porque medir o token solto não mostra o vazamento — ele só
existe dentro de um `Material`.

**O que isso custou.** Os 33 goldens foram regravados: o desvio estava em todas as telas, sempre
pequeno demais para alguém notar de olho. E o rodapé legal de `2a`, que vivia dentro da lista
porque com a fonte grande do sistema as três linhas empurravam a coluna para fora da tela, voltou
para o fim da coluna, onde o desenho o põe — a folga que faltava era exatamente a que o
espaçamento comia.

## O backup do sistema não leva os dados do app

**Decisão.** `android:allowBackup="false"`, e a transferência entre aparelhos fechada junto
(`dataExtractionRules`). O padrão do Android é o contrário.

**Por quê.** O que o app guarda no aparelho é cache e sessão; as anotações vivem no servidor e
voltam com o login. O backup copiaria para a nuvem do Google justamente o que não interessa
copiar, e a restauração traria uma sessão morta — a pessoa entraria de novo do mesmo jeito.
Ganho nenhum de um lado, dado a mais fora do aparelho do outro.

**O que muda se estiver errado.** Quem troca de celular perde… nada: entra na conta e as
anotações estão lá. É o desenho do produto (`8c` — "dados na nuvem") que torna a decisão barata.

## A cor de dica do escuro subiu dois pontos

**Decisão.** No "Verde Noite", `dica` é `#82888D` e não o `#80868B` que `16e` traz.

**Por quê.** A tabela do desenho declara 4,6:1 para essa cor e diz medir contra o card `#1E2124`,
que é o pior caso. Medido, o `#80868B` dá **4,39:1** ali — abaixo do mínimo AA para texto normal.
`#82888D` dá 4,51 no card e 5,14 no fundo, e é o menor ajuste que honra o número que o próprio
desenho declara.

**O que isso significa.** É a única cor do modo escuro que não foi transcrita literalmente, e a
razão é acessibilidade: o desenho pediu 4,6 e o valor não entregava. Se a intenção era o valor
exato e não a razão, é só dizer que eu volto — mas aí o gate de contraste passa a reprovar, e
convém baixar o mínimo dessa cor no teste de propósito, com o motivo escrito.

## O orbe entra no lugar do losango

`12e` dizia que o losango verde era a marca do Téo. `t13g` escolheu o orbe como o conceito, e
`t15` desenhou os dez momentos dele. Onde havia losango — barra do Início, cabeçalho da conversa,
convite e pedido de microfone — agora há o orbe. A regra que `12e` protegia continua de pé: a
marca do Téo é uma forma abstrata, nunca um ícone de robô.

## O orbe da conversa continua a 40dp

`15k` descreve a transição da barra para o chat como "o mesmo orbe cresce de 40 pra 96dp subindo
pro topo". O cabeçalho de `3b`, porém, é desenhado com a marca a 40dp e não tem espaço para 96 sem
refazer a tela. Ficou a 40, com o `Hero` que `15k` pede — a parte da regra que muda o que a pessoa
vê é "é o mesmo elemento, sem fade", e essa está honrada. Se o crescimento a 96 for para valer, ele
pede um estado novo de `3b` (conversa vazia), que o desenho ainda não tem.

## A resposta do Téo aparece palavra por palavra

`15f` descreve a cadência do orbe como acontecendo "enquanto o texto aparece palavra por palavra".
A conversa mostrava a resposta inteira de uma vez, então o estado não teria quando acontecer. A
revelação foi implementada junto: só a última fala, só acima de cinco palavras (`15f` diz que numa
resposta curta ele nem começa), teto de 2,5s como todo movimento de `t15`, e o leitor de tela
recebe a frase inteira desde o primeiro quadro — um texto que cresce seria anunciado em pedaços.

## O movimento fica desligado na suíte de testes

`test/flutter_test_config.dart` desliga as animações para todos os testes. Não é conveniência: o
Téo respira em loop (`15a`), e um loop sem fim faz `pumpAndSettle` esperar para sempre. Desligado,
cada teste vê o estado final — que é o que ele afirma — e os goldens ficam determinísticos. Os
testes que medem o movimento em si ligam de volta com `comMovimento`.

## O Téo saiu da barra de texto e virou o disco da navbar

`t22` refez o Início: a barra de texto de 76dp saiu e o Téo passou a viver no meio da barra de
abas (`22a`, `20a`). O que isso arrastou, e o que foi decidido onde o desenho não diz:

**O toque no disco abre a conversa, não o microfone.** O desenho rotula o botão "Falar com o Téo"
mas não diz o que o toque faz. Abrir direto o microfone pularia o convite de `4f`, que é onde quem
ainda não assina descobre o Téo e vê quantos comandos grátis tem (RN-144) — e deixaria sem caminho
quem não deu permissão, contra `12c`. O microfone continua a um toque de distância, dentro de `3b`.
O preço é o atalho de voz de um toque, que existia no botão de mic da barra e não tem substituto
no desenho novo.

**A barra de abas ocupa 26dp a mais do que desenha.** O disco sobe para fora dela, e no Flutter o
que fica fora da caixa do pai não recebe toque: metade do botão do Téo seria só desenho. A faixa
por onde ele sobe passou a fazer parte do componente, transparente. O conteúdo das telas perde
esses 26dp — bem menos que os 76 que a barra de texto ocupava.

**O rótulo das abas ficou em uma linha.** Com o Téo no meio, a aba estreitou; na fonte grande do
sistema "Ajustes" quebrava em duas linhas e estourava a altura da barra por 2dp.

**A pílula de `12c` deixou de existir.** Ela vivia na barra do Início. O pedido de permissão
acontece agora onde o microfone é usado — no sheet de `12c` dentro da conversa, que já existia.

## O `Hero` de `15k` saiu

`15k` pede que o orbe seja "o mesmo elemento" ao ir da barra para o chat. Com o Téo na barra de
abas, o disco e o cabeçalho da conversa acabavam na mesma subárvore em algumas transições, e dois
`Hero` com a mesma tag são um erro em tempo de execução — a tela quebra na mão do usuário. Um
efeito de transição não vale esse risco. A troca de tela usa a animação de rota padrão.

## O corpo do orbe é o de `22b` em todos os momentos

`22b` redesenhou o repouso: dois anéis concêntricos pulsando junto com o corpo, núcleo de 23 e
olhos de 14. Os outros nove momentos de `t15` foram desenhados com o núcleo de 25. Deixar cada um
com o seu faria o corpo saltar de tamanho na troca — exatamente o que `15k` proíbe. O corpo de
`22b` vale para todos; o que muda em cada momento continua sendo o que `t15` desenhou: o satélite,
os arcos, a onda, o ✓.

## A respiração acelerada de `22b` é só do Início

`22b` acelera o Téo de 3,4s para 1,4s quando alguém está atrasado. Quem sabe quem está atrasado é
a lista, e ela só existe no Início — nas outras duas abas ele respira no ritmo normal. Levar o
aviso para as três exigiria um estado global que o desenho não pede.

## O topo do Início rola, contra o que `20a` descreve

O handoff de `t24` fixa que o cabeçalho do Início não rola ("é irmão da lista, e só a lista
rola"). O usuário pediu o contrário depois de ver no aparelho, e reafirmou quando apontei a
contradição: o bloco do saldo é o primeiro item da lista e sai da tela ao rolar. Fica registrado
porque é a única divergência deliberada de comportamento entre o desenho e o app.

## Os sheets de "Renomear pessoa" e de escolher a pessoa foram inventados

`4e` lista o item "Renomear pessoa" e `11d` diz que "Trocar" move a dívida, mas nenhum dos dois
desenha a tela que aparece ao tocar. O layout, os textos e as medidas dos dois sheets saíram daqui,
seguindo o vocabulário dos sheets que o desenho tem (`4e` para o cabeçalho e as linhas de pessoa,
`1g` para o campo de nome). Pelo processo do projeto isto era motivo de parar e perguntar; ficou
registrado para o desenho decidir depois, e trocar sem medo.

## O aviso vive no `Overlay` da raiz

O toast era desenhado dentro da tela que o levantava. Com `11d` empilhada por cima do detalhe,
nenhum aviso vindo dela aparecia — inclusive o "Desfazer" de RN-120 depois de registrar um
pagamento por "+ Registrar". Agora ele vive no `Overlay` da raiz da navegação, acima de qualquer
rota, e sai de cena quando um sheet sobe: pairar sobre um sheet cobriria justamente a faixa dos
botões dele.

## "▲ melhor mês" não cabe na linha do número, e o cartão do topo cresce

`26a` monta os dois cartões do topo com o número e o rodapé na **mesma linha**, alinhados pela
base — "36 · 19 atrasados" — e o cartão fecha em 72dp. O cartão da esquerda, no artboard, não tem
rodapé nenhum: é só "Recebi em setembro / R$ 2,22".

No app o cartão da esquerda tem rodapé, porque `1k` o desenha: "▲ melhor mês". Com dados reais em
português esse par não cabe. O cartão tem 153dp de conteúdo, e "R$ 320" (71) mais o espaço, mais a
seta, mais "melhor mês" em 13/700 (85) somam 165. Nem baixando o rodapé para 12 e o espaço para 6
ele entra.

O que fiz: o rodapé desce para uma segunda linha quando não couber, e nenhum dos dois perde
caractere. O cartão então tem **91dp** em vez de 72, e os dois cartões do topo ficam dessa altura,
porque o `IntrinsicHeight` os iguala.

O que espera você, e é decisão de desenho:
- **manter assim** — o cartão cresce quando o rodapé é longo, e encolhe sozinho quando não é;
- **encurtar o rodapé** para uma palavra ("melhor"), que cabe na linha e devolve os 72dp;
- **tirar o rodapé do cartão da esquerda**, que é literalmente o que `26a` desenha — a informação
  continua na fala do Téo ("seu melhor mês até agora").

## O cartão da rosca e a linha do atrasado seguem `26a`, e `1h`/`7b`/`16b` encolheram junto

Os tokens do app nasceram todos com entrelinha 1,3. O artboard desenha caixas menores — 14 para
um rótulo de 12, 27 para um título de 22 — e a diferença ia se somando: cada item da legenda
ganhava 3dp, o cartão da rosca terminava 9dp mais alto, a coluna de cada atrasado 6dp.

Ajustei os tokens para a caixa do artboard. Três deles são compartilhados, então `1h`, `7b` e
`16b` encolheram cerca de 2dp cada: `rotuloDoSaldo` é o "Falta receber" do detalhe **e** o rótulo
da legenda do Resumo, e os três artboards desenham a mesma caixa de 14. Se em alguma dessas telas
a intenção era outra, é aqui que se separa o token.

## A barra de abas tem 76dp, e `26a` desenha 68

`t24` decidiu 76 para o orbe do Téo caber inteiro dentro dela, e essa é a decisão mais nova. Os
artboards do Resumo continuam desenhando a barra antiga de 68, porque foram recortados antes. O
app segue o `t24`; não é divergência a corrigir.

## `27b` — a régua de datas fica em 12, e o rodapé mantém a altura de `1h`

O artboard de `27b` escreve os rótulos da régua ("EMPRESTADO", "COMBINADO", "ÚLTIMO PGTO.") em
**11px**, e os botões do rodapé em 54 e 50. O app ficou em 12 e em 58 e 54, por dois motivos
diferentes.

O **11** contraria a escala do próprio desenho, que declara em `1b` "12 · 13 · 14 …" com o 12 como
mínimo absoluto, e há um teste que guarda esse piso. **Vale para todo 11 que os artboards do `t27`
escrevem em texto**, e não só para a régua: o rótulo "Contatos" de `27d` é o outro caso. Onze é o tamanho em que o rótulo some para
quem já não enxerga bem de perto — e o problema que `27b` veio resolver era largura, não altura: o
ano de dois dígitos, que eu implementei, é o que faz as três colunas caberem. Ficou em 12.

As **alturas do rodapé** são as de `1h`, que este turno não mexeu: `alturaBotaoWhatsApp` é token
compartilhado com o sheet de pagamento (`1i`), e trocá-lo aqui mudaria uma tela que ninguém
revisou neste turno. A nota de `27b` lista as suas correções — nome, valor herói, pílula, par
rótulo→valor, ano curto, observação — e nenhuma delas é o rodapé.

Se a intenção era o valor exato do artboard nos dois casos, os dois são de uma linha: baixar o
piso do teste de escala com o motivo escrito, e separar o token do botão de cobrança.

## Três lugares em que o `t27` não copia o artboard ao pé da letra

**O artigo antes do nome.** `27d` escreve "**A** Construtora Horizonte te deve …" e o aviso de
`7a` dizia "**O** Carlos já te deve …". O nome vem da agenda de quem usa o app e não diz gênero
nenhum: com o artigo fixo, "A Joelma" virava "O Joelma". Os dois textos ficaram sem artigo, que é
a única forma sempre correta em português. Se quiser o artigo de volta, ele precisa de um dado
novo — e nenhuma tela pergunta isso hoje.

**"— as 4 mais recentes abaixo".** O topo de `27e` desenha "12 dívidas acertadas desde abril — as
4 mais recentes abaixo". A tela lista **todas** as pessoas quitadas, e não as quatro mais
recentes: o artboard mostra quatro porque quatro é o que cabe na foto. A frase ficou sem esse
trecho, porque ele afirmaria um recorte que não existe. Se a lista passar a ser paginada, o
trecho volta junto.

**Os centavos do cartão de `27e`.** O artboard escreve o valor em 18 com os centavos em 12 —
66,7%, contra os 60% que RN-181 fixou e que o mesmo turno aplica em todo o resto. O app segue a
regra; a diferença é de 1,2dp por cartão. É a única contradição do desenho consigo mesmo neste
turno.

## Segunda rodada do `t27`: quatro contradições que ficam com o app

**As cores do botão do WhatsApp.** `27b` desenha borda, texto e bolinha em `#6FCB80` — o verde da
marca. `16e` tem linha própria para "WhatsApp — contorno `#4CC96A`" e `1u` escreve "ícone
`#25D366` só dentro do botão do WhatsApp". O app segue os dois tokens; a geometria (borda 1,5,
bolinha de 12, folga 10) segue `27b`. Se o verde do WhatsApp devia mesmo virar o verde do app,
é uma linha em `16e` — e aí o botão deixa de ser reconhecível como "o do WhatsApp".

**A observação de `27d`.** O artboard escreve `min-height:76px`, que é a altura do **conteúdo**:
somados o padding de 12 e a borda, o campo preenchido do artboard mede 102, e o do app mede 96.
Ou seja, a nota do turno ("nasce com três linhas") e o desenho não se contradizem — o artboard
pede um pouco mais que três linhas, e o app entrega três. Fica assim; a diferença é de 6dp e o
campo cresce com o texto.

**A altura do botão de salvar.** `27d` desenha 54 e o app usa os 56 de `alturaBotaoPrimario`, que
é o token de todas as telas — o mesmo caso já registrado para o rodapé de `27b`.

**Os 34 do valor herói de `27b`.** O artboard escreve 34px em "R$ 982.654,32", e a nota diz "34
quando tem sete dígitos". O número tem **seis** dígitos inteiros: pela escada de RN-181 ele sai em
40, e é o que o app faz. Para o herói dessa tela sair em 34, a escada teria de contar os dígitos
**com** os centavos — o que mudaria todos os valores do app, inclusive os do cartão de `27a`, que
o próprio turno mediu e aprovou.

## Terceira rodada do `t27`: quatro tintas do desenho que o app não segue

**`#1F5A30` nos discos verdes.** `27a`, `27b`, `27d` e `27e` escrevem esse verde no avatar do
quitado, no disco do pagamento e no botão Contatos. Ele existe em `16e`, mas na linha "Balão do
usuário"; a linha "Verde container" é `#17331F`, que é o que o app usa. A diferença é de
contraste: a inicial `#6FCB80` sobre `#1F5A30` dá 4,17:1 — abaixo de AA para o texto que `27a`
desenha ali —, e sobre `#17331F` dá 6,94:1. Se o container verde mudou de tom, é uma linha em
`16e`; enquanto não mudar, o app segue a tabela.

**`#C6CBCD` nos rótulos e nas observações.** Essa cor não existe em `16e`. Ela fica entre `texto`
(`#E8EAED`) e `textoSecundario` (`#9AA0A6`) e não tem papel na tabela, então o app usa o
secundário. É tinta solta do artboard: ou vira token, ou sai do desenho.

**O peso da inicial do avatar.** `27b` escreve 800; `5a`, `5b`, `1h`, `7b` e `16b` escrevem 700, e
o token é o mesmo em todas. O app fica nos 700 até o desenho decidir pelos dois lados.

**O botão em voo não esmaece mais.** `11b` desenha `opacity:.85` no botão enquanto envia, e o app
mantinha isso: o verde clareado punha o rótulo em 4,11:1 no tema claro — abaixo de AA justamente
quando "Salvando…" é o único texto da tela. O spinner ao lado já diz que a ação está em curso.

**E uma cor que o app inventou:** `sobreDestrutiva`. `16e` não tem linha para "texto sobre o
vermelho cheio" e nenhum artboard escuro desenha o botão destrutivo — mas ele existe no app, e o
branco sobre o salmão `#F28B82` do tema escuro dá 2,4:1 no "Excluir minha conta". O token entrou
com o mesmo papel que `sobreAcao` já tinha para o verde.

## O piso de 12 cede na régua de datas quando a tela é de 320dp

`27b` desenha três colunas com "EMPRESTADO", "COMBINADO" e "ÚLTIMO PGTO.". Num aparelho de 320dp
cada coluna tem 74 pontos, e a maior das três palavras pede 87 no corpo de 12 — não há como as
três caberem sem encolher. A escolha é entre um rótulo menor e uma palavra cortada no meio, e
RN-180 já decidiu essa: quem cede é o rótulo, nunca o dado.

O rótulo desce a 10,3 nessa largura, abaixo do "12 mínimo absoluto" que a escala declara. E o
número medido, para não haver ilusão sobre o alcance da exceção: com a fonte normal do sistema o
rótulo sai nos 12 inteiros em 360, 393 e 412dp, e só cede a 10,3 em 320. **Com a fonte grande
(1,3×) ele cede em toda a linha** — 9,4 em 360, 10,6 no A25 de 393, 11,3 em 412 —, e a essa
escala o que a pessoa lê continua maior do que a 1,0, porque o corpo é multiplicado depois.

Fica assim, com um piso guardado por teste, até o desenho dizer o que fazer: abreviar ("ÚLT.
PGTO."), empilhar as três colunas ou aceitar duas linhas por coluna.

## Mais três medidas do `t27` que ficam como estão

**A borda do campo.** Os artboards de `27d` e `28a` traçam as molduras em `#2E3236`, que é a
linha "Divisor / trilho" de `16e`; o app usa `borda` = `#3C4144`, que é a linha "Contorno de
campo" da mesma tabela. Duas cores que existem, com papéis declarados — e o papel de contorno de
campo é o que o app aplica. Enquanto `16e` disser isso, o app segue a tabela.

**"Marcar como quitado" fica 17dp acima do que `27b` desenha.** O rótulo é um botão de texto, e
`1u` exige 48dp de alvo: com o texto centrado nesse alvo, sobra ar entre ele e a borda de baixo.
O desenho encosta o texto na base porque não desenha alvo nenhum. Preferi o ar ao alvo menor.

**O botão "Contatos" tem a altura do campo, e não os 58 do desenho.** Os dois nascem da mesma
conta — padding, borda e a linha de texto na escala do sistema —, então eles fecham juntos em
qualquer tamanho de fonte. O número exato muda com a fonte; o que não muda é os dois terem o
mesmo.

## O rótulo de campo encolhe em vez de quebrar, e para de crescer acima de 1,3×

`27d` desenha os cinco rótulos numa linha só. Com a fonte grande do sistema eles quebram em duas,
e aí os dois campos de data — que são gêmeos, lado a lado — nascem em alturas diferentes, com o
"×" de um flutuando na altura do rótulo do outro. Quem cede é o rótulo, que é o que RN-180 manda
fazer quando falta largura: ele encolhe.

O efeito colateral está medido: na faixa que o app declara suportar (0,85× a 1,3×) o pior caso é
15,8 num aparelho de 320dp — acima do piso de 12. Acima de 1,3× não há efeito nenhum, porque
`app.dart` prende a escala do app inteiro nesse teto: quem põe a fonte no máximo do Android vê a
tela de 1,3×, com rótulo e dado do mesmo tamanho que já estão aqui.

A alternativa é deixar o rótulo quebrar e alinhar os dois campos por outro meio — o que exige que
o par de datas seja um componente, e não dois campos irmãos numa `Row`. Fica registrado para quando
o desenho disser o que fazer com a fonte máxima.

## O nome do cartão do Início fica em 17, e `27a` desenha 16

`5a` e `5b` escrevem 17 nos sete cartões que desenham; `27a`, que é o turno mais novo, escreve 16
no mesmo lugar. Como o resto do cartão de `27a` foi seguido à risca — o valor que desceu de linha,
a escada, os quatro estados —, essa é a única medida em que os dois desenhos se contradizem, e o
app ficou no 17 dos dois artboards mais antigos, que também é o tamanho de nome que `27b` usa no
detalhe. Um ponto, e é decisão de quem desenha.

## O trilho da barra do `50b` fica no divisor, e o desenho pede `#FCE8E6` com atraso

A nota do `50b` (versão `1794357892-9292`) pede o trilho da barra de cada dívida em `#FCE8E6`
quando ela atrasa, "como no `7b`". O app pinta o trilho sempre com o divisor desde o `c0a926d`,
porque `27a` e `27b` o desenham assim também nos cartões atrasados, e o vermelho lia como "parte
da dívida já venceu", que a barra não mede. O `50b` usa o mesmo cartão do `7b` do app, então
segue a mesma regra. Trocar só aqui deixaria os dois detalhes diferentes. Se o desenho quiser o
trilho vermelho, a mudança vale para todos os cartões de uma vez.
