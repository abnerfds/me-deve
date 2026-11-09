import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as dados from '../api/dados';
import { detalhe, divida } from '../teste/fabrica';
import { Quitar } from './Quitar';

const RESPOSTA = { devedor: detalhe([]), desfazer: { journal_id: 'j', expira_em: 'x' }, quitado_centavos: 0, quitado_formatado: '', quitou: true };
const DUAS = detalhe([divida({ id: 'a', descricao: 'gasolina', saldo_formatado: 'R$ 150,50' }), divida({ id: 'b' })], { total_aberto_formatado: 'R$ 1.350,50' });

function montar(d: ReturnType<typeof detalhe>, alvo: string) {
  const props = { aoQuitar: vi.fn(), fechar: vi.fn() };
  render(<Quitar detalhe={d} alvo={alvo} {...props} />);
  return { props, usuario: userEvent.setup() };
}

describe('Marcar como quitado (4c)', () => {
  it('tudo: encerra a pessoa inteira', async () => {
    const quitar = vi.spyOn(dados, 'quitar').mockResolvedValue(RESPOSTA);
    const { props, usuario } = montar(DUAS, 'tudo');
    expect(screen.getByText('As 2 dívidas de Dona Lúcia saem de “Quem me deve” e vão pra Quitados. O que falta (R$ 1.350,50) deixa de ser cobrado.')).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'Marcar tudo como quitado' }));
    expect(quitar).toHaveBeenCalledWith({ devedor: 'Dona Lúcia' });
    expect(props.aoQuitar).toHaveBeenCalledWith(RESPOSTA);
  });

  it('uma dívida entre várias, pelo nome dela', async () => {
    const quitar = vi.spyOn(dados, 'quitar').mockResolvedValue(RESPOSTA);
    const { usuario } = montar(DUAS, 'a');
    expect(screen.getByText(/^A dívida “gasolina” de Dona Lúcia sai de “Quem me deve”.*\(R\$ 150,50\)/)).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'Marcar como quitado' }));
    expect(quitar).toHaveBeenCalledWith({ divida: 'a' });
  });

  it('dívida única; a recusa aparece; Cancelar fecha', async () => {
    vi.spyOn(dados, 'quitar').mockRejectedValue(new Error('fora do ar'));
    const { props, usuario } = montar(detalhe([divida({ id: 'a' })]), 'a');
    expect(screen.getByText(/^Dona Lúcia sai de “Quem me deve”/)).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'Marcar como quitado' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('fora do ar');
    await usuario.click(screen.getByRole('button', { name: 'Cancelar' }));
    expect(props.fechar).toHaveBeenCalled();
  });

  it('id que não está mais aberto cai na primeira dívida aberta, sem título próprio', () => {
    montar(DUAS, 'sumiu');
    expect(screen.getByText(/A dívida “gasolina”/)).toBeInTheDocument();
    montar(detalhe([divida({ id: 'x' }), divida({ id: 'y' })]), 'y');
    expect(screen.getByText(/A dívida “Dívida de \d\d\/\d\d”/)).toBeInTheDocument();
  });
});
