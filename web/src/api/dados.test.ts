import { describe, expect, it, vi } from 'vitest';
import { confirmarProposta, exportarMes, falarComTeo, lerConversa, lerExtrato, atualizarConfiguracoes, exportarDados, previaDaExportacao, listarQuitados, apagarDivida, apagarPagamento, criarDivida, editarDivida, editarPagamento, renomearDevedor, desfazer, detalharDevedor, listarDevedores, quitar, registrarPagamento } from './dados';

const pagina = (ids: string[], cursor: string | null) =>
  new Response(JSON.stringify({ devedores: ids.map((id) => ({ id })), proximo_cursor: cursor, quantidade_quitados: 2 }), { status: 200 });

describe('dados', () => {
  it('junta todas as páginas da lista, seguindo o cursor (`5a`)', async () => {
    const espiao = vi
      .spyOn(globalThis, 'fetch')
      .mockResolvedValueOnce(pagina(['a', 'b'], 'c/2'))
      .mockResolvedValueOnce(pagina(['c'], null));

    const tudo = await listarDevedores();

    expect(tudo.devedores.map((d) => d.id)).toEqual(['a', 'b', 'c']);
    expect(tudo.quantidade_quitados).toBe(2);
    expect(espiao.mock.calls.map(([c]) => c)).toEqual(['/devedores', '/devedores?cursor=c%2F2']);
  });

  it('detalha uma pessoa pelo id (1h)', async () => {
    const espiao = vi.spyOn(globalThis, 'fetch').mockResolvedValueOnce(new Response('{"id":"a b"}', { status: 200 }));
    await expect(detalharDevedor('a b')).resolves.toEqual({ id: 'a b' });
    expect(espiao.mock.calls[0][0]).toBe('/devedores/a%20b');
  });

  it('anota a dívida em POST /dividas (1d)', async () => {
    const espiao = vi.spyOn(globalThis, 'fetch').mockResolvedValueOnce(new Response('{"id":"x"}', { status: 201 }));
    await criarDivida({ nome: 'Zé', valor_centavos: 1000, emprestado_em: '2026-11-09' });
    expect(espiao.mock.calls[0][0]).toBe('/dividas');
    expect(espiao.mock.calls[0][1]?.method).toBe('POST');
  });

  it('pagar, quitar e desfazer vão às rotas certas', async () => {
    const espiao = vi.spyOn(globalThis, 'fetch').mockImplementation(async () => new Response('{}', { status: 200 }));
    await registrarPagamento('p 1', { valor_centavos: 100, pago_em: '2026-11-09' });
    await quitar({ devedor: 'p 1' });
    await quitar({ divida: 'd 1' });
    await desfazer('j 1');
    await renomearDevedor('p 1', 'Zé');
    await apagarDivida('d 1');
    await editarDivida('d 1', { limpar_vencimento: true });
    await editarPagamento('g 1', { valor_centavos: 1, pago_em: '2026-11-09' });
    await apagarPagamento('g 1');
    await listarQuitados();
    await lerExtrato();
    await atualizarConfiguracoes({ tema: 'escuro' });
    await previaDaExportacao({ periodo: 'tudo', pessoas: [] });
    await exportarDados('pdf', { periodo: 'datas', de: '2026-01-01', ate: '2026-02-01', pessoas: ['a', 'b'] });
    await exportarDados('csv', { periodo: 'datas', pessoas: [] });
    await lerConversa();
    await falarComTeo('oi');
    await confirmarProposta('p 1');
    await exportarMes(2026, 11);
    expect(espiao.mock.calls.map(([c, o]) => `${o?.method} ${c}`)).toEqual([
      'POST /devedores/p%201/pagamentos',
      'POST /devedores/p%201/quitar',
      'POST /dividas/d%201/quitar',
      'POST /journal/j%201/desfazer',
      'PATCH /devedores/p%201',
      'DELETE /dividas/d%201',
      'PATCH /dividas/d%201',
      'PATCH /pagamentos/g%201',
      'DELETE /pagamentos/g%201',
      'GET /devedores/quitados',
      'GET /resumo/extrato',
      'PATCH /configuracoes',
      'GET /exportacoes/previa?periodo=tudo',
      'GET /exportacoes/dados.pdf?periodo=datas&de=2026-01-01&ate=2026-02-01&pessoas=a&pessoas=b',
      'GET /exportacoes/dados.csv?periodo=datas&de=&ate=',
      'GET /teo/mensagens',
      'POST /teo/mensagens',
      'POST /teo/propostas/p%201/confirmar',
      'GET /exportacoes/mensal.pdf?ano=2026&mes=11',
    ]);
  });
});
