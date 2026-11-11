import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import type { ListaDeQuitados } from '../api/dados';
import { detalhe, devedor, diaDaApi, divida } from '../teste/fabrica';
import { Historico } from './Historico';
import { Quitados } from './Quitados';

const lista = (devedores: ReturnType<typeof devedor>[]): ListaDeQuitados => ({ devedores, quantidade_de_dividas: 3, total_pago_centavos: 0, total_pago_formatado: 'R$ 2.700,00' });
const PAGO = (id: string, dias: number, valor: string) => ({ id, origem: 'manual', quitacao: false, desfeito: false, pago_em: diaDaApi(dias), saldo_apos_centavos: 0, saldo_apos_formatado: '', valor_centavos: 1, valor_formatado: valor });

describe('Quitados (11c, 27e)', () => {
  it('agrupa pelo mês da quitação, com "Pagou tudo" ou "Quitada"', async () => {
    const abrir = vi.fn();
    render(
      <Quitados
        abrir={abrir}
        lista={lista([
          devedor({ id: 'a', nome: 'Carla Mendes', data_de_referencia: '2026-09-26', total_emprestado_centavos: 240000, total_pago_centavos: 240000, total_emprestado_formatado: 'R$ 2.400,00' }),
          devedor({ id: 'b', nome: 'Thiago Rocha', descricao: 'viagem', data_de_referencia: '2026-09-02', total_emprestado_centavos: 1500, total_pago_centavos: 700 }),
          devedor({ id: 'c', nome: 'Dona Lúcia', data_de_referencia: '2025-06-08', total_emprestado_formatado: '', total_pago_formatado: 'R$ 200,00' }),
        ])}
      />,
    );
    expect(screen.getByText('3 dívidas quitadas · R$ 2.700,00 · toque para ver o histórico')).toBeInTheDocument();
    expect(screen.getByText(/^SETEMBRO/)).toBeInTheDocument();
    expect(screen.getByText('JUNHO DE 2025')).toBeInTheDocument();
    expect(screen.getByText('Pagou tudo em 26/09')).toBeInTheDocument();
    expect(screen.getByText('viagem · Quitada em 02/09')).toBeInTheDocument();
    expect(screen.getByText('R$ 200')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: /Carla Mendes/ }));
    expect(abrir).toHaveBeenCalledWith(expect.objectContaining({ id: 'a' }));
  });

  it('nada quitado ainda', () => {
    render(<Quitados abrir={vi.fn()} lista={lista([])} />);
    expect(screen.getByText('Nada quitado ainda.')).toBeInTheDocument();
  });
});

describe('Histórico de quem quitou (11f)', () => {
  const QUITADA = divida({ id: 'q1', descricao: 'cinema', valor_formatado: 'R$ 80,00', valor_centavos: 8000, emprestado_em: diaDaApi(-60), quitada_em: diaDaApi(-10), pagamentos: [PAGO('b', -10, 'R$ 50,00'), PAGO('a', -40, 'R$ 30,00'), PAGO('c', -25, 'R$ 0,00'), { ...PAGO('x', -20, 'R$ 9,00'), desfeito: true }] });

  function montar(dividas = [QUITADA]) {
    const props = { verAberto: vi.fn(), compartilhar: vi.fn(), novaDivida: vi.fn(), fechar: vi.fn() };
    render(<Historico detalhe={detalhe(dividas, { nome: 'Rafael Quitado', total_aberto_formatado: 'R$ 120,00' })} {...props} />);
    return props;
  }

  it('uma dívida: quando quitou, os pagamentos em ordem, sem o desfeito; nova dívida para quem não deve mais', async () => {
    const props = montar();
    expect(screen.getByText(/^Quitou em \d\d\/\d\d\/\d{4}$/)).toBeInTheDocument();
    expect(screen.getByText(/3 pagamentos$/)).toBeInTheDocument();
    expect(screen.getAllByText(/^\+R\$/).map((e) => e.textContent)).toEqual(['+R$ 30,00', '+R$ 0,00', '+R$ 50,00']);
    expect(screen.getByText('Sai um PDF só com as dívidas de Rafael Quitado, pronto pra mandar.')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Emprestou de novo? Anotar nova dívida' }));
    await userEvent.click(screen.getByRole('button', { name: /Compartilhar histórico/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Fechar' }));
    expect(props.novaDivida).toHaveBeenCalled();
    expect(props.compartilhar).toHaveBeenCalled();
    expect(props.fechar).toHaveBeenCalled();
  });

  it('várias quitadas, e quem ainda deve outra leva ao que está em aberto', async () => {
    const props = montar([QUITADA, divida({ id: 'q2', quitada_em: diaDaApi(-1), valor_centavos: 2000 }), divida({ id: 'q3', quitada_em: diaDaApi(-30), valor_centavos: 0 }), divida({ id: 'aberta' })]);
    expect(screen.getByText('3 dívidas quitadas · R$ 100,00')).toBeInTheDocument();
    expect(screen.getAllByText(/quitada em/)[0]).toHaveTextContent(/0 pagamentos$/);
    expect(screen.getAllByText(/^Dívida de/)).toHaveLength(2);
    expect(screen.queryByRole('button', { name: /Emprestou de novo/ })).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: /Rafael ainda te deve R\$ 120,00 em outra dívida/ }));
    expect(props.verAberto).toHaveBeenCalled();
  });
});
