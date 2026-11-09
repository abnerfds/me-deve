"""O app instalado é sempre mais novo ou mais velho que o servidor, nunca igual.

Uma pessoa com a versão de ontem no celular fala com o servidor de hoje, e a de hoje fala com o
servidor de ontem enquanto o deploy não sai. Um campo **obrigatório** acrescentado a um esquema de
resposta quebra o primeiro caso: o cliente gerado recusa o corpo inteiro e a tela vira erro.

Foi o que aconteceu com `origem` do pagamento: o detalhe do devedor parou de abrir no aparelho
enquanto a lista, que não lê pagamentos, continuava funcionando.

A lista abaixo é congelada de propósito. Acrescentar campo obrigatório a uma resposta exige passar
por aqui e responder à pergunta: quem tem a versão anterior instalada aguenta?
"""

from __future__ import annotations

from typing import Any

import pytest
from fastapi import FastAPI

from app.principal import criar_app


@pytest.fixture(scope="module")
def openapi_publicado() -> dict[str, Any]:
    """O contrato como ele sai daqui — sem banco, sem rede: é só a forma."""
    aplicacao: FastAPI = criar_app()
    return aplicacao.openapi()


#: Esquemas devolvidos em resposta e os campos que o cliente pode exigir de cada um.
#:
#: Só entra aqui campo que existe desde a primeira versão publicada, ou cuja ausência o app trata.
OBRIGATORIOS_POR_ESQUEMA: dict[str, set[str]] = {
    "AcaoDesfazivel": {"expira_em", "journal_id"},
    "ArquivoExportado": {"conteudo_base64", "nome", "resumo", "tipo"},
    # Esquema novo do `t25`: nasce com estes quatro, e nenhuma versão instalada o recebe hoje.
    "PreviaDaExportacao": {"dividas", "pagamentos", "pessoas", "titulo"},
    # Esquema novo do `52h`: só vem dentro de `quitacao_recente`, que é opcional; nenhuma versão
    # instalada o recebe hoje.
    "QuitacaoDesfazivel": {"dividas", "expira_em", "journal_id", "valor_formatado"},
    # Esquemas novos do `52k`: só vêm dentro de `quitacoes_recentes`, que tem padrão.
    "DividaQuitada": {"descricao", "emprestado_em", "valor_formatado"},
    "QuitacaoNosQuitados": {"devedor_id", "expira_em", "journal_id", "nome", "quantidade"},
    "BlocoDaConversa": {"tipo"},
    "CampoDaProposta": {"rotulo", "valor"},
    "ConfiguracoesAtualizadas": {"perfil"},
    "ContaCriada": {"perfil", "sessao"},
    # Esquemas novos da web (RN-106): nascem com estes campos, e só a web os lê.
    "ContaNaWeb": {"perfil", "sessao"},
    "SessaoDaWeb": {"expira_em", "token_de_acesso"},
    "DetalheDoDevedor": {
        "dias_de_atraso",
        "dividas",
        "id",
        "inicial",
        "mensagem_de_cobranca",
        "nome",
        "percentual_pago",
        "status",
        "total_aberto_centavos",
        "total_aberto_formatado",
        "total_emprestado_centavos",
        "total_emprestado_formatado",
        "total_pago_centavos",
        "total_pago_formatado",
    },
    "DevedorAtrasado": {
        "dias_de_atraso",
        "id",
        "inicial",
        "nome",
        "saldo_centavos",
        "saldo_formatado",
    },
    "DevedorNaLista": {
        "data_de_referencia",
        "descricao",
        "dias_de_atraso",
        "id",
        "inicial",
        "nome",
        "percentual_pago",
        "quantidade_atrasadas",
        "quantidade_de_dividas",
        "saldo_centavos",
        "saldo_formatado",
        "status",
        "total_emprestado_centavos",
        "total_pago_centavos",
        "total_pago_formatado",
    },
    "DividaEditada": {"devedor"},
    # Esquema novo do `t27`: a rota de quitados devolvia uma lista crua e passou a devolver o
    # objeto com o total do topo de `27e`. Nenhuma versão publicada o recebe hoje.
    "ListaDeQuitados": {
        "devedores",
        "quantidade_de_dividas",
        "total_pago_centavos",
        "total_pago_formatado",
    },
    "DividaLida": {
        "descricao",
        "dias_de_atraso",
        "emprestado_em",
        "id",
        "pagamentos",
        "percentual_pago",
        "quitada_em",
        "saldo_centavos",
        "saldo_formatado",
        "status",
        "total_pago_centavos",
        "total_pago_formatado",
        "valor_centavos",
        "valor_formatado",
        "vence_em",
    },
    "ErroDaApi": {"mensagem"},
    "HistoricoDoTeo": {"comandos_gratis_por_dia", "mensagens", "pro"},
    "MensagemDaConversa": {"id", "papel", "texto"},
    "MesDoGrafico": {"ano", "mes", "recebido_centavos", "recebido_formatado", "rotulo"},
    # Esquemas novos do `t45` (o extrato do Resumo): nascem com estes campos, e nenhuma versão
    # instalada chama a rota hoje.
    "Extrato": {
        "devedores_atrasados",
        "meses",
        "total_aberto_centavos",
        "total_aberto_formatado",
        "total_atrasado_centavos",
        "total_atrasado_formatado",
    },
    "MesDoExtrato": {
        "ano",
        "dividas_novas",
        "emprestado_centavos",
        "emprestado_formatado",
        "mes",
        "movimentos",
        "nome",
        "pagamentos",
        "recebido_centavos",
        "recebido_formatado",
        "rotulo",
    },
    "MovimentoDoExtrato": {
        "data",
        "devedor_id",
        "nome",
        "pagamento",
        "valor_centavos",
        "valor_formatado",
    },
    "MesExportado": {"ano", "mes"},
    "PagamentoLido": {
        "desfeito",
        "id",
        "pago_em",
        "saldo_apos_centavos",
        "saldo_apos_formatado",
        "valor_centavos",
        "valor_formatado",
    },
    "PagamentoRegistrado": {
        "desfazer",
        "devedor",
        "quitado_centavos",
        "quitado_formatado",
        "quitou",
    },
    "PaginaDeDevedores": {
        "devedores",
        "percentual_recebido",
        "proximo_cursor",
        "quantidade_quitados",
        "total_aberto_centavos",
        "total_aberto_formatado",
        "total_recebido_centavos",
        "total_recebido_formatado",
    },
    "Perfil": {
        "em_carencia",
        "email",
        "id",
        "lembrete_atraso",
        "lembrete_diario",
        "nome",
        "pro",
        "pro_ate",
    },
    "RespostaDoTeo": {"blocos", "comandos_gratis_por_dia", "mensagem_id", "pro"},
    "Resumo": {
        "atrasados",
        "devedores_ativos",
        "devedores_atrasados",
        "grafico",
        "melhor_mes",
        "mes_corrente",
        "percentual_atrasado_do_aberto",
        "percentual_recebido",
        "recebido_no_mes_centavos",
        "recebido_no_mes_formatado",
        "total_aberto_centavos",
        "total_aberto_formatado",
        "total_atrasado_centavos",
        "total_emprestado_centavos",
        "total_emprestado_formatado",
        "total_recebido_centavos",
        "total_recebido_formatado",
    },
    "Sessao": {"expira_em", "token_de_acesso", "token_de_renovacao"},
    # Esquemas novos do acompanhamento (RN-185 a RN-199): nascem com estes campos, e nenhuma
    # versão instalada os recebe hoje.
    "Acompanhamentos": {"avisos", "quem_emprestou"},
    "AvisoDeFimLido": {"id", "nome"},
    "ConviteAceito": {"nome", "quem_emprestou_id"},
    "ConviteCriado": {"por", "vale_ate"},
    "ConviteRecebido": {"criado_em", "estado", "id", "quem_convidou", "vale_ate"},
    "DividaAcompanhada": {
        "dias_de_atraso",
        "emprestado_em",
        "id",
        "pagamentos",
        "percentual_pago",
        "quitada_em",
        "saldo_centavos",
        "saldo_formatado",
        "status",
        "total_pago_centavos",
        "total_pago_formatado",
        "valor_centavos",
        "valor_formatado",
        "vence_em",
    },
    "EstadoDoAcompanhamento": {"estado"},
    "Notificacoes": {"convites", "email_confirmado", "novas"},
    "PagamentoAcompanhado": {"pago_em", "valor_centavos", "valor_formatado"},
    "PreviaDoConvite": {"ja_acompanha", "quantidade_de_dividas", "quem_convidou", "vale_ate"},
    "QuemEmprestou": {
        "dias_de_atraso",
        "dias_para_vencer",
        "dividas",
        "id",
        "inicial",
        "nome",
        "percentual_pago",
        "quantidade_atrasadas",
        "quantidade_de_dividas",
        "status",
        "total_aberto_centavos",
        "total_aberto_formatado",
        "total_emprestado_centavos",
        "total_emprestado_formatado",
        "total_pago_centavos",
        "total_pago_formatado",
    },
}


def _esquemas_de_resposta(openapi: dict[str, Any]) -> set[str]:
    """Os esquemas que aparecem em alguma resposta — pedidos podem exigir o que quiserem."""
    encontrados: set[str] = set()

    def visitar(no: Any) -> None:
        if isinstance(no, dict):
            referencia = no.get("$ref")
            if isinstance(referencia, str) and referencia.startswith("#/components/schemas/"):
                encontrados.add(referencia.rsplit("/", 1)[-1])
            for valor in no.values():
                visitar(valor)
        elif isinstance(no, list):
            for valor in no:
                visitar(valor)

    for caminho in openapi["paths"].values():
        for operacao in caminho.values():
            visitar(operacao.get("responses", {}))

    # Um esquema referenciado por outro também chega ao cliente.
    esquemas = openapi["components"]["schemas"]
    fronteira = set(encontrados)
    while fronteira:
        atual = fronteira.pop()
        antes = set(encontrados)
        visitar(esquemas.get(atual, {}))
        fronteira |= encontrados - antes
    return encontrados


def test_nenhuma_resposta_ganhou_campo_obrigatorio_sem_passar_por_aqui(
    openapi_publicado: dict[str, Any],
) -> None:
    openapi = openapi_publicado
    esquemas = openapi["components"]["schemas"]

    novos: dict[str, set[str]] = {}
    for nome in sorted(_esquemas_de_resposta(openapi)):
        # Esquemas de erro de validação do próprio FastAPI não são contrato nosso.
        if nome in {"HTTPValidationError", "ValidationError"}:
            continue
        obrigatorios = set(esquemas.get(nome, {}).get("required", []))
        conhecidos = OBRIGATORIOS_POR_ESQUEMA.get(nome, set())
        se_sobrar = obrigatorios - conhecidos
        if se_sobrar:
            novos[nome] = se_sobrar

    assert not novos, (
        "campo obrigatório novo em resposta — quem tem a versão anterior instalada recusaria o "
        f"corpo inteiro. Dê um padrão ao campo, ou registre a decisão aqui: {novos}"
    )


def test_a_lista_nao_cita_esquema_que_nao_existe(openapi_publicado: dict[str, Any]) -> None:
    """Esquema renomeado ou removido deixaria uma entrada morta protegendo nada."""
    esquemas = set(openapi_publicado["components"]["schemas"])
    fantasmas = set(OBRIGATORIOS_POR_ESQUEMA) - esquemas
    assert not fantasmas, f"a lista cita esquema que não existe mais: {sorted(fantasmas)}"
