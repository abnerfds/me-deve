// As contas de tela do desenho (`design/Me Deve Web v2.dc.html`): prazo, dinheiro e datas.
// O dinheiro já vem formatado da API (RN-020); aqui só se separa os centavos, que o desenho
// escreve menores.

const SEMANA = ['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'];
const pd = (n: number) => String(n).padStart(2, '0');

/** "R$ 7.226,93" → { reais: "R$ 7.226", cent: ",93" }. */
export function partes(formatado: string): { reais: string; cent: string } {
  const virgula = formatado.lastIndexOf(',');
  return { reais: formatado.slice(0, virgula), cent: formatado.slice(virgula) };
}

/** Hoje somado de `dias`, no relógio do aparelho. */
export function emDias(dias: number, hoje = new Date()): Date {
  const d = new Date(hoje.getFullYear(), hoje.getMonth(), hoje.getDate());
  d.setDate(d.getDate() + dias);
  return d;
}

/** "27/10"; de outro ano, "27/10/25", como o desenho. */
export const ddmm = (d: Date, hoje = new Date()) =>
  `${pd(d.getDate())}/${pd(d.getMonth() + 1)}` + (d.getFullYear() !== hoje.getFullYear() ? `/${String(d.getFullYear()).slice(2)}` : '');

/** "2026-10-27" da API → data local, sem o fuso deslocar o dia. */
export function dataDaApi(iso: string): Date {
  const [a, m, d] = iso.split('-').map(Number);
  return new Date(a, m - 1, d);
}

/** Dias de hoje até `data`: negativo é passado. */
export function diasAte(data: Date, hoje = new Date()): number {
  const zero = new Date(hoje.getFullYear(), hoje.getMonth(), hoje.getDate());
  return Math.round((data.getTime() - zero.getTime()) / 864e5);
}

export type Prazo = { texto: string; cor: string; ponto: string; peso: number; atraso: boolean };

/**
 * O prazo da linha, como o desenho escreve: "há 15 dias", "ontem", "vence hoje", "amanhã", o dia
 * da semana até 6 dias, "em N dias" e "sem prazo".
 */
export function prazo(diasDeAtraso: number, diasParaVencer: number | null | undefined, hoje = new Date()): Prazo {
  const neutro = { cor: 'var(--cor-texto-secundario)', ponto: 'var(--cor-texto-secundario)', peso: 600, atraso: false };
  if (diasDeAtraso > 0) {
    const texto = diasDeAtraso === 1 ? 'ontem' : `há ${diasDeAtraso} dias`;
    return { texto, cor: 'var(--cor-erro)', ponto: 'var(--cor-erro)', peso: 600, atraso: true };
  }
  if (diasParaVencer == null) return { ...neutro, texto: 'sem prazo', ponto: 'var(--cor-ponto-inativo)' };
  if (diasParaVencer === 0) {
    return { texto: 'vence hoje', cor: 'var(--cor-vence-hoje)', ponto: 'var(--cor-ponto-de-vence-hoje)', peso: 700, atraso: false };
  }
  if (diasParaVencer === 1) return { ...neutro, texto: 'amanhã' };
  if (diasParaVencer <= 6) return { ...neutro, texto: SEMANA[emDias(diasParaVencer, hoje).getDay()] };
  return { ...neutro, texto: `em ${diasParaVencer} dias` };
}

export const plural = (n: number, um: string, varios: string) => `${n} ${n === 1 ? um : varios}`;

/** Sem acento e sem caixa — a busca acha "Tia Joelma" com "joelma" (como a API, `27a`). */
export const normalizar = (texto: string) =>
  texto.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().trim();
