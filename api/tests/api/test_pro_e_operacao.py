"""Recursos do Pro, desfazer de vencimento e operação — `11f`, `2a`, `4f`, `11d`, `1m`."""

from __future__ import annotations

import base64
import io
from datetime import datetime, timedelta

from httpx import AsyncClient, Response
from pypdf import PdfReader
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.dominio.relogio import FUSO
from app.infra import seguranca, tabelas
from tests.api.conftest import Conta


def _texto_do_pdf(conteudo: bytes) -> str:
    """Lê o PDF de volta com outra biblioteca: o teste não pode confiar em quem gerou."""
    return "\n".join(pagina.extract_text() for pagina in PdfReader(io.BytesIO(conteudo)).pages)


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
    assert "Pagamentos de agosto de 2026" in texto
    assert "10/08/2026" in texto
    # O de julho não entra na conta nem na tabela.
    assert "30/07/2026" not in texto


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
    # só, e a asserção por texto não podia falhar.
    assert len(PdfReader(io.BytesIO(conteudo)).pages) >= 2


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

    linhas = conteudo.decode("utf-8").strip().splitlines()
    assert linhas[0].startswith("pessoa;divida")
    assert "Carlos Silva;Conserto do carro;R$ 600,00;2026-06-02;2026-08-15" in linhas[1]
    assert "R$ 150,00;2026-07-10;R$ 450,00" in linhas[1]


async def test_exportacao_de_divida_sem_pagamento_traz_o_saldo_cheio(
    cliente: AsyncClient, sessao_da_api: AsyncSession, marina: Conta
) -> None:
    """`11f` — dívida ainda sem nenhum pagamento aparece com o valor inteiro em aberto."""
    carlos = (await cliente.post("/dividas", json=CONSERTO, headers=marina.cabecalho)).json()
    await _virar_pro(sessao_da_api, marina)

    resposta = await cliente.get(f"/exportacoes/{carlos['id']}.csv", headers=marina.cabecalho)
    linhas = _arquivo(resposta)[1].decode("utf-8").strip().splitlines()
    assert linhas[1].endswith(";;;R$ 600,00")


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

    assert "Carlos Silva" in texto
    assert "1 dívida · 1 pagamento" in texto
    assert "Conserto do carro · emprestado" in texto
    assert "Conserto do carro · pagamento" in texto
    assert "10/07/2026" in texto
    assert "R$ 600,00" in texto
    assert "R$ 450,00" in texto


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
    # só, e a asserção por texto não podia falhar.
    assert len(PdfReader(io.BytesIO(conteudo)).pages) >= 2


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
