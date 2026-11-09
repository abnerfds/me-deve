import { act, cleanup, render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import * as baixar from '../baixar';
import * as dados from '../api/dados';
import { devedor } from '../teste/fabrica';
import { Teo } from './Teo';

type Bloco = dados.Bloco;
const conversa = (mensagens: dados.Conversa['mensagens'] = [], restantes: number | null = 3, pro = false): dados.Conversa => ({ mensagens, comandos_gratis_restantes: restantes, comandos_gratis_por_dia: 3, pro });
const resposta = (blocos: Bloco[], restantes: number | null = 2): dados.RespostaDoTeo => ({ blocos, comandos_gratis_restantes: restantes, comandos_gratis_por_dia: 3, mensagem_id: `m${Math.random()}`, pro: false });

function montar(o: { pro?: boolean; c?: dados.Conversa; estreita?: boolean; pessoas?: string[] } = {}) {
  vi.spyOn(dados, 'lerConversa').mockResolvedValue(o.c ?? conversa());
  const props = { fechar: vi.fn(), verDetalhe: vi.fn(), cobrar: vi.fn(), verResumo: vi.fn(), assinar: vi.fn(), mudou: vi.fn(), avisar: vi.fn() };
  render(<Teo pro={!!o.pro} nomeDoUsuario="Marina Alves" pessoas={o.pessoas ?? ['Rafa Moura', 'Dona Lúcia', 'Pedro']} estreita={!!o.estreita} {...props} />);
  return { props, usuario: userEvent.setup() };
}
const escrever = async (usuario: ReturnType<typeof userEvent.setup>, texto: string) => {
  await usuario.type(screen.getByLabelText('Escrever pro Téo'), texto);
  await usuario.click(screen.getByRole('button', { name: 'Enviar pro Téo' }));
};

describe('Téo (3b, 4b–4f)', () => {
  it('grátis: saudação com a cota, contador do servidor (RN-144) e sugestões com nomes de verdade', async () => {
    const { props, usuario } = montar({ c: conversa([], 2) });
    expect(screen.getByText(/Oi, Marina! .* Sem o Pro, são 3 comandos grátis por dia/)).toBeInTheDocument();
    expect(await screen.findByText('Restam 2 de 3 comandos grátis hoje')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Rafa me pagou 100' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Muda o prazo de Dona Lúcia pra segunda' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Apaga a dívida de Pedro' })).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'Assinar Pro' }));
    await usuario.click(screen.getByRole('button', { name: 'Fechar' }));
    await usuario.keyboard('{Escape}');
    expect(props.assinar).toHaveBeenCalled();
    expect(props.fechar).toHaveBeenCalledTimes(2);
  });

  it('Pro: sem cota e sem "Assinar Pro"; sem ninguém na lista, sugestões de exemplo', async () => {
    vi.spyOn(dados, 'falarComTeo').mockResolvedValue({ blocos: [{ tipo: 'texto', texto: 'Sem limite' }], comandos_gratis_por_dia: 3, mensagem_id: 'm', pro: true });
    const { usuario } = montar({ pro: true, c: conversa([], null, true), pessoas: [] });
    expect(await screen.findByText('Pronto pra anotar')).toBeInTheDocument();
    await escrever(usuario, 'oi');
    expect(await screen.findByText('Sem limite')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Assinar Pro' })).toBeNull();
    expect(screen.getByRole('button', { name: 'Rafa me pagou 100' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Apaga a dívida de Ana' })).toBeInTheDocument();
  });

  it('a conversa guardada volta: falas, blocos e texto puro do modelo', async () => {
    montar({ c: conversa([
      { id: '1', papel: 'usuario', texto: 'Oi' },
      { id: '2', papel: 'modelo', texto: 'Resposta antiga', blocos: [] },
      { id: '3', papel: 'modelo', texto: '', blocos: [{ tipo: 'texto', texto: 'Com bloco' }, { tipo: 'desconhecido' } as Bloco] },
    ]) });
    expect(await screen.findByText('Oi')).toBeInTheDocument();
    expect(screen.getByText('Resposta antiga')).toBeInTheDocument();
    expect(screen.getByText('Com bloco')).toBeInTheDocument();
  });

  it('pergunta e resposta: "Pensando…", a fala do usuário e o texto do Téo; a cota baixa', async () => {
    let liberar!: (r: dados.RespostaDoTeo) => void;
    vi.spyOn(dados, 'falarComTeo').mockReturnValue(new Promise((r) => (liberar = r)));
    const { usuario } = montar();
    await escrever(usuario, 'Quem está atrasado?');
    expect(screen.getByText('Quem está atrasado?', { selector: '.teo__balao--voce' })).toBeInTheDocument();
    expect(screen.getByText('Pensando…')).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'Rafa me pagou 100' }));
    expect(dados.falarComTeo).toHaveBeenCalledOnce();
    await act(async () => liberar(resposta([{ tipo: 'texto', texto: 'Ninguém atrasado.' }])));
    expect(screen.getByText('Ninguém atrasado.')).toBeInTheDocument();
    await vi.waitFor(() => expect(screen.getByText('Restam 2 de 3 comandos grátis hoje')).toBeInTheDocument(), { timeout: 2500 });
  });

  it('proposta (RN-171): confirma pelo toque, que grava e avisa a lista; Corrigir tira o card', async () => {
    const confirmar = vi.spyOn(dados, 'confirmarProposta').mockResolvedValue(resposta([{ tipo: 'feito', titulo: 'Dívida criada', journal_id: 'j1' }]));
    vi.spyOn(dados, 'falarComTeo').mockResolvedValue(resposta([
      { tipo: 'proposta', proposta_id: 'p1', detalhe: 'Léo', campos: [{ rotulo: 'Valor', valor: 'R$ 50,00', nota: 'pessoa nova' }], aviso: 'Confere o prazo.', rotulo_da_acao: 'Criar dívida' },
      { tipo: 'proposta', proposta_id: 'p2', titulo: 'Outra', campos: [] },
    ]));
    const desfazer = vi.spyOn(dados, 'desfazer').mockResolvedValueOnce().mockRejectedValueOnce(new Error('Passou o tempo'));
    const { props, usuario } = montar();
    await escrever(usuario, 'Anota: Léo me deve 50');
    expect(await screen.findByText('Entendi assim — confere?')).toBeInTheDocument();
    expect(screen.getByText('pessoa nova')).toBeInTheDocument();
    expect(screen.getByText('Confere o prazo.')).toBeInTheDocument();
    await usuario.click(screen.getAllByRole('button', { name: 'Corrigir' })[1]);
    expect(screen.getAllByRole('button', { name: 'Corrigir' })).toHaveLength(1);
    await usuario.click(screen.getByRole('button', { name: 'Criar dívida' }));
    expect(confirmar).toHaveBeenCalledWith('p1');
    expect(await screen.findByText('Dívida criada')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Criar dívida' })).toBeNull();
    expect(props.mudou).toHaveBeenCalled();
    await usuario.click(screen.getByRole('button', { name: 'Desfazer' }));
    expect(desfazer).toHaveBeenCalledWith('j1');
    expect(props.avisar).toHaveBeenCalledWith('Desfeito');
    await usuario.click(screen.getByRole('button', { name: 'Desfazer' }));
    expect(props.avisar).toHaveBeenCalledWith('Passou o tempo');
  });

  it('confirmação destrutiva: Cancelar e o botão vermelho; a falha devolve o card', async () => {
    vi.spyOn(dados, 'falarComTeo').mockResolvedValue(resposta([
      { tipo: 'confirmacao', proposta_id: 'c1', aviso: 'Isso apaga a dívida. Não dá pra desfazer.' },
      { tipo: 'confirmacao', proposta_id: 'c2', rotulo_da_acao: 'Apagar dívida' },
    ]));
    vi.spyOn(dados, 'confirmarProposta').mockRejectedValue(new Error('A nuvem não respondeu'));
    const { props, usuario } = montar();
    await escrever(usuario, 'Apaga a dívida da Ana');
    expect(await screen.findAllByText('Tem certeza?')).toHaveLength(2);
    await usuario.click(screen.getAllByRole('button', { name: 'Cancelar' })[1]);
    const apagar = screen.getByRole('button', { name: 'Apagar' });
    expect(apagar).toHaveAttribute('data-destrutiva', 'true');
    await usuario.click(apagar);
    expect(props.avisar).toHaveBeenCalledWith('A nuvem não respondeu');
    expect(screen.getByRole('button', { name: 'Apagar' })).toBeInTheDocument();
  });

  it('feito com pessoa leva ao detalhe; com mês, compartilha o PDF; sem ação, só o aviso', async () => {
    vi.spyOn(dados, 'falarComTeo').mockResolvedValue(resposta([
      { tipo: 'feito', titulo: 'Rafa quitado', detalhe: 'R$ 200 recebidos', devedor: devedor({ id: 'rafa' }), rotulo_da_acao: 'Ver na lista' },
      { tipo: 'feito', titulo: 'Novembro pronto', exportacao: { ano: 2026, mes: 11 } },
      { tipo: 'feito', titulo: 'Só isso' },
      { tipo: 'feito', titulo: 'Dívida de Zé', devedor: devedor({ id: 'ze' }) },
      { tipo: 'feito', titulo: 'Outubro', exportacao: { ano: 2026, mes: 10 }, rotulo_da_acao: 'Mandar' },
    ]));
    const pdf = vi.spyOn(dados, 'exportarMes').mockResolvedValueOnce({ conteudo_base64: '', nome: 'a.pdf', tipo: 'application/pdf', resumo: '' }).mockRejectedValueOnce(new Error('Isso faz parte do Me Deve Pro.'));
    const salvar = vi.spyOn(baixar, 'baixar').mockImplementation(() => undefined);
    const { props, usuario } = montar();
    await escrever(usuario, 'Rafa pagou tudo');
    expect(await screen.findByText('R$ 200 recebidos')).toBeInTheDocument();
    await usuario.click(screen.getAllByRole('button', { name: 'Ver na lista' })[0]);
    expect(props.verDetalhe).toHaveBeenCalledWith('rafa');
    await usuario.click(screen.getByRole('button', { name: 'Compartilhar' }));
    expect(pdf).toHaveBeenCalledWith(2026, 11);
    await vi.waitFor(() => expect(salvar).toHaveBeenCalled());
    await usuario.click(screen.getByRole('button', { name: 'Mandar' }));
    await vi.waitFor(() => expect(props.avisar).toHaveBeenCalledWith('Isso faz parte do Me Deve Pro.'));
    expect(screen.getByText('Só isso').closest('.teo__card')!.querySelector('button')).toBeNull();
  });

  it('devedor: cobrar e ver detalhe; resumo: os três meses e o resumo completo', async () => {
    vi.spyOn(dados, 'falarComTeo').mockResolvedValue(resposta([
      { tipo: 'devedor', devedor: devedor({ id: 'rafa', nome: 'Rafa Moura', inicial: 'R', dias_de_atraso: 3, percentual_pago: 40 }) },
      { tipo: 'devedor' },
      { tipo: 'resumo' },
      { tipo: 'resumo', resumo: { mes_corrente: 'nov', grafico: [{ ano: 2026, mes: 8, rotulo: 'ago', recebido_centavos: 0, recebido_formatado: 'R$ 0,00' }, { ano: 2026, mes: 10, rotulo: 'out', recebido_centavos: 1, recebido_formatado: 'R$ 70,00' }, { ano: 2026, mes: 11, rotulo: 'nov', recebido_centavos: 2, recebido_formatado: 'R$ 1.050,98' }, { ano: 2026, mes: 9, rotulo: 'set', recebido_centavos: 0, recebido_formatado: 'R$ 0,00' }] } as unknown as dados.Bloco['resumo'] },
    ]));
    const { props, usuario } = montar();
    await escrever(usuario, 'Como está o Rafa?');
    expect(await screen.findByText(/falta R\$ 2.076,93 · 40% pago/)).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'Cobrar no WhatsApp' }));
    await usuario.click(screen.getByRole('button', { name: 'Ver detalhe' }));
    expect(props.cobrar).toHaveBeenCalledWith('rafa');
    expect(props.verDetalhe).toHaveBeenCalledWith('rafa');
    expect(screen.queryByText('ago')).toBeNull();
    expect(screen.getByText('R$ 1.050,98').closest('[data-corrente]')).toHaveAttribute('data-corrente', 'true');
    await usuario.click(screen.getByRole('button', { name: 'Ver resumo completo' }));
    expect(props.verResumo).toHaveBeenCalled();
  });

  it('a recusa ao falar (cota acabou no celular) avisa; a cota zerada troca a caixa pelo convite do Pro', async () => {
    vi.spyOn(dados, 'falarComTeo').mockRejectedValueOnce(new Error('Seus 3 comandos grátis de hoje acabaram.')).mockResolvedValue(resposta([{ tipo: 'texto', texto: 'ok' }], 0));
    const { props, usuario } = montar({ c: conversa([], 1) });
    await escrever(usuario, 'oi');
    expect(props.avisar).toHaveBeenCalledWith('Seus 3 comandos grátis de hoje acabaram.');
    await escrever(usuario, 'oi');
    expect(await screen.findByText('Seus 3 comandos grátis de hoje acabaram')).toBeInTheDocument();
    expect(await screen.findByText('Comandos grátis de hoje: acabaram', {}, { timeout: 2500 })).toHaveAttribute('data-esgotado', 'true');
    expect(screen.queryByLabelText('Escrever pro Téo')).toBeNull();
    await usuario.click(screen.getByRole('button', { name: 'Como assinar o Pro' }));
    expect(props.assinar).toHaveBeenCalled();
  });

  it('a conversa que não carrega avisa; frase vazia não vai; na estreita o painel ocupa a tela', async () => {
    vi.spyOn(dados, 'lerConversa').mockRejectedValue(new Error('fora do ar'));
    const falar = vi.spyOn(dados, 'falarComTeo');
    const avisar = vi.fn();
    render(<Teo pro={false} nomeDoUsuario="Marina" pessoas={[]} estreita fechar={vi.fn()} verDetalhe={vi.fn()} cobrar={vi.fn()} verResumo={vi.fn()} assinar={vi.fn()} mudou={vi.fn()} avisar={avisar} />);
    await vi.waitFor(() => expect(avisar).toHaveBeenCalledWith('fora do ar'));
    expect(screen.getByRole('region', { name: 'Conversa com o Téo' })).toHaveAttribute('data-estreita', 'true');
    await userEvent.type(screen.getByLabelText('Escrever pro Téo'), '   ');
    await userEvent.click(screen.getByRole('button', { name: 'Enviar pro Téo' }));
    expect(falar).not.toHaveBeenCalled();
    await userEvent.click(document.querySelector('.teo__veu')!);
  });
});

class Ouvido {
  static ultimo: Ouvido;
  lang = ''; interimResults = false;
  onresult: ((e: unknown) => void) | null = null;
  onerror: ((e: { error: string }) => void) | null = null;
  onend: (() => void) | null = null;
  start = vi.fn();
  constructor() { Ouvido.ultimo = this; }
  ouvir(texto: string, isFinal: boolean) { act(() => this.onresult!({ results: [Object.assign([{ transcript: texto }], { isFinal })] })); }
}
const permissao = (query: () => Promise<{ state: string }>) => Object.defineProperty(navigator, 'permissions', { configurable: true, value: { query } });

describe('Téo — microfone', () => {
  afterEach(() => void delete (navigator as { permissions?: unknown }).permissions);

  it('sem Web Speech: aviso, placeholder e só o enviar', async () => {
    montar();
    expect(await screen.findByText('Este navegador não reconhece voz')).toBeInTheDocument();
    expect(screen.getByPlaceholderText('Escreva pro Téo')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Enviar pro Téo' })).toBeInTheDocument();
  });

  it('não perguntado: o toque pede, a fala aparece enquanto ouve e a frase final vai pro Téo', async () => {
    vi.stubGlobal('SpeechRecognition', Ouvido);
    const falar = vi.spyOn(dados, 'falarComTeo').mockResolvedValue(resposta([{ tipo: 'texto', texto: 'Anotado!' }]));
    const { usuario } = montar();
    expect(screen.getByPlaceholderText('Ou escreva pro Téo')).toBeInTheDocument();
    await usuario.click(await screen.findByRole('button', { name: 'Falar — o navegador vai pedir o microfone' }));
    expect(Ouvido.ultimo.lang).toBe('pt-BR');
    expect(screen.getByText('Permita o microfone no aviso do navegador')).toBeInTheDocument();
    expect(screen.getByText('Esperando o microfone…')).toBeInTheDocument();
    const primeiro = Ouvido.ultimo;
    await usuario.click(screen.getByRole('button', { name: 'Esperando permissão do microfone' }));
    expect(Ouvido.ultimo).toBe(primeiro);
    primeiro.ouvir('Rafa me', false);
    expect(screen.getByText('Rafa me…')).toBeInTheDocument();
    primeiro.ouvir('Rafa me pagou 100', true);
    expect(falar).toHaveBeenCalledWith('Rafa me pagou 100');
    expect(await screen.findByText('Anotado!')).toBeInTheDocument();
    act(() => primeiro.onend!());
  });

  it('permitido: "Falar"; erro comum só para de ouvir; "not-allowed" bloqueia e o toque explica', async () => {
    vi.stubGlobal('SpeechRecognition', Ouvido);
    permissao(() => Promise.resolve({ state: 'granted' }));
    const { props, usuario } = montar();
    await usuario.click(await screen.findByRole('button', { name: 'Falar' }));
    expect(screen.queryByRole('status')).toBeNull();
    act(() => Ouvido.ultimo.onerror!({ error: 'no-speech' }));
    await usuario.click(screen.getByRole('button', { name: 'Falar' }));
    act(() => Ouvido.ultimo.onerror!({ error: 'not-allowed' }));
    expect(screen.getByText('O microfone está bloqueado neste site')).toBeInTheDocument();
    expect(screen.getByPlaceholderText('Escreva pro Téo')).toBeInTheDocument();
    const antes = Ouvido.ultimo;
    await usuario.click(screen.getByRole('button', { name: 'Microfone bloqueado neste site' }));
    expect(Ouvido.ultimo).toBe(antes);
    expect(props.avisar).toHaveBeenCalledWith('Libere o microfone no cadeado ao lado do endereço e recarregue a página.');
  });

  it('Pro ouvindo: o status diz "Ouvindo…"', async () => {
    vi.stubGlobal('SpeechRecognition', Ouvido);
    permissao(() => Promise.resolve({ state: 'granted' }));
    const { usuario } = montar({ pro: true, c: conversa([], null, true) });
    await usuario.click(await screen.findByRole('button', { name: 'Falar' }));
    expect(screen.getByText('Ouvindo…')).toBeInTheDocument();
  });

  it('webkit: bloqueado de antes, perguntando, ou sem resposta da permissão', async () => {
    vi.stubGlobal('webkitSpeechRecognition', Ouvido);
    permissao(() => Promise.resolve({ state: 'denied' }));
    montar();
    expect(await screen.findByRole('button', { name: 'Microfone bloqueado neste site' })).toBeInTheDocument();
    cleanup();
    permissao(() => Promise.resolve({ state: 'prompt' }));
    montar();
    expect(await screen.findByRole('button', { name: 'Falar — o navegador vai pedir o microfone' })).toBeInTheDocument();
    cleanup();
    permissao(() => Promise.reject(new Error('microphone desconhecido')));
    montar();
    expect(await screen.findByRole('button', { name: 'Falar — o navegador vai pedir o microfone' })).toBeInTheDocument();
  });
});
