import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as dados from '../api/dados';
import * as sessao from '../api/sessao';
import { emDias, iso } from '../formato';
import { detalhe, devedor, divida } from '../teste/fabrica';
import { NovaDivida } from './NovaDivida';

const PESSOAS = [
  devedor({ nome: 'Dona Lúcia', id: 'lucia', saldo_formatado: 'R$ 1.200,00', descricao: 'Conserto da geladeira', dias_de_atraso: 8 }),
  devedor({ nome: 'Rafa Moura', id: 'rafa', quantidade_de_dividas: 2 }),
  devedor({ nome: 'Bruno Sales', id: 'bruno', dias_para_vencer: 3 }),
  devedor({ nome: 'Pedro Alencar', id: 'pedro' }),
];
const HOJE = iso(new Date());

function montar(nomeInicial?: string) {
  const props = { aoAnotar: vi.fn(), fechar: vi.fn() };
  render(<NovaDivida pessoas={PESSOAS} nomeInicial={nomeInicial} {...props} />);
  return { props, usuario: userEvent.setup(), nome: screen.getByLabelText('Quem pegou emprestado?') };
}

const anotar = () => screen.getByRole('button', { name: /^(Anotar dívida|Adicionar às dívidas de)/ });

describe('Nova dívida (1d, 7a)', () => {
  it('confere nome e valor antes de chamar a API', async () => {
    const criar = vi.spyOn(dados, 'criarDivida');
    const { usuario, nome } = montar();
    expect(nome).toHaveFocus();
    await usuario.click(anotar());
    expect(screen.getByText('Escreva o nome de quem te deve.')).toBeInTheDocument();
    expect(screen.getByText('Digite um valor maior que zero.')).toBeInTheDocument();
    expect(criar).not.toHaveBeenCalled();

    await usuario.type(nome, 'Zé');
    expect(screen.queryByText('Escreva o nome de quem te deve.')).toBeNull();
  });

  it('sugere quem já deve a partir de duas letras, sem atrapalhar quem continua digitando', async () => {
    const { usuario, nome } = montar();
    await usuario.type(nome, 'r');
    expect(screen.queryByText(/Já te deve/)).toBeNull();
    await usuario.type(nome, 'a');
    expect(screen.getByText('deve R$ 2.076,93')).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: /Rafa Moura/ }));
    expect(nome).toHaveValue('Rafa Moura');
    expect(screen.getByRole('status')).toHaveTextContent('Rafa já te deve R$ 2.076,93 (2 dívidas).');
    expect(anotar()).toHaveTextContent('Adicionar às dívidas de Rafa');
  });

  it.each([
    ['dona lucia', 'Dona Lúcia já te deve R$ 1.200,00 (conserto da geladeira, atrasada).'],
    ['BRUNO SALES', 'Bruno já te deve R$ 2.076,93 (em dia).'],
    ['pedro alencar', 'Pedro já te deve R$ 2.076,93 (sem prazo).'],
  ])('reconhece "%s" sem acento e sem caixa', async (digitado, texto) => {
    const { usuario, nome } = montar();
    await usuario.type(nome, digitado);
    expect(screen.getByRole('status')).toHaveTextContent(texto);
  });

  it('anota quem já deve com o nome da lista, e mostra o resumo "Vai ficar assim"', async () => {
    const pronto = detalhe([divida()], { id: 'lucia', nome: 'Dona Lúcia' });
    const criar = vi.spyOn(dados, 'criarDivida').mockResolvedValue(pronto);
    const { props, usuario, nome } = montar('dona lucia');

    await usuario.type(screen.getByLabelText('Quanto?'), '1.234,56');
    await usuario.click(screen.getByRole('button', { name: 'Em 7 dias' }));
    await usuario.type(screen.getByPlaceholderText('Pra que foi o dinheiro'), ' conserto ');
    expect(screen.getByText(/VAI FICAR ASSIM/).nextSibling).toHaveTextContent(
      new RegExp(`Dona Lúcia te deve R\\$ 1.234,56, emprestados em ${HOJE.split('-').reverse().join('/')}, pra pagar até`),
    );
    await usuario.click(anotar());

    expect(criar).toHaveBeenCalledWith({
      nome: 'Dona Lúcia',
      valor_centavos: 123456,
      emprestado_em: HOJE,
      vence_em: iso(emDias(7)),
      descricao: 'conserto',
    });
    expect(props.aoAnotar).toHaveBeenCalledWith(pronto, true);
    expect(nome).toBeInTheDocument();
  });

  it('pessoa nova, sem prazo e sem observação; "Ontem" muda a data', async () => {
    const criar = vi.spyOn(dados, 'criarDivida').mockResolvedValue(detalhe([divida()]));
    const { props, usuario, nome } = montar();
    await usuario.type(nome, '  Zé Ninguém ');
    await usuario.type(screen.getByLabelText('Quanto?'), '50');
    await usuario.click(screen.getByRole('button', { name: 'Ontem' }));
    expect(screen.getByText(/sem prazo pra pagar/)).toBeInTheDocument();
    await usuario.click(anotar());
    expect(criar).toHaveBeenCalledWith(expect.objectContaining({ nome: 'Zé Ninguém', valor_centavos: 5000, emprestado_em: iso(emDias(-1)), vence_em: null, descricao: null }));
    expect(props.aoAnotar).toHaveBeenCalledWith(expect.anything(), false);
  });

  it('datas: no futuro, vazia, e pagamento antes do empréstimo', async () => {
    const { usuario, nome } = montar();
    await usuario.type(nome, 'Zé');
    await usuario.type(screen.getByLabelText('Quanto?'), '10');
    const criado = screen.getByLabelText('Data do empréstimo');
    const vence = screen.getByLabelText('Data combinada para pagar');

    await usuario.clear(criado);
    await usuario.type(criado, iso(emDias(2)));
    await usuario.click(anotar());
    expect(screen.getByText('A data não pode estar no futuro.')).toBeInTheDocument();

    await usuario.clear(criado);
    await usuario.click(anotar());
    expect(screen.getByText('Escolha quando emprestou.')).toBeInTheDocument();
    expect(screen.getByText(/emprestados em —/)).toBeInTheDocument();

    await usuario.type(criado, iso(emDias(-3)));
    await usuario.type(vence, iso(emDias(-10)));
    await usuario.click(anotar());
    expect(screen.getByText('A data de pagamento não pode ser antes do empréstimo.')).toBeInTheDocument();
    await usuario.clear(vence);
    expect(screen.queryByText(/antes do empréstimo/)).toBeNull();
  });

  it('a recusa da API num campo vai para o campo; o resto, acima do botão', async () => {
    vi.spyOn(dados, 'criarDivida')
      .mockRejectedValueOnce(new sessao.ErroDaApi(422, { mensagem: 'O nome pode ter no máximo 60 caracteres', campo: 'nome', regra: 'RN-002' }))
      .mockRejectedValueOnce(new sessao.ErroDaApi(0, { mensagem: sessao.SEM_INTERNET, campo: null, regra: null }));
    const { usuario, nome } = montar();
    await usuario.type(nome, 'Zé');
    await usuario.type(screen.getByLabelText('Quanto?'), '10');

    await usuario.click(anotar());
    expect(await screen.findByText('O nome pode ter no máximo 60 caracteres')).toBeInTheDocument();
    await usuario.click(anotar());
    expect(await screen.findByRole('alert')).toHaveTextContent(sessao.SEM_INTERNET);
    expect(anotar()).toBeEnabled();
  });

  it('fecha pelo X', async () => {
    const { props, usuario } = montar();
    await usuario.click(screen.getByRole('button', { name: 'Fechar' }));
    expect(props.fechar).toHaveBeenCalled();
  });
});
