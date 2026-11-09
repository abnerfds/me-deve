import { act, render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import * as dados from './api/dados';
import * as sessao from './api/sessao';
import { pagina } from './teste/fabrica';
import { App } from './App';

function aparelhoEscuro(escuro: boolean) {
  vi.stubGlobal('matchMedia', () => ({ matches: escuro }));
}

describe('App', () => {
  beforeEach(() => void vi.spyOn(dados, 'listarDevedores').mockResolvedValue(pagina([])));

  it('sessão perdida no meio do uso (senha trocada em outro aparelho) volta para Entrar', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue({ tema: 'sistema' } as sessao.Perfil);
    let perder!: () => void;
    vi.spyOn(sessao, 'quandoPerderSessao').mockImplementation((f) => void (perder = f));
    render(<App />);
    await screen.findByRole('heading', { name: 'Quem me deve' });

    act(() => perder());

    expect(screen.getByRole('heading', { name: 'Entrar' })).toBeInTheDocument();
  });

  it('sem sessão viva, abre em "Entrar" com o tema do aparelho (RN-149)', async () => {
    aparelhoEscuro(true);
    vi.spyOn(sessao, 'retomar').mockResolvedValue(null);

    render(<App />);

    expect(await screen.findByRole('heading', { name: 'Entrar' })).toBeInTheDocument();
    expect(document.documentElement.dataset.theme).toBe('dark');
  });

  it('se a nuvem não responde ao abrir, "Entrar" diz por quê em vez de ficar em branco', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockRejectedValue(new Error(sessao.SEM_INTERNET));

    render(<App />);

    expect(await screen.findByRole('alert')).toHaveTextContent(sessao.SEM_INTERNET);
  });

  it('com sessão viva, entra direto e pinta o tema da conta', async () => {
    aparelhoEscuro(true);
    vi.spyOn(sessao, 'retomar').mockResolvedValue({ tema: 'claro' } as sessao.Perfil);

    render(<App />);

    expect(await screen.findByRole('heading', { name: 'Quem me deve' })).toBeInTheDocument();
    expect(document.documentElement.dataset.theme).toBe('light');
  });

  it('"Excluir conta" abre o modal sobre Entrar; excluir avisa e limpa o e-mail', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    const usuario = userEvent.setup({ advanceTimers: vi.advanceTimersByTime });
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue(null);
    vi.spyOn(sessao, 'entrar').mockResolvedValue({} as sessao.Perfil);
    vi.spyOn(sessao, 'excluirConta').mockResolvedValue();
    render(<App />);
    await usuario.type(await screen.findByLabelText('E-mail'), 'marina@gmail.com');

    await usuario.click(screen.getByRole('button', { name: 'Excluir conta' }));
    expect(screen.getByLabelText('E-mail da conta')).toHaveValue('marina@gmail.com');
    await usuario.click(screen.getByRole('button', { name: 'Cancelar' }));
    expect(screen.queryByRole('dialog')).toBeNull();

    await usuario.click(screen.getByRole('button', { name: 'Excluir conta' }));
    await usuario.type(screen.getByLabelText('Digite sua senha pra confirmar'), 'senha-boa');
    await usuario.click(screen.getByRole('button', { name: 'Excluir minha conta' }));

    expect(await screen.findByRole('status')).toHaveTextContent('Conta excluída. Seus dados foram apagados.');
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(screen.getByLabelText('E-mail')).toHaveValue('');

    act(() => vi.advanceTimersByTime(5000));
    expect(screen.queryByRole('status')).toBeNull();
  });

  it('"Esqueci minha senha" leva e traz o e-mail digitado', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue(null);
    render(<App />);
    await userEvent.type(await screen.findByLabelText('E-mail'), 'marina@gmail.com');

    await userEvent.click(screen.getByRole('button', { name: 'Esqueci minha senha' }));
    expect(screen.getByRole('heading', { name: 'Esqueceu a senha?' })).toBeInTheDocument();
    expect(screen.getByLabelText('E-mail')).toHaveValue('marina@gmail.com');

    await userEvent.clear(screen.getByLabelText('E-mail'));
    await userEvent.type(screen.getByLabelText('E-mail'), 'outra@gmail.com');
    await userEvent.click(screen.getByRole('button', { name: 'Voltar pra entrar' }));
    expect(screen.getByRole('heading', { name: 'Entrar' })).toBeInTheDocument();
    expect(screen.getByLabelText('E-mail')).toHaveValue('outra@gmail.com');
  });

  it('"Criar conta" e "Entrar" alternam as telas, e o aviso de abertura não volta', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockRejectedValue(new Error(sessao.SEM_INTERNET));
    render(<App />);
    await screen.findByRole('alert');

    await userEvent.click(screen.getByRole('button', { name: 'Criar conta' }));
    expect(screen.getByRole('heading', { name: 'Criar conta' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Entrar' }));

    expect(screen.getByRole('heading', { name: 'Entrar' })).toBeInTheDocument();
    expect(screen.queryByRole('alert')).toBeNull();
    expect(screen.getByLabelText('E-mail')).toHaveValue('');
  });

  it('"Esse e-mail já tem conta · Entrar" abre "Entrar" com o e-mail preenchido (RN-001)', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue(null);
    vi.spyOn(sessao, 'cadastrar').mockRejectedValue(
      new sessao.ErroDaApi(409, { mensagem: 'Esse e-mail já tem conta · Entrar', campo: 'email', regra: 'RN-001' }),
    );
    render(<App />);
    await userEvent.click(await screen.findByRole('button', { name: 'Criar conta' }));
    await userEvent.type(screen.getByLabelText('Como podemos te chamar?'), 'Marina');
    await userEvent.type(screen.getByLabelText('E-mail'), 'marina@gmail.com');
    await userEvent.type(screen.getByLabelText('Crie uma senha'), 'senha-boa');
    await userEvent.click(screen.getByRole('button', { name: 'Criar conta' }));

    await userEvent.click(within(await screen.findByText(/Esse e-mail já tem conta ·/)).getByRole('button'));

    expect(screen.getByRole('heading', { name: 'Entrar' })).toBeInTheDocument();
    expect(screen.getByLabelText('E-mail')).toHaveValue('marina@gmail.com');
  });

  it('criar a conta entra no app', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue(null);
    vi.spyOn(sessao, 'cadastrar').mockResolvedValue({ tema: 'sistema' } as sessao.Perfil);
    render(<App />);
    await userEvent.click(await screen.findByRole('button', { name: 'Criar conta' }));
    await userEvent.type(screen.getByLabelText('Como podemos te chamar?'), 'Marina');
    await userEvent.type(screen.getByLabelText('E-mail'), 'marina@gmail.com');
    await userEvent.type(screen.getByLabelText('Crie uma senha'), 'senha-boa');

    await userEvent.click(screen.getByRole('button', { name: 'Criar conta' }));

    expect(await screen.findByRole('heading', { name: 'Quem me deve' })).toBeInTheDocument();
  });

  it('o tema escuro da conta vale mesmo com o aparelho claro', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue({ tema: 'escuro' } as sessao.Perfil);

    render(<App />);

    await screen.findByRole('heading', { name: 'Quem me deve' });
    expect(document.documentElement.dataset.theme).toBe('dark');
  });

  it('logado: mudar o tema na conta pinta a tela; sair volta para Entrar vazio, e excluir avisa', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue({ nome: 'Marina', email: 'm@g.com', tema: 'claro', lembrete_atraso: true } as sessao.Perfil);
    vi.spyOn(dados, 'atualizarConfiguracoes').mockResolvedValue({ perfil: { nome: 'Marina', email: 'm@g.com', tema: 'escuro' } as sessao.Perfil, journal_id: null });
    vi.spyOn(sessao, 'sair').mockResolvedValue();
    vi.spyOn(sessao, 'excluirConta').mockResolvedValue();
    render(<App />);
    await screen.findByRole('heading', { name: 'Quem me deve' });
    await userEvent.click(screen.getAllByRole('button', { name: 'Ajustes' })[0]);
    await userEvent.click(screen.getByRole('radio', { name: 'Escuro' }));
    await vi.waitFor(() => expect(document.documentElement.dataset.theme).toBe('dark'));

    await userEvent.click(screen.getByRole('button', { name: 'Sair da conta' }));
    expect(await screen.findByRole('heading', { name: 'Entrar' })).toBeInTheDocument();
    expect(screen.queryByRole('status')).toBeNull();
  });

  it('excluir pelo Ajustes volta para Entrar com o aviso', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue({ nome: 'Marina', email: 'm@g.com', tema: 'claro' } as sessao.Perfil);
    vi.spyOn(sessao, 'excluirConta').mockResolvedValue();
    render(<App />);
    await screen.findByRole('heading', { name: 'Quem me deve' });
    await userEvent.click(screen.getAllByRole('button', { name: 'Ajustes' })[0]);
    await userEvent.click(screen.getByRole('button', { name: 'Excluir conta' }));
    await userEvent.type(screen.getByLabelText('Digite sua senha pra confirmar'), 'senha-boa');
    await userEvent.click(screen.getByRole('button', { name: 'Excluir minha conta' }));
    expect(await screen.findByText('Conta excluída. Seus dados foram apagados.')).toBeInTheDocument();
    expect(screen.getByRole('heading', { name: 'Entrar' })).toBeInTheDocument();
  });
});
