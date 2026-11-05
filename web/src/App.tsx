import { useEffect, useState } from 'react';
import { retomar, type Perfil } from './api/sessao';
import { Entrar } from './telas/Entrar';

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

  if (tela === 'login') {
    return (
      <Entrar
        aviso={aviso}
        aoEntrar={entrou}
        esqueci={() => setTela('esqueci')}
        irCadastro={() => setTela('cadastro')}
        excluirConta={() => setTela('excluir')}
      />
    );
  }
  // ponytail: provisório — cada tela abaixo entra no lugar deste aviso quando for implementada.
  if (tela === 'abrindo') return null;
  return <p style={{ color: '#FFFFFF', padding: 24 }}>Tela “{tela}” ainda não implementada.</p>;
}
