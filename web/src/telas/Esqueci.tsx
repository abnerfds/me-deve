import { useCallback, useState, type FormEvent } from 'react';
import { esquecerSenha } from '../api/sessao';
import { Marca } from './Entrar';
import { Toast } from './Toast';
import './de-fora.css';

/** O botão "Abrir o Gmail" do desenho: só para os provedores que têm caixa de entrada na web. */
const WEBMAIL: Record<string, [string, string]> = {
  'gmail.com': ['https://mail.google.com', 'Abrir o Gmail'],
  'outlook.com': ['https://outlook.live.com/mail', 'Abrir o Outlook'],
  'hotmail.com': ['https://outlook.live.com/mail', 'Abrir o Outlook'],
  'live.com': ['https://outlook.live.com/mail', 'Abrir o Outlook'],
  'yahoo.com': ['https://mail.yahoo.com', 'Abrir o Yahoo Mail'],
  'yahoo.com.br': ['https://mail.yahoo.com', 'Abrir o Yahoo Mail'],
};

const EMAIL_VALIDO = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

type Props = { emailInicial: string; voltar: (email: string) => void };

/** Telas "Esqueci minha senha" e "Link enviado" de `design/Me Deve Web v2.dc.html` (RN-103). */
export function Esqueci({ emailInicial, voltar }: Props) {
  const [email, setEmail] = useState(emailInicial);
  const [erro, setErro] = useState('');
  const [enviando, setEnviando] = useState(false);
  const [enviado, setEnviado] = useState(false);
  const [toast, setToast] = useState('');
  const sumir = useCallback(() => setToast(''), []);
  const webmail = WEBMAIL[email.split('@')[1] ?? ''];

  async function enviar(evento: FormEvent) {
    evento.preventDefault();
    const normalizado = email.trim().toLowerCase();
    if (!EMAIL_VALIDO.test(normalizado)) return setErro('Digite um e-mail válido');
    setEmail(normalizado);
    setEnviando(true);
    try {
      await esquecerSenha(normalizado);
      setEnviado(true);
    } catch (falha) {
      setErro((falha as Error).message);
    }
    setEnviando(false);
  }

  async function reenviar() {
    try {
      await esquecerSenha(email);
      setToast(`Link reenviado pra ${email}`);
    } catch (falha) {
      setToast((falha as Error).message);
    }
  }

  return (
    <div className="de-fora">
      <div className="de-fora__coluna">
        <Marca />
        {enviado ? (
          <div className="de-fora__cartao" role="status">
            <span className="selo-redondo">
              <span aria-hidden="true" className="icone">mark_email_read</span>
            </span>
            <div className="de-fora__cabeca">
              <h1 className="de-fora__titulo">Link enviado</h1>
              <p className="de-fora__texto">
                Confere tua caixa de entrada: mandamos o link pra <b>{email}</b>. Se não aparecer em
                alguns minutos, olhe também no spam.
              </p>
            </div>
            {webmail && (
              <a className="botao-principal" href={webmail[0]} target="_blank" rel="noopener">
                <span aria-hidden="true" className="icone">open_in_new</span>
                {webmail[1]}
              </a>
            )}
            <button type="button" className="botao-contorno" onClick={() => voltar(email)}>
              Voltar pra entrar
            </button>
            <div className="de-fora__alternar">
              <span>Não chegou?</span>
              <button type="button" className="botao-texto" onClick={reenviar}>
                Reenviar
              </button>
              <span aria-hidden="true">·</span>
              <button type="button" className="botao-texto" onClick={() => setEnviado(false)}>
                Usar outro e-mail
              </button>
            </div>
          </div>
        ) : (
          <form className="de-fora__cartao" onSubmit={enviar} noValidate>
            <div className="de-fora__cabeca">
              <button
                type="button"
                className="botao-voltar"
                aria-label="Voltar pra entrar"
                onClick={() => voltar(email)}
              >
                <span aria-hidden="true" className="icone">arrow_back</span>
              </button>
              <h1 className="de-fora__titulo">Esqueceu a senha?</h1>
              <p className="de-fora__texto">
                Digite seu e-mail e a gente manda um link pra criar uma nova.
              </p>
            </div>
            <label className="campo">
              <span className="campo__rotulo" id="esqueci-rotulo">
                E-mail
              </span>
              <input
                className="campo__entrada"
                type="email"
                value={email}
                onChange={(e) => (setEmail(e.target.value), setErro(''))}
                placeholder="voce@email.com"
                autoComplete="email"
                autoFocus
                aria-invalid={!!erro}
                aria-labelledby="esqueci-rotulo"
                aria-describedby="esqueci-erro"
              />
              {erro && (
                <span className="erro-do-formulario" id="esqueci-erro" role="alert">
                  {erro}
                </span>
              )}
            </label>
            <button type="submit" className="botao-principal" disabled={enviando}>
              {enviando ? 'Enviando…' : 'Enviar link'}
            </button>
          </form>
        )}
      </div>
      {toast && <Toast mensagem={toast} aoSumir={sumir} />}
    </div>
  );
}
