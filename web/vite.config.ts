/// <reference types="vitest/config" />
import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// As rotas da API, pelo primeiro trecho do caminho. Em produção a web e a API dividem a origem
// (`medeve.atoslogos.com`), e o cookie de RN-106 é preso a ela; em desenvolvimento o Vite repassa
// esses caminhos para a API local, e a origem continua uma só.
const API = process.env.MEDEVE_API ?? 'http://localhost:8000';
const ROTAS_DA_API = [
  'assinatura', 'auth', 'configuracoes', 'devedores', 'dividas', 'exportacoes',
  'journal', 'pagamentos', 'resumo', 'saude', 'teo',
];

export default defineConfig({
  base: '/app/',
  plugins: [react()],
  server: {
    proxy: Object.fromEntries(ROTAS_DA_API.map((r) => [`/${r}`, { target: API }])),
  },
  test: {
    environment: 'jsdom',
    setupFiles: ['./src/teste.ts'],
    coverage: {
      provider: 'v8',
      include: ['src/**/*.{ts,tsx}'],
      // Fora da medição, e só isto: tipos gerados (não têm código que rode) e o arranque que
      // monta a árvore no `#raiz` da página.
      exclude: ['src/api/contrato.ts', 'src/main.tsx', 'src/teste.ts', 'src/**/*.test.{ts,tsx}'],
      thresholds: { lines: 100, branches: 100, functions: 100, statements: 100 },
    },
  },
});
