import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as sessao from '../api/sessao';
import { Cadastro } from './Cadastro';

const PERFIL = { nome: 'Marina' } as sessao.Perfil;
const AJUDA = 'Pelo menos 8 caracteres. Só você acessa suas dívidas.';

function montar() {
  const props = { aoEntrar: vi.fn(), irLogin: vi.fn() };
  render(<Cadastro {...props} />);
  return {
    props,
    nome: screen.getByLabelText('Como podemos te chamar?'),
    email: screen.getByLabelText('E-mail'),
    senha: screen.getByLabelText('Crie uma senha'),
    criar: () => screen.getByRole('button', { name: 'Criar conta' }),
    usuario: userEvent.setup(),
  };
}

async function preencher(t: ReturnType<typeof montar>, nome = 'Marina', email = ' Marina@Gmail.com ') {
  await t.usuario.type(t.nome, nome);
  await t.usuario.type(t.email, email);
  await t.usuario.type(t.senha, 'senha-boa');
}

const erroDaApi = (status: number, mensagem: string, campo: string | null, regra: string | null) =>
  new sessao.ErroDaApi(status, { mensagem, campo, regra });

describe('Criar conta', () => {
  it('confere os três campos de uma vez, sem chamar a API (RN-002, RN-004)', async () => {
    const espiao = vi.spyOn(sessao, 'cadastrar');
    const t = montar();
    expect(t.nome).toHaveFocus();

    await t.usuario.click(t.criar());

    expect(screen.getByText('Escreva como podemos te chamar.')).toBeInTheDocument();
    expect(screen.getByText('Digite um e-mail válido')).toBeInTheDocument();
    expect(screen.getByText('A senha precisa ter pelo menos 8 caracteres')).toBeInTheDocument();
    expect(screen.queryByText(AJUDA)).toBeNull();
    for (const campo of [t.nome, t.email, t.senha]) expect(campo).toHaveAttribute('aria-invalid', 'true');
    expect(espiao).not.toHaveBeenCalled();
  });

  it('e-mail sem domínio não passa', async () => {
    const t = montar();
    await preencher(t, 'Marina', 'marina@gmail');
    await t.usuario.click(t.criar());
    expect(screen.getByText('Digite um e-mail válido')).toBeInTheDocument();
    expect(t.nome).toHaveAttribute('aria-invalid', 'false');
  });

  it('digitar num campo apaga só o erro dele', async () => {
    const t = montar();
    await t.usuario.click(t.criar());

    await t.usuario.type(t.senha, 'x');

    expect(screen.getByText(AJUDA)).toBeInTheDocument();
    expect(screen.getByText('Escreva como podemos te chamar.')).toBeInTheDocument();
  });

  it('cria a conta com o e-mail normalizado e entra (RN-003)', async () => {
    let liberar!: (p: sessao.Perfil) => void;
    const espiao = vi.spyOn(sessao, 'cadastrar').mockReturnValue(new Promise((r) => (liberar = r)));
    const t = montar();
    await preencher(t);

    await t.usuario.click(t.criar());

    expect(espiao).toHaveBeenCalledWith('Marina', 'marina@gmail.com', 'senha-boa');
    expect(screen.getByRole('button', { name: 'Criando a conta…' })).toBeDisabled();
    liberar(PERFIL);
    await vi.waitFor(() => expect(t.props.aoEntrar).toHaveBeenCalledWith(PERFIL));
  });

  it('e-mail que já tem conta oferece "Entrar" com o e-mail levado junto (RN-001)', async () => {
    vi.spyOn(sessao, 'cadastrar').mockRejectedValue(
      erroDaApi(409, 'Esse e-mail já tem conta · Entrar', 'email', 'RN-001'),
    );
    const t = montar();
    await preencher(t);

    await t.usuario.click(t.criar());
    const aviso = await screen.findByText(/Esse e-mail já tem conta ·/);
    await t.usuario.click(within(aviso).getByRole('button', { name: 'Entrar' }));

    expect(t.email).toHaveAttribute('aria-invalid', 'true');
    expect(t.props.irLogin).toHaveBeenCalledWith('marina@gmail.com');
    expect(screen.getByRole('button', { name: 'Criar conta' })).toBeEnabled();
  });

  it('a recusa da API num campo aparece embaixo dele', async () => {
    vi.spyOn(sessao, 'cadastrar').mockRejectedValue(
      erroDaApi(422, 'A senha pode ter no máximo 128 caracteres', 'senha', 'RN-004'),
    );
    const t = montar();
    await preencher(t);

    await t.usuario.click(t.criar());

    expect(await screen.findByText('A senha pode ter no máximo 128 caracteres')).toBeInTheDocument();
    expect(t.senha).toHaveAttribute('aria-invalid', 'true');
  });

  it('o que não é de campo (muitas tentativas, rede) aparece acima do botão e some ao digitar', async () => {
    vi.spyOn(sessao, 'cadastrar').mockRejectedValue(
      erroDaApi(429, 'Muitas tentativas. Espere um pouco e tente de novo.', null, 'RN-165'),
    );
    const t = montar();
    await preencher(t);

    await t.usuario.click(t.criar());
    expect(await screen.findByRole('alert')).toHaveTextContent('Muitas tentativas.');

    await t.usuario.type(t.nome, 'a');
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('"Já tem conta? Entrar" volta sem e-mail e os termos apontam para as páginas publicadas', async () => {
    const t = montar();
    await t.usuario.click(screen.getByRole('button', { name: 'Entrar' }));
    expect(t.props.irLogin).toHaveBeenCalledWith();
    expect(screen.getByRole('link', { name: 'Termos de Uso' })).toHaveAttribute('href', '/termos');
    expect(screen.getByRole('link', { name: 'Privacidade' })).toHaveAttribute('href', '/privacidade');
  });
});
