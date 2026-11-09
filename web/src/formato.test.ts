import { describe, expect, it } from 'vitest';
import { dataDaApi, ddmm, diasAte, emDias, normalizar, partes, plural, prazo } from './formato';

const QUARTA = new Date(2026, 10, 4); // 04/11/2026

describe('formato', () => {
  it('separa os centavos do dinheiro já formatado pela API (RN-020)', () => {
    expect(partes('R$ 7.226,93')).toEqual({ reais: 'R$ 7.226', cent: ',93' });
  });

  it('conta dias a partir de hoje', () => {
    expect(ddmm(emDias(3, QUARTA), QUARTA)).toBe('07/11');
    expect(ddmm(emDias(-5, QUARTA), QUARTA)).toBe('30/10');
    expect(ddmm(new Date(2025, 9, 25), QUARTA)).toBe('25/10/25');
    expect(ddmm(dataDaApi('2026-11-07'), QUARTA)).toBe('07/11');
    expect(diasAte(dataDaApi('2026-11-07'), QUARTA)).toBe(3);
    expect(diasAte(emDias(2))).toBe(2);
    expect(emDias(0)).toBeInstanceOf(Date);
  });

  it.each([
    [15, null, 'há 15 dias', true],
    [1, null, 'ontem', true],
    [0, null, 'sem prazo', false],
    [0, 0, 'vence hoje', false],
    [0, 1, 'amanhã', false],
    [0, 2, 'sexta', false],
    [0, 6, 'terça', false],
    [0, 7, 'em 7 dias', false],
  ])('prazo com %i dias de atraso e %s para vencer é "%s"', (atraso, vencer, texto, ehAtraso) => {
    const p = prazo(atraso, vencer, QUARTA);
    expect(p.texto).toBe(texto);
    expect(p.atraso).toBe(ehAtraso);
  });

  it('as cores do prazo: atraso em vermelho, hoje em âmbar e mais forte', () => {
    expect(prazo(3, null, QUARTA).cor).toBe('var(--cor-erro)');
    expect(prazo(0, 0, QUARTA)).toMatchObject({ cor: 'var(--cor-vence-hoje)', peso: 700 });
    expect(prazo(0, null, QUARTA).ponto).toBe('var(--cor-ponto-inativo)');
    expect(prazo(0, 3).texto).toBeTruthy();
  });

  it('plural e busca sem acento', () => {
    expect(plural(1, 'dívida', 'dívidas')).toBe('1 dívida');
    expect(plural(2, 'dívida', 'dívidas')).toBe('2 dívidas');
    expect(normalizar('  Ângela MÜLLER ')).toBe('angela muller');
  });
});
