import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as sessao from '../api/sessao';
import { ExcluirConta } from './ExcluirConta';

type Opcoes = { deFora?: boolean; ehPro?: boolean; emailInicial?: string };

function montar({ deFora = true, ehPro, emailInicial = 'marina@gmail.com' }: Opcoes = {}) {
  const props = { aoExcluir: vi.fn(), fechar: vi.fn() };
  render(<ExcluirConta deFora={deFora} ehPro={ehPro} emailInicial={emailInicial} {...props} />);
  return { props, usuario: userEvent.setup() };
}

const excluir = () => screen.getByRole('button', { name: 'Excluir minha conta' });
const senha = () => screen.getByLabelText('Digite sua senha pra confirmar');

describe('Excluir conta (9c, RN-092)', () => {
  it('de fora, pede o e-mail e avisa que a assinatura Pro, se houver, é cancelada (RN-093)', () => {
    montar();
    expect(screen.getByRole('dialog')).toBeInTheDocument();
    expect(screen.getByLabelText('E-mail da conta')).toHaveValue('marina@gmail.com');
    expect(screen.getByText('Se houver assinatura Pro, ela é cancelada no Google Play')).toBeInTheDocument();
  });

  it('com sessão, não pede o e-mail; quem é Pro lê o cancelamento, quem não é não lê', () => {
    montar({ deFora: false, ehPro: true });
    expect(screen.queryByLabelText('E-mail da conta')).toBeNull();
    expect(screen.getByText('A assinatura Pro é cancelada no Google Play')).toBeInTheDocument();
  });

  it('com sessão e sem Pro, só as duas perdas', () => {
    montar({ deFora: false });
    expect(screen.queryByText(/Google Play/)).toBeNull();
    expect(screen.getByText('Seu histórico com o Téo')).toBeInTheDocument();
  });

  it('confere o e-mail e a senha antes de chamar a API', async () => {
    const entrar = vi.spyOn(sessao, 'entrar');
    const { usuario } = montar({ emailInicial: 'marina' });

    await usuario.click(excluir());
    expect(screen.getByRole('alert')).toHaveTextContent('Digite o e-mail da conta.');

    await usuario.type(screen.getByLabelText('E-mail da conta'), '@gmail.com');
    expect(screen.queryByRole('alert')).toBeNull();
    await usuario.click(excluir());
    expect(screen.getByRole('alert')).toHaveTextContent('Digite sua senha pra confirmar.');
    expect(senha()).toHaveAttribute('aria-invalid', 'true');

    await usuario.type(senha(), 's');
    expect(screen.queryByRole('alert')).toBeNull();
    expect(entrar).not.toHaveBeenCalled();
  });

  it('de fora, entra com a senha e só então exclui', async () => {
    const entrar = vi.spyOn(sessao, 'entrar').mockResolvedValue({} as sessao.Perfil);
    const excluirConta = vi.spyOn(sessao, 'excluirConta').mockResolvedValue();
    const { props, usuario } = montar({ emailInicial: ' Marina@Gmail.com ' });

    await usuario.type(senha(), 'senha-boa');
    await usuario.click(excluir());

    expect(entrar).toHaveBeenCalledWith('marina@gmail.com', 'senha-boa');
    expect(excluirConta).toHaveBeenCalledWith('senha-boa');
    expect(props.aoExcluir).toHaveBeenCalled();
  });

  it('com sessão, exclui direto', async () => {
    const entrar = vi.spyOn(sessao, 'entrar');
    vi.spyOn(sessao, 'excluirConta').mockResolvedValue();
    const { props, usuario } = montar({ deFora: false });

    await usuario.type(senha(), 'senha-boa');
    await usuario.click(excluir());

    expect(entrar).not.toHaveBeenCalled();
    expect(props.aoExcluir).toHaveBeenCalled();
  });

  it('senha errada diz só "Senha incorreta."; Google fora do ar diz o que a API disse', async () => {
    vi.spyOn(sessao, 'entrar')
      .mockRejectedValueOnce(
        new sessao.ErroDaApi(401, { mensagem: 'Senha incorreta · Esqueci minha senha', campo: 'senha', regra: 'RN-101' }),
      )
      .mockResolvedValueOnce({} as sessao.Perfil);
    const excluirConta = vi.spyOn(sessao, 'excluirConta').mockRejectedValueOnce(
      new sessao.ErroDaApi(503, { mensagem: 'O Google Play não respondeu. Tente de novo.', campo: null, regra: null }),
    );
    const { props, usuario } = montar();
    await usuario.type(senha(), 'errada');

    await usuario.click(excluir());
    expect(await screen.findByRole('alert')).toHaveTextContent('Senha incorreta.');

    await usuario.click(excluir());
    expect(await screen.findByRole('alert')).toHaveTextContent('O Google Play não respondeu.');
    expect(excluirConta).toHaveBeenCalledOnce();
    expect(props.aoExcluir).not.toHaveBeenCalled();
    expect(excluir()).toBeEnabled();
  });

  it('"Cancelar", o "X" e o Esc fecham', async () => {
    const { props, usuario } = montar();
    await usuario.click(screen.getByRole('button', { name: 'Cancelar' }));
    await usuario.click(screen.getByRole('button', { name: 'Fechar' }));
    await usuario.keyboard('{Escape}');
    await usuario.keyboard('a');
    expect(props.fechar).toHaveBeenCalledTimes(3);
  });
});
