import { useId, useState, type FormEvent } from 'react';
import { cadastrar, ErroDaApi, type Perfil } from '../api/sessao';
import { Marca } from './Entrar';
import './de-fora.css';

type Campo = 'nome' | 'email' | 'senha';
/** `email: 'ja'` é o RN-001: o aviso vem com o atalho para "Entrar". */
type Erros = Partial<Record<Campo | 'geral', string>>;

type Props = {
  aoEntrar: (perfil: Perfil) => void;
  irLogin: (email?: string) => void;
};

const EMAIL_VALIDO = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

/** Tela "Criar conta" de `design/Me Deve Web v2.dc.html`. */
export function Cadastro({ aoEntrar, irLogin }: Props) {
  const [nome, setNome] = useState('');
  const [email, setEmail] = useState('');
  const [senha, setSenha] = useState('');
  const [erros, setErros] = useState<Erros>({});
  const [enviando, setEnviando] = useState(false);
  // O rótulo dá o nome do campo; o erro ou a ajuda embaixo dele, a descrição. Dentro do <label>,
  // sem isto, o leitor de tela anunciava tudo junto como se fosse o nome.
  const id = useId();
  const ligar = (campo: Campo) => ({
    'aria-labelledby': `${id}-${campo}`,
    'aria-describedby': `${id}-${campo}-nota`,
  });

  const mudar = (campo: Campo, setValor: (v: string) => void) => (v: string) => {
    setValor(v);
    setErros((e) => ({ ...e, [campo]: '', geral: '' }));
  };

  async function enviar(evento: FormEvent) {
    evento.preventDefault();
    const normalizado = email.trim().toLowerCase();
    const achados: Erros = {
      nome: nome.trim() ? '' : 'Escreva como podemos te chamar.',
      email: EMAIL_VALIDO.test(normalizado) ? '' : 'Digite um e-mail válido',
      senha: senha.length < 8 ? 'A senha precisa ter pelo menos 8 caracteres' : '',
    };
    if (achados.nome || achados.email || achados.senha) return setErros(achados);

    setEnviando(true);
    try {
      aoEntrar(await cadastrar(nome, normalizado, senha));
    } catch (falha) {
      const { corpo } = falha as ErroDaApi;
      const campo = corpo.campo as Campo | null;
      if (corpo.regra === 'RN-001') setErros({ email: 'ja' });
      else if (campo === 'nome' || campo === 'email' || campo === 'senha') setErros({ [campo]: corpo.mensagem });
      // Rede, nuvem fora, muitas tentativas: não é de campo nenhum.
      else setErros({ geral: corpo.mensagem });
      setEnviando(false);
    }
  }

  return (
    <div className="de-fora">
      <div className="de-fora__coluna">
        <Marca />
        <form className="de-fora__cartao" onSubmit={enviar} noValidate>
          <div className="de-fora__cabeca">
            <h1 className="de-fora__titulo">Criar conta</h1>
            <p className="de-fora__texto">
              Suas dívidas ficam salvas na nuvem — aqui e no app do celular, com o mesmo e-mail.
            </p>
          </div>
          <label className="campo">
            <span className="campo__rotulo" id={`${id}-nome`}>Como podemos te chamar?</span>
            <input
              className="campo__entrada"
              value={nome}
              onChange={(e) => mudar('nome', setNome)(e.target.value)}
              placeholder="Seu nome"
              autoComplete="given-name"
              autoFocus
              aria-invalid={!!erros.nome}
              {...ligar('nome')}
            />
            {erros.nome && (
              <span className="erro-do-formulario" id={`${id}-nome-nota`}>
                {erros.nome}
              </span>
            )}
          </label>
          <label className="campo">
            <span className="campo__rotulo" id={`${id}-email`}>E-mail</span>
            <input
              className="campo__entrada"
              type="email"
              value={email}
              onChange={(e) => mudar('email', setEmail)(e.target.value)}
              placeholder="voce@email.com"
              autoComplete="email"
              aria-invalid={!!erros.email}
              {...ligar('email')}
            />
            {erros.email === 'ja' ? (
              <span className="campo__ja" id={`${id}-email-nota`}>
                Esse e-mail já tem conta ·
                <button type="button" onClick={() => irLogin(email.trim().toLowerCase())}>
                  Entrar
                </button>
              </span>
            ) : (
              erros.email && (
                <span className="erro-do-formulario" id={`${id}-email-nota`}>
                  {erros.email}
                </span>
              )
            )}
          </label>
          <label className="campo">
            <span className="campo__rotulo" id={`${id}-senha`}>Crie uma senha</span>
            <input
              className="campo__entrada"
              type="password"
              value={senha}
              onChange={(e) => mudar('senha', setSenha)(e.target.value)}
              placeholder="Pelo menos 8 caracteres"
              autoComplete="new-password"
              aria-invalid={!!erros.senha}
              {...ligar('senha')}
            />
            {erros.senha ? (
              <span className="erro-do-formulario" id={`${id}-senha-nota`}>
                {erros.senha}
              </span>
            ) : (
              <span className="campo__ajuda" id={`${id}-senha-nota`}>
                Pelo menos 8 caracteres. Só você acessa suas dívidas.
              </span>
            )}
          </label>
          {erros.geral && (
            <span className="erro-do-formulario" role="alert">
              {erros.geral}
            </span>
          )}
          <button type="submit" className="botao-principal" disabled={enviando}>
            {enviando ? 'Criando a conta…' : 'Criar conta'}
          </button>
          <p className="de-fora__aceite">
            Criando a conta, você aceita os <a href="/termos">Termos de Uso</a> e a{' '}
            <a href="/privacidade">Privacidade</a>.
          </p>
          <div className="de-fora__alternar">
            <span>Já tem conta?</span>
            <button type="button" className="botao-texto" onClick={() => irLogin()}>
              Entrar
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
