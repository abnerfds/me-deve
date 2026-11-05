import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as sessao from './api/sessao';
import { App } from './App';

function aparelhoEscuro(escuro: boolean) {
  vi.stubGlobal('matchMedia', () => ({ matches: escuro }));
}

describe('App', () => {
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

    expect(await screen.findByText(/Tela “app”/)).toBeInTheDocument();
    expect(document.documentElement.dataset.theme).toBe('light');
  });

  it.each([
    ['Esqueci minha senha', 'esqueci'],
    ['Criar conta', 'cadastro'],
    ['Excluir conta', 'excluir'],
  ])('"%s" leva à tela %s', async (botao, tela) => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue(null);
    render(<App />);

    await userEvent.click(await screen.findByRole('button', { name: botao }));

    expect(screen.getByText(`Tela “${tela}” ainda não implementada.`)).toBeInTheDocument();
  });

  it('o tema escuro da conta vale mesmo com o aparelho claro', async () => {
    aparelhoEscuro(false);
    vi.spyOn(sessao, 'retomar').mockResolvedValue({ tema: 'escuro' } as sessao.Perfil);

    render(<App />);

    await screen.findByText(/Tela “app”/);
    expect(document.documentElement.dataset.theme).toBe('dark');
  });
});
