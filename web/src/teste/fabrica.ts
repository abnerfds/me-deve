import type { Devedor, PaginaDeDevedores } from '../api/dados';

/** Uma pessoa da lista com o mínimo que a tela lê; o resto vem de `extra`. */
export function devedor(extra: Partial<Devedor> = {}): Devedor {
  return {
    id: extra.nome ?? 'Bruno Sales',
    nome: 'Bruno Sales',
    inicial: (extra.nome ?? 'B')[0],
    descricao: null,
    data_de_referencia: '2026-10-01',
    saldo_centavos: 207693,
    saldo_formatado: 'R$ 2.076,93',
    total_pago_centavos: 0,
    total_pago_formatado: 'R$ 0,00',
    total_emprestado_centavos: 0,
    percentual_pago: 0,
    status: 'em_dia',
    dias_de_atraso: 0,
    dias_para_vencer: null,
    quantidade_de_dividas: 1,
    quantidade_atrasadas: 0,
    quantidade_de_pagamentos: 0,
    ...extra,
  } as Devedor;
}

export function pagina(devedores: Devedor[], extra: Partial<PaginaDeDevedores> = {}): PaginaDeDevedores {
  const atrasados = devedores.filter((d) => d.dias_de_atraso > 0).length;
  return {
    devedores,
    percentual_recebido: 0,
    proximo_cursor: null,
    quantidade_atrasados: atrasados,
    quantidade_em_dia: devedores.length - atrasados,
    quantidade_quitados: 5,
    total_aberto_centavos: 722693,
    total_aberto_formatado: 'R$ 7.226,93',
    total_recebido_centavos: 473529,
    total_recebido_formatado: 'R$ 4.735,29',
    total_atrasado_formatado: 'R$ 3.626,93',
    ...extra,
  } as PaginaDeDevedores;
}

/** Muda a largura da janela e avisa quem mede (`useFaixa`). */
export function largura(w: number) {
  Object.defineProperty(window, 'innerWidth', { configurable: true, value: w });
  window.dispatchEvent(new Event('resize'));
}
