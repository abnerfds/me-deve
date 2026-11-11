import type { components } from './contrato';
import { chamar } from './sessao';

export type Devedor = components['schemas']['DevedorNaLista'];
export type PaginaDeDevedores = components['schemas']['PaginaDeDevedores'];
export type Detalhe = components['schemas']['DetalheDoDevedor'];
export type Divida = components['schemas']['DividaLida'];

/**
 * `5a` — a lista inteira, de página em página (30 por vez). Os chips e a busca filtram aqui,
 * na hora, como o desenho; os totais e as contagens vêm da primeira página, que já são do todo.
 */
// ponytail: carrega tudo de uma vez; com milhares de pessoas, paginar na rolagem.
export async function listarDevedores(): Promise<PaginaDeDevedores> {
  const primeira = await chamar<PaginaDeDevedores>('/devedores');
  const devedores = [...primeira.devedores];
  let cursor = primeira.proximo_cursor;
  while (cursor) {
    const pagina = await chamar<PaginaDeDevedores>(`/devedores?cursor=${encodeURIComponent(cursor)}`);
    devedores.push(...pagina.devedores);
    cursor = pagina.proximo_cursor;
  }
  return { ...primeira, devedores, proximo_cursor: null };
}

/** `1h` — a pessoa com todas as dívidas e os pagamentos. */
export function detalharDevedor(id: string): Promise<Detalhe> {
  return chamar<Detalhe>(`/devedores/${encodeURIComponent(id)}`);
}

export type PedidoDeDivida = components['schemas']['PedidoDeDivida'];

/** `1d`/`7a` — anota a dívida; o nome igual a um que já existe entra na lista dele (RN-010). */
export function criarDivida(pedido: PedidoDeDivida): Promise<Detalhe> {
  return chamar<Detalhe>('/dividas', 'POST', pedido);
}

export type PagamentoRegistrado = components['schemas']['PagamentoRegistrado'];

/**
 * `1i`/`7c` — sem `divida_id`, abate da mais antiga primeiro (RN-081); com ela, só daquela
 * (RN-085).
 */
export function registrarPagamento(
  devedorId: string,
  pedido: components['schemas']['PedidoDePagamento'],
): Promise<PagamentoRegistrado> {
  return chamar<PagamentoRegistrado>(`/devedores/${encodeURIComponent(devedorId)}/pagamentos`, 'POST', pedido);
}

/** Marca como quitado: a pessoa toda, ou uma dívida só. */
export function quitar(alvo: { devedor: string } | { divida: string }): Promise<PagamentoRegistrado> {
  const caminho = 'devedor' in alvo ? `/devedores/${encodeURIComponent(alvo.devedor)}` : `/dividas/${encodeURIComponent(alvo.divida)}`;
  return chamar<PagamentoRegistrado>(`${caminho}/quitar`, 'POST');
}

/** RN-120 — desfaz a última ação, dentro dos 5 minutos. */
export function desfazer(journalId: string): Promise<void> {
  return chamar<void>(`/journal/${encodeURIComponent(journalId)}/desfazer`, 'POST');
}

/** `4e` — corrige o nome em todas as dívidas da pessoa, contando as quitadas. */
export function renomearDevedor(id: string, nome: string): Promise<Detalhe> {
  return chamar<Detalhe>(`/devedores/${encodeURIComponent(id)}`, 'PATCH', { nome });
}

/** `4c` — apagar não tem "Desfazer" (RN-123): por isso a confirmação diz o que se perde. */
export function apagarDivida(id: string): Promise<void> {
  return chamar<void>(`/dividas/${encodeURIComponent(id)}`, 'DELETE');
}

export type PedidoDeEdicao = components['schemas']['PedidoDeEdicaoDeDivida'];
export type DividaEditada = components['schemas']['DividaEditada'];

/** `11d` — valor, datas, observação, a pessoa (RN-111) e um pagamento junto (RN-113). */
export function editarDivida(id: string, pedido: PedidoDeEdicao): Promise<DividaEditada> {
  return chamar<DividaEditada>(`/dividas/${encodeURIComponent(id)}`, 'PATCH', pedido);
}

export function editarPagamento(id: string, pedido: { valor_centavos: number; pago_em: string }): Promise<Detalhe> {
  return chamar<Detalhe>(`/pagamentos/${encodeURIComponent(id)}`, 'PATCH', pedido);
}

export function apagarPagamento(id: string): Promise<Detalhe> {
  return chamar<Detalhe>(`/pagamentos/${encodeURIComponent(id)}`, 'DELETE');
}

export type ListaDeQuitados = components['schemas']['ListaDeQuitados'];
export type Arquivo = components['schemas']['ArquivoExportado'];

/** `11c`/`27e` — quem quitou, do mais recente para o mais antigo. */
export function listarQuitados(): Promise<ListaDeQuitados> {
  return chamar<ListaDeQuitados>('/devedores/quitados');
}

export type Configuracoes = components['schemas']['ConfiguracoesAtualizadas'];

/** `1l`/`16d` — aparência e os dois lembretes, que valem para o celular também. */
export function atualizarConfiguracoes(pedido: components['schemas']['PedidoDeConfiguracoes']): Promise<Configuracoes> {
  return chamar<Configuracoes>('/configuracoes', 'PATCH', pedido);
}

/** O recorte de `25b`: período e quem. Sem pessoas é todo mundo (RN-176). */
export type Recorte = { periodo: 'tudo' | 'mes' | 'ano' | 'datas'; de?: string; ate?: string; pessoas: string[] };

function consulta(r: Recorte): string {
  const q = new URLSearchParams({ periodo: r.periodo });
  if (r.periodo === 'datas') q.set('de', r.de ?? ''), q.set('ate', r.ate ?? '');
  r.pessoas.forEach((p) => q.append('pessoas', p));
  return q.toString();
}

/** `25b` — quantas dívidas, pagamentos e pessoas sairiam; não gera arquivo (RN-177). */
export function previaDaExportacao(r: Recorte): Promise<components['schemas']['PreviaDaExportacao']> {
  return chamar(`/exportacoes/previa?${consulta(r)}`);
}

/** `25b` — gera a planilha ou o relatório. Recurso Pro (RN-145). */
export function exportarDados(formato: 'csv' | 'pdf', r: Recorte): Promise<Arquivo> {
  return chamar<Arquivo>(`/exportacoes/dados.${formato}?${consulta(r)}`);
}

export type Extrato = components['schemas']['Extrato'];

/** `45b` — os meses com o recebido, o emprestado e o extrato de cada um. */
export function lerExtrato(): Promise<Extrato> {
  return chamar<Extrato>('/resumo/extrato');
}

export type Conversa = components['schemas']['HistoricoDoTeo'];
export type RespostaDoTeo = components['schemas']['RespostaDoTeo'];
export type Bloco = components['schemas']['BlocoDaConversa'];

/** `3b` — a conversa guardada e quantos comandos grátis restam hoje (RN-144). */
export function lerConversa(): Promise<Conversa> {
  return chamar<Conversa>('/teo/mensagens');
}

/** Fala com o Téo. Criar e apagar voltam como proposta, que só grava no toque (RN-171). */
export function falarComTeo(texto: string): Promise<RespostaDoTeo> {
  return chamar<RespostaDoTeo>('/teo/mensagens', 'POST', { texto });
}

/** RN-172 — o toque no card executa a proposta por REST, sem passar pelo modelo. */
export function confirmarProposta(id: string): Promise<RespostaDoTeo> {
  return chamar<RespostaDoTeo>(`/teo/propostas/${encodeURIComponent(id)}/confirmar`, 'POST');
}

/** `4d` — o PDF do mês que o Téo oferece para compartilhar. */
export function exportarMes(ano: number, mes: number): Promise<Arquivo> {
  return chamar<Arquivo>(`/exportacoes/mensal.pdf?ano=${ano}&mes=${mes}`);
}
