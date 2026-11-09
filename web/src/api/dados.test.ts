import { describe, expect, it, vi } from 'vitest';
import { detalharDevedor, listarDevedores } from './dados';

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
});
