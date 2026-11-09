import { useState, type FormEvent } from 'react';
import { entrar, type Perfil } from '../api/sessao';
import './de-fora.css';

export function Marca() {
  return (
    <div className="marca">
      <div className="marca__selo">
        <span className="marca__md">md</span>
        <span className="marca__ponto" />
      </div>
      <span className="marca__nome">Me Deve</span>
    </div>
  );
}

type Props = {
  /** Por que a aba não voltou logada (rede, nuvem). Some na primeira tentativa de entrar. */
  aviso?: string;
  /** Quem veio de "Esse e-mail já tem conta · Entrar" chega com o e-mail preenchido. */
  emailInicial?: string;
  aoEntrar: (perfil: Perfil) => void;
  esqueci: (email: string) => void;
  irCadastro: () => void;
  excluirConta: (email: string) => void;
};

/** Tela "Entrar" de `design/Me Deve Web v2.dc.html`. */
export function Entrar({
  aviso = '',
  emailInicial = '',
  aoEntrar,
  esqueci,
  irCadastro,
  excluirConta,
}: Props) {
  const [email, setEmail] = useState(emailInicial);
  const [senha, setSenha] = useState('');
  const [erro, setErro] = useState('');
  const [mostrarAviso, setMostrarAviso] = useState(true);
  const [enviando, setEnviando] = useState(false);
  const mensagem = erro || (mostrarAviso ? aviso : '');

  async function enviar(evento: FormEvent) {
    evento.preventDefault();
    setMostrarAviso(false);
    if (!/@/.test(email)) return setErro('Digite um e-mail válido');
    if (!senha) return setErro('Digite sua senha.');
    setEnviando(true);
    try {
      aoEntrar(await entrar(email, senha));
    } catch (falha) {
      setErro((falha as Error).message);
      setEnviando(false);
    }
  }

  return (
    <div className="de-fora">
      <div className="de-fora__coluna">
        <Marca />
        <form className="de-fora__cartao" onSubmit={enviar} noValidate>
          <div className="de-fora__cabeca">
            <h1 className="de-fora__titulo">Entrar</h1>
            <p className="de-fora__texto">
              Suas dívidas a receber, no computador, no tablet ou no celular.
            </p>
          </div>
          <label className="campo">
            <span className="campo__rotulo">E-mail</span>
            <input
              className="campo__entrada"
              type="email"
              value={email}
              onChange={(e) => (setEmail(e.target.value), setErro(''))}
              placeholder="voce@email.com"
              autoComplete="email"
              aria-invalid={!!erro && !/@/.test(email)}
            />
          </label>
          <label className="campo">
            <span className="campo__rotulo">Senha</span>
            <input
              className="campo__entrada"
              type="password"
              value={senha}
              onChange={(e) => (setSenha(e.target.value), setErro(''))}
              placeholder="••••••••"
              autoComplete="current-password"
              aria-invalid={!!erro && !senha}
            />
          </label>
          {mensagem && (
            <span className="erro-do-formulario" role="alert">
              {mensagem}
            </span>
          )}
          <div className="entrar__esqueci">
            <button type="button" className="botao-texto" onClick={() => esqueci(email)}>
              Esqueci minha senha
            </button>
          </div>
          <button type="submit" className="botao-principal" disabled={enviando}>
            {enviando ? 'Entrando…' : 'Entrar'}
          </button>
          <div className="de-fora__alternar">
            <span>Ainda não tem conta?</span>
            <button type="button" className="botao-texto" onClick={irCadastro}>
              Criar conta
            </button>
          </div>
        </form>
        <div className="de-fora__rodape">
          <a href="/termos">Termos de Uso</a>
          <a href="/privacidade">Privacidade</a>
          <button type="button" onClick={() => excluirConta(email)}>
            Excluir conta
          </button>
        </div>
      </div>
    </div>
  );
}
