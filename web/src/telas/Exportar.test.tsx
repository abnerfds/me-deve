import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import * as baixar from '../baixar';
import * as dados from '../api/dados';
import { emDias, iso } from '../formato';
import { Exportar } from './Exportar';

const PESSOAS = [{ id: 'a', nome: 'Ana', info: 'deve R$ 10,00' }, { id: 'z', nome: 'Zé', info: 'quitou' }];
const ARQUIVO = { conteudo_base64: '', nome: 'me-deve_tudo.csv', tipo: 'text/csv', resumo: '3 dívidas · 2 pagamentos' };

function montar(pro = true, inicial?: { formato: 'pdf'; pessoas: string[] }) {
  const props = { assinar: vi.fn(), fechar: vi.fn() };
  render(<Exportar pessoas={PESSOAS} pro={pro} inicial={inicial} {...props} />);
  return { props, usuario: userEvent.setup() };
}

describe('Exportar (25b)', () => {
  it('a prévia vem da API e muda com o formato; gera, baixa e mostra o arquivo pronto', async () => {
    const previa = vi.spyOn(dados, 'previaDaExportacao').mockResolvedValue({ dividas: 3, pagamentos: 1, pessoas: 2, titulo: '' });
    const exportar = vi.spyOn(dados, 'exportarDados').mockResolvedValue(ARQUIVO);
    const salvar = vi.spyOn(baixar, 'baixar').mockImplementation(() => undefined);
    const { props, usuario } = montar();
    expect(await screen.findByText('Vai sair 1 planilha com 3 dívidas e 1 pagamento, de 2 pessoas — nome, valor, data, o que foi pago, o que falta e sua observação.')).toBeInTheDocument();
    expect(previa).toHaveBeenCalledWith({ periodo: 'tudo', de: '', ate: '', pessoas: [] });
    await usuario.click(screen.getByRole('radio', { name: /Relatório PDF/ }));
    expect(await screen.findByText(/Vai sair 1 relatório em PDF com 3 dívidas/)).toBeInTheDocument();
    await usuario.click(screen.getByRole('radio', { name: /Planilha CSV/ }));
    await usuario.click(await screen.findByRole('button', { name: 'Gerar planilha' }));

    expect(exportar).toHaveBeenCalledWith('csv', expect.objectContaining({ periodo: 'tudo' }));
    expect(salvar).toHaveBeenCalledWith(ARQUIVO);
    expect(screen.getByRole('heading', { name: 'Planilha pronta' })).toBeInTheDocument();
    expect(screen.getByText('me-deve_tudo.csv')).toBeInTheDocument();
    await usuario.click(screen.getByRole('button', { name: 'Baixar de novo' }));
    expect(salvar).toHaveBeenCalledTimes(2);
    await usuario.click(screen.getByRole('button', { name: 'Pronto' }));
    expect(props.fechar).toHaveBeenCalled();
  });

  it('PDF pronto tem o título do relatório; a recusa da API ao gerar aparece', async () => {
    vi.spyOn(dados, 'previaDaExportacao').mockResolvedValue({ dividas: 1, pagamentos: 0, pessoas: 1, titulo: '' });
    vi.spyOn(dados, 'exportarDados').mockRejectedValueOnce(new Error('Isso faz parte do Me Deve Pro.')).mockResolvedValue({ ...ARQUIVO, nome: 'a.pdf' });
    vi.spyOn(baixar, 'baixar').mockImplementation(() => undefined);
    const { usuario } = montar(true, { formato: 'pdf', pessoas: ['z'] });
    expect(screen.getByRole('radio', { name: /Escolher pessoas · 1/ })).toHaveAttribute('aria-checked', 'true');
    await usuario.click(await screen.findByRole('button', { name: 'Gerar relatório' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('Isso faz parte');
    await usuario.click(screen.getByRole('button', { name: 'Gerar relatório' }));
    expect(await screen.findByRole('heading', { name: 'Relatório pronto' })).toBeInTheDocument();
  });

  it('período: este mês, o ano e datas (com as duas, e na ordem)', async () => {
    const previa = vi.spyOn(dados, 'previaDaExportacao').mockResolvedValue({ dividas: 0, pagamentos: 0, pessoas: 0, titulo: '' });
    const { usuario } = montar();
    await usuario.click(screen.getByRole('radio', { name: 'Este mês' }));
    expect(previa).toHaveBeenLastCalledWith(expect.objectContaining({ periodo: 'mes' }));
    await usuario.click(screen.getByRole('radio', { name: String(new Date().getFullYear()) }));
    expect(previa).toHaveBeenLastCalledWith(expect.objectContaining({ periodo: 'ano' }));
    expect(await screen.findByText('Nada pra exportar nesse recorte. Troque o período ou as pessoas.')).toBeInTheDocument();

    await usuario.click(screen.getByRole('radio', { name: 'Escolher datas' }));
    expect(screen.getAllByText('Escolha as duas datas.')).toHaveLength(2);
    await usuario.type(screen.getByLabelText('De'), iso(emDias(-1)));
    await usuario.type(screen.getByLabelText('Até'), iso(emDias(-5)));
    expect(screen.getAllByText('A data final não pode ser antes da inicial.')).toHaveLength(2);
    await usuario.clear(screen.getByLabelText('Até'));
    await usuario.type(screen.getByLabelText('Até'), iso(new Date()));
    expect(previa).toHaveBeenLastCalledWith({ periodo: 'datas', de: iso(emDias(-1)), ate: iso(new Date()), pessoas: [] });
    expect(screen.getByRole('button', { name: 'Gerar planilha' })).toHaveAttribute('aria-disabled', 'true');
    await usuario.click(screen.getByRole('button', { name: 'Gerar planilha' }));
  });

  it('escolher pessoas: marcar e desmarcar; ninguém marcado não é "todo mundo"', async () => {
    const previa = vi.spyOn(dados, 'previaDaExportacao').mockResolvedValue({ dividas: 1, pagamentos: 0, pessoas: 1, titulo: '' });
    const { usuario } = montar();
    await usuario.click(screen.getByRole('radio', { name: 'Escolher pessoas' }));
    expect(screen.getByText('Nada pra exportar nesse recorte. Troque o período ou as pessoas.')).toBeInTheDocument();
    await usuario.click(screen.getByRole('checkbox', { name: /Zé/ }));
    expect(previa).toHaveBeenLastCalledWith(expect.objectContaining({ pessoas: ['z'] }));
    expect(screen.getByText('quitou')).toBeInTheDocument();
    await usuario.click(screen.getByRole('checkbox', { name: /Zé/ }));
    expect(screen.getByRole('checkbox', { name: /Zé/ })).toHaveAttribute('aria-checked', 'false');
    await usuario.click(screen.getByRole('radio', { name: 'Todo mundo' }));
    expect(screen.queryByRole('checkbox')).toBeNull();
  });

  it('grátis: vê a prévia e o caminho do Pro, sem o botão de gerar; a prévia que falha diz por quê', async () => {
    vi.spyOn(dados, 'previaDaExportacao').mockRejectedValue(new Error('A nuvem não respondeu'));
    const { props, usuario } = montar(false);
    expect(await screen.findByText('A nuvem não respondeu')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /Gerar/ })).toBeNull();
    await usuario.click(screen.getByRole('button', { name: 'Como assinar o Pro' }));
    expect(props.assinar).toHaveBeenCalled();
  });

  it('a prévia que chega atrasada, de um recorte que já mudou, é descartada', async () => {
    let atrasada!: (p: { dividas: number; pagamentos: number; pessoas: number; titulo: string }) => void;
    vi.spyOn(dados, 'previaDaExportacao')
      .mockReturnValueOnce(new Promise((r) => (atrasada = r)))
      .mockResolvedValue({ dividas: 2, pagamentos: 0, pessoas: 1, titulo: '' });
    const { usuario } = montar();
    await usuario.click(screen.getByRole('radio', { name: /Relatório PDF/ }));
    expect(await screen.findByText(/relatório em PDF com 2 dívidas/)).toBeInTheDocument();
    atrasada({ dividas: 9, pagamentos: 9, pessoas: 9, titulo: '' });
    await new Promise((r) => setTimeout(r, 10));
    expect(screen.queryByText(/9 dívidas/)).toBeNull();
  });
});
