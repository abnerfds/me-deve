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

**Tema escuro fora do v1.** Já era decisão consciente registrada em `12f`. Os pares de token de
`1b` deixam a derivação pronta para quando entrar.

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

**Riverpod e navegação por estado, sem GoRouter por enquanto.** A navegação de `1a` é achatada —
tudo a no máximo dois toques do Início — e o fluxo de conta é linear. Um roteador declarativo
entra quando as abas existirem.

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
