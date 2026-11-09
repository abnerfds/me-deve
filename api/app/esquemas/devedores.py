"""Contratos HTTP da lista, do detalhe e dos pagamentos.

Os campos de exibição — valor formatado, percentual, dias de atraso, status — vêm calculados
daqui. O app **não** recalcula regra de negócio (é a regra de arquitetura da estratégia de
testes: duas implementações da mesma regra divergem, e a divergência aparece como número
diferente entre a lista e o detalhe).
"""

from __future__ import annotations

import uuid
from datetime import date, datetime

from pydantic import BaseModel, Field


class AcaoDesfazivel(BaseModel):
    """Toda ação reversível volta com isto, para o app desenhar o "Desfazer" (RN-120).

    O instante é completo, com fuso: a janela é de **cinco minutos** (RN-121), e uma data seria
    precisão de menos para dizer quando o botão morre — "hoje" não ajuda ninguém a decidir se
    ainda dá tempo.
    """

    journal_id: str
    expira_em: datetime


class PagamentoLido(BaseModel):
    """Uma linha do histórico de `1h`: "+ R$ 100,00 · 10/07 · ficou faltando R$ 450"."""

    id: str
    valor_centavos: int
    valor_formatado: str
    pago_em: date
    saldo_apos_centavos: int
    saldo_apos_formatado: str
    desfeito: bool
    #: RN-115 — 'manual' ou 'teo'. Tem padrão, e não é obrigatório: um campo de resposta que
    #: chega sem valor não pode derrubar a tela de quem ainda roda contra um servidor mais
    #: antigo. Foi assim que o detalhe do devedor parou de abrir no aparelho.
    origem: str = "manual"

    #: `52h` — criado por "Marcar como quitado": "09/11 · quitação", sem faixa de desfazer
    #: (RN-201). Com padrão, pelo mesmo motivo de [origem].
    quitacao: bool = False

    #: `52c` — o pagamento que ainda pode ser desfeito (RN-120): "agora · Desfazer" na própria
    #: linha, por quem perdeu o toast. Nulo fora da janela, já desfeito, ou em respostas que não
    #: são a leitura do detalhe.
    desfazer: AcaoDesfazivel | None = None


class DividaLida(BaseModel):
    """Uma dívida dentro do detalhe (`7b`: "Conserto do carro R$ 450,00")."""

    id: str
    valor_centavos: int
    valor_formatado: str
    saldo_centavos: int
    saldo_formatado: str
    total_pago_centavos: int
    total_pago_formatado: str
    percentual_pago: int
    descricao: str | None
    emprestado_em: date
    vence_em: date | None
    quitada_em: date | None
    status: str
    dias_de_atraso: int
    pagamentos: list[PagamentoLido]


class DevedorNaLista(BaseModel):
    """O card de `5b`. Traz tudo que o card desenha, sem o app precisar de uma segunda chamada."""

    id: str
    nome: str
    inicial: str = Field(
        description="Primeira letra do nome, para o avatar. Quem está quitado ganha um ✓ no "
        "lugar dela, mas quem desenha isso é o app: o glifo não cabe num campo de dados."
    )
    descricao: str | None = Field(description="Observação da dívida mais recente, como em `5a`")
    data_de_referencia: date = Field(description="Empréstimo mais recente, ou quitação")
    saldo_centavos: int
    saldo_formatado: str
    total_pago_centavos: int
    total_pago_formatado: str
    total_emprestado_centavos: int
    percentual_pago: int
    status: str
    dias_de_atraso: int

    #: `27a` — quantos dias faltam para o vencimento mais próximo em aberto. Nulo quando não há
    #: data combinada; zero é "vence hoje". O cartão diz "vence em 12 dias", e sem esse número o
    #: app só saberia dizer "em dia", que não é o que o desenho escreve.
    dias_para_vencer: int | None = None

    quantidade_de_dividas: int
    quantidade_atrasadas: int
    total_emprestado_formatado: str = ""

    #: `27e` — "Ingresso do show · 1 pagamento · quitado em 03/09". Conta só o que vale: um
    #: pagamento desfeito não aparece no histórico da pessoa e não pode ser contado aqui
    #: (RN-032).
    quantidade_de_pagamentos: int = 0

    #: `27a` — "pagou R$ 17.345,67 de R$ 999.999,99" na linha de baixo do cartão.
    #: O total emprestado já vinha em centavos; formatá-lo no app significaria uma segunda
    #: versão da regra de dinheiro.


class PaginaDeDevedores(BaseModel):
    """`5a` — a lista, o topo e o link "Quitados (N) →"."""

    devedores: list[DevedorNaLista]
    proximo_cursor: str | None
    total_aberto_centavos: int
    total_aberto_formatado: str
    total_recebido_centavos: int
    total_recebido_formatado: str

    #: Quanto do emprestado já voltou, em percentual inteiro (RN-042). Vem calculado daqui: o
    #: arredondamento é regra de negócio e não pode ter uma segunda versão dentro do app.
    percentual_recebido: int

    quantidade_quitados: int

    #: `27a` — os dois chips do topo. Contados sobre a lista **inteira**, e não sobre o recorte:
    #: eles são o resumo de tudo, e "19 atrasados" não pode virar "3 atrasados" só porque a
    #: pessoa filtrou por atrasados.
    quantidade_atrasados: int = 0
    quantidade_em_dia: int = 0

    #: `36b` — "Atrasado · 3 pessoas" com o valor embaixo, e a linha de soma do filtro (`39c`).
    #: O em dia é o resto do aberto. Como as contagens, saem da lista **inteira**.
    #: Os padrões são de compatibilidade (o portão de `test_compatibilidade.py`), e nunca "R$ 0,00":
    #: o gerador do client Dart escreve o padrão numa string sem escapar o `$`, e o app inteiro
    #: deixa de compilar.
    total_atrasado_centavos: int = 0
    total_atrasado_formatado: str = ""
    total_em_dia_centavos: int = 0
    total_em_dia_formatado: str = ""

    #: `38c` — "Vence primeiro · sexta" quando ninguém atrasou: em quantos dias vence a próxima
    #: parcela em aberto, e quanto vence nesse dia (somando quem vence junto). Nulo quando
    #: nenhuma dívida em aberto tem data — aí a célula vira "Sem prazo · N pessoas".
    proximo_vencimento_dias: int | None = None
    proximo_vencimento_formatado: str | None = None


class DividaQuitada(BaseModel):
    """`52l` — o que o cartão diz da dívida: a observação ou, sem ela, o valor e a data."""

    descricao: str | None
    valor_formatado: str
    emprestado_em: date


class QuitacaoNosQuitados(BaseModel):
    """`52k` — a quitação que fez a pessoa entrar em Quitados, e que ainda pode ser desfeita."""

    journal_id: str
    expira_em: datetime
    devedor_id: str
    nome: str
    #: Quantas dívidas esta quitação acertou.
    quantidade: int
    #: A dívida, quando foi uma só: o cartão diz qual.
    divida: DividaQuitada | None = None


class ListaDeQuitados(BaseModel):
    """`27e` — quem já acertou, e o total que a lista resume."""

    devedores: list[DevedorNaLista]

    #: Tudo que já voltou, somado sobre a lista inteira. Vai com **centavo** (RN-183): é o
    #: número que a pessoa confere contra o próprio bolso, não uma grandeza de leitura rápida.
    total_pago_centavos: int
    total_pago_formatado: str

    #: Quantas dívidas foram acertadas ao todo — uma pessoa pode ter acertado várias.
    quantidade_de_dividas: int

    #: `52k` — um cartão por pessoa que acabou de entrar aqui, o mais novo em cima.
    quitacoes_recentes: list[QuitacaoNosQuitados] = Field(default_factory=list)

    #: A quitação mais antiga da lista, para o "desde abril" do topo. Nula na lista vazia.
    desde: date | None = None


class QuitacaoDesfazivel(BaseModel):
    """`52h`/`52i` — a quitação que ainda pode ser desfeita, inteira, por um cartão só (RN-201)."""

    journal_id: str
    expira_em: datetime
    #: O que faltava no momento da quitação: "Os R$ 430,00 que faltavam…".
    valor_formatado: str
    #: As dívidas quitadas por ela; o app diz qual foi, ou quantas.
    dividas: list[str]
    #: `52l` — quantas a ação deixou em aberto: o texto sai do resultado, não da contagem de
    #: agora. Nulo nas quitações de antes de o número ser guardado.
    abertas_depois: int | None = None


class DetalheDoDevedor(BaseModel):
    """`1h` com uma dívida, `7b` com duas ou mais."""

    id: str
    nome: str
    inicial: str
    status: str
    dias_de_atraso: int
    total_aberto_centavos: int
    total_aberto_formatado: str
    total_pago_centavos: int
    total_pago_formatado: str
    total_emprestado_centavos: int
    total_emprestado_formatado: str
    percentual_pago: int
    dividas: list[DividaLida]
    mensagem_de_cobranca: str = Field(description="Texto pronto do WhatsApp, editável no app")
    #: `52h` — nula fora dos 5 minutos, ou nas respostas que não leem o journal.
    quitacao_recente: QuitacaoDesfazivel | None = None


class PedidoDeDivida(BaseModel):
    """`1g` — os 4 campos visíveis mais a observação."""

    nome: str
    valor_centavos: int
    emprestado_em: date
    vence_em: date | None = None
    descricao: str | None = None


class PedidoDeEdicaoDePagamento(BaseModel):
    """`11d` — a linha do pagamento, editada onde ela está (RN-113)."""

    valor_centavos: int | None = None
    pago_em: date | None = None


class PedidoDeEdicaoDePagamentoNaDivida(PedidoDeEdicaoDePagamento):
    """A mesma edição, dentro do pedido da dívida — e por isso com o id junto."""

    id: uuid.UUID


class PedidoDeEdicaoDeDivida(BaseModel):
    """`11d` — valor, datas, observação e a pessoa (RN-111)."""

    valor_centavos: int | None = None
    emprestado_em: date | None = None
    vence_em: date | None = None
    limpar_vencimento: bool = False
    descricao: str | None = None
    #: RN-111 — "Trocar" move a dívida inteira, com os pagamentos dela, para outra pessoa.
    devedor_id: uuid.UUID | None = None
    #: RN-113 — a linha de pagamento que estava aberta em `11d`. Vai na mesma transação que o
    #: resto: a tela tem um ponto de confirmação só, e separar as duas chamadas fazia cada uma
    #: ser julgada contra o estado antigo da outra — subir a dívida e o pagamento juntos era
    #: sempre recusado.
    pagamento: PedidoDeEdicaoDePagamentoNaDivida | None = None


class PedidoDeRenomeacao(BaseModel):
    """`4e` — "Renomear pessoa": corrige o nome em todas as dívidas dela (RN-112)."""

    nome: str


class PedidoDePagamento(BaseModel):
    """`1i` e `7c`.

    `divida_id` nulo aciona o padrão "mais antiga primeiro" (RN-081); preenchido, o valor vai
    inteiro para a dívida escolhida (RN-085).
    """

    valor_centavos: int
    pago_em: date
    divida_id: str | None = None


class DividaEditada(BaseModel):
    """`11d` — mudar o vencimento é reversível por 5 minutos (RN-120)."""

    devedor: DetalheDoDevedor
    desfazer: AcaoDesfazivel | None = Field(
        default=None, description="Presente só quando o vencimento mudou"
    )


class PagamentoRegistrado(BaseModel):
    devedor: DetalheDoDevedor
    quitou: bool = Field(description="`1t` estado QUITADO — dispara a celebração")
    quitado_centavos: int = Field(
        description="O saldo que esta operação encerrou — o 'R$ 450 que faltavam' de `1t`. "
        "É o antes menos o depois: o app não consegue derivá-lo, porque o devedor devolvido já "
        "está com o saldo novo, e em RN-056 nada foi pago."
    )
    quitado_formatado: str
    desfazer: AcaoDesfazivel


class ArquivoExportado(BaseModel):
    """`11f` — o histórico pronto para ser compartilhado.

    O conteúdo vai em base64 dentro do JSON, e não como corpo binário, porque o client Dart é
    gerado do OpenAPI: uma resposta binária vira `void` no client e os bytes se perdem no meio
    do caminho — o app mostrava "arquivo gerado" sem arquivo nenhum.
    """

    nome: str = Field(description='Como em `11f`: "Carlos-Silva-historico.pdf"')
    tipo: str = Field(description="`application/pdf` ou `text/csv`")
    conteudo_base64: str

    #: "2 dívidas · 3 pagamentos" — a linha que o sheet mostra embaixo do nome.
    resumo: str


class PreviaDaExportacao(BaseModel):
    """`25b` — o que a frase acima do botão promete, antes de gerar coisa nenhuma.

    "Vai sair 1 planilha com 38 dívidas e 51 pagamentos": quem é leigo não sabe o que é CSV, mas
    sabe o que é uma planilha com 38 dívidas. Os números saem da mesma seleção do arquivo
    (RN-177).
    """

    dividas: int
    pagamentos: int

    #: Quantas pessoas entram no recorte — "de 4 pessoas" quando o filtro é "Escolher pessoas".
    pessoas: int

    #: Como o período se chama em português: "Tudo", "Setembro de 2026", "De 01/09 a 30/09".
    titulo: str
