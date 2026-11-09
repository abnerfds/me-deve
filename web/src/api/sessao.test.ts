import { describe, expect, it, vi } from 'vitest';
import { cadastrar, chamar, entrar, ErroDaApi, esquecerSenha, excluirConta, quandoPerderSessao, retomar, SEM_INTERNET } from './sessao';

const PERFIL = { id: '1', nome: 'Marina', email: 'marina@gmail.com', tema: 'sistema' };

function responder(...respostas: Response[]) {
  const espiao = vi.spyOn(globalThis, 'fetch');
  respostas.forEach((r) => espiao.mockResolvedValueOnce(r));
  return espiao;
}

const json = (corpo: unknown, status = 200) =>
  new Response(JSON.stringify(corpo), { status, headers: { 'Content-Type': 'application/json' } });

describe('sessão da web (RN-106)', () => {
  it('sem ninguém cuidando da sessão, perder a sessão só sobe o erro', async () => {
    responder(json({ mensagem: 'x', campo: null, regra: null }, 401), json({ mensagem: 'x', campo: null, regra: 'RN-101' }, 401));
    await expect(chamar('/devedores')).rejects.toMatchObject({ status: 401 });
  });

  it('entra pela rota da web e devolve o perfil', async () => {
    const espiao = responder(json({ sessao: { token_de_acesso: 'a1', expira_em: 'x' }, perfil: PERFIL }));

    await expect(entrar('marina@gmail.com', 'senha-boa')).resolves.toEqual(PERFIL);

    const [caminho, pedido] = espiao.mock.calls[0];
    expect(caminho).toBe('/auth/web/login');
    expect(pedido?.method).toBe('POST');
    expect(JSON.parse(pedido?.body as string)).toEqual({ email: 'marina@gmail.com', senha: 'senha-boa' });
  });

  it('cria a conta pela rota da web e já entra', async () => {
    const espiao = responder(json({ sessao: { token_de_acesso: 'c1', expira_em: 'x' }, perfil: PERFIL }, 201));

    await expect(cadastrar('Marina', 'marina@gmail.com', 'senha-boa')).resolves.toEqual(PERFIL);

    const [caminho, pedido] = espiao.mock.calls[0];
    expect(caminho).toBe('/auth/web/cadastro');
    expect(JSON.parse(pedido?.body as string)).toEqual({ nome: 'Marina', email: 'marina@gmail.com', senha: 'senha-boa' });
  });

  it('excluir a conta manda a senha e depois fecha a sessão do cookie (RN-092, RN-106)', async () => {
    const espiao = responder(new Response(null, { status: 204 }), new Response(null, { status: 204 }));

    await excluirConta('senha-boa');

    expect(espiao.mock.calls.map(([c]) => c)).toEqual(['/auth/conta/excluir', '/auth/web/sair']);
    expect(JSON.parse(espiao.mock.calls[0][1]?.body as string)).toEqual({ senha: 'senha-boa' });
    // Sem sessão, o pedido seguinte não leva token nenhum.
    responder(new Response(null, { status: 202 }));
    await esquecerSenha('a@b.c');
    expect((espiao.mock.calls[2][1]?.headers as Record<string, string>).Authorization).toBeUndefined();
  });

  it('pede o link de redefinição e aceita o 202 sem corpo (RN-103)', async () => {
    const espiao = responder(new Response(null, { status: 202 }));

    await expect(esquecerSenha('marina@gmail.com')).resolves.toBeUndefined();

    const [caminho, pedido] = espiao.mock.calls[0];
    expect(caminho).toBe('/auth/esqueci-senha');
    expect(JSON.parse(pedido?.body as string)).toEqual({ email: 'marina@gmail.com' });
  });

  it('retoma pelo cookie e lê o perfil com o token de acesso novo', async () => {
    const espiao = responder(json({ token_de_acesso: 'a2', expira_em: 'x' }), json(PERFIL));

    await expect(retomar()).resolves.toEqual(PERFIL);

    expect(espiao.mock.calls[0][0]).toBe('/auth/web/renovar');
    const [caminho, pedido] = espiao.mock.calls[1];
    expect(caminho).toBe('/configuracoes');
    expect((pedido?.headers as Record<string, string>).Authorization).toBe('Bearer a2');
  });

  it('sem sessão viva, retomar devolve null', async () => {
    responder(json({ mensagem: 'Senha incorreta · Esqueci minha senha', campo: 'senha', regra: 'RN-101' }, 401));
    await expect(retomar()).resolves.toBeNull();
  });

  it('rede caída ao retomar sobe como erro, não como "sem sessão"', async () => {
    vi.spyOn(globalThis, 'fetch').mockRejectedValueOnce(new TypeError('Failed to fetch'));
    await expect(retomar()).rejects.toMatchObject({ status: 0, message: SEM_INTERNET });
  });

  it('nuvem fora do ar ao retomar também sobe como erro', async () => {
    responder(new Response('<html>Bad Gateway</html>', { status: 502 }));
    await expect(retomar()).rejects.toMatchObject({ status: 502 });
  });

  it('duas retomadas juntas (abas abertas juntas) giram o token uma vez só', async () => {
    const espiao = responder(
      json({ token_de_acesso: 'a3', expira_em: 'x' }),
      json(PERFIL),
      json(PERFIL),
    );

    await expect(Promise.all([retomar(), retomar()])).resolves.toEqual([PERFIL, PERFIL]);

    const caminhos = espiao.mock.calls.map(([c]) => c);
    expect(caminhos.filter((c) => c === '/auth/web/renovar')).toHaveLength(1);
    const cabecalhos = espiao.mock.calls.slice(1).map(([, p]) => (p?.headers as Record<string, string>).Authorization);
    expect(cabecalhos).toEqual(['Bearer a3', 'Bearer a3']);
  });

  it('o acesso que outra aba renovou passa a valer nesta', async () => {
    new BroadcastChannel('medeve-sessao').postMessage('de-outra-aba');
    await new Promise((r) => setTimeout(r, 20));
    const espiao = responder(json({ sessao: { token_de_acesso: 'a4', expira_em: 'x' }, perfil: PERFIL }));

    await entrar('marina@gmail.com', 'senha-boa');

    expect((espiao.mock.calls[0][1]?.headers as Record<string, string>).Authorization).toBe('Bearer de-outra-aba');
  });

  it('chamada autenticada renova no 401 e tenta de novo uma vez (RN-102)', async () => {
    const espiao = responder(
      json({ mensagem: 'expirou', campo: null, regra: null }, 401),
      json({ token_de_acesso: 'novo', expira_em: 'x' }),
      json({ ok: 1 }),
    );

    await expect(chamar('/devedores')).resolves.toEqual({ ok: 1 });

    expect(espiao.mock.calls.map(([c]) => c)).toEqual(['/devedores', '/auth/web/renovar', '/devedores']);
    expect((espiao.mock.calls[2][1]?.headers as Record<string, string>).Authorization).toBe('Bearer novo');
  });

  it('se nem a renovação passa, a sessão acabou e quem cuida dela é avisado', async () => {
    const perdeu = vi.fn();
    quandoPerderSessao(perdeu);
    responder(json({ mensagem: 'x', campo: null, regra: null }, 401), json({ mensagem: 'x', campo: null, regra: 'RN-101' }, 401));

    await expect(chamar('/devedores')).rejects.toMatchObject({ status: 401 });
    expect(perdeu).toHaveBeenCalledOnce();
  });

  it('rede caída na renovação não derruba a sessão; outros erros passam direto', async () => {
    const perdeu = vi.fn();
    quandoPerderSessao(perdeu);
    responder(json({ mensagem: 'x', campo: null, regra: null }, 401));
    vi.mocked(globalThis.fetch).mockRejectedValueOnce(new TypeError('Failed to fetch'));
    await expect(chamar('/devedores')).rejects.toMatchObject({ status: 0 });

    responder(json({ mensagem: 'Não encontrado', campo: null, regra: 'RN-091' }, 404));
    await expect(chamar('/devedores/x')).rejects.toMatchObject({ status: 404 });
    expect(perdeu).not.toHaveBeenCalled();
  });

  it('o erro da API chega com a mensagem pronta (RN-101)', async () => {
    responder(json({ mensagem: 'Senha incorreta · Esqueci minha senha', campo: 'senha', regra: 'RN-101' }, 401));

    const falha = await entrar('marina@gmail.com', 'errada').catch((e) => e);

    expect(falha).toBeInstanceOf(ErroDaApi);
    expect(falha.status).toBe(401);
    expect(falha.message).toBe('Senha incorreta · Esqueci minha senha');
  });

  it('rede caída vira o texto de "Sem internet"', async () => {
    vi.spyOn(globalThis, 'fetch').mockRejectedValueOnce(new TypeError('Failed to fetch'));
    await expect(entrar('a@b.c', 'x')).rejects.toMatchObject({ status: 0, message: SEM_INTERNET });
  });

  it('erro sem o corpo da API (502 do nginx) vira o texto de "Erro do servidor"', async () => {
    responder(new Response('<html>Bad Gateway</html>', { status: 502 }));
    await expect(entrar('a@b.c', 'x')).rejects.toMatchObject({
      status: 502,
      message: 'Não conseguimos falar com a nuvem agora.',
    });
  });
});
