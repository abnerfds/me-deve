import { useState, type FormEvent } from 'react';
import { entrar, ErroDaApi, excluirConta } from '../api/sessao';
import { CabecaDoModal, Modal } from '../componentes/Modal';
import './de-fora.css';
import './excluir-conta.css';

type Props = {
  /** Aberto pela tela Entrar, sem sessão: pede o e-mail da conta também. */
  deFora: boolean;
  emailInicial?: string;
  /** Só com sessão: quem é Pro lê que a assinatura é cancelada (RN-093). */
  ehPro?: boolean;
  aoExcluir: () => void;
  fechar: () => void;
};

const EMAIL_VALIDO = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

/** Modal "Excluir conta" de `design/Me Deve Web v2.dc.html` — `9c`, RN-092 e RN-093. */
export function ExcluirConta({ deFora, emailInicial = '', ehPro = false, aoExcluir, fechar }: Props) {
  const [email, setEmail] = useState(emailInicial);
  const [senha, setSenha] = useState('');
  const [erro, setErro] = useState('');
  const [enviando, setEnviando] = useState(false);

  const perdas = ['Todas as dívidas e pagamentos anotados', 'Seu histórico com o Téo'];
  if (deFora) perdas.push('Se houver assinatura Pro, ela é cancelada no Google Play');
  else if (ehPro) perdas.push('A assinatura Pro é cancelada no Google Play');

  async function confirmar(evento: FormEvent) {
    evento.preventDefault();
    if (deFora && !EMAIL_VALIDO.test(email.trim())) return setErro('Digite o e-mail da conta.');
    if (!senha) return setErro('Digite sua senha pra confirmar.');
    setEnviando(true);
    try {
      // De fora não há sessão: entrar primeiro é o que prova que a conta é de quem pede.
      if (deFora) await entrar(email.trim().toLowerCase(), senha);
      await excluirConta(senha);
      aoExcluir();
    } catch (falha) {
      const { status, message } = falha as ErroDaApi;
      setErro(status === 401 ? 'Senha incorreta.' : message);
      setEnviando(false);
    }
  }

  return (
    <Modal fechar={fechar}>
      <form className="excluir" onSubmit={confirmar} noValidate>
        <CabecaDoModal titulo="Excluir conta" fechar={fechar} />
        <div className="excluir__perdas">
          <span className="excluir__aviso">Isso apaga tudo, pra sempre</span>
          {perdas.map((texto) => (
            <span key={texto} className="excluir__perda">
              <span aria-hidden="true">·</span>
              {texto}
            </span>
          ))}
        </div>
        <span className="excluir__nota">
          Vale para o app no celular também — é a mesma conta. Não dá pra desfazer.
        </span>
        {deFora && (
          <label className="campo">
            <span className="campo__rotulo">E-mail da conta</span>
            <input
              className="campo__entrada"
              type="email"
              value={email}
              onChange={(e) => (setEmail(e.target.value), setErro(''))}
              autoComplete="email"
              placeholder="voce@email.com"
            />
          </label>
        )}
        <label className="campo">
          <span className="campo__rotulo" id="excluir-senha">
            Digite sua senha pra confirmar
          </span>
          <input
            className="campo__entrada"
            type="password"
            value={senha}
            onChange={(e) => (setSenha(e.target.value), setErro(''))}
            autoComplete="current-password"
            aria-labelledby="excluir-senha"
            aria-describedby="excluir-erro"
            aria-invalid={!!erro}
          />
          {erro && (
            <span className="erro-do-formulario" id="excluir-erro" role="alert">
              {erro}
            </span>
          )}
        </label>
        <button type="submit" className="botao-destrutivo" disabled={enviando}>
          Excluir minha conta
        </button>
        <button type="button" className="excluir__cancelar" onClick={fechar}>
          Cancelar
        </button>
      </form>
    </Modal>
  );
}
