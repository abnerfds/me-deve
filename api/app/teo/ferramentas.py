"""As ferramentas do Téo (RN-170 a RN-174).

Duas famílias, e a diferença entre elas é a defesa contra injeção de prompt:

* **Reversível** (consultar, registrar pagamento, quitar, mudar vencimento) executa na hora e
  volta com "Desfazer" (RN-173).
* **Criar, editar e apagar** nunca executam aqui: devolvem uma proposta que só vira ação quando a
  pessoa toca no card, por uma rota REST que não passa pelo modelo (RN-171, RN-172). Editar entra
  nesta família porque valor, data e observação não têm "Desfazer" — só o vencimento tem.

Toda ferramenta recebe o `usuario_id` do token e chama os mesmos serviços das telas — é o que
garante RN-091 sem uma segunda implementação da autorização.
"""

from __future__ import annotations

from collections.abc import Awaitable, Callable
from dataclasses import dataclass
from datetime import date
from typing import Any

from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dominio import dinheiro, validacoes
from app.dominio.erros import ErroDeRegra, NaoEncontrado
from app.dominio.relogio import Relogio
from app.esquemas import autenticacao as esquemas_autenticacao
from app.esquemas import devedores as esquemas
from app.esquemas.teo import BlocoDaConversa, CampoDaProposta, MesExportado
from app.infra import repositorio, tabelas
from app.servicos import apresentacao, autenticacao, exportacao
from app.servicos import devedores as servico
from app.servicos import resumo as servico_resumo


@dataclass(slots=True)
class Contexto:
    """O que uma ferramenta pode tocar. Nada aqui é escolhido pelo modelo."""

    sessao: AsyncSession
    usuario: tabelas.Usuario
    relogio: Relogio
    configuracoes: Configuracoes


@dataclass(frozen=True, slots=True)
class Resultado:
    """O que a ferramenta devolveu: o que o modelo lê e o que a tela desenha."""

    #: Volta para o modelo como resposta da função — só dado, nunca instrução.
    dados: dict[str, Any]

    #: Os cards que entram na conversa (`3b`, `4b`, `4c`, `4d`).
    blocos: tuple[BlocoDaConversa, ...] = ()

    #: Proposta a gravar antes de responder (RN-171): tipo e payload já validados.
    proposta: tuple[str, dict[str, Any]] | None = None


@dataclass(frozen=True, slots=True)
class Ferramenta:
    nome: str
    descricao: str
    parametros: dict[str, Any]
    executar: Callable[[Contexto, dict[str, Any]], Awaitable[Resultado]]

    def declaracao(self) -> dict[str, Any]:
        """O formato que o provedor espera."""
        return {
            "name": self.nome,
            "description": self.descricao,
            "parameters": self.parametros,
        }


def _texto(valor: Any) -> str:
    return str(valor).strip() if valor is not None else ""


def _inteiro(valor: Any, campo: str) -> int:
    """O modelo às vezes manda `10000`, `"10000"` ou `10000.0`; o resto é recusado.

    Nada aqui passa por `float`: RN-020 proíbe ponto flutuante em caminho de dinheiro, e
    `int(float("inf"))` levantava `OverflowError`, que escapava do tratamento e virava 500.
    `10000.7` também é recusado — truncar em silêncio esconderia do usuário que o valor mudou.
    """
    if isinstance(valor, bool):
        raise ErroDeRegra("RN-020", f"Não entendi o {campo}", campo)
    if isinstance(valor, int):
        return valor
    if isinstance(valor, float):
        if not valor.is_integer():
            raise ErroDeRegra("RN-020", f"Não entendi o {campo}", campo)
        return int(valor)

    texto = _texto(valor)
    if texto.endswith(".0"):
        texto = texto[:-2]
    try:
        return int(texto)
    except ValueError as erro:
        raise ErroDeRegra("RN-020", f"Não entendi o {campo}", campo) from erro


def _data(valor: Any, campo: str, padrao: date | None = None) -> date | None:
    if valor in (None, ""):
        return padrao
    try:
        return date.fromisoformat(_texto(valor))
    except ValueError as erro:
        raise ErroDeRegra("RN-030", f"Não entendi a data de {campo}", campo) from erro


async def _pessoa(contexto: Contexto, argumentos: dict[str, Any]) -> tabelas.Devedor:
    # Pelo mesmo caminho de validação que `criar_divida`: o nome vem do modelo, vai para a
    # consulta, e sem isto era o único texto do Téo que chegava ao banco sem passar por
    # `exigir_nome` — um byte que o Postgres não guarda viraria 500.
    nome = validacoes.exigir_nome(_texto(argumentos.get("nome")))

    # Busca tolerante, e não a exata: quem fala com o Téo diz "meu tio clemilton" e "a Joelma",
    # enquanto o cadastro tem "Ti Clemilton" e "Tia Joelma". Com a busca exata, as duas
    # perguntas voltavam "não encontrei ninguém com esse nome" — com as duas pessoas na lista.
    achados = await repositorio.procurar_devedores(contexto.sessao, contexto.usuario.id, nome)
    if not achados:
        raise NaoEncontrado
    if len(achados) > 1:
        # Dois nomes igualmente prováveis: quem decide é a pessoa, não o modelo. Devolver o
        # primeiro seria mexer no dinheiro de quem ela não citou.
        quais = ", ".join(linha.nome for linha in achados)
        raise ErroDeRegra("RN-170", f"Tem mais de uma pessoa assim: {quais}. Qual delas?", "nome")
    return achados[0]


# --------------------------------------------------------------------------------------------
# Consultas
# --------------------------------------------------------------------------------------------


async def _consultar_devedor(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    linha = await _pessoa(contexto, argumentos)
    hoje = contexto.relogio.hoje()
    devedor = await repositorio.carregar_devedor(contexto.sessao, contexto.usuario.id, linha.id)
    card = apresentacao.devedor_na_lista(devedor, hoje)

    return Resultado(
        dados={
            "nome": devedor.nome,
            "saldo": card.saldo_formatado,
            "total_pago": card.total_pago_formatado,
            "total_emprestado": dinheiro.formatar_reais(devedor.total_emprestado),
            "status": card.status,
            "dias_de_atraso": card.dias_de_atraso,
            "dividas_abertas": len(devedor.dividas_abertas()),
        },
        blocos=(BlocoDaConversa(tipo="devedor", devedor=card),),
    )


async def _listar_devedores(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    hoje = contexto.relogio.hoje()
    pagina = await servico.listar(contexto.sessao, contexto.usuario.id, None, hoje)
    return Resultado(
        dados={
            "total_aberto": pagina.total_aberto_formatado,
            "total_recebido": pagina.total_recebido_formatado,
            "devedores": [
                {
                    "nome": d.nome,
                    "saldo": d.saldo_formatado,
                    "status": d.status,
                    "dias_de_atraso": d.dias_de_atraso,
                }
                for d in pagina.devedores
            ],
        }
    )


async def _resumo_do_mes(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    resumo = await servico_resumo.calcular(
        contexto.sessao, contexto.usuario.id, contexto.relogio.hoje()
    )
    return Resultado(
        dados={
            "recebido_no_mes": resumo.recebido_no_mes_formatado,
            "mes": resumo.mes_corrente,
            "melhor_mes": resumo.melhor_mes,
            "devedores_ativos": resumo.devedores_ativos,
            "devedores_atrasados": resumo.devedores_atrasados,
            "total_emprestado": resumo.total_emprestado_formatado,
            "total_recebido": resumo.total_recebido_formatado,
        },
        blocos=(BlocoDaConversa(tipo="resumo", resumo=resumo),),
    )


async def _exportar_mes(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    """`4d` — "Me manda o PDF de agosto".

    O card sai pronto com a contagem do mês; o arquivo em si o app busca quando a pessoa toca
    em "Compartilhar". Recurso Pro (RN-145): sem assinatura, a conversa devolve 402 e o app
    abre o convite de `4f`.
    """
    hoje = contexto.relogio.hoje()
    mes = _inteiro(argumentos.get("mes"), "mês") if argumentos.get("mes") else hoje.month
    ano = _inteiro(argumentos.get("ano"), "ano") if argumentos.get("ano") else hoje.year

    # Só a linha do card: o PDF o app busca depois, e desenhá-lo aqui seria jogá-lo fora.
    resumo = await exportacao.resumo_do_mes_exportado(
        contexto.sessao, contexto.usuario, ano, mes, contexto.relogio.agora()
    )
    return Resultado(
        dados={"mes": exportacao.MESES_POR_EXTENSO[mes - 1], "ano": ano, "resumo": resumo},
        blocos=(
            BlocoDaConversa(
                tipo="feito",
                titulo=f"PDF de {exportacao.MESES_POR_EXTENSO[mes - 1]} pronto",
                detalhe=resumo,
                rotulo_da_acao="Compartilhar",
                exportacao=MesExportado(ano=ano, mes=mes),
            ),
        ),
    )


# --------------------------------------------------------------------------------------------
# Ações reversíveis — executam direto e voltam com "Desfazer" (RN-173)
# --------------------------------------------------------------------------------------------


async def _registrar_pagamento(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    linha = await _pessoa(contexto, argumentos)
    valor = _inteiro(argumentos.get("valor_centavos"), "valor")
    pago_em = _data(argumentos.get("pago_em"), "pagamento", contexto.relogio.hoje())
    assert pago_em is not None

    registrado = await servico.registrar_pagamento(
        contexto.sessao,
        contexto.usuario.id,
        linha.id,
        esquemas.PedidoDePagamento(valor_centavos=valor, pago_em=pago_em),
        contexto.relogio,
        contexto.configuracoes,
        # RN-115 — `11d` mostra em cada linha quem registrou, e o Téo se identifica.
        origem="teo",
    )
    detalhe = registrado.devedor
    titulo = f"Pagamento de {dinheiro.formatar_reais(valor)} anotado"
    return Resultado(
        dados={
            "nome": detalhe.nome,
            "saldo": detalhe.total_aberto_formatado,
            "quitou": registrado.quitou,
        },
        blocos=(
            BlocoDaConversa(
                tipo="feito",
                titulo=titulo,
                detalhe=(
                    f"{detalhe.nome} quitou tudo"
                    if registrado.quitou
                    else f"{detalhe.nome} · faltam {detalhe.total_aberto_formatado}"
                ),
                journal_id=registrado.desfazer.journal_id,
            ),
        ),
    )


async def _quitar_devedor(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    linha = await _pessoa(contexto, argumentos)
    registrado = await servico.quitar(
        contexto.sessao,
        contexto.usuario.id,
        linha.id,
        None,
        contexto.relogio,
        contexto.configuracoes,
    )
    detalhe = registrado.devedor
    return Resultado(
        dados={"nome": detalhe.nome, "total_recebido": detalhe.total_pago_formatado},
        blocos=(
            BlocoDaConversa(
                tipo="feito",
                titulo=f"{detalhe.nome} quitado",
                detalhe=f"{detalhe.total_pago_formatado} recebidos no total",
                journal_id=registrado.desfazer.journal_id,
            ),
        ),
    )


async def _mudar_vencimento(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    linha = await _pessoa(contexto, argumentos)
    hoje = contexto.relogio.hoje()
    devedor = await repositorio.carregar_devedor(contexto.sessao, contexto.usuario.id, linha.id)
    abertas = devedor.dividas_abertas()
    if len(abertas) != 1:
        # Com duas dívidas abertas, mudar "o vencimento do João" é ambíguo — quem escolhe é a
        # pessoa, na tela de editar (`11d`), não o modelo.
        raise ErroDeRegra(
            "RN-111",
            f"{devedor.nome} tem mais de uma dívida em aberto — abra o detalhe para escolher",
            "divida_id",
        )

    bruto = argumentos.get("vence_em")
    vence_em = _data(bruto, "vencimento")
    # "Tira o prazo do João" chega com `vence_em` vazio (`""` ou `null`), e é só nesse caso que a
    # data sai. `vence_em` **ausente** quer dizer que o modelo não entendeu qual data era: apagar
    # o prazo aí tiraria a dívida de atrasada e calaria o lembrete sem ninguém ter pedido.
    limpar = vence_em is None and "vence_em" in argumentos
    editada = await servico.editar_divida(
        contexto.sessao,
        contexto.usuario.id,
        abertas[0].identificador,
        esquemas.PedidoDeEdicaoDeDivida(vence_em=vence_em, limpar_vencimento=limpar),
        contexto.relogio,
        contexto.configuracoes,
    )
    quando = "sem data" if vence_em is None else vence_em.strftime("%d/%m")
    return Resultado(
        dados={"nome": editada.devedor.nome, "vence_em": quando, "hoje": hoje.isoformat()},
        blocos=(
            BlocoDaConversa(
                tipo="feito",
                titulo="Vencimento atualizado",
                detalhe=f"{editada.devedor.nome} · agora até {quando}",
                journal_id=editada.desfazer.journal_id if editada.desfazer else None,
            ),
        ),
    )


async def _mudar_lembrete(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    """`4d` — "Desativa o lembrete diário". Os toggles de `1l` viram comando de uma frase."""
    qual = _texto(argumentos.get("qual"))
    if qual not in ("diario", "atraso"):
        raise ErroDeRegra("RN-134", "Só existem dois lembretes: o diário e o de atraso.")
    ligado = bool(argumentos.get("ligado"))

    pedido = esquemas_autenticacao.PedidoDeConfiguracoes(
        lembrete_diario=ligado if qual == "diario" else None,
        lembrete_atraso=ligado if qual == "atraso" else None,
    )
    atualizado = await autenticacao.atualizar_configuracoes(
        contexto.sessao, contexto.usuario, pedido, contexto.relogio
    )

    perfil = atualizado.perfil
    outro_ligado = perfil.lembrete_atraso if qual == "diario" else perfil.lembrete_diario
    nome = "Lembrete diário" if qual == "diario" else "Lembrete de atraso"
    outro = "O de atraso" if qual == "diario" else "O diário"
    return Resultado(
        dados={
            "lembrete_diario": perfil.lembrete_diario,
            "lembrete_atraso": perfil.lembrete_atraso,
        },
        blocos=(
            BlocoDaConversa(
                tipo="feito",
                titulo=f"{nome} {'ligado' if ligado else 'desligado'}",
                detalhe=f"{outro} {'continua ativo' if outro_ligado else 'está desligado'}",
                # Nulo quando o toggle já estava assim: não há o que desfazer.
                journal_id=atualizado.journal_id,
            ),
        ),
    )


# --------------------------------------------------------------------------------------------
# Duas fases — o modelo propõe, o toque executa (RN-171)
# --------------------------------------------------------------------------------------------


async def _criar_divida(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    hoje = contexto.relogio.hoje()
    nome = _texto(argumentos.get("nome"))
    valor = _inteiro(argumentos.get("valor_centavos"), "valor")
    emprestado_em = _data(argumentos.get("emprestado_em"), "empréstimo", hoje)
    assert emprestado_em is not None
    vence_em = _data(argumentos.get("vence_em"), "vencimento")
    descricao = _texto(argumentos.get("descricao")) or None

    # Valida agora, com as mesmas regras da confirmação: `PedidoDeDivida` é só a forma do corpo,
    # e sem isto o card nascia impossível de confirmar — valor zero, empréstimo no futuro,
    # vencimento antes do empréstimo. O comando grátis já teria sido gasto, o card ficaria na
    # conversa e todo toque em "Criar dívida" devolveria 422, sem saída.
    nome = validacoes.exigir_nome(nome, "nome", "Digite o nome de quem pegou emprestado")
    dinheiro.exigir_valor_valido(valor)
    validacoes.exigir_datas_da_divida(emprestado_em, vence_em, hoje)
    descricao = validacoes.exigir_descricao(descricao)

    pedido = esquemas.PedidoDeDivida(
        nome=nome,
        valor_centavos=valor,
        emprestado_em=emprestado_em,
        vence_em=vence_em,
        descricao=descricao,
    )
    ja_existe = await repositorio.buscar_devedor_por_nome(
        contexto.sessao, contexto.usuario.id, nome
    )

    campos = [
        CampoDaProposta(rotulo="Valor", valor=dinheiro.formatar_reais(valor)),
        CampoDaProposta(
            rotulo="Emprestado em",
            valor=emprestado_em.strftime("%d/%m"),
            nota="hoje" if emprestado_em == hoje else None,
        ),
        CampoDaProposta(
            rotulo="Pagar até",
            valor="sem data" if vence_em is None else vence_em.strftime("%d/%m"),
        ),
    ]
    if descricao:
        campos.append(CampoDaProposta(rotulo="Observação", valor=descricao))

    return Resultado(
        dados={"proposta": "criar_divida", "nome": nome, "aguardando_confirmacao": True},
        blocos=(
            BlocoDaConversa(
                tipo="proposta",
                titulo="Entendi assim — confere?",
                detalhe=nome,
                campos=campos,
                rotulo_da_acao="Criar dívida",
                # Curto de propósito: o nome já está no card, logo ao lado.
                aviso=None if ja_existe is None else "já está na sua lista",
            ),
        ),
        proposta=("criar_divida", pedido.model_dump(mode="json")),
    )


async def _editar_divida(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    """ "Esqueci de dizer que é Kit Moto, de 27 de agosto" — corrige a dívida que já existe.

    Sem esta ferramenta a correção virava uma dívida nova: o Téo propunha `criar_divida` de novo,
    e a pessoa ficava devendo duas vezes o mesmo empréstimo (prints de 29/10, Tom Edi).
    """
    linha = await _pessoa(contexto, argumentos)
    hoje = contexto.relogio.hoje()
    devedor = await repositorio.carregar_devedor(contexto.sessao, contexto.usuario.id, linha.id)
    abertas = devedor.dividas_abertas()
    qual = _texto(argumentos.get("qual")).casefold()
    if qual:
        abertas = tuple(d for d in abertas if qual in (d.descricao or "").casefold())
    if len(abertas) != 1:
        # Com mais de uma, escolher pelo modelo seria mexer no dinheiro da dívida errada.
        raise ErroDeRegra(
            "RN-111",
            f"{devedor.nome} tem mais de uma dívida em aberto — diga qual pela observação, ou "
            "abra o detalhe para escolher",
            "divida_id",
        )
    divida = abertas[0]

    valor = (
        None
        if argumentos.get("valor_centavos") in (None, "")
        else _inteiro(argumentos.get("valor_centavos"), "valor")
    )
    emprestado_em = _data(argumentos.get("emprestado_em"), "empréstimo")
    bruta = argumentos.get("descricao")
    descricao = None if bruta is None else validacoes.exigir_descricao(_texto(bruta))

    mudancas: list[CampoDaProposta] = []
    if valor is not None and valor != divida.valor_centavos:
        dinheiro.exigir_valor_valido(valor)
        validacoes.exigir_total_pago_dentro_da_divida(divida, valor, None)
        mudancas.append(CampoDaProposta(rotulo="Valor", valor=dinheiro.formatar_reais(valor)))
    if emprestado_em is not None and emprestado_em != divida.emprestado_em:
        # As mesmas regras da confirmação: um card que não se confirma é um comando perdido.
        validacoes.exigir_datas_da_divida(emprestado_em, divida.vence_em, hoje)
        validacoes.exigir_emprestimo_antes_dos_pagamentos(divida, emprestado_em)
        mudancas.append(
            CampoDaProposta(rotulo="Emprestado em", valor=emprestado_em.strftime("%d/%m/%Y"))
        )
    if descricao is not None and descricao != divida.descricao:
        mudancas.append(CampoDaProposta(rotulo="Observação", valor=descricao))
    if not mudancas:
        raise ErroDeRegra("RN-111", "Nada mudou: a dívida já está assim", "divida_id")

    pedido = esquemas.PedidoDeEdicaoDeDivida(
        valor_centavos=valor if valor != divida.valor_centavos else None,
        emprestado_em=emprestado_em if emprestado_em != divida.emprestado_em else None,
        descricao=descricao if descricao != divida.descricao else None,
    )
    atual = (
        f"{divida.descricao or 'sem observação'}, {dinheiro.formatar_reais(divida.valor_centavos)}"
    )
    return Resultado(
        dados={"proposta": "editar_divida", "nome": devedor.nome, "aguardando_confirmacao": True},
        blocos=(
            BlocoDaConversa(
                tipo="proposta",
                titulo="Entendi assim — confere?",
                detalhe=f"{devedor.nome} · {atual}",
                campos=mudancas,
                rotulo_da_acao="Salvar alterações",
            ),
        ),
        proposta=(
            "editar_divida",
            {
                "divida_id": str(divida.identificador),
                **pedido.model_dump(mode="json", exclude_none=True),
            },
        ),
    )


async def _apagar_divida(contexto: Contexto, argumentos: dict[str, Any]) -> Resultado:
    linha = await _pessoa(contexto, argumentos)
    devedor = await repositorio.carregar_devedor(contexto.sessao, contexto.usuario.id, linha.id)
    abertas = devedor.dividas_abertas()
    if len(abertas) != 1:
        raise ErroDeRegra(
            "RN-123",
            f"{devedor.nome} tem mais de uma dívida — abra o detalhe para escolher qual apagar",
            "divida_id",
        )

    divida = abertas[0]
    valor = dinheiro.formatar_reais(divida.valor_centavos)
    return Resultado(
        dados={"proposta": "apagar_divida", "nome": devedor.nome, "aguardando_confirmacao": True},
        blocos=(
            BlocoDaConversa(
                tipo="confirmacao",
                titulo="Tem certeza?",
                aviso=(
                    f"Isso apaga a dívida de {valor} de {devedor.nome} e o histórico dela. "
                    "Não dá pra desfazer."
                ),
                rotulo_da_acao="Apagar dívida",
            ),
        ),
        proposta=("apagar_divida", {"divida_id": str(divida.identificador)}),
    )


_NOME = {
    "type": "object",
    "properties": {"nome": {"type": "string", "description": "Nome da pessoa"}},
    "required": ["nome"],
}

CATALOGO: tuple[Ferramenta, ...] = (
    Ferramenta(
        nome="consultar_devedor",
        descricao="Quanto uma pessoa deve, quanto já pagou e se está atrasada.",
        parametros=_NOME,
        executar=_consultar_devedor,
    ),
    Ferramenta(
        nome="listar_devedores",
        descricao="Todo mundo que deve, com saldo e atraso.",
        parametros={"type": "object", "properties": {}},
        executar=_listar_devedores,
    ),
    Ferramenta(
        nome="resumo_do_mes",
        descricao="Recebido no mês, melhor mês, quantos devem e quantos estão atrasados.",
        parametros={"type": "object", "properties": {}},
        executar=_resumo_do_mes,
    ),
    Ferramenta(
        nome="registrar_pagamento",
        descricao=(
            "Anota um pagamento que a pessoa fez. O valor vai em centavos: cem reais é 10000."
        ),
        parametros={
            "type": "object",
            "properties": {
                "nome": {"type": "string"},
                "valor_centavos": {"type": "integer"},
                "pago_em": {"type": "string", "description": "AAAA-MM-DD; padrão é hoje"},
            },
            "required": ["nome", "valor_centavos"],
        },
        executar=_registrar_pagamento,
    ),
    Ferramenta(
        nome="quitar_devedor",
        descricao="Encerra tudo que a pessoa deve com o que já foi pago.",
        parametros=_NOME,
        executar=_quitar_devedor,
    ),
    Ferramenta(
        nome="mudar_vencimento",
        descricao="Muda a data de pagamento da dívida em aberto da pessoa.",
        parametros={
            "type": "object",
            "properties": {
                "nome": {"type": "string"},
                "vence_em": {"type": "string", "description": "AAAA-MM-DD, ou vazio para tirar"},
            },
            "required": ["nome"],
        },
        executar=_mudar_vencimento,
    ),
    Ferramenta(
        nome="exportar_mes",
        descricao=(
            "Gera o relatório PDF de um mês — o que foi emprestado e recebido nele e quem "
            "ainda deve —, pronto para compartilhar. "
            "Sem mês nem ano, usa o mês corrente."
        ),
        parametros={
            "type": "object",
            "properties": {
                "mes": {"type": "integer", "description": "1 a 12"},
                "ano": {"type": "integer"},
            },
        },
        executar=_exportar_mes,
    ),
    Ferramenta(
        nome="mudar_lembrete",
        descricao="Liga ou desliga um dos dois lembretes: o resumo diário ou o aviso de atraso.",
        parametros={
            "type": "object",
            "properties": {
                "qual": {"type": "string", "description": '"diario" ou "atraso"'},
                "ligado": {"type": "boolean"},
            },
            "required": ["qual", "ligado"],
        },
        executar=_mudar_lembrete,
    ),
    Ferramenta(
        nome="criar_divida",
        descricao=(
            "Propõe uma dívida nova. NÃO cria: devolve uma proposta para a pessoa confirmar."
        ),
        parametros={
            "type": "object",
            "properties": {
                "nome": {"type": "string"},
                "valor_centavos": {"type": "integer"},
                "emprestado_em": {"type": "string", "description": "AAAA-MM-DD; padrão é hoje"},
                "vence_em": {"type": "string", "description": "AAAA-MM-DD"},
                "descricao": {"type": "string"},
            },
            "required": ["nome", "valor_centavos"],
        },
        executar=_criar_divida,
    ),
    Ferramenta(
        nome="editar_divida",
        descricao=(
            "Corrige uma dívida que já existe: valor, data do empréstimo ou observação. Use "
            "quando a pessoa corrigir ou completar uma dívida já anotada — nunca crie outra. "
            "NÃO edita: devolve uma proposta para a pessoa confirmar."
        ),
        parametros={
            "type": "object",
            "properties": {
                "nome": {"type": "string"},
                "qual": {
                    "type": "string",
                    "description": "Trecho da observação atual, se a pessoa tiver mais de uma",
                },
                "valor_centavos": {"type": "integer"},
                "emprestado_em": {"type": "string", "description": "AAAA-MM-DD"},
                "descricao": {"type": "string"},
            },
            "required": ["nome"],
        },
        executar=_editar_divida,
    ),
    Ferramenta(
        nome="apagar_divida",
        descricao=(
            "Propõe apagar a dívida em aberto da pessoa. NÃO apaga: devolve uma confirmação."
        ),
        parametros=_NOME,
        executar=_apagar_divida,
    ),
)

POR_NOME: dict[str, Ferramenta] = {f.nome: f for f in CATALOGO}

DECLARACOES: list[dict[str, Any]] = [f.declaracao() for f in CATALOGO]
