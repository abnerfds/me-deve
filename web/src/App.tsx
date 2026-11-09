import { useEffect, useState } from 'react';
import { retomar, type Perfil } from './api/sessao';
import { Cadastro } from './telas/Cadastro';
import { Entrar } from './telas/Entrar';
import { Esqueci } from './telas/Esqueci';

type Tela = 'abrindo' | 'login' | 'cadastro' | 'esqueci' | 'excluir' | 'app';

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

  useEffect(() => {
    retomar()
      .then((p) => (p ? entrou(p) : setTela('login')))
      // Rede caída ou nuvem fora: "Entrar" diz qual, e entrar de novo resolve.
      .catch((erro: Error) => (setAviso(erro.message), setTela('login')));
  }, []);

  useEffect(() => aplicarTema(perfil?.tema ?? 'sistema'), [perfil]);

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
      <Entrar
        aviso={aviso}
        emailInicial={emailDoLogin}
        aoEntrar={entrou}
        esqueci={(email) => (setEmailDoLogin(email), ir('esqueci'))}
        irCadastro={() => ir('cadastro')}
        excluirConta={() => ir('excluir')}
      />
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
  // ponytail: provisório — cada tela abaixo entra no lugar deste aviso quando for implementada.
  if (tela === 'abrindo') return null;
  return <p style={{ color: '#FFFFFF', padding: 24 }}>Tela “{tela}” ainda não implementada.</p>;
}
