import { useCallback, useEffect, useState } from 'react';
import { quandoPerderSessao, retomar, type Perfil } from './api/sessao';
import { Cadastro } from './telas/Cadastro';
import { Entrar } from './telas/Entrar';
import { Esqueci } from './telas/Esqueci';
import { ExcluirConta } from './telas/ExcluirConta';
import { Logado } from './telas/Logado';
import { Toast } from './telas/Toast';

type Tela = 'abrindo' | 'login' | 'cadastro' | 'esqueci' | 'app';

/** RN-149 — o tema da conta; antes de entrar, o do aparelho. */
function aplicarTema(tema: string) {
  const escuro =
    tema === 'escuro' || (tema === 'sistema' && matchMedia('(prefers-color-scheme: dark)').matches);
  document.documentElement.dataset.theme = escuro ? 'dark' : 'light';
}

export function App() {
  const [tela, setTela] = useState<Tela>('abrindo');
  const [perfil, setPerfil] = useState<Perfil | null>(null);
  const [aviso, setAviso] = useState('');
  const [emailDoLogin, setEmailDoLogin] = useState('');
  /** O e-mail com que "Excluir conta" foi aberto pela tela Entrar; `null` com o modal fechado. */
  const [excluindo, setExcluindo] = useState<string | null>(null);
  const [toast, setToast] = useState('');
  const sumir = useCallback(() => setToast(''), []);
  // Trocar a chave monta "Entrar" de novo, vazia: depois da exclusão não sobra nada digitado.
  const [chaveDoLogin, setChaveDoLogin] = useState(0);

  useEffect(() => {
    retomar()
      .then((p) => (p ? entrou(p) : setTela('login')))
      // Rede caída ou nuvem fora: "Entrar" diz qual, e entrar de novo resolve.
      .catch((erro: Error) => (setAviso(erro.message), setTela('login')));
  }, []);

  useEffect(() => aplicarTema(perfil?.tema ?? 'sistema'), [perfil]);

  // Sessão revogada no meio do uso (senha trocada no celular, "sair" em outra aba): volta a Entrar.
  useEffect(() => quandoPerderSessao(() => (setPerfil(null), setTela('login'))), []);

  function entrou(p: Perfil) {
    setPerfil(p);
    setTela('app');
  }

  // Sair de "Entrar" leva o aviso de abertura junto: ele fala daquela tentativa, não da próxima.
  function ir(destino: Tela) {
    setAviso('');
    setTela(destino);
  }

  if (tela === 'login') {
    return (
      <>
        <Entrar
          key={chaveDoLogin}
          aviso={aviso}
          emailInicial={emailDoLogin}
          aoEntrar={entrou}
          esqueci={(email) => (setEmailDoLogin(email), ir('esqueci'))}
          irCadastro={() => ir('cadastro')}
          excluirConta={setExcluindo}
        />
        {excluindo !== null && (
          <ExcluirConta
            deFora
            emailInicial={excluindo}
            fechar={() => setExcluindo(null)}
            aoExcluir={() => {
              setExcluindo(null);
              setEmailDoLogin('');
              setChaveDoLogin((c) => c + 1);
              setToast('Conta excluída. Seus dados foram apagados.');
            }}
          />
        )}
        {toast && <Toast mensagem={toast} aoSumir={sumir} />}
      </>
    );
  }
  if (tela === 'esqueci') {
    return (
      <Esqueci emailInicial={emailDoLogin} voltar={(email) => (setEmailDoLogin(email), setTela('login'))} />
    );
  }
  if (tela === 'cadastro') {
    return (
      <Cadastro
        aoEntrar={entrou}
        irLogin={(email = '') => (setEmailDoLogin(email), setTela('login'))}
      />
    );
  }
  if (tela === 'abrindo' || !perfil) return null;
  return (
    <Logado
      perfil={perfil}
      aoMudarPerfil={setPerfil}
      aoSair={(mensagem) => (setPerfil(null), setEmailDoLogin(''), setTela('login'), mensagem && setToast(mensagem))}
    />
  );
}
