import { describe, expect, it } from 'vitest';
import { ddmmaa, iso, paraCentavos, primeiro, reais, dataDaApi, ddmm, diasAte, emDias, normalizar, partes, plural, prazo } from './formato';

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

  it('dinheiro digitado vira centavos inteiros (RN-020), e volta escrito como a API', () => {
    expect(paraCentavos('1.234,56')).toBe(123456);
    expect(paraCentavos('R$ 50')).toBe(5000);
    expect(paraCentavos('0,5')).toBe(50);
    expect(paraCentavos('abc')).toBe(0);
    expect(reais(123456)).toBe('R$ 1.234,56');
  });

  it('datas no formato da API e no do desenho', () => {
    expect(iso(QUARTA)).toBe('2026-11-04');
    expect(ddmmaa('2026-11-04')).toBe('04/11/2026');
  });

  it('o primeiro nome, menos de "Dona", "Tia", "Tio" e "Seu"', () => {
    expect(primeiro('Rafa Moura')).toBe('Rafa');
    expect(primeiro('Dona Lúcia')).toBe('Dona Lúcia');
  });
});
