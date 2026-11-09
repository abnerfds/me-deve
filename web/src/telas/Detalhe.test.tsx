import { useState } from 'react';
import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import type { Detalhe as Dados } from '../api/dados';
import { detalhe, diaDaApi, divida } from '../teste/fabrica';
import { Detalhe } from './Detalhe';

function montar(dados: Dados) {
  const props = { fechar: vi.fn(), abrirMenu: vi.fn(), registrarPagamento: vi.fn(), quitar: vi.fn(), cobrar: vi.fn(), editar: vi.fn(), apagar: vi.fn() };
  function ComEstado() {
    const [abertas, setAbertas] = useState<Record<string, boolean>>({});
    return <Detalhe detalhe={dados} abertas={abertas} alternar={(id) => setAbertas((a) => ({ ...a, [id]: !a[id] }))} {...props} />;
  }
  render(<ComEstado />);
  return props;
}

const PAGO = { id: 'p1', origem: 'manual', quitacao: false, desfeito: false, pago_em: diaDaApi(-2), saldo_apos_centavos: 0, saldo_apos_formatado: '', valor_centavos: 30000, valor_formatado: 'R$ 300,00' };

describe('Detalhe (1h, 7b)', () => {
  it('uma dívida: status pelo prazo, metas, observação e pagamentos sem o desfeito (RN-032)', () => {
    montar(
      detalhe(
        [
          divida({
            dias_de_atraso: 8,
            vence_em: diaDaApi(-8),
            descricao: 'Conserto da geladeira',
            pagamentos: [PAGO, { ...PAGO, id: 'p2', desfeito: true, valor_formatado: 'R$ 50,00' }],
          }),
        ],
        { total_pago_centavos: 30000, total_pago_formatado: 'R$ 300,00', percentual_pago: 25 },
      ),
    );
    expect(screen.getByText('Atrasado há 8 dias')).toBeInTheDocument();
    expect(screen.getByText('Falta receber')).toBeInTheDocument();
    expect(screen.getByText('Recebi R$ 300,00 de R$ 1.200,00')).toBeInTheDocument();
    expect(screen.getByText('Vence')).toBeInTheDocument();
    expect(screen.getByText('Conserto da geladeira')).toBeInTheDocument();
    expect(screen.getByText('PAGAMENTOS').nextSibling).toHaveTextContent('1');
    expect(screen.getByText('+R$ 300')).toBeInTheDocument();
    expect(screen.queryByText('+R$ 50')).toBeNull();
    expect(screen.getByRole('button', { name: 'Marcar como quitado' })).toBeInTheDocument();
  });

  it.each([
    [1, 'Atrasado desde ontem'],
    [0, 'Sem prazo'],
  ])('uma dívida com %i dia de atraso: "%s"; sem pagamento, "nada pago ainda"', (atraso, status) => {
    montar(detalhe([divida({ dias_de_atraso: atraso, vence_em: atraso ? diaDaApi(-1) : null })]));
    expect(screen.getByText(status, { selector: '.detalhe__status' })).toBeInTheDocument();
    expect(screen.getByText('Emprestei R$ 1.200,00 · nada pago ainda')).toBeInTheDocument();
    expect(screen.getByText('Nenhum pagamento ainda.')).toBeInTheDocument();
  });

  it('sem prazo, a meta "Vence" diz "Sem prazo"', () => {
    montar(detalhe([divida()]));
    expect(screen.getByText('Sem prazo', { selector: '.detalhe__meta' })).toBeInTheDocument();
  });

  it('várias dívidas: abre cada uma, com pagamentos, Editar e Apagar; quitadas ficam de fora', async () => {
    const props = montar(
      detalhe(
        [
          divida({ id: 'b', descricao: 'segunda', emprestado_em: diaDaApi(-10), vence_em: diaDaApi(3), saldo_formatado: 'R$ 27,35' }),
          divida({ id: 'a', emprestado_em: diaDaApi(-40), dias_de_atraso: 5, vence_em: diaDaApi(-5), pagamentos: [PAGO] }),
          divida({ id: 'q', descricao: 'quitada', quitada_em: diaDaApi(-1) }),
        ],
        { total_pago_centavos: 30000, total_pago_formatado: 'R$ 300,00' },
      ),
    );
    expect(screen.getByText('2 dívidas · 1 atrasada')).toBeInTheDocument();
    expect(screen.getByText('Falta receber no total')).toBeInTheDocument();
    expect(screen.getByText('Recebi R$ 300,00 de R$ 1.200,00 emprestados')).toBeInTheDocument();
    expect(screen.getByText('Primeiro empréstimo')).toBeInTheDocument();
    expect(screen.queryByText('quitada')).toBeNull();

    const [mais, segunda] = screen.getAllByRole('button', { expanded: false });
    expect(mais).toHaveTextContent(/^Dívida de \d\d\/\d\d/);
    expect(mais).toHaveTextContent(/era pra \d\d\/\d\d/);
    expect(mais).toHaveTextContent('atrasada há 5 dias');
    expect(segunda).toHaveTextContent(/até \d\d\/\d\d/);

    await userEvent.click(mais);
    expect(mais).toHaveAttribute('aria-expanded', 'true');
    expect(screen.getByText('+R$ 300')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Editar' }));
    await userEvent.click(screen.getByRole('button', { name: 'Apagar' }));
    expect(props.editar).toHaveBeenCalledWith(expect.objectContaining({ id: 'a' }));
    expect(props.apagar).toHaveBeenCalledWith(expect.objectContaining({ id: 'a' }));

    await userEvent.click(segunda);
    expect(screen.getByText('Nenhum pagamento nesta dívida.')).toBeInTheDocument();
    await userEvent.click(mais);
    expect(mais).toHaveAttribute('aria-expanded', 'false');
    expect(screen.getByRole('button', { name: 'Marcar tudo como quitado' })).toBeInTheDocument();
  });

  it('os pagamentos vêm do mais novo para o mais velho', () => {
    const antigo = { ...PAGO, id: 'p0', pago_em: diaDaApi(-20), valor_formatado: 'R$ 100,00' };
    montar(detalhe([divida({ pagamentos: [antigo, PAGO] })]));
    const valores = screen.getAllByText(/^\+R\$/).map((e) => e.textContent);
    expect(valores).toEqual(['+R$ 300,00', '+R$ 100,00']);
    montar(detalhe([divida({ pagamentos: [PAGO, antigo] })]));
  });

  it('várias dívidas em dia', () => {
    montar(detalhe([divida({ id: 'a' }), divida({ id: 'b' })]));
    expect(screen.getByText('2 dívidas · em dia')).toBeInTheDocument();
  });

  it('as ações do painel', async () => {
    const props = montar(detalhe([divida()]));
    for (const nome of ['Mais ações', 'Fechar', 'Registrar pagamento', 'Cobrar pelo WhatsApp', 'Marcar como quitado']) {
      await userEvent.click(screen.getByRole('button', { name: nome }));
    }
    expect(props.abrirMenu).toHaveBeenCalled();
    expect(props.fechar).toHaveBeenCalled();
    expect(props.registrarPagamento).toHaveBeenCalled();
    expect(props.cobrar).toHaveBeenCalled();
    expect(props.quitar).toHaveBeenCalled();
    expect(within(screen.getByText('Dona Lúcia').parentElement!).getByText('Sem prazo')).toBeInTheDocument();
  });
});
