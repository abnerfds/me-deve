import type { Arquivo } from './api/dados';

/** Entrega ao navegador o arquivo que a API devolve em base64 — o download começa sozinho. */
export function baixar(arquivo: Arquivo): void {
  const bytes = Uint8Array.from(atob(arquivo.conteudo_base64), (c) => c.charCodeAt(0));
  const url = URL.createObjectURL(new Blob([bytes], { type: arquivo.tipo }));
  const link = document.createElement('a');
  link.href = url;
  link.download = arquivo.nome;
  link.click();
  URL.revokeObjectURL(url);
}
