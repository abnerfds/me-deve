import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as sessao from '../api/sessao';
import { Entrar } from './Entrar';

const PERFIL = { nome: 'Marina' } as sessao.Perfil;

function montar() {
  const props = { aoEntrar: vi.fn(), esqueci: vi.fn(), irCadastro: vi.fn(), excluirConta: vi.fn() };
  render(<Entrar {...props} />);
  const email = screen.getByLabelText('E-mail');
  const senha = screen.getByLabelText('Senha');
  return { props, email, senha, usuario: userEvent.setup() };
}

describe('Entrar', () => {
  it('pede um e-mail com @ antes de chamar a API, e marca os dois campos vazios', async () => {
    const espiao = vi.spyOn(sessao, 'entrar');
    const { email, senha, usuario } = montar();

    await usuario.click(screen.getByRole('button', { name: 'Entrar' }));

    expect(screen.getByRole('alert')).toHaveTextContent('Digite um e-mail válido');
    expect(email).toHaveAttribute('aria-invalid', 'true');
    expect(senha).toHaveAttribute('aria-invalid', 'true');
    expect(espiao).not.toHaveBeenCalled();
  });

  it('pede a senha e marca só ela', async () => {
    const { email, senha, usuario } = montar();

    await usuario.type(email, 'marina@gmail.com');
    await usuario.click(screen.getByRole('button', { name: 'Entrar' }));

    expect(screen.getByRole('alert')).toHaveTextContent('Digite sua senha.');
    expect(email).toHaveAttribute('aria-invalid', 'false');
    expect(senha).toHaveAttribute('aria-invalid', 'true');
  });

  it('digitar apaga o erro', async () => {
    const { email, senha, usuario } = montar();
    await usuario.click(screen.getByRole('button', { name: 'Entrar' }));

    await usuario.type(email, 'm');
    expect(screen.queryByRole('alert')).toBeNull();

    await usuario.click(screen.getByRole('button', { name: 'Entrar' }));
    await usuario.type(senha, 's');
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('mostra "Entrando…" enquanto a API responde e entrega o perfil', async () => {
    let liberar!: (p: sessao.Perfil) => void;
    const espiao = vi.spyOn(sessao, 'entrar').mockReturnValue(new Promise((r) => (liberar = r)));
    const { props, email, senha, usuario } = montar();

    await usuario.type(email, 'marina@gmail.com');
    await usuario.type(senha, 'senha-boa');
    await usuario.click(screen.getByRole('button', { name: 'Entrar' }));

    expect(espiao).toHaveBeenCalledWith('marina@gmail.com', 'senha-boa');
    expect(screen.getByRole('button', { name: 'Entrando…' })).toBeDisabled();

    liberar(PERFIL);
    await vi.waitFor(() => expect(props.aoEntrar).toHaveBeenCalledWith(PERFIL));
  });

  it('mostra a mensagem da API e devolve o botão (RN-101)', async () => {
    vi.spyOn(sessao, 'entrar').mockRejectedValue(
      new sessao.ErroDaApi(401, { mensagem: 'Senha incorreta · Esqueci minha senha', campo: 'senha', regra: 'RN-101' }),
    );
    const { props, email, senha, usuario } = montar();

    await usuario.type(email, 'marina@gmail.com');
    await usuario.type(senha, 'errada');
    await usuario.click(screen.getByRole('button', { name: 'Entrar' }));

    expect(await screen.findByRole('alert')).toHaveTextContent('Senha incorreta · Esqueci minha senha');
    expect(screen.getByRole('button', { name: 'Entrar' })).toBeEnabled();
    expect(props.aoEntrar).not.toHaveBeenCalled();
  });

  it('leva o e-mail digitado para "Esqueci minha senha" e "Excluir conta"', async () => {
    const { props, email, usuario } = montar();
    await usuario.type(email, 'marina@gmail.com');

    await usuario.click(screen.getByRole('button', { name: 'Esqueci minha senha' }));
    await usuario.click(screen.getByRole('button', { name: 'Excluir conta' }));
    await usuario.click(screen.getByRole('button', { name: 'Criar conta' }));

    expect(props.esqueci).toHaveBeenCalledWith('marina@gmail.com');
    expect(props.excluirConta).toHaveBeenCalledWith('marina@gmail.com');
    expect(props.irCadastro).toHaveBeenCalled();
  });

  it('mostra o aviso de abertura sem marcar campo, e o tira na primeira tentativa', async () => {
    const props = { aoEntrar: vi.fn(), esqueci: vi.fn(), irCadastro: vi.fn(), excluirConta: vi.fn() };
    render(<Entrar aviso={sessao.SEM_INTERNET} {...props} />);

    expect(screen.getByRole('alert')).toHaveTextContent(sessao.SEM_INTERNET);
    expect(screen.getByLabelText('E-mail')).toHaveAttribute('aria-invalid', 'false');

    await userEvent.click(screen.getByRole('button', { name: 'Entrar' }));
    expect(screen.getByRole('alert')).toHaveTextContent('Digite um e-mail válido');
  });

  it('aponta para os termos e a privacidade publicados', () => {
    montar();
    expect(screen.getByRole('link', { name: 'Termos de Uso' })).toHaveAttribute('href', '/termos');
    expect(screen.getByRole('link', { name: 'Privacidade' })).toHaveAttribute('href', '/privacidade');
  });
});
