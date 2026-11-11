import type { components } from './contrato';

export type Perfil = components['schemas']['Perfil'];
type ContaNaWeb = components['schemas']['ContaNaWeb'];
type SessaoDaWeb = components['schemas']['SessaoDaWeb'];
type CorpoDeErro = components['schemas']['ErroDaApi'];

/** Resposta de erro da API, com a mensagem pronta para a tela. */
export class ErroDaApi extends Error {
  constructor(
    readonly status: number,
    readonly corpo: CorpoDeErro,
  ) {
    super(corpo.mensagem);
  }
}

/** Texto do desenho para quando a nuvem não responde (`Erro do servidor`). */
const SEM_NUVEM = 'Não conseguimos falar com a nuvem agora.';

/** Texto do desenho para quando a rede caiu (`Sem internet`). */
export const SEM_INTERNET = 'Sem internet. Tente de novo quando a conexão voltar.';

// RN-106 — o token de acesso vive só aqui, na memória da aba. O de renovação está num cookie
// `HttpOnly` que este código nunca vê: o navegador o manda sozinho para `/auth/web`.
let acesso: string | null = null;

async function pedir<T>(caminho: string, metodo: string, corpo?: unknown): Promise<T> {
  let resposta: Response;
  try {
    resposta = await fetch(caminho, {
      method: metodo,
      headers: {
        'Content-Type': 'application/json',
        ...(acesso ? { Authorization: `Bearer ${acesso}` } : {}),
      },
      body: corpo === undefined ? undefined : JSON.stringify(corpo),
    });
  } catch {
    throw new ErroDaApi(0, { mensagem: SEM_INTERNET, campo: null, regra: null });
  }
  if (resposta.ok) {
    const texto = await resposta.text(); // 202 e 204 chegam sem corpo
    return (texto ? JSON.parse(texto) : undefined) as T;
  }
  // Um 502 do nginx chega como HTML: sem o corpo da API, a tela mostra o texto do desenho.
  const erro = await resposta.json().catch(() => ({ mensagem: SEM_NUVEM, campo: null, regra: null }));
  throw new ErroDaApi(resposta.status, erro);
}

async function abrirSessao(caminho: string, corpo: object): Promise<Perfil> {
  const conta = await pedir<ContaNaWeb>(caminho, 'POST', corpo);
  acesso = conta.sessao.token_de_acesso;
  return conta.perfil;
}

export function entrar(email: string, senha: string): Promise<Perfil> {
  return abrirSessao('/auth/web/login', { email, senha });
}

/** `9b` na web — derruba a sessão do cookie e esquece o acesso desta aba (RN-106). */
export async function sair(): Promise<void> {
  await pedir<void>('/auth/web/sair', 'POST');
  acesso = null;
}

/**
 * `9c` — RN-092: apaga a conta inteira, com a senha no mesmo pedido. Depois fecha a sessão: o
 * cookie apontaria para uma sessão que a exclusão já apagou em cascata.
 */
export async function excluirConta(senha: string): Promise<void> {
  await pedir<void>('/auth/conta/excluir', 'POST', { senha });
  await sair();
}

/** RN-103 — a API responde 202 exista ou não a conta; a tela sempre vira "Link enviado". */
export function esquecerSenha(email: string): Promise<void> {
  return pedir<void>('/auth/esqueci-senha', 'POST', { email });
}

export function cadastrar(nome: string, email: string, senha: string): Promise<Perfil> {
  return abrirSessao('/auth/web/cadastro', { nome, email, senha });
}

// As abas abertas dividem um cookie só. Renovar gira o token (RN-100) e revoga a sessão de antes,
// e com ela o acesso das outras abas: por isso a renovação anda em fila entre as abas (Web Locks),
// e quem renova entrega o acesso novo às demais. A aba que esperou na fila aproveita esse acesso em
// vez de girar o token de novo — sem isso, duas abas abertas juntas deslogavam uma à outra.
const canal = new BroadcastChannel('medeve-sessao');
canal.onmessage = (mensagem: MessageEvent<string>) => (acesso = mensagem.data);

async function renovar(): Promise<void> {
  const visto = acesso;
  await navigator.locks.request('medeve-renovar', async () => {
    if (acesso !== visto) return;
    acesso = (await pedir<SessaoDaWeb>('/auth/web/renovar', 'POST')).token_de_acesso;
    canal.postMessage(acesso);
  });
}

let aoPerderSessao: () => void = () => undefined;

/** Quem chamar quando a sessão morreu de vez (revogada, senha trocada): volta para "Entrar". */
export function quandoPerderSessao(chamada: () => void): void {
  aoPerderSessao = chamada;
}

/**
 * Chamada autenticada. O acesso dura 15 minutos (RN-100): no 401, renova pelo cookie e tenta
 * uma vez de novo (RN-102). Se nem a renovação passa, a sessão acabou.
 */
export async function chamar<T>(caminho: string, metodo = 'GET', corpo?: unknown): Promise<T> {
  try {
    return await pedir<T>(caminho, metodo, corpo);
  } catch (erro) {
    if ((erro as ErroDaApi).status !== 401) throw erro;
  }
  try {
    await renovar();
  } catch (erro) {
    if ((erro as ErroDaApi).status === 401) aoPerderSessao();
    throw erro;
  }
  return pedir<T>(caminho, metodo, corpo);
}

/**
 * A aba recarregada volta logada pelo cookie. Sem sessão viva (401), devolve `null`; rede caída e
 * nuvem fora do ar sobem como erro, para a tela dizer qual — a pessoa continua logada.
 */
export async function retomar(): Promise<Perfil | null> {
  try {
    await renovar();
  } catch (erro) {
    if ((erro as ErroDaApi).status === 401) return null;
    throw erro;
  }
  return pedir<Perfil>('/configuracoes', 'GET');
}
