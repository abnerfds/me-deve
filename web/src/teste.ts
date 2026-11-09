import '@testing-library/jest-dom/vitest';
import { cleanup } from '@testing-library/react';
import { afterEach, vi } from 'vitest';

// O jsdom não tem Web Locks. Esta fila faz o que o navegador faz: um pedido de cada vez.
let fila: Promise<unknown> = Promise.resolve();
Object.defineProperty(navigator, 'locks', {
  value: {
    request: (_nome: string, tarefa: () => Promise<unknown>) => {
      const vez = fila.then(tarefa);
      fila = vez.catch(() => undefined);
      return vez;
    },
  },
});

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
  vi.useRealTimers();
});
