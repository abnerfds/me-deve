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
