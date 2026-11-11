"""Recursos do Pro, desfazer de vencimento e operação — `11f`, `2a`, `4f`, `11d`, `1m`."""

from __future__ import annotations

import base64
import io
import threading
import uuid
from datetime import datetime, timedelta
from typing import Any

import pytest
from httpx import AsyncClient, Response
from pypdf import PdfReader
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio.relogio import FUSO
from app.infra import seguranca, tabelas
from app.servicos import exportacao
from tests.api.conftest import Conta
from tests.dominio import cenario


def _texto_do_pdf(conteudo: bytes) -> str:
    """Lê o PDF de volta com outra biblioteca: o teste não pode confiar em quem gerou."""
    return "\n".join(pagina.extract_text() for pagina in PdfReader(io.BytesIO(conteudo)).pages)


def _corrido(texto: str) -> str:
    """O texto sem as quebras de linha do parágrafo: a frase inteira, onde quer que ela quebre."""
    return " ".join(texto.split())


def _arquivo(resposta: Response) -> tuple[str, bytes, str]:
    """Nome, bytes e resumo do arquivo exportado (`11f`)."""
    corpo = resposta.json()
    return corpo["nome"], base64.b64decode(corpo["conteudo_base64"]), corpo["resumo"]


CONSERTO = {
    "nome": "Carlos Silva",
    "valor_centavos": 60000,
    "emprestado_em": "2026-06-02",
    "vence_em": "2026-08-15",
    "descricao": "Conserto do carro",
}


async def _virar_pro(sessao: AsyncSession, conta: Conta) -> None:
    """RN-141 — a assinatura é decidida no servidor, nunca pelo cliente (RN-140)."""
    await sessao.execute(
        update(tabelas.Usuario)
        .where(tabelas.Usuario.email == conta.email)
        .values(pro_ate=datetime(2026, 9, 27, 12, 0, tzinfo=FUSO))
    )
    await sessao.commit()


# ---------------------------------------------------------------------------
# Exportação — `11f`
# ---------------------------------------------------------------------------


async def test_pdf_do_mes_conta_so_o_que_entrou_no_mes(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession
) -> None:
    """`4d` — "Me manda o PDF de agosto"."""
    await _virar_pro(sessao_da_api, marina)
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    for valor, dia in ((15000, "2026-08-10"), (5000, "2026-08-20"), (9000, "2026-07-30")):
        await cliente.post(
            f"/devedores/{carlos['id']}/pagamentos",
            json={"valor_centavos": valor, "pago_em": dia},
            headers=marina.cabecalho,
        )

    resposta = await cliente.get("/exportacoes/mensal.pdf?ano=2026&mes=8", headers=marina.cabecalho)
    assert resposta.status_code == 200, resposta.text
    nome, conteudo, resumo = _arquivo(resposta)

    assert resumo == "2 pagamentos · R$ 200 recebidos"
    assert nome == "agosto-2026-historico.pdf"
    texto = _texto_do_pdf(conteudo)
    # O mês é o relatório "por período", do dia 1 ao último dia.
    assert "01/08/2026 a 31/08/2026 · gerado em 27/08/2026 às" in texto
    assert "Recebi no período\nR$ 200,00" in texto
    assert "+R$ 150,00" in texto
    assert "10/08/2026" in texto
    # O de julho não entra na conta nem no histórico: a dívida entra pelo saldo de 01/08.
    assert "30/07/2026" not in texto
    assert "Saldo anterior · Conserto do carro, empréstimo de 02/06/2026" in _corrido(texto)


async def test_pdf_do_mes_so_enxerga_quem_pediu(
    cliente: AsyncClient, marina: Conta, bob: Conta, sessao_da_api: AsyncSession
) -> None:
    """RN-091 — o mês do Bob não conta o que a Marina recebeu."""
    await _virar_pro(sessao_da_api, marina)
    await _virar_pro(sessao_da_api, bob)
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-08-10"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.get("/exportacoes/mensal.pdf?ano=2026&mes=8", headers=bob.cabecalho)
    assert resposta.status_code == 200, resposta.text
    _, _, resumo = _arquivo(resposta)
    assert resumo == "0 pagamentos · R$ 0 recebidos"


async def test_pdf_do_mes_sem_pro_responde_402(cliente: AsyncClient, marina: Conta) -> None:
    """RN-145 — vale para a exportação por voz igual à de `11f`."""
    resposta = await cliente.get("/exportacoes/mensal.pdf?ano=2026&mes=8", headers=marina.cabecalho)
    assert resposta.status_code == 402
    assert resposta.json()["mensagem"] == "Isso faz parte do Me Deve Pro."


async def test_mes_fora_do_calendario_e_recusado(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession
) -> None:
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(
        "/exportacoes/mensal.pdf?ano=2026&mes=13", headers=marina.cabecalho
    )
    assert resposta.status_code == 422
    assert resposta.json()["mensagem"] == "Mês precisa estar entre 1 e 12."

    antigo = await cliente.get("/exportacoes/mensal.pdf?ano=1999&mes=8", headers=marina.cabecalho)
    assert antigo.status_code == 422
    assert antigo.json()["mensagem"] == "Ano fora do que dá para exportar."


async def test_pdf_de_um_pagamento_fala_no_singular(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession
) -> None:
    """Um pagamento único fala no singular, como a linha do card.

    O nome antigo prometia "usa o mês corrente por padrão" e mandava `?ano=2026&mes=8` — o
    contrário do que dizia. O padrão do mês corrente é da ferramenta do Téo, e quem o verifica é
    `test_exportar_mes_sem_mes_usa_o_corrente`; nesta rota, ano e mês são obrigatórios.
    """
    await _virar_pro(sessao_da_api, marina)
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-08-10"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.get("/exportacoes/mensal.pdf?ano=2026&mes=8", headers=marina.cabecalho)
    _, _, resumo = _arquivo(resposta)
    assert resumo == "1 pagamento · R$ 150 recebidos"


async def test_pdf_do_mes_longo_pagina(
    cliente: AsyncClient, marina: Conta, sessao_da_api: AsyncSession
) -> None:
    """Um mês cheio não cabe numa folha — e nenhum pagamento pode sumir na borda."""
    await _virar_pro(sessao_da_api, marina)
    devedor = await cliente.post(
        "/dividas", json={**CONSERTO, "valor_centavos": 600000}, headers=marina.cabecalho
    )
    devedor_id = devedor.json()["id"]
    for _ in range(40):
        await cliente.post(
            f"/devedores/{devedor_id}/pagamentos",
            json={"valor_centavos": 1000, "pago_em": "2026-08-10"},
            headers=marina.cabecalho,
        )

    resposta = await cliente.get("/exportacoes/mensal.pdf?ano=2026&mes=8", headers=marina.cabecalho)
    conteudo = _arquivo(resposta)[1]
    # Contado pelo pypdf, não por substring: `/Page` aparece várias vezes num PDF de uma página
    # só. O histórico já começa na segunda folha, então "vira a página" é passar da segunda.
    paginas = PdfReader(io.BytesIO(conteudo)).pages
    assert len(paginas) >= 3
    texto = _texto_do_pdf(conteudo)
    assert "Carlos Silva · continuação" in texto
    assert texto.count("+R$ 10,00") == 40


async def test_exportar_sem_pro_responde_402(cliente: AsyncClient, marina: Conta) -> None:
    """RN-145 — sem assinatura, o app abre o convite do plano (`4f`)."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()

    resposta = await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=marina.cabecalho)
    assert resposta.status_code == 402
    assert resposta.json()["mensagem"] == "Isso faz parte do Me Deve Pro."
    assert resposta.json()["regra"] == "RN-145"


async def test_exportar_com_pro_devolve_o_csv(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`11f` — "Carlos-Silva-historico", com as dívidas e os pagamentos."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-10"},
        headers=marina.cabecalho,
    )
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=marina.cabecalho)
    assert resposta.status_code == 200
    nome, conteudo, _ = _arquivo(resposta)
    assert nome == "Carlos-Silva-historico.csv"

    # `design/Relatorio CSV.dc.html` — UTF-8 com BOM, uma linha por movimentação, valores que
    # a planilha soma e a situação de hoje (o Conserto venceu em 15/08 e hoje é 27/08).
    assert conteudo.startswith(b"\xef\xbb\xbf")
    assert conteudo.decode("utf-8-sig").splitlines() == [
        "Data;Pessoa;Dívida;Tipo;Valor;Saldo da dívida;Vencimento;Situação",
        "02/06/2026;Carlos Silva;Conserto do carro;Empréstimo;600,00;600,00;15/08/2026;Atrasado",
        "10/07/2026;Carlos Silva;Conserto do carro;Pagamento;150,00;450,00;15/08/2026;Atrasado",
    ]


async def test_o_perfil_conta_os_relatorios_do_mes(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-145 — `12b` mostra "N relatórios gerados este mês", e o N é da conta.

    Sem esta contagem o card "CSV e PDF ilimitados" teria de mostrar uma frase fixa, e o desenho
    pede ali um dado real.
    """
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await _virar_pro(sessao_da_api, marina)

    antes = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert antes["relatorios_no_mes"] == 0

    await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=marina.cabecalho)
    await cliente.get(f"/exportacoes/{carlos['id']}.pdf", headers=marina.cabecalho)
    await cliente.get("/exportacoes/mensal.pdf?ano=2026&mes=8", headers=marina.cabecalho)

    depois = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert depois["relatorios_no_mes"] == 3


async def test_o_contador_e_de_quem_exportou(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta, bob: Conta
) -> None:
    """RN-145 com RN-091 — o número é da conta, e de mais nenhuma.

    Sem o filtro por dono, `12b` somaria as exportações do app inteiro e contaria para a Marina
    o que o Bob gerou.
    """
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=bob.cabecalho)).json()
    await _virar_pro(sessao_da_api, bob)
    await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=bob.cabecalho)
    await cliente.get(f"/exportacoes/{carlos['id']}.pdf", headers=bob.cabecalho)

    dela = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    dele = (await cliente.get("/configuracoes", headers=bob.cabecalho)).json()
    assert dela["relatorios_no_mes"] == 0
    assert dele["relatorios_no_mes"] == 2


async def test_o_teo_gerando_o_resumo_nao_conta_relatorio(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-145 — o Téo monta o card com a linha de resumo e **joga o PDF fora**.

    Contar ali daria o oposto do que a regra promete: o número subiria por um arquivo que a
    pessoa nunca recebeu, e ficaria parado quando ela recebesse um de verdade.
    """
    from app.servicos import exportacao

    await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)
    await _virar_pro(sessao_da_api, marina)
    usuario = await sessao_da_api.get(tabelas.Usuario, uuid.UUID(marina.id))
    assert usuario is not None

    # O mesmo caminho que a ferramenta do Téo usa por dentro.
    await exportacao.exportar_mes(sessao_da_api, usuario, 2026, 8, cenario.RELOGIO.agora())

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["relatorios_no_mes"] == 0


async def test_a_exportacao_recusada_nao_entra_na_conta(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-145 — o que não saiu não é relatório gerado.

    Contar a tentativa faria o número da tela desmentir o que a pessoa recebeu — e quem não é
    Pro veria o contador subir sem nunca ter tido um arquivo na mão.
    """
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()

    recusada = await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=marina.cabecalho)
    assert recusada.status_code == 402

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["relatorios_no_mes"] == 0


async def test_o_contador_e_do_mes_corrente_no_fuso_daqui(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-145 com RN-060 — o corte é o mês civil de São Paulo, não o de UTC.

    O relógio do teste está em 27/08. Uma exportação de julho não conta, e uma das 22h de 31/07
    em São Paulo — que em UTC já é agosto — também não: ela é de julho aqui.
    """
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await _virar_pro(sessao_da_api, marina)
    await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=marina.cabecalho)

    sessao_da_api.add(
        tabelas.Exportacao(
            usuario_id=uuid.UUID(marina.id),
            formato="pdf",
            criado_em=datetime(2026, 7, 31, 22, 0, tzinfo=FUSO),
        )
    )
    await sessao_da_api.flush()

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["relatorios_no_mes"] == 1


async def test_exportacao_de_divida_sem_pagamento_traz_o_saldo_cheio(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`11f` — dívida ainda sem nenhum pagamento sai na linha do empréstimo, com o saldo cheio."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=marina.cabecalho)
    linhas = _arquivo(resposta)[1].decode("utf-8-sig").splitlines()
    assert linhas[1:] == [
        "02/06/2026;Carlos Silva;Conserto do carro;Empréstimo;600,00;600,00;15/08/2026;Atrasado"
    ]


async def test_pdf_sem_pro_responde_402(cliente: AsyncClient, marina: Conta) -> None:
    """RN-145 — o mesmo muro do CSV; o app abre o convite de `4f`."""
    devedor = await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)
    resposta = await cliente.get(
        f"/exportacoes/{devedor.json()['id']}.pdf", headers=marina.cabecalho
    )

    assert resposta.status_code == 402
    assert resposta.json()["regra"] == "RN-145"


async def test_pdf_com_pro_sai_como_arquivo(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`11f` — "Carlos-Silva-historico.pdf", pronto para o WhatsApp."""
    devedor = await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)
    devedor_id = devedor.json()["id"]
    await cliente.post(
        f"/devedores/{devedor_id}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-10"},
        headers=marina.cabecalho,
    )
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(f"/exportacoes/{devedor_id}.pdf", headers=marina.cabecalho)

    assert resposta.status_code == 200
    nome, conteudo, resumo = _arquivo(resposta)
    assert nome == "Carlos-Silva-historico.pdf"
    assert resposta.json()["tipo"] == "application/pdf"
    assert resumo == "1 dívida · 1 pagamento"
    # PDF de verdade: assinatura do formato.
    assert conteudo.startswith(b"%PDF-")
    assert conteudo.rstrip().endswith(b"%%EOF")


async def test_pdf_traz_o_historico_dentro(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """O arquivo é a prova do acerto: nome, totais e cada linha do histórico têm que estar lá."""
    devedor = await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)
    devedor_id = devedor.json()["id"]
    await cliente.post(
        f"/devedores/{devedor_id}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-07-10"},
        headers=marina.cabecalho,
    )
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(f"/exportacoes/{devedor_id}.pdf", headers=marina.cabecalho)
    texto = _texto_do_pdf(_arquivo(resposta)[1])

    # `11f` é o relatório "por pessoas", com uma pessoa só.
    assert "Tudo · 1 pessoa · gerado em 27/08/2026 às" in texto
    assert "1 pessoa escolhida: Carlos Silva." in texto
    assert "Ainda tenho a receber em 27/08/2026 · só de 1 pessoa\nR$ 450,00" in texto
    assert "Empréstimo · Conserto do carro" in texto
    assert "10/07/2026\nPagamento\n+R$ 150,00\nR$ 450,00" in texto
    assert "R$ 600,00" in texto


async def test_pdf_de_historico_longo_pagina(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """Trinta pagamentos não cabem numa folha — e não podem sumir na borda."""
    devedor = await cliente.post(
        "/dividas",
        json={**CONSERTO, "valor_centavos": 600000},
        headers=marina.cabecalho,
    )
    devedor_id = devedor.json()["id"]
    for _ in range(40):
        await cliente.post(
            f"/devedores/{devedor_id}/pagamentos",
            json={"valor_centavos": 1000, "pago_em": "2026-07-10"},
            headers=marina.cabecalho,
        )
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(f"/exportacoes/{devedor_id}.pdf", headers=marina.cabecalho)

    conteudo = _arquivo(resposta)[1]
    # Contado pelo pypdf, não por substring: `/Page` aparece várias vezes num PDF de uma página
    # só. O histórico já começa na segunda folha, então "vira a página" é passar da segunda.
    paginas = PdfReader(io.BytesIO(conteudo)).pages
    assert len(paginas) >= 3
    texto = _texto_do_pdf(conteudo)
    assert "Carlos Silva · continuação" in texto
    assert texto.count("+R$ 10,00") == 40
    assert f"Página {len(paginas)} de {len(paginas)}" in texto


async def test_nome_com_emoji_nao_derruba_a_exportacao(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`Content-Disposition` é latin-1: um nome com emoji derrubava a exportação com 500."""
    devedor = await cliente.post(
        "/dividas",
        json={**CONSERTO, "nome": "Ana 💜 Beatriz"},
        headers=marina.cabecalho,
    )
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(
        f"/exportacoes/{devedor.json()['id']}.pdf", headers=marina.cabecalho
    )

    assert resposta.status_code == 200
    assert _arquivo(resposta)[0] == "Ana-Beatriz-historico.pdf"


async def test_nome_sem_nenhuma_letra_ainda_gera_arquivo(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    devedor = await cliente.post(
        "/dividas", json={**CONSERTO, "nome": "💜💜"}, headers=marina.cabecalho
    )
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(
        f"/exportacoes/{devedor.json()['id']}.csv", headers=marina.cabecalho
    )

    assert _arquivo(resposta)[0] == "historico.csv"


async def test_csv_neutraliza_formula_no_nome_e_na_observacao(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """O arquivo é feito para ser mandado adiante: célula que começa com `=` executa no Excel."""
    await cliente.post(
        "/dividas",
        json={
            **CONSERTO,
            "nome": '=HYPERLINK("http://x")',
            "descricao": "@SUM(A1:A9)",
        },
        headers=marina.cabecalho,
    )
    await _virar_pro(sessao_da_api, marina)

    lista = await cliente.get("/devedores", headers=marina.cabecalho)
    devedor_id = lista.json()["devedores"][0]["id"]
    conteudo = _arquivo(
        await cliente.get(f"/exportacoes/{devedor_id}.csv", headers=marina.cabecalho)
    )[1].decode("utf-8")

    assert "'=HYPERLINK" in conteudo
    assert "'@SUM(A1:A9)" in conteudo


async def test_exportacao_de_outro_usuario_responde_404(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta, bob: Conta
) -> None:
    """RN-091 vale também no recurso Pro."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await _virar_pro(sessao_da_api, bob)

    resposta = await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=bob.cabecalho)
    assert resposta.status_code == 404


async def test_assinatura_expirada_perde_o_recurso(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-142 — o Pro vale até o fim do período pago, e não além."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await sessao_da_api.execute(
        update(tabelas.Usuario)
        .where(tabelas.Usuario.email == marina.email)
        .values(pro_ate=datetime(2026, 8, 26, 12, 0, tzinfo=FUSO))
    )
    await sessao_da_api.commit()

    resposta = await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=marina.cabecalho)
    assert resposta.status_code == 402


# ---------------------------------------------------------------------------
# Desfazer a mudança de vencimento — `11d` + RN-120
# ---------------------------------------------------------------------------


async def test_mudar_o_vencimento_e_reversivel(cliente: AsyncClient, marina: Conta) -> None:
    """RN-120 — "Vencimento atualizado · Desfazer" de `4c`."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    divida_id = carlos["dividas"][0]["id"]

    editada = await cliente.patch(
        f"/dividas/{divida_id}", json={"vence_em": "2026-09-15"}, headers=marina.cabecalho
    )
    assert editada.json()["devedor"]["dividas"][0]["status"] == "em_dia"
    journal_id = editada.json()["desfazer"]["journal_id"]
    assert journal_id

    assert (
        await cliente.post(f"/journal/{journal_id}/desfazer", headers=marina.cabecalho)
    ).status_code == 204

    detalhe = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    assert detalhe["dividas"][0]["vence_em"] == "2026-08-15"
    assert detalhe["dividas"][0]["status"] == "atrasada"


async def test_desfazer_limpeza_de_vencimento_devolve_a_data(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-121 — o journal guarda o valor anterior, inclusive quando ele era nulo."""
    sem_data = {**CONSERTO, "vence_em": None}
    carlos = (await cliente.post("/dividas", json=sem_data, headers=marina.cabecalho)).json()
    divida_id = carlos["dividas"][0]["id"]

    editada = await cliente.patch(
        f"/dividas/{divida_id}", json={"vence_em": "2026-09-15"}, headers=marina.cabecalho
    )
    await cliente.post(
        f"/journal/{editada.json()['desfazer']['journal_id']}/desfazer",
        headers=marina.cabecalho,
    )

    detalhe = (await cliente.get(f"/devedores/{carlos['id']}", headers=marina.cabecalho)).json()
    assert detalhe["dividas"][0]["vence_em"] is None


async def test_editar_sem_mexer_no_vencimento_nao_gera_desfazer(
    cliente: AsyncClient, marina: Conta
) -> None:
    """RN-120 — só o que muda estado reversível ganha "Desfazer"."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    editada = await cliente.patch(
        f"/dividas/{carlos['dividas'][0]['id']}",
        json={"descricao": "Conserto e revisão"},
        headers=marina.cabecalho,
    )
    assert editada.json()["desfazer"] is None


async def test_desfazer_journal_de_outro_usuario_responde_404(
    cliente: AsyncClient, marina: Conta, bob: Conta
) -> None:
    """RN-091."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    editada = await cliente.patch(
        f"/dividas/{carlos['dividas'][0]['id']}",
        json={"vence_em": "2026-09-15"},
        headers=marina.cabecalho,
    )
    resposta = await cliente.post(
        f"/journal/{editada.json()['desfazer']['journal_id']}/desfazer",
        headers=bob.cabecalho,
    )
    assert resposta.status_code == 404


# ---------------------------------------------------------------------------
# Operação
# ---------------------------------------------------------------------------


async def test_health_check_responde(cliente: AsyncClient) -> None:
    """Usado pelo deploy e pelo smoke test em produção."""
    resposta = await cliente.get("/saude")
    assert resposta.status_code == 200
    assert resposta.json() == {"status": "ok"}


async def test_login_regrava_hash_antigo(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """Argon2 sobe os parâmetros com o tempo; o hash é atualizado no próximo login."""
    from argon2 import PasswordHasher

    fraco = PasswordHasher(time_cost=1, memory_cost=8, parallelism=1).hash("senha-boa")
    await sessao_da_api.execute(
        update(tabelas.Usuario)
        .where(tabelas.Usuario.email == marina.email)
        .values(senha_hash=fraco)
    )
    await sessao_da_api.commit()

    resposta = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert resposta.status_code == 200

    novo = await sessao_da_api.scalar(
        select(tabelas.Usuario.senha_hash).where(tabelas.Usuario.email == marina.email)
    )
    assert novo != fraco
    assert seguranca.precisa_reprocessar(str(novo)) is False


async def test_renovacao_com_token_vencido_e_recusada(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-100 — o token de renovação também tem prazo."""
    await sessao_da_api.execute(
        update(tabelas.Sessao)
        .where(tabelas.Sessao.token_hash == seguranca.resumir_token(marina.token_de_renovacao))
        .values(expira_em=datetime(2026, 8, 27, 9, 0, tzinfo=FUSO) - timedelta(days=1))
    )
    await sessao_da_api.commit()

    resposta = await cliente.post(
        "/auth/renovar", json={"token_de_renovacao": marina.token_de_renovacao}
    )
    assert resposta.status_code == 401


# ---------------------------------------------------------------------------
# Exportação geral — `25a`, `25b`, `25c`
# ---------------------------------------------------------------------------


async def _cenario_de_exportacao(cliente: AsyncClient, conta: Conta) -> tuple[str, str]:
    """Duas pessoas, três dívidas e dois pagamentos, espalhados no tempo."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=conta.cabecalho)).json()
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 15000, "pago_em": "2026-08-10"},
        headers=conta.cabecalho,
    )
    bianca = (
        await cliente.post(
            "/dividas",
            json={"nome": "Bianca Ramos", "valor_centavos": 8000, "emprestado_em": "2026-08-26"},
            headers=conta.cabecalho,
        )
    ).json()
    return carlos["id"], bianca["id"]


async def test_exportacao_geral_traz_todo_mundo_num_arquivo_so(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`25b` — a folha de Ajustes exporta o conjunto, e não uma pessoa (RN-175)."""
    await _cenario_de_exportacao(cliente, marina)
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get("/exportacoes/dados.csv", headers=marina.cabecalho)
    assert resposta.status_code == 200, resposta.text
    nome, conteudo, resumo = _arquivo(resposta)

    # RN-178 — o nome carrega o recorte e o dia, para dois exports não se sobrescreverem.
    assert nome == "me-deve_2026-08-27.csv"
    assert resumo == "2 dívidas · 1 pagamento"

    # Todo mundo no mesmo arquivo, a movimentação mais antiga primeiro.
    linhas = conteudo.decode("utf-8-sig").splitlines()
    assert [linha.split(";")[:4] for linha in linhas[1:]] == [
        ["02/06/2026", "Carlos Silva", "Conserto do carro", "Empréstimo"],
        ["10/08/2026", "Carlos Silva", "Conserto do carro", "Pagamento"],
        ["26/08/2026", "Bianca Ramos", "", "Empréstimo"],
    ]
    assert linhas[2].endswith(";150,00;450,00;15/08/2026;Atrasado")


async def test_o_periodo_escolhe_as_dividas_pela_atividade(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-175 — "Este mês" traz o que **aconteceu** no mês.

    A dívida do Carlos é de junho e teria ficado de fora por data de empréstimo; o pagamento de
    agosto é que a põe no arquivo. Na planilha ela abre com o "Saldo anterior" do dia 1º, e o
    pagamento desconta dele; o empréstimo de junho fica de fora.
    """
    await _cenario_de_exportacao(cliente, marina)
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get("/exportacoes/dados.csv?periodo=mes", headers=marina.cabecalho)
    nome, conteudo, resumo = _arquivo(resposta)
    assert nome == "me-deve_agosto-2026.csv"
    assert resumo == "2 dívidas · 1 pagamento"
    planilha = conteudo.decode("utf-8-sig")
    assert "01/08/2026;Carlos Silva;Conserto do carro;Saldo anterior;600,00;600,00;" in planilha
    assert "10/08/2026;Carlos Silva;Conserto do carro;Pagamento;150,00;450,00;" in planilha
    assert "02/06/2026" not in planilha

    # Um intervalo que termina antes do pagamento deixa a dívida de junho de fora.
    #
    # No formato que o app **emite**: o client Dart serializa `DateTime` como ISO em UTC, e a
    # rota recebe `date`. Escrito só como "2026-08-20", este teste passava enquanto o intervalo
    # não gerava arquivo nenhum no aparelho.
    antes = await cliente.get(
        "/exportacoes/dados.csv"
        "?periodo=datas&de=2026-08-20T00:00:00.000Z&ate=2026-08-27T00:00:00.000Z",
        headers=marina.cabecalho,
    )
    nome, conteudo, resumo = _arquivo(antes)
    assert nome == "me-deve_2026-08-20_a_2026-08-27.csv"
    assert resumo == "1 dívida · 0 pagamentos"
    assert "Conserto do carro" not in conteudo.decode("utf-8-sig")


async def test_escolher_pessoas_filtra_e_respeita_o_dono(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta, bob: Conta
) -> None:
    """RN-175 com RN-091 — "Escolher pessoas" cobre o export de uma pessoa; de outro dono, 404.

    Devolver arquivo vazio diria que a pessoa não tem dívidas, quando o que houve é que ela não
    é dele.
    """
    carlos, _ = await _cenario_de_exportacao(cliente, marina)
    await _virar_pro(sessao_da_api, marina)
    await _virar_pro(sessao_da_api, bob)
    do_bob = (await cliente.post("/dividas", json=CONSERTO, headers=bob.cabecalho)).json()

    resposta = await cliente.get(
        f"/exportacoes/dados.csv?pessoas={carlos}", headers=marina.cabecalho
    )
    nome, conteudo, resumo = _arquivo(resposta)
    assert nome == "me-deve_1-pessoa_2026-08-27.csv"
    assert resumo == "1 dívida · 1 pagamento"
    assert "Bianca Ramos" not in conteudo.decode("utf-8-sig")

    alheia = await cliente.get(
        f"/exportacoes/dados.csv?pessoas={do_bob['id']}", headers=marina.cabecalho
    )
    assert alheia.status_code == 404


async def test_a_previa_conta_o_que_o_arquivo_traz(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-177 — a frase de `25b` sai da mesma seleção do arquivo, e não de outra contagem."""
    await _cenario_de_exportacao(cliente, marina)
    await _virar_pro(sessao_da_api, marina)

    previa = (await cliente.get("/exportacoes/previa", headers=marina.cabecalho)).json()
    assert previa == {"dividas": 2, "pagamentos": 1, "pessoas": 2, "titulo": "Tudo"}

    _, _, resumo = _arquivo(await cliente.get("/exportacoes/dados.csv", headers=marina.cabecalho))
    assert resumo == "2 dívidas · 1 pagamento"

    recorte = "?periodo=datas&de=2026-08-20T00:00:00.000Z&ate=2026-08-27T00:00:00.000Z"
    previa = (await cliente.get(f"/exportacoes/previa{recorte}", headers=marina.cabecalho)).json()
    assert previa["titulo"] == "De 20/08/2026 a 27/08/2026"
    _, _, resumo = _arquivo(
        await cliente.get(f"/exportacoes/dados.csv{recorte}", headers=marina.cabecalho)
    )
    assert resumo == f"{previa['dividas']} dívida · {previa['pagamentos']} pagamentos"


async def test_a_previa_nao_conta_relatorio(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-177 — abrir a folha e mexer nos filtros não é gerar relatório.

    A prévia é chamada a cada toque em `25b`; contada como exportação, o "N relatórios gerados
    este mês" de `12b` subiria sozinho enquanto a pessoa ainda decidia o formato.
    """
    await _cenario_de_exportacao(cliente, marina)
    await _virar_pro(sessao_da_api, marina)

    for periodo in ("tudo", "mes", "ano"):
        await cliente.get(f"/exportacoes/previa?periodo={periodo}", headers=marina.cabecalho)

    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["relatorios_no_mes"] == 0

    await cliente.get("/exportacoes/dados.csv", headers=marina.cabecalho)
    perfil = (await cliente.get("/configuracoes", headers=marina.cabecalho)).json()
    assert perfil["relatorios_no_mes"] == 1


async def test_recorte_sem_sentido_e_recusado(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-176 — período que não existe, data faltando e intervalo invertido não viram arquivo."""
    await _virar_pro(sessao_da_api, marina)

    for consulta in (
        "?periodo=semana",
        "?periodo=datas",
        "?periodo=datas&de=2026-08-27T00:00:00.000Z",
        "?periodo=datas&de=2026-08-27T00:00:00.000Z&ate=2026-08-01T00:00:00.000Z",
    ):
        resposta = await cliente.get(f"/exportacoes/dados.csv{consulta}", headers=marina.cabecalho)
        assert resposta.status_code == 422, consulta
        assert resposta.json()["regra"] == "RN-176"


async def test_exportacao_geral_sem_pro_responde_402(cliente: AsyncClient, marina: Conta) -> None:
    """RN-145 — sem assinatura o botão de `25b` vira "Assinar pra exportar" e abre `4f`.

    A prévia continua de pé: na web, o cadeado diz "a prévia acima é exatamente o que sairia".
    """
    await _cenario_de_exportacao(cliente, marina)

    for caminho in ("dados.csv", "dados.pdf"):
        resposta = await cliente.get(f"/exportacoes/{caminho}", headers=marina.cabecalho)
        assert resposta.status_code == 402, caminho
        assert resposta.json()["regra"] == "RN-145"
    previa = await cliente.get("/exportacoes/previa", headers=marina.cabecalho)
    assert previa.status_code == 200
    assert previa.json() == {"dividas": 2, "pagamentos": 1, "pessoas": 2, "titulo": "Tudo"}


async def test_o_pdf_geral_abre_e_traz_as_duas_pessoas(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`25b` — "Relatório pronto pra imprimir", com uma seção por pessoa."""
    await _cenario_de_exportacao(cliente, marina)
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get("/exportacoes/dados.pdf", headers=marina.cabecalho)
    nome, conteudo, _ = _arquivo(resposta)
    assert nome == "me-deve_2026-08-27.pdf"

    texto = _texto_do_pdf(conteudo)
    assert "Tudo · gerado em 27/08/2026 às" in texto
    assert "todo mundo: 2 pessoas em aberto." in _corrido(texto)
    assert "Carlos Silva" in texto
    assert "Bianca Ramos" in texto


async def test_o_ano_tem_nome_de_arquivo_proprio(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-178 — cada recorte de `25b` deixa a marca dele no nome do arquivo."""
    await _cenario_de_exportacao(cliente, marina)
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get("/exportacoes/dados.csv?periodo=ano", headers=marina.cabecalho)
    nome, _, _ = _arquivo(resposta)
    assert nome == "me-deve_2026.csv"


async def test_o_pdf_geral_vira_a_pagina_quando_a_lista_nao_cabe(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`25b` — trinta pessoas com histórico não cabem numa página.

    Sem a quebra, o reportlab continua escrevendo abaixo da margem: as linhas saem fora do papel
    e o arquivo chega com metade do histórico invisível — pior do que faltar, porque parece
    completo.
    """
    await _virar_pro(sessao_da_api, marina)
    for indice in range(30):
        devedor = (
            await cliente.post(
                "/dividas",
                json={
                    "nome": f"Pessoa {indice:02d}",
                    "valor_centavos": 50000,
                    "emprestado_em": "2026-06-02",
                    "descricao": "Empréstimo",
                },
                headers=marina.cabecalho,
            )
        ).json()
        for dia in ("2026-07-10", "2026-08-10"):
            await cliente.post(
                f"/devedores/{devedor['id']}/pagamentos",
                json={"valor_centavos": 10000, "pago_em": dia},
                headers=marina.cabecalho,
            )

    resposta = await cliente.get("/exportacoes/dados.pdf", headers=marina.cabecalho)
    _, conteudo, resumo = _arquivo(resposta)
    assert resumo == "30 dívidas · 60 pagamentos"

    paginas = PdfReader(io.BytesIO(conteudo)).pages
    assert len(paginas) > 1
    texto = "".join(pagina.extract_text() for pagina in paginas)
    # A primeira e a última pessoa aparecem: a virada de página não come ninguém.
    assert "Pessoa 00" in texto
    assert "Pessoa 29" in texto


async def test_o_pdf_geral_vira_a_pagina_antes_de_comecar_uma_pessoa(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`25b` — a virada que acontece **entre** duas pessoas, e não no meio do histórico.

    Com histórico curto, cada bloco desce pouco e a folha acaba bem na hora de escrever o nome
    do próximo. Sem esta quebra, o nome era desenhado abaixo da margem e a pessoa sumia do
    arquivo inteiro — o teste das trinta pessoas nunca passava por aqui, porque lá a virada
    sempre acontecia dentro do histórico, que é o outro caminho.
    """
    await _virar_pro(sessao_da_api, marina)
    for indice in range(25):
        await cliente.post(
            "/dividas",
            json={
                "nome": f"Pessoa {indice:02d}",
                "valor_centavos": 50000,
                "emprestado_em": "2026-06-02",
                "descricao": "Empréstimo",
            },
            headers=marina.cabecalho,
        )

    resposta = await cliente.get("/exportacoes/dados.pdf", headers=marina.cabecalho)
    _, conteudo, resumo = _arquivo(resposta)
    assert resumo == "25 dívidas · 0 pagamentos"

    paginas = PdfReader(io.BytesIO(conteudo)).pages
    assert len(paginas) > 1

    # Onde cada coisa **foi desenhada**, e não só que ela está no arquivo: sem a quebra a cabeça
    # do bloco ainda sai no PDF e a extração a encontra — mas no pé da folha, com o histórico
    # dela já na página seguinte. É a posição que prova a correção. A âncora é o "Falta" da
    # cabeça de cada bloco; o nome sozinho não serve, porque ele também está na tabela de cima.
    nomes: list[str] = []
    for pagina in paginas:
        desenhado: list[tuple[str, float]] = []

        def anotar(
            texto: str,
            _cm: Any,
            tm: list[float],
            *_resto: Any,
            onde: list[tuple[str, float]] = desenhado,
        ) -> None:
            if texto.strip():
                onde.append((texto.strip(), tm[5]))

        pagina.extract_text(visitor_text=anotar)
        nomes.append(pagina.extract_text())

        for texto, altura in desenhado:
            if texto != "Falta":
                continue
            abaixo = [t for t, y in desenhado if y < altura and t.startswith("Empréstimo")]
            assert abaixo, "a cabeça de um bloco ficou sozinha no pé da página, sem o histórico"

    texto = "".join(nomes)
    # E ninguém fica de fora na virada: a primeira e a última precisam estar no papel.
    assert "Pessoa 00" in texto
    assert "Pessoa 24" in texto


async def test_no_periodo_o_falta_e_o_de_hoje_e_a_divida_antiga_entra_pelo_saldo(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-175 — o período escolhe as dívidas pela atividade; o "Falta" é o da pessoa, hoje.

    O desenho diz: "Emprestado e Pago contam só o período; Falta e Situação são de hoje". O PDF
    antigo do mês anunciava só o saldo das dívidas do recorte — "em aberto R$ 700,00" de quem
    deve R$ 1.300,00 —, e é este arquivo que vai no WhatsApp para o devedor.
    """
    await _virar_pro(sessao_da_api, marina)
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await cliente.post(
        "/dividas",
        json={
            "nome": "Carlos Silva",
            "devedor_id": carlos["id"],
            "valor_centavos": 80000,
            "emprestado_em": "2026-03-02",
            "descricao": "Notebook",
        },
        headers=marina.cabecalho,
    )
    await cliente.post(
        f"/devedores/{carlos['id']}/pagamentos",
        json={"valor_centavos": 10000, "pago_em": "2026-08-10"},
        headers=marina.cabecalho,
    )

    do_mes = await cliente.get("/exportacoes/dados.pdf?periodo=mes", headers=marina.cabecalho)
    texto = _texto_do_pdf(_arquivo(do_mes)[1])
    # Emprestado e Pago do mês; Falta da pessoa inteira, hoje — e ela está em atraso desde 15/08.
    assert "Carlos Silva\nR$ 0,00\nR$ 100,00\nR$ 1.300,00\nEm atraso há 12 dias" in texto
    # As duas dívidas estavam abertas em 01/08 e entram pelo saldo que tinham nesse dia; o
    # pagamento de agosto foi para o Notebook. O bloco fecha com o "Falta" de R$ 1.300,00.
    corrido = _corrido(texto)
    assert "2 dívidas · venceu em 15/08/2026 · em atraso há 12 dias" in corrido
    assert "Saldo anterior · Notebook, empréstimo de 02/03/2026 — R$ 800,00" in corrido
    assert "10/08/2026 Pagamento +R$ 100,00 R$ 700,00" in corrido
    assert "Saldo anterior · Conserto do carro, empréstimo de 02/06/2026 — R$ 600,00" in corrido

    # RN-177 — a prévia conta as mesmas duas dívidas que o PDF põe no papel, e não só a que
    # teve movimento; pagamento, só o do período.
    previa = (await cliente.get("/exportacoes/previa?periodo=mes", headers=marina.cabecalho)).json()
    assert (previa["dividas"], previa["pagamentos"], previa["pessoas"]) == (2, 1, 1)
    assert _arquivo(do_mes)[2] == "2 dívidas · 1 pagamento"
    # A planilha traz as mesmas duas dívidas: cada uma abre com o "Saldo anterior" do dia 1º,
    # como no PDF. Sem a linha, o Conserto do carro — sem movimento em agosto — entrava na
    # prévia e sumia do arquivo. O pagamento do Notebook desconta do saldo anterior.
    planilha = _arquivo(
        await cliente.get("/exportacoes/dados.csv?periodo=mes", headers=marina.cabecalho)
    )[1].decode("utf-8-sig")
    assert planilha.splitlines()[1:] == [
        "01/08/2026;Carlos Silva;Notebook;Saldo anterior;800,00;800,00;;Em dia",
        "01/08/2026;Carlos Silva;Conserto do carro;Saldo anterior;600,00;600,00;"
        "15/08/2026;Atrasado",
        "10/08/2026;Carlos Silva;Notebook;Pagamento;100,00;700,00;;Em dia",
    ]

    tudo = await cliente.get("/exportacoes/dados.pdf", headers=marina.cabecalho)
    texto = _texto_do_pdf(_arquivo(tudo)[1])
    assert "Carlos Silva\nR$ 1.400,00\nR$ 100,00\nR$ 1.300,00" in texto


async def test_nome_comprido_nao_imprime_por_cima_do_saldo(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """RN-002 permite 60 caracteres, e a partir de uns 45 o nome encostava no valor."""
    await _virar_pro(sessao_da_api, marina)
    # Sessenta caracteres largos, o máximo que RN-002 permite.
    nome = "WMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWMWM"
    await cliente.post(
        "/dividas",
        json={"nome": nome, "valor_centavos": 150000, "emprestado_em": "2026-06-02"},
        headers=marina.cabecalho,
    )

    resposta = await cliente.get("/exportacoes/dados.pdf", headers=marina.cabecalho)
    _, conteudo, _ = _arquivo(resposta)
    texto = _texto_do_pdf(conteudo)

    # RN-180 — o valor sai inteiro, e quem cede é o nome: ele quebra de linha dentro da coluna
    # dele, em vez de ser desenhado por cima do valor. Nada é cortado — juntas, as linhas
    # devolvem o nome inteiro.
    assert "R$ 1.500,00" in texto
    assert nome not in texto
    assert nome in texto.replace("\n", "")


async def test_a_exportacao_geral_neutraliza_formula_no_csv(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """O arquivo de `25b` é o que mais circula, e ele não pode executar no Excel de quem recebe.

    A regra já valia para `11f`; o CSV geral é outro caminho, e sem este teste apagar o escape
    dele deixava a suíte inteira verde.
    """
    await _virar_pro(sessao_da_api, marina)
    await cliente.post(
        "/dividas",
        json={
            "nome": '=HYPERLINK("http://x")',
            "valor_centavos": 5000,
            "emprestado_em": "2026-06-02",
            "descricao": "+SOMA(A1:A9)",
        },
        headers=marina.cabecalho,
    )

    resposta = await cliente.get("/exportacoes/dados.csv", headers=marina.cabecalho)
    _, conteudo, _ = _arquivo(resposta)
    linhas = conteudo.decode("utf-8").strip().splitlines()

    # O apóstrofo entra antes do "=", e o próprio `csv` põe a célula entre aspas por causa do
    # ponto e vírgula que o nome não tem — o que importa é o apóstrofo colado no sinal.
    assert "'=HYPERLINK" in linhas[1]
    assert "'+SOMA(A1:A9)" in linhas[1]


async def test_pessoa_de_outro_dono_da_404_mesmo_sem_pro(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta, bob: Conta
) -> None:
    """RN-091 antes de RN-145, como em `11f`.

    Na ordem inversa, quem pede a exportação de uma pessoa que não é dele recebe 402 — e aprende,
    pelo código de erro, que aquela pessoa existe.
    """
    do_bob = (await cliente.post("/dividas", json=CONSERTO, headers=bob.cabecalho)).json()

    for caminho in ("previa", "dados.csv", "dados.pdf"):
        resposta = await cliente.get(
            f"/exportacoes/{caminho}?pessoas={do_bob['id']}", headers=marina.cabecalho
        )
        assert resposta.status_code == 404, caminho


async def test_o_pdf_e_desenhado_fora_do_loop(
    cliente: AsyncClient,
    sessao_da_api: AsyncSession,
    marina: Conta,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Desenhar o PDF é CPU pura e leva segundos num relatório longo. Em produção roda um worker
    só: dentro do loop, esse tempo parava todas as outras requisições junto — nas três entradas.
    """
    carlos, _ = await _cenario_de_exportacao(cliente, marina)
    await _virar_pro(sessao_da_api, marina)
    original = exportacao._relatorio_em_pdf
    onde: list[int] = []

    def anotando(*args: Any) -> bytes:
        onde.append(threading.get_ident())
        return original(*args)

    monkeypatch.setattr(exportacao, "_relatorio_em_pdf", anotando)
    for caminho in ("dados.pdf", f"{carlos}.pdf", "mensal.pdf?ano=2026&mes=8"):
        resposta = await cliente.get(f"/exportacoes/{caminho}", headers=marina.cabecalho)
        assert resposta.status_code == 200, caminho

    assert len(onde) == 3
    assert threading.get_ident() not in onde
