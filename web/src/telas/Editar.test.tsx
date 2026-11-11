import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as dados from '../api/dados';
import { emDias, iso } from '../formato';
import { detalhe, devedor, diaDaApi, divida } from '../teste/fabrica';
import { Editar } from './Editar';

const PAGO = (id: string, centavos: number, dias: number) => ({
  id, origem: 'manual', quitacao: false, desfeito: false, pago_em: diaDaApi(dias), saldo_apos_centavos: 0, saldo_apos_formatado: '',
  valor_centavos: centavos, valor_formatado: '',
});
const DIVIDA = divida({
  id: 'd', valor_centavos: 120000, emprestado_em: diaDaApi(-30), vence_em: diaDaApi(5), descricao: 'Conserto',
  pagamentos: [PAGO('p1', 30000, -10), PAGO('p2', 10000, -5), { ...PAGO('px', 999, -4), desfeito: true }],
});
const PESSOAS = [devedor({ id: 'lucia', nome: 'Dona Lúcia' }), devedor({ id: 'rafa', nome: 'Rafa Moura' }), devedor({ id: 'ana', nome: 'Ana Paula' })];
const SALVA = { devedor: detalhe([DIVIDA]), desfazer: null };

function montar(d = DIVIDA) {
  const props = { aoSalvar: vi.fn(), apagar: vi.fn(), fechar: vi.fn() };
  render(<Editar divida={d} devedor={{ id: 'lucia', nome: 'Dona Lúcia' }} pessoas={PESSOAS} {...props} />);
  return { props, usuario: userEvent.setup() };
}
const salvar = () => screen.getByRole('button', { name: 'Salvar alterações' });

describe('Editar dívida (11d)', () => {
  it('chega preenchida, sem os pagamentos desfeitos (RN-032), e salva o que mudou', async () => {
    const editar = vi.spyOn(dados, 'editarDivida').mockResolvedValue(SALVA);
    const { props, usuario } = montar();
    expect(screen.getByLabelText('Quanto emprestei?')).toHaveValue('1200,00');
    expect(screen.getByText('já recebeu R$ 400,00 · faltam R$ 800,00')).toBeInTheDocument();
    expect(screen.getByText('2 pagamentos · R$ 400,00')).toBeInTheDocument();
    await usuario.clear(screen.getByPlaceholderText('Pra que foi o dinheiro'));
    await usuario.click(salvar());
    expect(editar).toHaveBeenCalledWith('d', {
      valor_centavos: 120000, emprestado_em: DIVIDA.emprestado_em, descricao: null, vence_em: DIVIDA.vence_em, limpar_vencimento: false,
    });
    expect(props.aoSalvar).toHaveBeenCalledWith(SALVA, 'lucia');
  });

  it('confere valor, datas e prazo antes de chamar a API', async () => {
    const editar = vi.spyOn(dados, 'editarDivida');
    const { usuario } = montar();
    const valor = screen.getByLabelText('Quanto emprestei?');
    const criado = screen.getByLabelText('Quando emprestei');
    await usuario.clear(valor);
    await usuario.click(salvar());
    expect(screen.getByText('Digite um valor maior que zero.')).toBeInTheDocument();
    await usuario.type(valor, '100');
    await usuario.click(salvar());
    expect(screen.getByText('Já recebeu R$ 400,00 desta dívida — o valor não pode ser menor que isso.')).toBeInTheDocument();
    await usuario.clear(valor);
    await usuario.type(valor, '1200');

    await usuario.clear(criado);
    await usuario.click(salvar());
    expect(screen.getByText('Escolha quando emprestou.')).toBeInTheDocument();
    await usuario.type(criado, iso(emDias(3)));
    await usuario.click(salvar());
    expect(screen.getByText('A data não pode estar no futuro.')).toBeInTheDocument();
    await usuario.clear(criado);
    await usuario.type(criado, iso(emDias(-7)));
    await usuario.click(salvar());
    expect(screen.getByText('Tem pagamento antes dessa data. Confira os pagamentos abaixo.')).toBeInTheDocument();
    await usuario.clear(criado);
    await usuario.type(criado, iso(emDias(-3)));
    await usuario.clear(screen.getByLabelText('Vai pagar até'));
    await usuario.type(screen.getByLabelText('Vai pagar até'), iso(emDias(-20)));
    await usuario.click(salvar());
    expect(screen.getByText('A data de pagamento não pode ser antes do empréstimo.')).toBeInTheDocument();
    expect(editar).not.toHaveBeenCalled();
  });

  it('prazo: tirar e escolher de novo (7 dias, ou a data do empréstimo se for depois)', async () => {
    const editar = vi.spyOn(dados, 'editarDivida').mockResolvedValue(SALVA);
    const { usuario } = montar();
    await usuario.click(screen.getByRole('button', { name: 'Tirar prazo' }));
    expect(screen.getByText('Sem prazo')).toBeInTheDocument();
    await usuario.click(salvar());
    expect(editar).toHaveBeenLastCalledWith('d', expect.objectContaining({ limpar_vencimento: true }));
    await usuario.click(screen.getByRole('button', { name: 'Escolher data' }));
    expect(screen.getByLabelText('Vai pagar até')).toHaveValue(iso(emDias(7)));
  });

  it('sem prazo de início, "Escolher data" não deixa o prazo antes do empréstimo', async () => {
    montar(divida({ id: 'd', emprestado_em: iso(emDias(-1)), vence_em: null }));
    const usuario = userEvent.setup();
    const criado = screen.getByLabelText('Quando emprestei');
    await usuario.clear(criado);
    await usuario.type(criado, iso(new Date()));
    expect(screen.getByText('Nenhum pagamento registrado.')).toBeInTheDocument();
    expect(screen.getByText('nada recebido ainda')).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'Escolher data' }));
    expect(screen.getByLabelText('Vai pagar até')).toHaveValue(iso(emDias(7)));
    await usuario.click(screen.getByRole('button', { name: 'Tirar prazo' }));
    await usuario.clear(criado);
    await usuario.type(criado, iso(emDias(10)));
    await usuario.click(screen.getByRole('button', { name: 'Escolher data' }));
    expect(screen.getByLabelText('Vai pagar até')).toHaveValue(iso(emDias(10)));
  });

  it('trocar de pessoa: sugere, avisa, e só aceita quem está na lista (RN-111)', async () => {
    const editar = vi.spyOn(dados, 'editarDivida').mockResolvedValue(SALVA);
    const { props, usuario } = montar();
    await usuario.click(screen.getByRole('button', { name: 'Trocar' }));
    const pessoa = screen.getByLabelText('Pessoa');
    expect(screen.getByText(/Continua com Dona Lúcia/)).toBeInTheDocument();
    await usuario.clear(pessoa);
    expect(screen.getByText('Escreva o nome de quem pegou emprestado.')).toBeInTheDocument();
    await usuario.click(salvar());
    expect(screen.getAllByText('Escreva o nome de quem pegou emprestado.')).toHaveLength(2);
    await usuario.type(pessoa, 'Zé');
    expect(screen.getByText('Escolha alguém da sua lista.')).toBeInTheDocument();
    await usuario.click(salvar());
    expect(editar).not.toHaveBeenCalled();
    await usuario.clear(pessoa);
    await usuario.type(pessoa, 'ra');
    await usuario.click(screen.getByRole('button', { name: /Rafa Moura/ }));
    expect(screen.getByText('A dívida passa pra Rafa Moura e entra junto com as que já estão lá.')).toBeInTheDocument();
    await usuario.click(salvar());
    expect(editar).toHaveBeenCalledWith('d', expect.objectContaining({ devedor_id: 'rafa' }));
    expect(props.aoSalvar).toHaveBeenCalledWith(SALVA, 'rafa');
  });

  it('pagamentos: editar um vai junto na edição (RN-113); outro editado, removido e novo vão cada um na sua rota', async () => {
    const editar = vi.spyOn(dados, 'editarDivida').mockResolvedValue(SALVA);
    const editarPag = vi.spyOn(dados, 'editarPagamento').mockResolvedValue(detalhe([]));
    const apagarPag = vi.spyOn(dados, 'apagarPagamento').mockResolvedValue(detalhe([]));
    const registrar = vi.spyOn(dados, 'registrarPagamento').mockResolvedValue({} as dados.PagamentoRegistrado);
    const tres = divida({ ...DIVIDA, pagamentos: [...DIVIDA.pagamentos, PAGO('p3', 5000, -2)] });
    const { usuario } = montar(tres);
    const [, p2Editar, p1Editar] = screen.getAllByRole('button', { name: 'Editar' });

    await usuario.click(p1Editar);
    await usuario.clear(screen.getByLabelText('Valor pago'));
    await usuario.type(screen.getByLabelText('Valor pago'), '200');
    await usuario.click(p2Editar);
    await usuario.clear(screen.getByLabelText('Valor pago'));
    await usuario.type(screen.getByLabelText('Valor pago'), '150');
    await usuario.click(screen.getByRole('button', { name: 'Pronto' }));
    await usuario.click(screen.getAllByRole('button', { name: 'Editar' })[0]);
    await usuario.click(screen.getByRole('button', { name: 'Remover' }));
    await usuario.click(screen.getByRole('button', { name: /Registrar/ }));
    await usuario.type(screen.getByLabelText('Valor pago'), '10');
    await usuario.click(salvar());

    expect(apagarPag).toHaveBeenCalledWith('p3');
    expect(editar).toHaveBeenCalledWith('d', expect.objectContaining({ pagamento: { id: 'p1', valor_centavos: 20000, pago_em: diaDaApi(-10) } }));
    expect(editarPag).toHaveBeenCalledWith('p2', { valor_centavos: 15000, pago_em: diaDaApi(-5) });
    expect(registrar).toHaveBeenCalledWith('lucia', { valor_centavos: 1000, pago_em: iso(new Date()), divida_id: 'd' });
  });

  it('a linha de pagamento confere valor, data e total', async () => {
    const { usuario } = montar();
    await usuario.click(screen.getByRole('button', { name: /Registrar/ }));
    const valor = screen.getByLabelText('Valor pago');
    const data = screen.getByLabelText('Data do pagamento');
    const pronto = () => usuario.click(screen.getByRole('button', { name: 'Pronto' }));
    await pronto();
    expect(screen.getByRole('alert')).toHaveTextContent('Digite o valor pago.');
    await usuario.type(valor, '10');
    await usuario.clear(data);
    await pronto();
    expect(screen.getByRole('alert')).toHaveTextContent('Escolha a data do pagamento.');
    await usuario.type(data, iso(emDias(2)));
    await pronto();
    expect(screen.getByRole('alert')).toHaveTextContent('A data não pode estar no futuro.');
    await usuario.clear(data);
    await usuario.type(data, iso(emDias(-60)));
    await pronto();
    expect(screen.getByRole('alert')).toHaveTextContent('O pagamento não pode ser antes do empréstimo.');
    await usuario.clear(data);
    await usuario.type(data, iso(new Date()));
    await usuario.clear(valor);
    await usuario.type(valor, '900');
    await pronto();
    expect(screen.getByRole('alert')).toHaveTextContent('Passa do valor da dívida (R$ 1.200,00).');
    // Abrir outra linha confere a aberta primeiro; salvar também.
    await usuario.click(screen.getAllByRole('button', { name: 'Editar' })[0]);
    await usuario.click(salvar());
    expect(screen.getByRole('alert')).toHaveTextContent('Passa do valor');
    await usuario.click(screen.getByRole('button', { name: 'Cancelar' }));
    expect(screen.queryByLabelText('Valor pago')).toBeNull();
  });

  it('a recusa da API aparece; Apagar e o X', async () => {
    vi.spyOn(dados, 'editarDivida').mockRejectedValue(new Error('A nuvem não respondeu'));
    const { props, usuario } = montar();
    await usuario.click(salvar());
    expect(await screen.findByRole('alert')).toHaveTextContent('A nuvem não respondeu');
    expect(salvar()).toBeEnabled();
    await usuario.click(screen.getByRole('button', { name: 'Apagar esta dívida' }));
    await usuario.click(screen.getByRole('button', { name: 'Fechar' }));
    expect(props.apagar).toHaveBeenCalled();
    expect(props.fechar).toHaveBeenCalled();
  });
});
