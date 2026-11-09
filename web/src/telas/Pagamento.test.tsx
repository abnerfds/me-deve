import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as dados from '../api/dados';
import { iso } from '../formato';
import { detalhe, diaDaApi, divida } from '../teste/fabrica';
import { Pagamento } from './Pagamento';

const UMA = detalhe([divida({ id: 'a' })], { total_aberto_centavos: 120000 });
const DUAS = detalhe(
  [
    divida({ id: 'b', descricao: 'gasolina', emprestado_em: diaDaApi(-5), saldo_centavos: 15050, saldo_formatado: 'R$ 150,50' }),
    divida({ id: 'a', emprestado_em: diaDaApi(-40), saldo_centavos: 150, saldo_formatado: 'R$ 1,50' }),
    divida({ id: 'q', quitada_em: diaDaApi(-1) }),
  ],
  { total_aberto_centavos: 15200 },
);
const RESPOSTA = { devedor: UMA, desfazer: { journal_id: 'j1', expira_em: 'x' }, quitado_centavos: 0, quitado_formatado: '', quitou: false };

function montar(d = UMA) {
  const props = { aoAnotar: vi.fn(), fechar: vi.fn() };
  render(<Pagamento detalhe={d} {...props} />);
  return { props, usuario: userEvent.setup(), valor: screen.getByLabelText('Valor do pagamento') };
}
const anotar = () => screen.getByRole('button', { name: 'Anotar pagamento' });

describe('Registrar pagamento (1i, 7c)', () => {
  it('uma dívida: atalhos Tudo e Metade, e o pagamento vai para ela, com a data de hoje', async () => {
    const registrar = vi.spyOn(dados, 'registrarPagamento').mockResolvedValue(RESPOSTA);
    const { props, usuario, valor } = montar();
    expect(screen.getByText('Dona Lúcia · falta R$ 1.200,00')).toBeInTheDocument();
    expect(valor).toHaveFocus();
    expect(screen.queryByText('Abater de')).toBeNull();

    await usuario.click(screen.getByRole('button', { name: 'Metade · R$ 600,00' }));
    expect(valor).toHaveValue('600,00');
    await usuario.click(screen.getByRole('button', { name: 'Tudo · R$ 1.200,00' }));
    await usuario.click(anotar());

    expect(registrar).toHaveBeenCalledWith('Dona Lúcia', { valor_centavos: 120000, pago_em: iso(new Date()), divida_id: 'a' });
    expect(props.aoAnotar).toHaveBeenCalledWith(RESPOSTA, 120000);
  });

  it('confere o valor: zero, e mais do que falta', async () => {
    const registrar = vi.spyOn(dados, 'registrarPagamento');
    const { usuario, valor } = montar();
    await usuario.click(anotar());
    expect(screen.getByRole('alert')).toHaveTextContent('Digite quanto a pessoa pagou.');
    await usuario.type(valor, '2000');
    expect(screen.queryByRole('alert')).toBeNull();
    await usuario.click(anotar());
    expect(screen.getByRole('alert')).toHaveTextContent('É mais do que falta (R$ 1.200,00).');
    expect(registrar).not.toHaveBeenCalled();
  });

  it('várias dívidas: "Mais antiga primeiro" manda sem dívida (RN-081); escolher uma manda só para ela (RN-085)', async () => {
    const registrar = vi.spyOn(dados, 'registrarPagamento').mockResolvedValue(RESPOSTA);
    const { usuario, valor } = montar(DUAS);
    expect(screen.getByRole('radio', { name: 'Mais antiga primeiro' })).toHaveAttribute('aria-checked', 'true');
    expect(screen.getByText('Abate primeiro da dívida mais antiga; se sobrar, passa pra próxima.')).toBeInTheDocument();
    const nomes = screen.getAllByRole('radio').map((r) => r.textContent);
    expect(nomes[1]).toMatch(/^Dívida de \d\d\/\d\d · R\$ 1,50$/);
    expect(nomes[2]).toBe('gasolina · R$ 150,50');

    await usuario.type(valor, '10');
    await usuario.click(screen.getByRole('radio', { name: /^Dívida de/ }));
    expect(screen.getByText('Abate só desta dívida.')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /^Metade/ })).toBeNull();
    await usuario.click(anotar());
    expect(screen.getByRole('alert')).toHaveTextContent('É mais do que falta (R$ 1,50).');

    await usuario.click(screen.getByRole('radio', { name: 'Mais antiga primeiro' }));
    await usuario.click(anotar());
    expect(registrar).toHaveBeenLastCalledWith('Dona Lúcia', expect.objectContaining({ divida_id: null }));
  });

  it('escolher a dívida manda o pagamento só para ela, na ordem do empréstimo mais antigo', async () => {
    const registrar = vi.spyOn(dados, 'registrarPagamento').mockResolvedValue(RESPOSTA);
    const tres = detalhe([...DUAS.dividas, divida({ id: 'c', descricao: 'meio', emprestado_em: diaDaApi(-20) })]);
    const { usuario, valor } = montar(tres);
    expect(screen.getAllByRole('radio').map((r) => r.textContent?.split(' · ')[0])).toEqual(['Mais antiga primeiro', expect.stringMatching(/^Dívida de/), 'meio', 'gasolina']);
    await usuario.type(valor, '10');
    await usuario.click(screen.getByRole('radio', { name: 'gasolina · R$ 150,50' }));
    await usuario.click(anotar());
    expect(registrar).toHaveBeenCalledWith('Dona Lúcia', expect.objectContaining({ divida_id: 'b', valor_centavos: 1000 }));
  });

  it('a recusa da API aparece e o botão volta', async () => {
    vi.spyOn(dados, 'registrarPagamento').mockRejectedValue(new Error('Sem internet. Tente de novo quando a conexão voltar.'));
    const { usuario, valor } = montar();
    await usuario.type(valor, '10');
    await usuario.click(anotar());
    expect(await screen.findByRole('alert')).toHaveTextContent('Sem internet.');
    expect(anotar()).toBeEnabled();
    await usuario.click(screen.getByRole('button', { name: 'Fechar' }));
  });
});
