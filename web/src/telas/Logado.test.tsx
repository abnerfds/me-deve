import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { act } from 'react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import * as dados from '../api/dados';
import * as sessao from '../api/sessao';
import type { Perfil } from '../api/sessao';
import { detalhe, devedor, divida, largura, pagina } from '../teste/fabrica';
import { Logado } from './Logado';

const PERFIL = { nome: 'Marina Alves', email: 'marina@gmail.com', pro: false, tema: 'claro', lembrete_atraso: true, lembrete_diario: false } as Perfil;
const LISTA = pagina([devedor({ nome: 'Dona Lúcia', dias_de_atraso: 8 }), devedor({ nome: 'Rafa Moura' })]);

describe('App logado', () => {
  beforeEach(() => void vi.spyOn(dados, 'detalharDevedor').mockResolvedValue(detalhe([divida()], { id: 'Rafa Moura', nome: 'Rafa Moura' })));

  it('carrega a lista e mostra o Início com o topo', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    expect(screen.getByLabelText('Carregando')).toBeInTheDocument();
    expect(await screen.findByText('Dona Lúcia')).toBeInTheDocument();
    expect(screen.getByText('R$ 7.226')).toBeInTheDocument();
    expect(screen.getByText('Plano grátis')).toBeInTheDocument();
  });

  it('nuvem fora: "Tentar de novo", e da segunda falha em diante o suporte', async () => {
    largura(1440);
    const espiao = vi.spyOn(dados, 'listarDevedores').mockRejectedValue(new Error('fora'));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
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
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Atrasado · 1 pessoa/ }));
    expect(screen.getByRole('button', { name: 'Atrasados · 1' })).toHaveAttribute('aria-pressed', 'true');
    expect(screen.queryByText('Rafa Moura')).toBeNull();
    await userEvent.click(screen.getByRole('button', { name: 'Todos · 2' }));
    expect(screen.getByText('Rafa Moura')).toBeInTheDocument();
  });

  it('sem atrasados, "Atrasado" leva a todos', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(pagina([devedor()], { quantidade_atrasados: undefined, total_atrasado_formatado: undefined }));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: 'Atrasado R$ 0,00' }));
    expect(screen.getByText('R$ 0,00')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Todos · 1' })).toHaveAttribute('aria-pressed', 'true');
  });

  it('na larga, escolher uma pessoa marca a linha e a lista fica compacta abaixo de 1360', async () => {
    largura(1280);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    expect(await screen.findByText('PESSOA')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: /Rafa Moura/ }));
    expect(screen.queryByText('PESSOA')).toBeNull();
    expect(screen.getByRole('button', { name: /Rafa Moura/ })).toHaveAttribute('aria-current', 'true');
    // Trocar de aba na larga mantém a escolha só no Início.
    vi.spyOn(dados, 'lerExtrato').mockResolvedValue({ devedores_atrasados: 0, total_aberto_centavos: 0, total_aberto_formatado: 'R$ 0,00', total_atrasado_centavos: 0, total_atrasado_formatado: 'R$ 0,00', meses: [] });
    await userEvent.click(screen.getByRole('button', { name: 'Resumo' }));
    await userEvent.click(await screen.findByRole('button', { name: 'Anotar primeira dívida' }));
    expect(screen.getByRole('heading', { name: 'Nova dívida' })).toBeInTheDocument();
    await userEvent.click(screen.getAllByRole('button', { name: 'Fechar' }).at(-1)!);
    await userEvent.click(screen.getByRole('button', { name: 'Início' }));
    expect(screen.getByRole('button', { name: /Rafa Moura/ })).toHaveAttribute('aria-current', 'false');
  });

  it('busca pelo cabeçalho na larga', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.type(await screen.findByRole('searchbox', { name: 'Buscar pessoa' }), 'rafa');
    expect(screen.queryByText('Dona Lúcia')).toBeNull();
  });

  it('estreita: a lupa abre e fecha a busca, que limpa ao fechar; Quitados abre a aba', async () => {
    largura(390);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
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
    vi.spyOn(dados, 'listarQuitados').mockResolvedValue({ devedores: [], quantidade_de_dividas: 0, total_pago_centavos: 0, total_pago_formatado: 'R$ 0,00' });
    await userEvent.click(screen.getByRole('button', { name: 'Quitados · 5 →' }));
    expect(await screen.findByText('Nada quitado ainda.')).toBeInTheDocument();
  });

  it('sem internet, o aviso aparece e some quando a conexão volta', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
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
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: 'Anotar primeira dívida' }));
    expect(screen.getByRole('heading', { name: 'Quem me deve' })).toBeInTheDocument();
  });

  it('Téo: grava e a lista relê; cobrar, detalhe, resumo e assinar saem do painel', async () => {
    largura(1440);
    const listar = vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'lerExtrato').mockReturnValue(new Promise(() => undefined));
    vi.spyOn(dados, 'lerConversa').mockResolvedValue({ mensagens: [], comandos_gratis_restantes: 3, comandos_gratis_por_dia: 3, pro: false });
    const rafa = devedor({ id: 'Rafa Moura', nome: 'Rafa Moura' });
    vi.spyOn(dados, 'falarComTeo').mockResolvedValue({ mensagem_id: 'm1', comandos_gratis_restantes: 2, comandos_gratis_por_dia: 3, pro: false, blocos: [
      { tipo: 'feito', titulo: 'Pagamento anotado' }, { tipo: 'devedor', devedor: rafa }, { tipo: 'resumo', resumo: { mes_corrente: 'nov', grafico: [] } as unknown as dados.Bloco['resumo'] },
    ] });
    const abrir = vi.spyOn(window, 'open').mockReturnValue(null);
    const usuario = userEvent.setup();
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await screen.findByText('Dona Lúcia');
    const abrirTeo = async () => {
      await usuario.click(screen.getByRole('button', { name: 'Falar com o Téo — há atrasos' }));
      await usuario.type(await screen.findByLabelText('Escrever pro Téo'), 'Rafa pagou 100');
      await usuario.click(screen.getByRole('button', { name: 'Enviar pro Téo' }));
      await screen.findByText('Pagamento anotado');
    };
    await abrirTeo();
    await vi.waitFor(() => expect(listar).toHaveBeenCalledTimes(2));
    await usuario.keyboard('{Escape}');
    expect(screen.queryByRole('region', { name: 'Conversa com o Téo' })).toBeNull();
    expect(screen.getByText('Dona Lúcia')).toBeInTheDocument();
    await abrirTeo();

    await usuario.click(screen.getByRole('button', { name: 'Cobrar no WhatsApp' }));
    await vi.waitFor(() => expect(abrir).toHaveBeenCalledWith(expect.stringContaining('https://wa.me/?text='), '_blank', 'noopener'));
    vi.mocked(dados.detalharDevedor).mockRejectedValueOnce(new Error('A nuvem não respondeu'));
    await usuario.click(screen.getByRole('button', { name: 'Cobrar no WhatsApp' }));
    expect(await screen.findByText('A nuvem não respondeu')).toBeInTheDocument();

    await usuario.click(screen.getByRole('button', { name: 'Assinar Pro' }));
    expect(await screen.findByRole('dialog')).toBeInTheDocument();
    await usuario.keyboard('{Escape}');
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(screen.getByRole('region', { name: 'Conversa com o Téo' })).toBeInTheDocument();

    await usuario.click(screen.getByRole('button', { name: 'Ver detalhe' }));
    expect(screen.queryByRole('region', { name: 'Conversa com o Téo' })).toBeNull();
    expect(await screen.findByRole('complementary', { name: 'Detalhe da pessoa' })).toBeInTheDocument();

    await abrirTeo();
    await usuario.click(screen.getByRole('button', { name: 'Ver resumo completo' }));
    expect(screen.queryByRole('region', { name: 'Conversa com o Téo' })).toBeNull();

    await abrirTeo();
    await usuario.click(screen.getByRole('button', { name: 'Fechar' }));
    expect(screen.queryByRole('region', { name: 'Conversa com o Téo' })).toBeNull();
  });

  it('escolher uma pessoa abre o painel; o X, o Esc e o véu fecham', async () => {
    largura(900);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'detalharDevedor').mockResolvedValue(detalhe([divida()], { id: 'Rafa Moura', nome: 'Rafa Moura' }));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);

    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    expect(await screen.findByRole('complementary', { name: 'Detalhe da pessoa' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Fechar' }));
    expect(screen.queryByRole('complementary')).toBeNull();

    await userEvent.click(screen.getByRole('button', { name: /Rafa Moura/ }));
    await screen.findByRole('complementary');
    await userEvent.keyboard('{Escape}');
    expect(screen.queryByRole('complementary')).toBeNull();

    await userEvent.click(screen.getByRole('button', { name: /Rafa Moura/ }));
    await screen.findByRole('complementary');
    await userEvent.click(document.querySelector('.detalhe-veu')!);
    expect(screen.queryByRole('complementary')).toBeNull();
    await userEvent.keyboard('a');
  });

  it('na larga, o painel fica ao lado; "Cobrar pelo WhatsApp" abre a mensagem pronta da API', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    const usuario = userEvent.setup({ advanceTimers: vi.advanceTimersByTime });
    largura(1440);
    const abrir = vi.spyOn(window, 'open').mockReturnValue(null);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'detalharDevedor').mockResolvedValue(detalhe([divida()], { id: 'Rafa Moura', nome: 'Rafa Moura' }));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await usuario.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await screen.findByRole('complementary');
    expect(document.querySelector('.detalhe-veu')).toBeNull();

    for (const nome of ['Mais ações', 'Registrar pagamento', 'Marcar como quitado']) {
      await usuario.click(screen.getByRole('button', { name: nome }));
    }
    await usuario.click(screen.getByRole('button', { name: 'Cobrar pelo WhatsApp' }));

    expect(abrir).toHaveBeenCalledWith(
      'https://wa.me/?text=Oi%2C%20L%C3%BAcia!%20Passando%20pra%20lembrar%20dos%20R%24%201.200%2C00.',
      '_blank',
      'noopener',
    );
    expect(screen.getByRole('status')).toHaveTextContent('Mensagem pronta no WhatsApp');
    act(() => vi.advanceTimersByTime(5000));
    expect(screen.queryByRole('status')).toBeNull();
  });

  it('pessoa que sumiu (apagada em outro aparelho) não abre painel; trocar de pessoa no meio não mistura', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    let liberar!: (d: ReturnType<typeof detalhe>) => void;
    vi.spyOn(dados, 'detalharDevedor')
      .mockReturnValueOnce(new Promise((r) => (liberar = r)))
      .mockRejectedValueOnce(new Error('404'));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(screen.getByRole('button', { name: /Dona Lúcia/ }));
    liberar(detalhe([divida()], { id: 'Rafa Moura' }));
    await vi.waitFor(() => expect(screen.getByRole('button', { name: /Dona Lúcia/ })).toHaveAttribute('aria-current', 'false'));
    expect(screen.queryByRole('complementary')).toBeNull();
  });

  it('Nova dívida: anota, avisa, relê a lista e abre o painel da pessoa na larga', async () => {
    largura(1440);
    const listar = vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'criarDivida').mockResolvedValue(detalhe([divida()], { id: 'Rafa Moura', nome: 'Rafa Moura' }));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: 'Nova dívida' }));
    await userEvent.type(screen.getByLabelText('Quem pegou emprestado?'), 'Rafa Moura');
    await userEvent.type(screen.getByLabelText('Quanto?'), '10');
    await userEvent.click(screen.getByRole('button', { name: 'Adicionar às dívidas de Rafa' }));

    expect(await screen.findByText('Dívida de Rafa Moura anotada')).toBeInTheDocument();
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(await screen.findByRole('complementary')).toBeInTheDocument();
    await vi.waitFor(() => expect(listar).toHaveBeenCalledTimes(2));
  });

  it('Nova dívida de pessoa nova, fora da larga, não abre painel; a releitura que falha mantém a lista', async () => {
    largura(900);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValueOnce(LISTA).mockRejectedValueOnce(new Error('fora'));
    vi.spyOn(dados, 'criarDivida').mockResolvedValue(detalhe([divida()], { id: 'ze', nome: 'Zé' }));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: 'Nova dívida' }));
    await userEvent.type(screen.getByLabelText('Quem pegou emprestado?'), 'Zé');
    await userEvent.type(screen.getByLabelText('Quanto?'), '10');
    await userEvent.click(screen.getByRole('button', { name: 'Anotar dívida' }));
    expect(await screen.findByText('Dívida de Zé anotada')).toBeInTheDocument();
    expect(screen.queryByRole('complementary')).toBeNull();
    expect(screen.getByText('Dona Lúcia')).toBeInTheDocument();
  });

  it('sem internet, Nova dívida não abre e avisa', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await screen.findByText('Dona Lúcia');
    Object.defineProperty(navigator, 'onLine', { configurable: true, value: false });
    act(() => void window.dispatchEvent(new Event('offline')));
    await userEvent.click(screen.getByRole('button', { name: 'Nova dívida' }));
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(screen.getByText('Sem internet. Tente de novo quando a conexão voltar.')).toBeInTheDocument();
    Object.defineProperty(navigator, 'onLine', { configurable: true, value: true });
  });

  it('Esc com o modal aberto fecha só o modal, não o painel', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await screen.findByRole('complementary');
    await userEvent.click(screen.getByRole('button', { name: 'Nova dívida' }));
    await userEvent.keyboard('{Escape}');
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(screen.getByRole('complementary')).toBeInTheDocument();
  });

  it('pagar: anota, avisa com Desfazer, e desfazer volta atrás (RN-120)', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const pago = detalhe([divida()], { id: 'Rafa Moura', nome: 'Rafa Moura', total_pago_centavos: 1000, total_pago_formatado: 'R$ 10,00' });
    vi.spyOn(dados, 'registrarPagamento').mockResolvedValue({ devedor: pago, desfazer: { journal_id: 'j1', expira_em: 'x' }, quitado_centavos: 0, quitado_formatado: '', quitou: false });
    vi.spyOn(dados, 'detalharDevedor').mockResolvedValueOnce(detalhe([divida()], { id: 'Rafa Moura', nome: 'Rafa Moura' })).mockResolvedValue(pago);
    const desfazer = vi.spyOn(dados, 'desfazer').mockResolvedValueOnce().mockRejectedValueOnce(new Error('Passou o tempo de desfazer'));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Registrar pagamento' }));
    await userEvent.type(screen.getByLabelText('Valor do pagamento'), '10');
    await userEvent.click(screen.getByRole('button', { name: 'Anotar pagamento' }));

    expect(await screen.findByText('Pagamento de R$ 10,00 anotado')).toBeInTheDocument();
    expect(screen.getByText('Recebi R$ 10,00 de R$ 1.200,00')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Desfazer' }));
    expect(desfazer).toHaveBeenCalledWith('j1');
    expect(await screen.findByText('Desfeito')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Desfazer' })).toBeNull();

    await userEvent.click(screen.getByRole('button', { name: 'Registrar pagamento' }));
    await userEvent.type(screen.getByLabelText('Valor do pagamento'), '10');
    await userEvent.click(screen.getByRole('button', { name: 'Anotar pagamento' }));
    await userEvent.click(await screen.findByRole('button', { name: 'Desfazer' }));
    expect(await screen.findByText('Passou o tempo de desfazer')).toBeInTheDocument();
  });

  it('pagar tudo: "quitou tudo" e o painel fecha', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const quitado = detalhe([divida({ quitada_em: '2026-11-09' })], { id: 'Rafa Moura', nome: 'Rafa Moura' });
    vi.spyOn(dados, 'registrarPagamento').mockResolvedValue({ devedor: quitado, desfazer: { journal_id: 'j', expira_em: 'x' }, quitado_centavos: 0, quitado_formatado: '', quitou: true });
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Registrar pagamento' }));
    await userEvent.click(screen.getByRole('button', { name: /^Tudo/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Anotar pagamento' }));
    expect(await screen.findByText('Rafa Moura quitou tudo')).toBeInTheDocument();
    expect(screen.queryByRole('complementary')).toBeNull();
  });

  it('quitar: uma dívida, ou tudo de quem tem várias', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const resposta = (dividas: ReturnType<typeof divida>[]) => ({ devedor: detalhe(dividas, { id: 'Rafa Moura', nome: 'Rafa Moura' }), desfazer: { journal_id: 'j', expira_em: 'x' }, quitado_centavos: 0, quitado_formatado: '', quitou: true });
    const quitar = vi.spyOn(dados, 'quitar').mockResolvedValueOnce(resposta([divida({ id: 'b' })])).mockResolvedValueOnce(resposta([]));
    vi.spyOn(dados, 'detalharDevedor')
      .mockResolvedValueOnce(detalhe([divida({ id: 'a' }), divida({ id: 'b' })], { id: 'Rafa Moura', nome: 'Rafa Moura' }))
      .mockResolvedValue(detalhe([divida({ id: 'b' })], { id: 'Rafa Moura', nome: 'Rafa Moura' }));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Marcar tudo como quitado' }));
    await userEvent.click(screen.getAllByRole('button', { name: 'Marcar tudo como quitado' }).at(-1)!);
    expect(quitar).toHaveBeenCalledWith({ devedor: 'Rafa Moura' });
    expect(await screen.findByText('Dívida foi pra Quitados')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Marcar como quitado' }));
    await userEvent.click(screen.getAllByRole('button', { name: 'Marcar como quitado' }).at(-1)!);
    expect(quitar).toHaveBeenLastCalledWith({ divida: 'b' });
    expect(await screen.findByText('Rafa Moura foi pra Quitados')).toBeInTheDocument();
  });

  it('sem internet, pagar e quitar avisam em vez de abrir; os modais fecham pelo X', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Registrar pagamento' }));
    await userEvent.click(screen.getAllByRole('button', { name: 'Fechar' }).at(-1)!);
    await userEvent.click(screen.getByRole('button', { name: 'Marcar como quitado' }));
    await userEvent.click(screen.getByRole('button', { name: 'Cancelar' }));
    expect(screen.queryByRole('dialog')).toBeNull();

    Object.defineProperty(navigator, 'onLine', { configurable: true, value: false });
    act(() => void window.dispatchEvent(new Event('offline')));
    await userEvent.click(screen.getByRole('button', { name: 'Registrar pagamento' }));
    await userEvent.click(screen.getByRole('button', { name: 'Marcar como quitado' }));
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(screen.getByText('Sem internet. Tente de novo quando a conexão voltar.')).toBeInTheDocument();
    Object.defineProperty(navigator, 'onLine', { configurable: true, value: true });
  });

  it('menu ⋯: renomear avisa com o nome novo; "Editar ou apagar uma dívida" abre a primeira', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const duas = detalhe([divida({ id: 'a' }), divida({ id: 'b' })], { id: 'Rafa Moura', nome: 'Rafa Moura' });
    vi.spyOn(dados, 'detalharDevedor').mockResolvedValue(duas);
    vi.spyOn(dados, 'renomearDevedor').mockResolvedValue({ ...duas, nome: 'Rafael Moura' });
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Editar ou apagar uma dívida/ }));
    expect(screen.getAllByRole('button', { expanded: true })).toHaveLength(1);

    await userEvent.click(screen.getByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Renomear pessoa/ }));
    await userEvent.clear(screen.getByLabelText('Novo nome'));
    await userEvent.type(screen.getByLabelText('Novo nome'), 'Rafael Moura');
    await userEvent.click(screen.getByRole('button', { name: 'Renomear' }));
    expect(await screen.findByText('Agora é Rafael Moura em 2 dívidas')).toBeInTheDocument();

    await userEvent.click(screen.getByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /encerra as 2 dívidas/ }));
    expect(screen.getByRole('heading', { name: 'Marcar tudo como quitado?' })).toBeInTheDocument();
  });

  it('menu ⋯ de uma dívida: apagar a última fecha o painel; quitar e editar', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'apagarDivida').mockResolvedValue();
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Marcar como quitada/ }));
    expect(screen.getByRole('heading', { name: 'Marcar como quitado?' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Cancelar' }));
    await userEvent.click(screen.getByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Editar dívida/ }));
    expect(screen.getByRole('heading', { name: 'Editar dívida' })).toBeInTheDocument();
    await userEvent.click(screen.getAllByRole('button', { name: 'Fechar' }).at(-1)!);

    await userEvent.click(screen.getByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Apagar dívida/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Apagar dívida' }));
    expect(await screen.findByText('Dívida apagada')).toBeInTheDocument();
    expect(screen.queryByRole('complementary')).toBeNull();
  });

  it('apagar uma entre várias mantém o painel; sem internet o menu avisa', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'detalharDevedor').mockResolvedValue(detalhe([divida({ id: 'a' }), divida({ id: 'b' })], { id: 'Rafa Moura', nome: 'Rafa Moura' }));
    vi.spyOn(dados, 'apagarDivida').mockResolvedValue();
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    const [primeira] = await screen.findAllByRole('button', { expanded: false });
    await userEvent.click(primeira);
    await userEvent.click(screen.getByRole('button', { name: 'Apagar' }));
    await userEvent.click(screen.getByRole('button', { name: 'Apagar dívida' }));
    expect(await screen.findByText('Dívida apagada')).toBeInTheDocument();
    expect(screen.getByRole('complementary')).toBeInTheDocument();

    Object.defineProperty(navigator, 'onLine', { configurable: true, value: false });
    act(() => void window.dispatchEvent(new Event('offline')));
    await userEvent.click(screen.getByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Renomear pessoa/ }));
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(screen.getByText('Sem internet. Tente de novo quando a conexão voltar.')).toBeInTheDocument();
    Object.defineProperty(navigator, 'onLine', { configurable: true, value: true });
  });

  it('menu, renomear e apagar fecham sem fazer nada', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const apagar = vi.spyOn(dados, 'apagarDivida');
    const renomear = vi.spyOn(dados, 'renomearDevedor');
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getAllByRole('button', { name: 'Fechar' }).at(-1)!);
    await userEvent.click(screen.getByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Renomear pessoa/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Cancelar' }));
    await userEvent.click(screen.getByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Apagar dívida/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Cancelar' }));
    expect(screen.queryByRole('dialog')).toBeNull();
    expect(apagar).not.toHaveBeenCalled();
    expect(renomear).not.toHaveBeenCalled();
  });

  it('Editar pelo menu: salva, avisa; dívida movida abre o painel de quem ficou com ela', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const editar = vi.spyOn(dados, 'editarDivida').mockResolvedValue({ devedor: detalhe([divida()], { id: 'Dona Lúcia' }), desfazer: { journal_id: 'j', expira_em: 'x' } });
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Editar dívida/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Trocar' }));
    await userEvent.clear(screen.getByLabelText('Pessoa'));
    await userEvent.type(screen.getByLabelText('Pessoa'), 'Dona Lúcia');
    await userEvent.click(screen.getByRole('button', { name: 'Salvar alterações' }));
    expect(editar).toHaveBeenCalledWith('d1', expect.objectContaining({ devedor_id: 'Dona Lúcia' }));
    expect(await screen.findByText('Alterações salvas')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Desfazer' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /Dona Lúcia/ })).toHaveAttribute('aria-current', 'true');
  });

  it('Editar que quita: "foi pra Quitados"; fica em quem ainda deve, ou fecha; Apagar e X pelo Editar', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const duas = detalhe([divida({ id: 'a' }), divida({ id: 'b' })], { id: 'Rafa Moura', nome: 'Rafa Moura' });
    vi.spyOn(dados, 'detalharDevedor').mockResolvedValue(duas);
    vi.spyOn(dados, 'editarDivida').mockResolvedValue({ devedor: detalhe([divida({ id: 'a', quitada_em: '2026-11-09' })]), desfazer: null });
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    const [primeira] = await screen.findAllByRole('button', { expanded: false });
    await userEvent.click(primeira);
    await userEvent.click(screen.getByRole('button', { name: 'Editar' }));
    await userEvent.click(screen.getByRole('button', { name: 'Apagar esta dívida' }));
    expect(screen.getByRole('heading', { name: 'Apagar esta dívida?' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Cancelar' }));
    await userEvent.click(screen.getByRole('button', { name: 'Editar' }));
    await userEvent.click(screen.getAllByRole('button', { name: 'Fechar' }).at(-1)!);
    await userEvent.click(screen.getByRole('button', { name: 'Editar' }));
    await userEvent.click(screen.getByRole('button', { name: 'Salvar alterações' }));
    expect(await screen.findByText('Salvo — a dívida foi pra Quitados')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Desfazer' })).toBeNull();
    expect(screen.getByRole('complementary')).toBeInTheDocument();
  });

  it('Editar que quita a única dívida fecha o painel', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'editarDivida').mockResolvedValue({ devedor: detalhe([divida({ quitada_em: '2026-11-09' })]), desfazer: null });
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Mais ações' }));
    await userEvent.click(screen.getByRole('button', { name: /Editar dívida/ }));
    await userEvent.click(screen.getByRole('button', { name: 'Salvar alterações' }));
    expect(await screen.findByText('Salvo — a dívida foi pra Quitados')).toBeInTheDocument();
    expect(screen.queryByRole('complementary')).toBeNull();
  });

  it('Quitados: carrega, abre o histórico, leva ao que está em aberto; erro tem "Tentar de novo"', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const quitados = { devedores: [devedor({ id: 'Rafa Moura', nome: 'Rafa Moura', data_de_referencia: '2026-10-30' })], quantidade_de_dividas: 1, total_pago_centavos: 0, total_pago_formatado: 'R$ 80,00' };
    vi.spyOn(dados, 'listarQuitados').mockRejectedValueOnce(new Error('fora')).mockResolvedValue(quitados);
    vi.spyOn(dados, 'detalharDevedor')
      .mockRejectedValueOnce(new Error('Não encontrado'))
      .mockResolvedValue(detalhe([divida({ quitada_em: '2026-10-30' }), divida({ id: 'aberta' })], { id: 'Rafa Moura', nome: 'Rafa Moura' }));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: 'Quitados · 5 →' }));
    await userEvent.click(await screen.findByRole('button', { name: 'Tentar de novo' }));
    await userEvent.click(await screen.findByRole('button', { name: /Rafa Moura/ }));
    expect(await screen.findByText('Não encontrado')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: /Rafa Moura/ }));
    await userEvent.click(await screen.findByRole('button', { name: /ainda te deve/ }));
    expect(screen.getByRole('heading', { name: 'Quem me deve' })).toBeInTheDocument();
    expect(await screen.findByRole('complementary')).toBeInTheDocument();
  });

  it('Histórico: compartilhar abre o Exportar já com a pessoa e o PDF; nova dívida já com o nome', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'listarQuitados').mockResolvedValue({ devedores: [devedor({ id: 'Zé', nome: 'Zé Quitado', data_de_referencia: '2026-10-30' })], quantidade_de_dividas: 1, total_pago_centavos: 0, total_pago_formatado: 'R$ 80,00' });
    vi.spyOn(dados, 'detalharDevedor').mockResolvedValue(detalhe([divida({ quitada_em: '2026-10-30' })], { id: 'Zé', nome: 'Zé Quitado' }));
    vi.spyOn(dados, 'previaDaExportacao').mockResolvedValue({ dividas: 1, pagamentos: 2, pessoas: 1, titulo: '' });
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await userEvent.click(await screen.findByRole('button', { name: 'Quitados · 5 →' }));
    await userEvent.click(await screen.findByRole('button', { name: /Zé Quitado/ }));
    await userEvent.click(await screen.findByRole('button', { name: /Compartilhar histórico/ }));
    expect(await screen.findByRole('heading', { name: 'Exportar dados' })).toBeInTheDocument();
    expect(screen.getByRole('radio', { name: /Relatório PDF/ })).toHaveAttribute('aria-checked', 'true');
    expect(screen.getByRole('checkbox', { name: /Zé Quitado/ })).toHaveAttribute('aria-checked', 'true');
    expect(screen.getByText('Exportar é do Me Deve Pro')).toBeInTheDocument();
    await userEvent.click(screen.getAllByRole('button', { name: 'Fechar' }).at(-1)!);

    await userEvent.click(screen.getByRole('button', { name: /Zé Quitado/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Emprestou de novo? Anotar nova dívida' }));
    expect(screen.getByLabelText('Quem pegou emprestado?')).toHaveValue('Zé Quitado');
    await userEvent.click(screen.getAllByRole('button', { name: 'Fechar' }).at(-1)!);
    await userEvent.click(screen.getByRole('button', { name: /Zé Quitado/ }));
    await userEvent.click(await screen.findByRole('button', { name: 'Fechar' }));
    expect(screen.queryByRole('dialog')).toBeNull();
  });


  it('Ajustes: alterar senha manda o link; sair e excluir voltam para Entrar; assinar e exportar abrem', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'listarQuitados').mockRejectedValue(new Error('fora'));
    vi.spyOn(dados, 'previaDaExportacao').mockResolvedValue({ dividas: 1, pagamentos: 0, pessoas: 1, titulo: '' });
    const esquecer = vi.spyOn(sessao, 'esquecerSenha').mockResolvedValueOnce().mockRejectedValueOnce(new Error('Muitas tentativas.'));
    vi.spyOn(sessao, 'sair').mockRejectedValueOnce(new Error(sessao.SEM_INTERNET)).mockResolvedValueOnce();
    vi.spyOn(sessao, 'excluirConta').mockResolvedValue();
    const aoSair = vi.fn();
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={aoSair} />);
    await screen.findByText('Dona Lúcia');
    await userEvent.click(screen.getByRole('button', { name: 'Ajustes' }));

    await userEvent.click(screen.getByRole('button', { name: 'Alterar senha' }));
    expect(esquecer).toHaveBeenCalledWith('marina@gmail.com');
    expect(await screen.findByText('Mandamos um link pra marina@gmail.com')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Alterar senha' }));
    expect(await screen.findByText('Muitas tentativas.')).toBeInTheDocument();

    await userEvent.click(screen.getByRole('button', { name: /Exportar dados/ }));
    expect(await screen.findByRole('heading', { name: 'Exportar dados' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Como assinar o Pro' }));
    expect(screen.getByRole('heading', { name: 'Me Deve Pro' })).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Entendi' }));

    await userEvent.click(screen.getByRole('button', { name: 'Assinar pelo celular' }));
    await userEvent.click(screen.getByRole('button', { name: 'Entendi' }));
    await userEvent.click(screen.getByRole('button', { name: 'Excluir conta' }));
    await userEvent.click(screen.getByRole('button', { name: 'Cancelar' }));
    await userEvent.click(screen.getByRole('button', { name: 'Sair da conta' }));
    expect(await screen.findByText(sessao.SEM_INTERNET)).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Sair da conta' }));
    await vi.waitFor(() => expect(aoSair).toHaveBeenCalledWith());

    await userEvent.click(screen.getByRole('button', { name: 'Excluir conta' }));
    await userEvent.type(screen.getByLabelText('Digite sua senha pra confirmar'), 'senha-boa');
    await userEvent.click(screen.getByRole('button', { name: 'Excluir minha conta' }));
    await vi.waitFor(() => expect(aoSair).toHaveBeenCalledWith('Conta excluída. Seus dados foram apagados.'));
  });

  it('Exportar pelo Ajustes lista quem deve e quem quitou, em ordem; fecha', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    vi.spyOn(dados, 'listarQuitados').mockResolvedValue({ devedores: [devedor({ id: 'Rafa Moura', nome: 'Rafa Moura' }), devedor({ id: 'ze', nome: 'Abel Quitado' })], quantidade_de_dividas: 2, total_pago_centavos: 0, total_pago_formatado: '' });
    vi.spyOn(dados, 'previaDaExportacao').mockResolvedValue({ dividas: 1, pagamentos: 0, pessoas: 1, titulo: '' });
    render(<Logado perfil={{ ...PERFIL, pro: true }} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await screen.findByText('Dona Lúcia');
    await userEvent.click(screen.getByRole('button', { name: 'Ajustes' }));
    await userEvent.click(screen.getByRole('button', { name: /Exportar dados/ }));
    await userEvent.click(await screen.findByRole('radio', { name: 'Escolher pessoas' }));
    expect(screen.getAllByRole('checkbox').map((c) => c.textContent)).toEqual([
      'check_box_outline_blankAbel Quitadoquitou',
      'check_box_outline_blankDona Lúciadeve R$ 2.076,93',
      'check_box_outline_blankRafa Mouradeve R$ 2.076,93',
    ]);
    await userEvent.click(screen.getAllByRole('button', { name: 'Fechar' }).at(-1)!);
    expect(screen.queryByRole('dialog')).toBeNull();
  });

  it('Ajustes sem internet: exportar, alterar senha e excluir avisam', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await screen.findByText('Dona Lúcia');
    await userEvent.click(screen.getByRole('button', { name: 'Ajustes' }));
    Object.defineProperty(navigator, 'onLine', { configurable: true, value: false });
    act(() => void window.dispatchEvent(new Event('offline')));
    for (const nome of [/Exportar dados/, 'Alterar senha', 'Excluir conta']) await userEvent.click(screen.getByRole('button', { name: nome }));
    expect(screen.queryByRole('dialog')).toBeNull();
    Object.defineProperty(navigator, 'onLine', { configurable: true, value: true });
  });

  it('Resumo: carrega; erro tem "Tentar de novo"; movimento de quem deve abre no Início, de quem quitou abre o histórico', async () => {
    largura(1440);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const meses = [{ ano: 2026, mes: 11, nome: '', rotulo: '', recebido_centavos: 1, recebido_formatado: 'R$ 0,01', emprestado_centavos: 0, emprestado_formatado: 'R$ 0,00', pagamentos: 0, dividas_novas: 0, movimentos: [
      { data: '2026-11-09', devedor_id: 'Rafa Moura', nome: 'Rafa Moura', pagamento: true, quitou: false, valor_centavos: 1, valor_formatado: 'R$ 0,01', vence_em: null },
      { data: '2026-11-08', devedor_id: 'ze', nome: 'Zé Quitado', pagamento: true, quitou: true, valor_centavos: 1, valor_formatado: 'R$ 0,01', vence_em: null },
    ] }];
    vi.spyOn(dados, 'lerExtrato').mockRejectedValueOnce(new Error('fora')).mockResolvedValue({ devedores_atrasados: 1, total_aberto_centavos: 0, total_aberto_formatado: 'R$ 1,00', total_atrasado_centavos: 0, total_atrasado_formatado: 'R$ 1,00', meses });
    vi.spyOn(dados, 'detalharDevedor').mockImplementation(async (id) => (id === 'ze' ? detalhe([divida({ quitada_em: '2026-11-08' })], { id: 'ze', nome: 'Zé Quitado' }) : detalhe([divida()], { id: 'Rafa Moura', nome: 'Rafa Moura' })));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await screen.findByText('Dona Lúcia');
    await userEvent.click(screen.getByRole('button', { name: 'Resumo' }));
    await userEvent.click(await screen.findByRole('button', { name: 'Tentar de novo' }));
    await userEvent.click(await screen.findByRole('button', { name: /Zé Quitado/ }));
    expect(await screen.findByText('DÍVIDAS QUITADAS')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'Fechar' }));
    await userEvent.click(screen.getByRole('button', { name: /^09\/11Rafa Moura/ }));
    expect(screen.getByRole('heading', { name: 'Quem me deve' })).toBeInTheDocument();
    expect(await screen.findByRole('complementary')).toBeInTheDocument();
  });

  it('Resumo na estreita mostra o total e o atraso leva aos atrasados; movimento que sumiu avisa', async () => {
    largura(390);
    vi.spyOn(dados, 'listarDevedores').mockResolvedValue(LISTA);
    const meses = [{ ano: 2026, mes: 11, nome: '', rotulo: '', recebido_centavos: 0, recebido_formatado: 'R$ 0,00', emprestado_centavos: 0, emprestado_formatado: 'R$ 0,00', pagamentos: 0, dividas_novas: 0, movimentos: [
      { data: '2026-11-09', devedor_id: 'sumiu', nome: 'Sumido', pagamento: true, quitou: true, valor_centavos: 1, valor_formatado: 'R$ 0,01', vence_em: null },
    ] }];
    vi.spyOn(dados, 'lerExtrato').mockResolvedValue({ devedores_atrasados: 1, total_aberto_centavos: 0, total_aberto_formatado: 'R$ 1,00', total_atrasado_centavos: 0, total_atrasado_formatado: 'R$ 1,00', meses });
    vi.spyOn(dados, 'detalharDevedor').mockRejectedValue(new Error('Não encontrado'));
    render(<Logado perfil={PERFIL} aoMudarPerfil={vi.fn()} aoSair={vi.fn()} />);
    await screen.findByText('Dona Lúcia');
    await userEvent.click(screen.getByRole('button', { name: 'Resumo' }));
    await userEvent.click(await screen.findByRole('button', { name: /Sumido/ }));
    expect(await screen.findByText('Não encontrado')).toBeInTheDocument();
    await userEvent.click(screen.getByRole('button', { name: 'R$ 1,00 atrasados com 1 pessoa' }));
    expect(screen.getByRole('button', { name: /^Atrasados/ })).toHaveAttribute('aria-pressed', 'true');
  });
});
