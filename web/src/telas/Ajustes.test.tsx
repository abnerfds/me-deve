import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as dados from '../api/dados';
import type { Perfil } from '../api/sessao';
import { Ajustes } from './Ajustes';
import { Assinar, PLAY } from './Assinar';

const PERFIL = {
  id: 'u', nome: 'marina Alves', email: 'marina@gmail.com', tema: 'claro', pro: false, pro_ate: null,
  lembrete_atraso: true, lembrete_diario: false, em_carencia: false, assinatura_cancelada: false, relatorios_no_mes: 0,
} as Perfil;

function montar(perfil: Partial<Perfil> = {}, escuro = false) {
  vi.stubGlobal('matchMedia', () => ({ matches: escuro }));
  const props = { aoMudarPerfil: vi.fn(), exportar: vi.fn(), alterarSenha: vi.fn(), sair: vi.fn(), excluir: vi.fn(), assinar: vi.fn(), avisar: vi.fn() };
  render(<Ajustes perfil={{ ...PERFIL, ...perfil }} {...props} />);
  return { props, usuario: userEvent.setup() };
}

describe('Ajustes (1l, 16d, 12b)', () => {
  it('aparência: o tema escolhido vai para a conta (RN-149)', async () => {
    const pronto = { ...PERFIL, tema: 'escuro' };
    const atualizar = vi.spyOn(dados, 'atualizarConfiguracoes').mockResolvedValue({ perfil: pronto, journal_id: null });
    const { props, usuario } = montar();
    expect(screen.getByText('Verde Claro')).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: 'Claro' })).toHaveAttribute('aria-checked', 'true');
    await usuario.click(screen.getByRole('radio', { name: 'Escuro' }));
    expect(atualizar).toHaveBeenCalledWith({ tema: 'escuro' });
    expect(props.aoMudarPerfil).toHaveBeenCalledWith(pronto);
  });

  it.each([
    [{ tema: 'escuro' }, false, 'Verde Noite'],
    [{ tema: 'sistema' }, true, 'Seguindo o sistema: escuro agora'],
    [{ tema: 'sistema' }, false, 'Seguindo o sistema: claro agora'],
  ])('descrição do tema %o', (perfil, escuro, texto) => {
    montar(perfil, escuro);
    expect(screen.getByText(texto)).toBeInTheDocument();
  });

  it('lembretes: o diário depende do aviso de atraso (RN-147); a recusa avisa', async () => {
    const atualizar = vi.spyOn(dados, 'atualizarConfiguracoes').mockRejectedValueOnce(new Error('Sem internet.')).mockResolvedValue({ perfil: PERFIL, journal_id: 'j' });
    const { props, usuario } = montar();
    const [atraso, diario] = screen.getAllByRole('switch');
    expect(atraso).toHaveAttribute('aria-checked', 'true');
    expect(diario).toHaveAttribute('aria-disabled', 'false');
    expect(screen.getByText('Só nos dias em que houver atraso')).toBeInTheDocument();
    await usuario.click(diario);
    expect(props.avisar).toHaveBeenCalledWith('Sem internet.');
    await usuario.click(atraso);
    expect(atualizar).toHaveBeenLastCalledWith({ lembrete_atraso: false });
  });

  it('sem o aviso de atraso, o diário fica desligado e não muda', async () => {
    const atualizar = vi.spyOn(dados, 'atualizarConfiguracoes');
    const { usuario } = montar({ lembrete_atraso: false, lembrete_diario: true });
    const diario = screen.getAllByRole('switch')[1];
    expect(diario).toHaveAttribute('aria-checked', 'false');
    expect(diario).toHaveAttribute('aria-disabled', 'true');
    expect(screen.getByText(/Depende do aviso de atraso/)).toBeInTheDocument();
    await usuario.click(diario);
    expect(atualizar).not.toHaveBeenCalled();
  });

  it('dois toques seguidos não mandam duas mudanças', async () => {
    let liberar!: () => void;
    const atualizar = vi.spyOn(dados, 'atualizarConfiguracoes').mockReturnValue(new Promise((r) => (liberar = () => r({ perfil: PERFIL, journal_id: null }))));
    const { usuario } = montar();
    await usuario.click(screen.getByRole('radio', { name: 'Escuro' }));
    await usuario.click(screen.getByRole('radio', { name: 'Sistema' }));
    liberar();
    expect(atualizar).toHaveBeenCalledOnce();
  });

  it('grátis: o selo PRO no Exportar, a oferta sem promessa de mês grátis, e os atalhos da conta', async () => {
    const { props, usuario } = montar();
    expect(screen.getByText('PRO')).toBeInTheDocument();
    expect(screen.getByText('M')).toBeInTheDocument();
    expect(screen.getByText('marina@gmail.com · dados na nuvem')).toBeInTheDocument();
    expect(screen.queryByText(/mês grátis/i)).toBeNull();
    for (const nome of [/Exportar dados/, 'Alterar senha', 'Sair da conta', 'Excluir conta', 'Assinar pelo celular']) {
      await usuario.click(screen.getByRole('button', { name: nome }));
    }
    expect(props.exportar).toHaveBeenCalled();
    expect(props.alterarSenha).toHaveBeenCalled();
    expect(props.sair).toHaveBeenCalled();
    expect(props.excluir).toHaveBeenCalled();
    expect(props.assinar).toHaveBeenCalled();
    expect(screen.getByRole('link', { name: 'Termos de Uso' })).toHaveAttribute('href', '/termos');
  });

  it.each([
    [false, /^Assinatura ativa · renova em \d\d\/\d\d por R\$ 7,99/],
    [true, /^Assinatura cancelada · o Pro vale até \d\d\/\d\d/],
  ])('Pro (cancelada: %s)', (cancelada, texto) => {
    montar({ pro: true, pro_ate: '2026-11-28T03:00:00Z', assinatura_cancelada: cancelada });
    expect(screen.getByText('ATIVA')).toBeInTheDocument();
    expect(screen.queryByText('PRO')).toBeNull();
    expect(screen.getByText(texto)).toBeInTheDocument();
  });

  it('Pro sem data de fim não quebra', () => {
    montar({ pro: true, pro_ate: null });
    expect(screen.getByText(/^Assinatura ativa · renova em +por R\$ 7,99/)).toBeInTheDocument();
  });
});

describe('Assinar pelo celular', () => {
  it('explica o caminho pelo Play, com a conta daqui, e fecha', async () => {
    const fechar = vi.fn();
    render(<Assinar email="marina@gmail.com" fechar={fechar} />);
    expect(screen.getByText('Use a mesma conta daqui: marina@gmail.com')).toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'Baixar o app no Google Play' })).toHaveAttribute('href', PLAY);
    expect(screen.queryByText(/mês grátis/i)).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: 'Entendi' }));
    await userEvent.click(screen.getByRole('button', { name: 'Fechar' }));
    expect(fechar).toHaveBeenCalledTimes(2);
  });
});
