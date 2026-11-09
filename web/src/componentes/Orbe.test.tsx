import { render } from '@testing-library/react';
import { describe, expect, it } from 'vitest';
import { Orbe, type EstadoDoTeo } from './Orbe';

const animacoes = (estado: EstadoDoTeo) => {
  const { container } = render(<Orbe lado={48} estado={estado} />);
  return [...container.querySelectorAll('g')].map((g) => g.style.animation).join(' | ');
};

describe('Orbe do Téo', () => {
  it.each([
    ['repouso', '3.4s ease-in-out infinite teoBreath'],
    ['aviso', '1.4s ease-in-out 0.35s infinite teoRing'],
    ['ouvindo', '0.8s ease-in-out 0.2s infinite teoRing'],
    ['pensando', 'teoSquash'],
    ['falando', 'teoTalkEye'],
    ['anotado', 'teoJump'],
    ['naoEntendi', 'teoShake'],
  ] as [EstadoDoTeo, string][])('%s anima com %s', (estado, trecho) => {
    expect(animacoes(estado)).toContain(trecho);
  });
});
