import { useCallback, useEffect, useState } from 'react';
import { listarDevedores, type PaginaDeDevedores } from '../api/dados';
import type { Perfil } from '../api/sessao';
import { Casca, type Aba } from '../componentes/Casca';
import { useFaixa } from '../componentes/useFaixa';
import { Carregando, ErroDoServidor } from './Estados';
import { Busca, Inicio, type Filtro } from './Inicio';

type Estado = 'carregando' | 'erro' | 'pronto';

/** O app depois de entrar: a casca, a aba aberta e os dados da lista. */
export function Logado({ perfil }: { perfil: Perfil }) {
  const { w, larga, media, estreita } = useFaixa();
  const [aba, setAba] = useState<Aba>('inicio');
  const [dados, setDados] = useState<PaginaDeDevedores | null>(null);
  const [estado, setEstado] = useState<Estado>('carregando');
  const [falhas, setFalhas] = useState(0);
  const [filtro, setFiltro] = useState<Filtro>('todos');
  const [busca, setBusca] = useState('');
  const [buscaAberta, setBuscaAberta] = useState(false);
  const [selecionado, setSelecionado] = useState<string | null>(null);
  const [semInternet, setSemInternet] = useState(!navigator.onLine);

  const carregar = useCallback(() => {
    setEstado('carregando');
    listarDevedores()
      .then((d) => (setDados(d), setEstado('pronto')))
      .catch(() => (setFalhas((f) => f + 1), setEstado('erro')));
  }, []);

  useEffect(carregar, [carregar]);

  useEffect(() => {
    const mudar = () => setSemInternet(!navigator.onLine);
    window.addEventListener('online', mudar);
    window.addEventListener('offline', mudar);
    return () => (window.removeEventListener('online', mudar), window.removeEventListener('offline', mudar));
  }, []);

  function irAba(destino: Aba) {
    setAba(destino);
    setBuscaAberta(false);
    // Fora da larga, o detalhe cobre a lista: trocar de aba o fecha.
    if (!larga || destino !== 'inicio') setSelecionado(null);
  }

  const atrasadas = dados?.quantidade_atrasados ?? 0;
  const topo =
    estado === 'pronto' && dados
      ? {
          aberto: dados.total_aberto_formatado,
          recebido: dados.total_recebido_formatado,
          atrasado: dados.total_atrasado_formatado ?? 'R$ 0,00',
          pessoasAtrasadas: atrasadas,
        }
      : null;
  const comDetalhe = !!selecionado;
  // ponytail: Nova dívida e Téo entram nas próximas telas.
  const abrirNova = () => undefined;

  let conteudo;
  if (estado === 'carregando') conteudo = <Carregando />;
  else if (estado === 'erro' || !dados) conteudo = <ErroDoServidor tentarDeNovo={carregar} falhas={falhas} />;
  else if (aba === 'inicio')
    conteudo = (
      <Inicio
        dados={dados}
        filtro={filtro}
        escolherFiltro={setFiltro}
        busca={busca}
        setBusca={setBusca}
        estreita={estreita}
        buscaAberta={buscaAberta}
        compacta={estreita || (larga && comDetalhe && w < 1360)}
        selecionado={selecionado}
        abrir={setSelecionado}
        irQuitados={() => irAba('quitados')}
        abrirNova={abrirNova}
      />
    );
  // ponytail: provisório — Quitados, Resumo e Ajustes entram nas próximas telas.
  else conteudo = <p>Tela “{aba}” ainda não implementada.</p>;

  return (
    <Casca
      nome={perfil.nome}
      pro={perfil.pro}
      aba={aba}
      irAba={irAba}
      topo={topo}
      carregando={estado === 'carregando'}
      semInternet={semInternet}
      verAtrasados={() => (irAba('inicio'), setFiltro(atrasadas ? 'atrasados' : 'todos'))}
      abrirNova={abrirNova}
      abrirTeo={() => undefined}
      novaComTexto={!(larga && comDetalhe && w < 1440) && !(media && w < 860)}
      busca={<Busca valor={busca} mudar={setBusca} />}
      alternarBusca={() => (setBuscaAberta((a) => !a), buscaAberta && setBusca(''))}
      mostraFab={estreita && aba === 'inicio' && !selecionado && estado === 'pronto'}
    >
      {conteudo}
    </Casca>
  );
}
