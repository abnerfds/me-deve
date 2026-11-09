import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { act } from 'react';
import { describe, expect, it, vi } from 'vitest';
import { largura } from '../teste/fabrica';
import { Casca, type Aba, type Topo } from './Casca';

const TOPO: Topo = { aberto: 'R$ 7.226,93', recebido: 'R$ 4.735,29', atrasado: 'R$ 3.626,93', pessoasAtrasadas: 3 };

type Opcoes = { aba?: Aba; topo?: Topo | null; carregando?: boolean; semInternet?: boolean; mostraFab?: boolean; novaComTexto?: boolean; pro?: boolean };

function montar(w: number, o: Opcoes = {}) {
  largura(w);
  const props = { irAba: vi.fn(), verAtrasados: vi.fn(), abrirNova: vi.fn(), abrirTeo: vi.fn(), alternarBusca: vi.fn(), fecharDetalhe: vi.fn() };
  render(
    <Casca
      nome="Marina Alves"
      pro={!!o.pro}
      aba={o.aba ?? 'inicio'}
      topo={o.topo === undefined ? TOPO : o.topo}
      carregando={!!o.carregando}
      semInternet={!!o.semInternet}
      novaComTexto={o.novaComTexto ?? true}
      busca={<input aria-label="busca de teste" />}
      mostraFab={!!o.mostraFab}
      {...props}
    >
      <p>conteúdo</p>
    </Casca>,
  );
  return props;
}

describe('Casca do app logado', () => {
  it('larga: barra lateral com o topo, a navegação e quem está logado', async () => {
    const props = montar(1440, { pro: true });
    expect(screen.getByText('R$ 7.226')).toBeInTheDocument();
    expect(screen.getByText(',93')).toBeInTheDocument();
    expect(screen.getByText('Atrasado · 3 pessoas')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Início' })).toHaveAttribute('aria-current', 'page');
    expect(screen.getByText('Me Deve Pro')).toBeInTheDocument();
    expect(screen.getByLabelText('busca de teste')).toBeInTheDocument();

    await userEvent.click(screen.getByRole('button', { name: /Marina Alves/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Resumo' }));
    await userEvent.click(screen.getByRole('button', { name: /Atrasado · 3 pessoas/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Nova dívida' }));
    await userEvent.click(screen.getByRole('button', { name: 'Falar com o Téo — há atrasos' }));
    expect(props.irAba.mock.calls).toEqual([['ajustes'], ['resumo']]);
    expect(props.verAtrasados).toHaveBeenCalled();
    expect(props.abrirNova).toHaveBeenCalled();
    expect(props.abrirTeo).toHaveBeenCalled();
  });

  it('sem dados ainda: o esqueleto pulsa no lugar dos valores; com erro, para', () => {
    montar(1440, { topo: null, carregando: true });
    expect(document.querySelector('[data-pulsando="true"]')).toBeInTheDocument();
    expect(screen.queryByText('Recebi')).toBeNull();
  });

  it('média: pílulas em cima e os valores só no Início; o botão vira só o ícone', async () => {
    const props = montar(900, { novaComTexto: false, topo: { ...TOPO, pessoasAtrasadas: 1 } });
    expect(screen.getByText('Atrasado · 1 pessoa')).toBeInTheDocument();
    expect(screen.queryByText('Nova dívida')).toBeNull();
    expect(screen.getByRole('button', { name: 'Nova dívida' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Ajustes' }));
    expect(props.irAba).toHaveBeenCalledWith('ajustes');
  });

  it('média fora do Início: sem os valores; Quitados tem voltar e mantém Início aceso', async () => {
    const props = montar(900, { aba: 'quitados', topo: { ...TOPO, pessoasAtrasadas: 0 } });
    expect(screen.queryByText('Recebi')).toBeNull();
    expect(screen.getByRole('heading', { name: 'Quitados' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Início' })).toHaveAttribute('aria-current', 'page');
    expect(screen.getByRole('button', { name: 'Falar com o Téo' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Voltar' }));
    expect(props.irAba).toHaveBeenCalledWith('inicio');
  });

  it('estreita no Início: faixa com a lupa, barra de baixo com o Téo e o botão flutuante', async () => {
    const props = montar(390, { mostraFab: true, semInternet: true, topo: { ...TOPO, pessoasAtrasadas: 0 } });
    expect(screen.getByText('Atrasado')).toBeInTheDocument();
    expect(screen.getByRole('status')).toHaveTextContent('Você está sem internet.');
    expect(screen.queryByRole('heading')).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: 'Buscar pessoa' }));
    await userEvent.click(screen.getByRole('button', { name: 'Nova dívida' }));
    await userEvent.click(screen.getByRole('button', { name: 'Falar com o Téo' }));
    await userEvent.click(screen.getByRole('button', { name: 'Ajustes' }));
    await userEvent.click(screen.getByRole('button', { name: 'Resumo' }));
    expect(props.alternarBusca).toHaveBeenCalled();
    expect(props.abrirNova).toHaveBeenCalled();
    expect(props.abrirTeo).toHaveBeenCalled();
    expect(props.irAba.mock.calls).toEqual([['ajustes'], ['resumo']]);
  });

  it('estreita fora do Início: o título desce para o conteúdo, com voltar em Quitados', async () => {
    const props = montar(390, { aba: 'quitados' });
    expect(screen.queryByRole('button', { name: 'Buscar pessoa' })).toBeNull();
    expect(screen.getByRole('heading', { name: 'Quitados' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Voltar' }));
    expect(props.irAba).toHaveBeenCalledWith('inicio');
  });

  it('estreita em Ajustes: aba acesa, sem voltar', () => {
    montar(390, { aba: 'ajustes', topo: null });
    expect(screen.getByRole('heading', { name: 'Ajustes' })).toBeInTheDocument();
    expect(screen.getAllByRole('button', { name: 'Ajustes' })[0]).toHaveAttribute('aria-current', 'page');
    expect(screen.queryByRole('button', { name: 'Voltar' })).toBeNull();
  });

  it('acompanha a largura da janela', () => {
    montar(1440);
    expect(screen.getByText('Marina Alves')).toBeInTheDocument();
    act(() => largura(390));
    expect(screen.queryByText('Marina Alves')).toBeNull();
  });
});
