import { act, render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as sessao from '../api/sessao';
import { Esqueci } from './Esqueci';

function montar(emailInicial = '') {
  const voltar = vi.fn();
  render(<Esqueci emailInicial={emailInicial} voltar={voltar} />);
  return { voltar, email: screen.getByLabelText('E-mail'), usuario: userEvent.setup() };
}

const enviar = () => screen.getByRole('button', { name: 'Enviar link' });

describe('Esqueci minha senha', () => {
  it('chega com o e-mail que estava em "Entrar"', () => {
    const { email } = montar('marina@gmail.com');
    expect(email).toHaveValue('marina@gmail.com');
    expect(email).toHaveFocus();
  });

  it('e-mail inválido não chama a API, e digitar apaga o erro', async () => {
    const espiao = vi.spyOn(sessao, 'esquecerSenha');
    const { email, usuario } = montar('marina');

    await usuario.click(enviar());

    expect(screen.getByRole('alert')).toHaveTextContent('Digite um e-mail válido');
    expect(email).toHaveAttribute('aria-invalid', 'true');
    expect(email).toHaveAccessibleName('E-mail');
    expect(espiao).not.toHaveBeenCalled();

    await usuario.type(email, '@gmail.com');
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('manda o link e vira "Link enviado", com atalho para o Gmail (RN-103)', async () => {
    let liberar!: () => void;
    const espiao = vi.spyOn(sessao, 'esquecerSenha').mockReturnValue(new Promise((r) => (liberar = r)));
    const { usuario } = montar(' Marina@Gmail.com ');

    await usuario.click(enviar());

    expect(espiao).toHaveBeenCalledWith('marina@gmail.com');
    expect(screen.getByRole('button', { name: 'Enviando…' })).toBeDisabled();
    liberar();

    expect(await screen.findByRole('heading', { name: 'Link enviado' })).toBeInTheDocument();
    expect(screen.getByText('marina@gmail.com')).toBeInTheDocument();
    const gmail = screen.getByRole('link', { name: /Abrir o Gmail/ });
    expect(gmail).toHaveAttribute('href', 'https://mail.google.com');
    expect(gmail).toHaveAttribute('target', '_blank');
  });

  it('sem caixa de entrada conhecida na web, não há atalho', async () => {
    vi.spyOn(sessao, 'esquecerSenha').mockResolvedValue();
    const { usuario } = montar('marina@empresa.com.br');
    await usuario.click(enviar());
    await screen.findByRole('heading', { name: 'Link enviado' });
    expect(screen.queryByRole('link')).toBeNull();
  });

  it('a recusa da API (muitas tentativas) fica no formulário', async () => {
    vi.spyOn(sessao, 'esquecerSenha').mockRejectedValue(new Error('Muitas tentativas. Espere um pouco e tente de novo.'));
    const { usuario } = montar('marina@gmail.com');

    await usuario.click(enviar());

    expect(await screen.findByRole('alert')).toHaveTextContent('Muitas tentativas.');
    expect(enviar()).toBeEnabled();
  });

  it('"Reenviar" manda de novo e avisa; a falha também avisa', async () => {
    const espiao = vi.spyOn(sessao, 'esquecerSenha').mockResolvedValue();
    const { usuario } = montar('marina@gmail.com');
    await usuario.click(enviar());

    await usuario.click(await screen.findByRole('button', { name: 'Reenviar' }));
    expect(espiao).toHaveBeenCalledTimes(2);
    expect(screen.getByText('Link reenviado pra marina@gmail.com')).toBeInTheDocument();

    espiao.mockRejectedValueOnce(new Error(sessao.SEM_INTERNET));
    await usuario.click(screen.getByRole('button', { name: 'Reenviar' }));
    expect(await screen.findByText(sessao.SEM_INTERNET)).toBeInTheDocument();
  });

  it('o aviso de "Reenviar" some sozinho', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    vi.spyOn(sessao, 'esquecerSenha').mockResolvedValue();
    const usuario = userEvent.setup({ advanceTimers: vi.advanceTimersByTime });
    render(<Esqueci emailInicial="marina@gmail.com" voltar={vi.fn()} />);
    await usuario.click(enviar());
    await usuario.click(await screen.findByRole('button', { name: 'Reenviar' }));
    expect(await screen.findByText('Link reenviado pra marina@gmail.com')).toBeInTheDocument();

    act(() => vi.advanceTimersByTime(5000));

    expect(screen.queryByText('Link reenviado pra marina@gmail.com')).toBeNull();
    vi.useRealTimers();
  });

  it('"Usar outro e-mail" volta ao formulário com o e-mail digitado', async () => {
    vi.spyOn(sessao, 'esquecerSenha').mockResolvedValue();
    const { usuario } = montar('marina@gmail.com');
    await usuario.click(enviar());

    await usuario.click(await screen.findByRole('button', { name: 'Usar outro e-mail' }));

    expect(screen.getByLabelText('E-mail')).toHaveValue('marina@gmail.com');
  });

  it('os dois "Voltar pra entrar" levam o e-mail de volta', async () => {
    vi.spyOn(sessao, 'esquecerSenha').mockResolvedValue();
    const { voltar, usuario } = montar('marina@gmail.com');

    await usuario.click(screen.getByRole('button', { name: 'Voltar pra entrar' }));
    await usuario.click(enviar());
    await usuario.click(await screen.findByRole('button', { name: 'Voltar pra entrar' }));

    expect(voltar.mock.calls).toEqual([['marina@gmail.com'], ['marina@gmail.com']]);
  });
});
