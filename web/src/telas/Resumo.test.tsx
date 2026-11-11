import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import type { Extrato } from '../api/dados';
import { Resumo } from './Resumo';

const ANO = new Date().getFullYear();
type Mes = Extrato['meses'][number];
const mes = (ano: number, m: number, extra: Partial<Mes> = {}): Mes => ({
  ano, mes: m, nome: '', rotulo: '', recebido_centavos: 0, recebido_formatado: 'R$ 0,00', emprestado_centavos: 0,
  emprestado_formatado: 'R$ 0,00', pagamentos: 0, dividas_novas: 0, movimentos: [], ...extra,
});
const mov = (extra: Partial<Mes['movimentos'][number]> = {}) => ({
  data: `${ANO}-11-09`, devedor_id: 'rafa', nome: 'Rafa', pagamento: true, quitou: false, valor_centavos: 5000, valor_formatado: 'R$ 50,00', vence_em: null, ...extra,
});
const EXTRATO: Extrato = {
  devedores_atrasados: 2, total_aberto_centavos: 0, total_aberto_formatado: 'R$ 7.226,93', total_atrasado_centavos: 0, total_atrasado_formatado: 'R$ 3.626,93',
  meses: [
    mes(ANO, 11, { recebido_centavos: 105098, recebido_formatado: 'R$ 1.050,98', emprestado_formatado: 'R$ 185,51', pagamentos: 1, dividas_novas: 2,
      movimentos: [mov(), mov({ devedor_id: 'ze', nome: 'Zé', quitou: true }), mov({ pagamento: false, nome: 'Ana', devedor_id: 'ana', vence_em: `${ANO}-11-24` }), mov({ pagamento: false, nome: 'Bia', devedor_id: 'bia' })] }),
    mes(ANO, 10, { recebido_centavos: 7000, recebido_formatado: 'R$ 70,00', emprestado_formatado: 'R$ 2.839,74', movimentos: [mov({ data: `${ANO}-10-30` })] }),
    mes(ANO, 9),
    mes(ANO - 1, 12, { movimentos: [mov({ data: `${ANO - 1}-12-01` })] }),
    mes(ANO, 8), mes(ANO, 7), mes(ANO, 6),
  ],
};

function montar(extrato = EXTRATO, comTotal = true) {
  const props = { verAtrasados: vi.fn(), abrir: vi.fn(), abrirNova: vi.fn() };
  render(<Resumo extrato={extrato} comTotal={comTotal} {...props} />);
  return { props, usuario: userEvent.setup() };
}

describe('Resumo (45b)', () => {
  it('os últimos seis meses, o mais novo escolhido, com recebido, emprestado e contagem', async () => {
    const { props, usuario } = montar();
    expect(screen.getAllByRole('button', { pressed: false }).length + 1).toBe(6);
    expect(screen.getByRole('button', { name: 'nov', pressed: true })).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: `dez ${String(ANO - 1).slice(2)}` })).toBeNull();
    expect(screen.getByText('Recebi em novembro')).toBeInTheDocument();
    expect(screen.getByText('1 pagamento · 2 dívidas novas')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Recebi em novembro: R$ 1.050,98' })).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'R$ 3.626,93 atrasados com 2 pessoas' }));
    expect(props.verAtrasados).toHaveBeenCalled();
  });

  it('o extrato: do mês escolhido para trás, pulando os vazios, com a legenda de cada movimento', async () => {
    const { props, usuario } = montar();
    const extrato = screen.getByRole('region', { name: 'Extrato' });
    expect(within(extrato).getAllByText('Pagou parte')).toHaveLength(2);
    expect(within(extrato).getByText('Pagou tudo')).toBeInTheDocument();
    expect(within(extrato).getByText('Emprestei · vence 24/11')).toBeInTheDocument();
    expect(within(extrato).getByText('Emprestei · sem prazo')).toBeInTheDocument();
    expect(within(extrato).getByText('Outubro')).toBeInTheDocument();
    expect(within(extrato).getByText('Recebi R$ 70,00 · emprestei R$ 2.839,74')).toBeInTheDocument();
    expect(within(extrato).queryByText('Setembro')).toBeNull();
    await usuario.click(within(extrato).getByRole('button', { name: /Zé/ }));
    expect(props.abrir).toHaveBeenCalledWith('ze');

    await usuario.click(screen.getByRole('button', { name: 'set' }));
    expect(within(extrato).getByText('Nada anotado neste mês.')).toBeInTheDocument();
    expect(within(extrato).queryByText('Outubro')).toBeNull();
    await usuario.click(screen.getByRole('button', { name: 'Recebi em julho: R$ 0,00' }));
    expect(screen.getByText('Recebi em julho')).toBeInTheDocument();
  });

  it('mês de outro ano leva o ano no chip e no nome; sem atraso, sem a linha vermelha; na larga, sem o total', () => {
    montar({ ...EXTRATO, devedores_atrasados: 0, meses: [mes(ANO - 1, 12, { movimentos: [mov({ data: `${ANO - 1}-12-01` })] }), mes(ANO, 1)] }, false);
    expect(screen.getByRole('button', { name: `dez ${String(ANO - 1).slice(2)}` })).toBeInTheDocument();
    expect(screen.queryByText('Ainda tenho a receber')).toBeNull();
    expect(screen.queryByText(/atrasados com/)).toBeNull();
  });

  it('o mês de outro ano escolhido mostra "de AAAA"', async () => {
    montar({ ...EXTRATO, meses: [mes(ANO - 1, 12), mes(ANO, 1)] });
    await userEvent.click(screen.getByRole('button', { name: `dez ${String(ANO - 1).slice(2)}` }));
    expect(screen.getByText(`Recebi em dezembro de ${ANO - 1}`)).toBeInTheDocument();
  });

  it('conta nova, sem mês nenhum: o convite do Início', async () => {
    const { props, usuario } = montar({ ...EXTRATO, meses: [] });
    await usuario.click(screen.getByRole('button', { name: 'Anotar primeira dívida' }));
    expect(props.abrirNova).toHaveBeenCalled();
  });
});
