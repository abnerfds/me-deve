import { describe, expect, it, vi } from 'vitest';
import { baixar } from './baixar';

describe('baixar', () => {
  it('transforma o base64 da API num arquivo e clica no link de download', () => {
    const criar = vi.fn(() => 'blob:x');
    const soltar = vi.fn();
    vi.stubGlobal('URL', { createObjectURL: criar, revokeObjectURL: soltar });
    const clique = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => undefined);

    baixar({ conteudo_base64: btoa('oi'), nome: 'me-deve.pdf', tipo: 'application/pdf', resumo: '' });

    const blob = (criar.mock.calls[0] as unknown as [Blob])[0];
    expect(blob.type).toBe('application/pdf');
    expect(blob.size).toBe(2);
    expect(clique).toHaveBeenCalled();
    expect(soltar).toHaveBeenCalledWith('blob:x');
  });
});
