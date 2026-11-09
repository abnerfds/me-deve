import { render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import { devedor, pagina } from '../teste/fabrica';
import { Inicio, type Filtro } from './Inicio';

const LISTA = [
  devedor({ nome: 'Carlos Henrique', dias_de_atraso: 15, quantidade_de_dividas: 2, quantidade_atrasadas: 1, saldo_formatado: 'R$ 430,00' }),
  devedor({ nome: 'Dona Lúcia', dias_de_atraso: 8, descricao: 'Conserto da geladeira' }),
  devedor({ nome: 'Rafa Moura', dias_para_vencer: 0 }),
  devedor({ nome: 'Juliana Costa', descricao: 'Presente da Bia' }),
  devedor({ nome: 'Pedro Alencar' }),
  devedor({ nome: 'Ana Paula', quantidade_de_dividas: 2 }),
];

type Opcoes = { compacta?: boolean; estreita?: boolean; filtro?: Filtro; busca?: string; buscaAberta?: boolean; lista?: typeof LISTA };

function montar(o: Opcoes = {}) {
  const props = { escolherFiltro: vi.fn(), setBusca: vi.fn(), abrir: vi.fn(), irQuitados: vi.fn(), abrirNova: vi.fn() };
  render(
    <Inicio
      dados={pagina(o.lista ?? LISTA)}
      filtro={o.filtro ?? 'todos'}
      busca={o.busca ?? ''}
      estreita={!!o.estreita}
      buscaAberta={!!o.buscaAberta}
      compacta={!!o.compacta}
      selecionado="Dona Lúcia"
      {...props}
    />,
  );
  return props;
}

const linha = (nome: string) => screen.getByRole('button', { name: new RegExp(nome) });

describe('Início (5a, 27a)', () => {
  it('uma linha por pessoa, com o que falta, o prazo e a linha de baixo do desenho', () => {
    montar();
    expect(screen.getByText('PESSOA')).toBeInTheDocument();
    expect(within(linha('Carlos Henrique')).getByText('2 dívidas · 1 atrasada')).toBeInTheDocument();
    expect(within(linha('Carlos Henrique')).getByText('há 15 dias')).toBeInTheDocument();
    expect(within(linha('Carlos Henrique')).getByText(',00')).toBeInTheDocument();
    expect(within(linha('Dona Lúcia')).getByText(/^vence \d\d\/\d\d · Conserto da geladeira$/)).toBeInTheDocument();
    expect(within(linha('Juliana Costa')).getByText('Presente da Bia')).toBeInTheDocument();
    expect(within(linha('Pedro Alencar')).getByText('sem data combinada')).toBeInTheDocument();
    expect(within(linha('Rafa Moura')).getByText('vence hoje')).toBeInTheDocument();
    expect(within(linha('Ana Paula')).getByText('2 dívidas')).toBeInTheDocument();
    expect(linha('Dona Lúcia')).toHaveAttribute('aria-current', 'true');
  });

  it('chips com as contagens do todo, e o escolhido marcado', async () => {
    const props = montar({ filtro: 'atrasados' });
    expect(screen.getByRole('button', { name: 'Todos · 6' })).toHaveAttribute('aria-pressed', 'false');
    expect(screen.getByRole('button', { name: 'Atrasados · 2' })).toHaveAttribute('aria-pressed', 'true');
    await userEvent.click(screen.getByRole('button', { name: 'Em dia · 4' }));
    expect(props.escolherFiltro).toHaveBeenCalledWith('emdia');
  });

  it('os chips filtram na hora', () => {
    montar({ filtro: 'atrasados' });
    expect(screen.queryByText('Rafa Moura')).toBeNull();
    expect(screen.getByText('Dona Lúcia')).toBeInTheDocument();
  });

  it('"Em dia" esconde os atrasados', () => {
    montar({ filtro: 'emdia' });
    expect(screen.queryByText('Dona Lúcia')).toBeNull();
    expect(screen.getByText('Rafa Moura')).toBeInTheDocument();
  });

  it('a busca acha sem acento e sem caixa, como a API (27a)', () => {
    montar({ busca: 'lucia' });
    expect(screen.getByText('Dona Lúcia')).toBeInTheDocument();
    expect(screen.queryByText('Rafa Moura')).toBeNull();
  });

  it.each([
    [{ busca: 'zé' }, 'Ninguém com esse nome', 'Confira a grafia ou limpe a busca.'],
    [{ filtro: 'atrasados' as Filtro, lista: [devedor()] }, 'Ninguém atrasado', 'Tudo em dia. Bom sinal.'],
    [{ filtro: 'emdia' as Filtro, lista: [devedor({ dias_de_atraso: 2 })] }, 'Ninguém em dia', 'Todo mundo que te deve está atrasado.'],
  ])('lista vazia pelo recorte: %o', (o, titulo, texto) => {
    montar(o);
    expect(screen.getByText(titulo)).toBeInTheDocument();
    expect(screen.getByText(texto)).toBeInTheDocument();
  });

  it('sem as contagens na resposta (versão antiga da API), os chips contam zero', () => {
    render(
      <Inicio
        dados={pagina([devedor()], { quantidade_atrasados: undefined, quantidade_em_dia: undefined })}
        filtro="todos"
        escolherFiltro={vi.fn()}
        busca=""
        setBusca={vi.fn()}
        estreita={false}
        buscaAberta={false}
        compacta={false}
        selecionado={null}
        abrir={vi.fn()}
        irQuitados={vi.fn()}
        abrirNova={vi.fn()}
      />,
    );
    expect(screen.getByRole('button', { name: 'Todos · 0' })).toBeInTheDocument();
  });

  it('conta nova: o convite para a primeira dívida (1f)', async () => {
    const props = montar({ lista: [] });
    expect(screen.getByRole('heading', { name: 'Ninguém te deve nada — ainda.' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Anotar primeira dívida' }));
    expect(props.abrirNova).toHaveBeenCalled();
  });

  it('abrir uma pessoa e ir para os quitados', async () => {
    const props = montar();
    await userEvent.click(linha('Rafa Moura'));
    await userEvent.click(screen.getByRole('button', { name: 'Quitados · 5 →' }));
    expect(props.abrir).toHaveBeenCalledWith('Rafa Moura');
    expect(props.irQuitados).toHaveBeenCalled();
  });

  it('compacta: o valor e o prazo na mesma linha, e a linha de baixo só para quem tem várias dívidas', async () => {
    const props = montar({ compacta: true });
    expect(screen.queryByText('PESSOA')).toBeNull();
    expect(within(linha('Carlos Henrique')).getByText('2 dívidas · 1 atrasada')).toBeInTheDocument();
    expect(within(linha('Dona Lúcia')).queryByText(/Conserto/)).toBeNull();
    await userEvent.click(linha('Juliana Costa'));
    expect(props.abrir).toHaveBeenCalledWith('Juliana Costa');
  });

  it('estreita: "Quem me deve" no topo da lista, e a busca aberta pela lupa', async () => {
    const props = montar({ estreita: true, compacta: true, buscaAberta: true });
    expect(screen.getByText('Quem me deve')).toBeInTheDocument();
    const busca = screen.getByRole('searchbox', { name: 'Buscar pessoa' });
    expect(busca).toHaveFocus();
    await userEvent.type(busca, 'a');
    expect(props.setBusca).toHaveBeenCalledWith('a');
    await userEvent.click(screen.getByRole('button', { name: 'Quitados · 5 →' }));
    expect(props.irQuitados).toHaveBeenCalled();
  });

  it('estreita sem a busca aberta não mostra a caixa', () => {
    montar({ estreita: true, compacta: true });
    expect(screen.queryByRole('searchbox')).toBeNull();
  });
});
