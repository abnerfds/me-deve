import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as dados from '../api/dados';
import { detalhe, divida } from '../teste/fabrica';
import { Apagar, Menu, Renomear } from './MaisAcoes';

const PAGO = { id: 'p', origem: 'manual', quitacao: false, desfeito: false, pago_em: '2026-11-01', saldo_apos_centavos: 0, saldo_apos_formatado: '', valor_centavos: 1, valor_formatado: 'R$ 0,01' };

describe('Mais ações (4e)', () => {
  it('uma dívida: editar, quitar, renomear e apagar (em vermelho)', async () => {
    const escolher = vi.fn();
    render(<Menu detalhe={detalhe([divida()])} escolher={escolher} fechar={vi.fn()} />);
    expect(screen.getByText('deve R$ 1.200,00')).toBeInTheDocument();
    const itens = screen.getAllByRole('button').slice(1).map((b) => b.textContent);
    expect(itens).toEqual([
      'editEditar dívidavalor, datas, observação e pagamentos',
      'task_altMarcar como quitadaencerra com o que já foi pago',
      'badgeRenomear pessoacorrige o nome em todas as dívidas dela',
      'deleteApagar dívidapede confirmação · não tem volta',
    ]);
    expect(screen.getByRole('button', { name: /Apagar dívida/ })).toHaveAttribute('data-perigo', 'true');
    await userEvent.click(screen.getByRole('button', { name: /Apagar dívida/ }));
    expect(escolher).toHaveBeenCalledWith('apagar');
  });

  it('várias dívidas: renomear, quitar tudo e mostrar as dívidas', async () => {
    const escolher = vi.fn();
    const fechar = vi.fn();
    render(<Menu detalhe={detalhe([divida({ id: 'a' }), divida({ id: 'b' })])} escolher={escolher} fechar={fechar} />);
    expect(screen.getByText('encerra as 2 dívidas com o que já foi pago')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: /Editar ou apagar uma dívida/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Fechar' }));
    expect(escolher).toHaveBeenCalledWith('mostrar-dividas');
    expect(fechar).toHaveBeenCalled();
  });
});

describe('Renomear pessoa', () => {
  const montar = () => {
    const props = { aoRenomear: vi.fn(), fechar: vi.fn() };
    render(<Renomear detalhe={detalhe([divida(), divida({ id: 'q', quitada_em: '2026-01-01' })])} outrosNomes={['Dona Lúcia', 'Rafa Moura']} {...props} />);
    return { props, campo: screen.getByLabelText('Novo nome'), usuario: userEvent.setup() };
  };
  const renomear = () => screen.getByRole('button', { name: 'Renomear' });

  it('conta as dívidas, quitadas também; vazio, igual e nome de outra pessoa não passam', async () => {
    const { props, campo, usuario } = montar();
    expect(screen.getByText('Corrige o nome em todas as dívidas de Dona Lúcia — 2 dívidas, contando as quitadas.')).toBeInTheDocument();
    await usuario.clear(campo);
    await usuario.click(renomear());
    expect(screen.getByRole('alert')).toHaveTextContent('Escreva o nome.');
    await usuario.type(campo, 'rafa  moura');
    await usuario.click(renomear());
    expect(screen.getByRole('alert')).toHaveTextContent('Já tem alguém chamado Rafa Moura. Pra juntar as dívidas, use “Trocar” em Editar dívida.');
    await usuario.clear(campo);
    await usuario.type(campo, 'Dona Lúcia');
    await usuario.click(renomear());
    expect(props.fechar).toHaveBeenCalled();
  });

  it('renomeia, e a recusa da API aparece', async () => {
    const pronto = detalhe([divida()], { nome: 'Lúcia Ramos' });
    vi.spyOn(dados, 'renomearDevedor').mockRejectedValueOnce(new Error('O nome pode ter no máximo 60 caracteres')).mockResolvedValueOnce(pronto);
    const { props, campo, usuario } = montar();
    await usuario.clear(campo);
    await usuario.type(campo, ' Lúcia   Ramos ');
    await usuario.click(renomear());
    expect(await screen.findByRole('alert')).toHaveTextContent('no máximo 60');
    await usuario.click(renomear());
    expect(dados.renomearDevedor).toHaveBeenLastCalledWith('Dona Lúcia', 'Lúcia Ramos');
    expect(props.aoRenomear).toHaveBeenCalledWith(pronto);
    await usuario.click(screen.getByRole('button', { name: 'Cancelar' }));
  });
});

describe('Apagar dívida (RN-123)', () => {
  it('diz o que se perde: valor, pessoa, observação e pagamentos', async () => {
    const apagar = vi.spyOn(dados, 'apagarDivida').mockRejectedValueOnce(new Error('fora do ar')).mockResolvedValueOnce();
    const aoApagar = vi.fn();
    render(<Apagar divida={divida({ id: 'a', descricao: 'Conserto', pagamentos: [PAGO, { ...PAGO, id: 'x', desfeito: true }] })} pessoa="Dona Lúcia" aoApagar={aoApagar} fechar={vi.fn()} />);
    expect(screen.getByText('Isso apaga a dívida de R$ 1.200,00 de Dona Lúcia (conserto) e 1 pagamento registrado. Não dá pra desfazer.')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Apagar dívida' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('fora do ar');
    await userEvent.click(screen.getByRole('button', { name: 'Apagar dívida' }));
    expect(apagar).toHaveBeenCalledWith('a');
    expect(aoApagar).toHaveBeenCalled();
  });

  it('sem observação e sem pagamentos, a frase é curta', async () => {
    const fechar = vi.fn();
    render(<Apagar divida={divida()} pessoa="Rafa" aoApagar={vi.fn()} fechar={fechar} />);
    expect(screen.getByText('Isso apaga a dívida de R$ 1.200,00 de Rafa. Não dá pra desfazer.')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Cancelar' }));
    expect(fechar).toHaveBeenCalled();
  });
});
