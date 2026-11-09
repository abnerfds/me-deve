import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { act } from 'react';
import { describe, expect, it, vi } from 'vitest';
import * as dados from '../api/dados';
import type { Perfil } from '../api/sessao';
import { devedor, largura, pagina } from '../teste/fabrica';
import { Logado } from './Logado';

const PERFIL = { nome: 'Marina Alves', pro: false } as Perfil;
const LISTA = pagina([devedor({ nome: 'Dona Lúcia', dias_de_atraso: 8 }), devedor({ nome: 'Rafa Moura' })]);

describe('App logado', () => {
  it('carrega a lista e mostra o Início com o topo', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} />);
    expect(screen.getByLabelText('Carregando')).toBeInTheDocument();
    expect(await screen.findByText('Dona Lúcia')).toBeInTheDocument();
    expect(screen.getByText('R$ 7.226')).toBeInTheDocument();
    expect(screen.getByText('Plano grátis')).toBeInTheDocument();
  });

  it('nuvem fora: "Tentar de novo", e da segunda falha em diante o suporte', async () => {
    largura(1440);
    const espiao = vi.spyOn(dados, 'listarDevedores').mockRejectedValue(new Error('fora'));
    render(<Logado perfil={PERFIL} />);
    expect(await screen.findByRole('heading', { name: 'Ops, algo deu errado' })).toBeInTheDocument();
    expect(screen.queryByRole('link', { name: 'Falar com o suporte' })).toBeNull();

    await userEvent.click(screen.getByRole('button', { name: 'Tentar de novo' }));
    expect(await screen.findByRole('link', { name: 'Falar com o suporte' })).toHaveAttribute('href', '/suporte');

    espiao.mockResolvedValue(LISTA);
    await userEvent.click(screen.getByRole('button', { name: 'Tentar de novo' }));
    expect(await screen.findByText('Rafa Moura')).toBeInTheDocument();
  });

  it('"Atrasado" no topo filtra os atrasados; sem atrasados, mostra todos', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} />);
    await userEvent.click(await screen.findByRole('button', { name: /Atrasado · 1 pessoa/ }));
    expect(screen.getByRole('button', { name: 'Atrasados · 1' })).toHaveAttribute('aria-pressed', 'true');
    expect(screen.queryByText('Rafa Moura')).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: 'Todos · 2' }));
    expect(screen.getByText('Rafa Moura')).toBeInTheDocument();
  });

  it('sem atrasados, "Atrasado" leva a todos', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(pagina([devedor()], { quantidade_atrasados: undefined, total_atrasado_formatado: undefined }));
    render(<Logado perfil={PERFIL} />);
    await userEvent.click(await screen.findByRole('button', { name: 'Atrasado R$ 0,00' }));
    expect(screen.getByText('R$ 0,00')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Todos · 1' })).toHaveAttribute('aria-pressed', 'true');
  });

  it('na larga, escolher uma pessoa marca a linha e a lista fica compacta abaixo de 1360', async () => {
    largura(1280);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} />);
    expect(await screen.findByText('PESSOA')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: /Rafa Moura/ }));
    expect(screen.queryByText('PESSOA')).toBeNull();
    expect(screen.getByRole('button', { name: /Rafa Moura/ })).toHaveAttribute('aria-current', 'true');
    // Trocar de aba na larga mantém a escolha só no Início.
    await userEvent.click(screen.getByRole('button', { name: 'Resumo' }));
    expect(screen.getByText('Tela “resumo” ainda não implementada.')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Início' }));
    expect(screen.getByRole('button', { name: /Rafa Moura/ })).toHaveAttribute('aria-current', 'false');
  });

  it('busca pelo cabeçalho na larga', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} />);
    await userEvent.type(await screen.findByRole('searchbox', { name: 'Buscar pessoa' }), 'rafa');
    expect(screen.queryByText('Dona Lúcia')).toBeNull();
  });

  it('estreita: a lupa abre e fecha a busca, que limpa ao fechar; Quitados abre a aba', async () => {
    largura(390);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} />);
    await screen.findByText('Dona Lúcia');
    expect(screen.getByRole('button', { name: 'Nova dívida' })).toBeInTheDocument();

    await userEvent.click(screen.getByRole('button', { name: 'Buscar pessoa' }));
    await userEvent.type(screen.getByRole('searchbox'), 'rafa');
    expect(screen.queryByText('Dona Lúcia')).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: 'Buscar pessoa' }));
    expect(screen.queryByRole('searchbox')).toBeNull();
    expect(screen.getByText('Dona Lúcia')).toBeInTheDocument();

    await userEvent.click(screen.getByRole('button', { name: /Rafa Moura/ }));
    expect(screen.queryByRole('button', { name: 'Nova dívida' })).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: 'Quitados · 5 →' }));
    expect(screen.getByText('Tela “quitados” ainda não implementada.')).toBeInTheDocument();
  });

  it('sem internet, o aviso aparece e some quando a conexão volta', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} />);
    await screen.findByText('Dona Lúcia');
    Object.defineProperty(navigator, 'onLine', { configurable: true, value: false });
    act(() => void window.dispatchEvent(new Event('offline')));
    expect(screen.getByRole('status')).toHaveTextContent('Você está sem internet.');
    Object.defineProperty(navigator, 'onLine', { configurable: true, value: true });
    act(() => void window.dispatchEvent(new Event('online')));
    expect(screen.queryByRole('status')).toBeNull();
  });

  it('conta nova: os botões de Nova dívida ainda não abrem nada (próxima tela)', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(pagina([]));
    render(<Logado perfil={PERFIL} />);
    await userEvent.click(await screen.findByRole('button', { name: 'Anotar primeira dívida' }));
    await userEvent.click(screen.getByRole('button', { name: 'Falar com o Téo' }));
    expect(screen.getByRole('heading', { name: 'Quem me deve' })).toBeInTheDocument();
  });
});
