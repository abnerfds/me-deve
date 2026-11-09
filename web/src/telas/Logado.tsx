import { useCallback, useEffect, useState } from 'react';
import { desfazer, detalharDevedor, lerExtrato, listarDevedores, type Extrato, listarQuitados, type ListaDeQuitados, type PagamentoRegistrado, type Detalhe as DadosDoDetalhe, type PaginaDeDevedores } from '../api/dados';
import { Casca, type Aba } from '../componentes/Casca';
import { useFaixa } from '../componentes/useFaixa';
import { Detalhe } from './Detalhe';
import { Carregando, ErroDoServidor } from './Estados';
import { esquecerSenha, sair, SEM_INTERNET, type Perfil } from '../api/sessao';
import { plural, reais } from '../formato';
import { NovaDivida } from './NovaDivida';
import { Ajustes } from './Ajustes';
import { Assinar } from './Assinar';
import { Editar } from './Editar';
import { ExcluirConta } from './ExcluirConta';
import { Exportar, type PessoaExportavel } from './Exportar';
import { Historico } from './Historico';
import { Quitados } from './Quitados';
import { Resumo } from './Resumo';
import { Teo } from './Teo';
import { Apagar, Menu, Renomear } from './MaisAcoes';
import { Pagamento } from './Pagamento';
import { Quitar } from './Quitar';
import { Toast } from './Toast';
import { Busca, Inicio, type Filtro } from './Inicio';

type Estado = 'carregando' | 'erro' | 'pronto';

/** O app depois de entrar: a casca, a aba aberta e os dados da lista. */
type Props = {
  perfil: Perfil;
  aoMudarPerfil: (p: Perfil) => void;
  /** Saiu ou excluiu a conta: volta para Entrar, com o aviso quando houver. */
  aoSair: (aviso?: string) => void;
};

export function Logado({ perfil, aoMudarPerfil, aoSair }: Props) {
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
  /** O modal aberto; `null` com nenhum. Em `quitar`, `'tudo'` ou o id da dívida. */
  const [modal, setModal] = useState<'nova' | 'pagar' | 'menu' | 'renomear' | 'assinar' | 'excluir' | { quitar: string } | { apagar: string } | { editar: string } | null>(null);
  /** O Exportar aberto, com quem pode entrar e o que já vem escolhido. */
  const [exportar, setExportar] = useState<{ pessoas: PessoaExportavel[]; inicial?: { formato: 'pdf'; pessoas: string[] } } | null>(null);
  /** `null` carregando, `'erro'` quando a nuvem não respondeu. */
  const [quitados, setQuitados] = useState<ListaDeQuitados | 'erro' | null>(null);
  /** `null` carregando, `'erro'` quando a nuvem não respondeu. */
  const [extrato, setExtrato] = useState<Extrato | 'erro' | null>(null);
  /** O histórico aberto de quem quitou (`11f`). */
  const [historico, setHistorico] = useState<DadosDoDetalhe | null>(null);
  /** O nome que "Anotar nova dívida" do histórico já deixa escrito. */
  const [nomeDaNova, setNomeDaNova] = useState('');
  const [teoAberto, setTeoAberto] = useState(false);
  /** As dívidas abertas na lista do painel. */
  const [abertas, setAbertas] = useState<Record<string, boolean>>({});
  const [detalhe, setDetalhe] = useState<DadosDoDetalhe | null>(null);
  const [toast, setToast] = useState('');
  /** O journal da última ação: o "Desfazer" do toast (RN-120). */
  const [journal, setJournal] = useState<string | null>(null);
  const sumir = useCallback(() => (setToast(''), setJournal(null)), []);
  const avisar = (mensagem: string, desfazivel: string | null = null) => (setToast(mensagem), setJournal(desfazivel));
  /** Sobe a cada escrita: a lista e o painel leem de novo, sem o esqueleto piscar. */
  const [versao, setVersao] = useState(0);

  useEffect(() => setAbertas({}), [selecionado]);

  useEffect(() => {
    if (aba !== 'resumo') return;
    setExtrato(null);
    lerExtrato().then(setExtrato, () => setExtrato('erro'));
  }, [aba, versao]);

  useEffect(() => {
    if (aba !== 'quitados') return;
    setQuitados(null);
    listarQuitados().then(setQuitados, () => setQuitados('erro'));
  }, [aba, versao]);

  useEffect(() => {
    if (!selecionado) return setDetalhe(null);
    let vivo = true;
    detalharDevedor(selecionado)
      .then((d) => vivo && setDetalhe(d))
      // A pessoa sumiu (apagada em outro aparelho) ou a nuvem caiu: o painel não abre.
      .catch(() => vivo && setSelecionado(null));
    return () => void (vivo = false);
  }, [selecionado, versao]);

  // Esc fecha o que está por cima: o modal (ele mesmo cuida disso) ou, sem modal, o painel.
  useEffect(() => {
    const tecla = (e: KeyboardEvent) => e.key === 'Escape' && !modal && !teoAberto && setSelecionado(null);
    window.addEventListener('keydown', tecla);
    return () => window.removeEventListener('keydown', tecla);
  }, [modal, teoAberto]);

  const carregar = useCallback(() => {
    setEstado('carregando');
    listarDevedores()
      .then((d) => (setDados(d), setEstado('pronto')))
      .catch(() => (setFalhas((f) => f + 1), setEstado('erro')));
  }, []);

  useEffect(carregar, [carregar]);

  useEffect(() => {
    if (!versao) return;
    // ponytail: falhou a releitura, fica a lista de antes; a próxima escrita tenta de novo.
    listarDevedores().then(setDados, () => undefined);
  }, [versao]);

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
  // Sem internet dá pra consultar, não dá pra anotar (desenho, "Sem internet").
  const abrirNova = (nome = '') => (semInternet ? avisar(SEM_INTERNET) : (setNomeDaNova(nome), setModal('nova')));

  // Sem internet dá pra consultar, não dá pra anotar.
  const escrever =
    <A extends unknown[]>(abrir: (...a: A) => void) =>
    (...a: A) =>
      semInternet ? avisar(SEM_INTERNET) : abrir(...a);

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
        abrirNova={() => abrirNova()}
      />
    );
  else if (aba === 'quitados')
    conteudo =
      quitados === 'erro' ? (
        <ErroDoServidor tentarDeNovo={() => setVersao((v) => v + 1)} falhas={1} />
      ) : quitados ? (
      <Quitados lista={quitados} abrir={(d) => detalharDevedor(d.id).then(setHistorico, (e: Error) => avisar(e.message))} />
    ) : (
      <Carregando />
    );
  else if (aba === 'ajustes')
    conteudo = (
      <Ajustes
        perfil={perfil}
        aoMudarPerfil={aoMudarPerfil}
        avisar={avisar}
        exportar={escrever(() => abrirExportar())}
        assinar={() => setModal('assinar')}
        excluir={escrever(() => setModal('excluir'))}
        alterarSenha={escrever(() =>
          esquecerSenha(perfil.email).then(() => avisar(`Mandamos um link pra ${perfil.email}`), (e: Error) => avisar(e.message)),
        )}
        sair={() => sair().then(() => aoSair(), (e: Error) => avisar(e.message))}
      />
    );
  else
    conteudo =
      extrato === 'erro' ? (
        <ErroDoServidor tentarDeNovo={() => setVersao((v) => v + 1)} falhas={1} />
      ) : extrato ? (
        <Resumo
          extrato={extrato}
          comTotal={!larga}
          verAtrasados={() => (irAba('inicio'), setFiltro('atrasados'))}
          abrirNova={() => abrirNova()}
          abrir={(id) =>
            // Quem ainda deve abre no Início; quem quitou, no histórico.
            dados.devedores.some((d) => d.id === id)
              ? (irAba('inicio'), setSelecionado(id))
              : detalharDevedor(id).then(setHistorico, (e: Error) => avisar(e.message))
          }
        />
      ) : (
        <Carregando />
      );


  /** Depois de pagar ou quitar: o painel já vem atualizado na resposta; a lista é lida de novo. */
  function depoisDeAbater(r: PagamentoRegistrado, mensagem: (aindaDeve: boolean) => string) {
    const aindaDeve = r.devedor.dividas.some((d) => !d.quitada_em);
    setModal(null);
    if (aindaDeve) setDetalhe(r.devedor);
    else setSelecionado(null);
    setVersao((v) => v + 1);
    avisar(mensagem(aindaDeve), r.desfazer.journal_id);
  }

  /** Exportar lista quem deve e quem já quitou (`25b`); sem os quitados, segue com quem deve. */
  async function abrirExportar(inicial?: { formato: 'pdf'; pessoas: string[] }) {
    // Só abre com a lista carregada: Ajustes e Quitados aparecem depois dela.
    const abertos = dados!.devedores.map((d) => ({ id: d.id, nome: d.nome, info: `deve ${d.saldo_formatado}` }));
    const quitadas = await listarQuitados().then((l) => l.devedores, () => []);
    const todas = [...abertos, ...quitadas.filter((q) => !abertos.some((a) => a.id === q.id)).map((q) => ({ id: q.id, nome: q.nome, info: 'quitou' }))];
    setExportar({ pessoas: todas.sort((a, b) => a.nome.localeCompare(b.nome, 'pt-BR')), inicial });
  }

  async function desfazerUltima() {
    const id = journal!;
    sumir();
    try {
      await desfazer(id);
      setVersao((v) => v + 1);
      avisar('Desfeito');
    } catch (falha) {
      avisar((falha as Error).message);
    }
  }
  const painel =
    detalhe && detalhe.id === selecionado && detalhe.dividas.some((d) => !d.quitada_em) ? (
      <Detalhe
        detalhe={detalhe}
        abertas={abertas}
        alternar={(id) => setAbertas((a) => ({ ...a, [id]: !a[id] }))}
        fechar={() => setSelecionado(null)}
        abrirMenu={() => setModal('menu')}
        registrarPagamento={escrever(() => setModal('pagar'))}
        quitar={escrever(() => {
          const abertas = detalhe.dividas.filter((d) => !d.quitada_em);
          setModal({ quitar: abertas.length > 1 ? 'tudo' : abertas[0].id });
        })}
        editar={escrever((d) => setModal({ editar: d.id }))}
        apagar={escrever((d) => setModal({ apagar: d.id }))}
        cobrar={() => {
          // A mensagem vem pronta da API, a mesma do app: o envio é de quem cobra.
          window.open('https://wa.me/?text=' + encodeURIComponent(detalhe.mensagem_de_cobranca), '_blank', 'noopener');
          avisar('Mensagem pronta no WhatsApp');
        }}
      />
    ) : undefined;

  return (
    <>
    <Casca
      nome={perfil.nome}
      pro={perfil.pro}
      aba={aba}
      irAba={irAba}
      topo={topo}
      carregando={estado === 'carregando'}
      semInternet={semInternet}
      verAtrasados={() => (irAba('inicio'), setFiltro(atrasadas ? 'atrasados' : 'todos'))}
      abrirNova={() => abrirNova()}
      abrirTeo={() => setTeoAberto(true)}
      novaComTexto={!(larga && comDetalhe && w < 1440) && !(media && w < 860)}
      busca={<Busca valor={busca} mudar={setBusca} />}
      alternarBusca={() => (setBuscaAberta((a) => !a), buscaAberta && setBusca(''))}
      mostraFab={estreita && aba === 'inicio' && !selecionado && estado === 'pronto'}
      detalhe={aba === 'inicio' ? painel : undefined}
      fecharDetalhe={() => setSelecionado(null)}
    >
      {conteudo}
    </Casca>
    {modal === 'nova' && dados && (
      <NovaDivida
        pessoas={dados.devedores}
        nomeInicial={nomeDaNova}
        fechar={() => setModal(null)}
        aoAnotar={(d, jaDevia) => {
          setModal(null);
          setAba('inicio');
          setFiltro('todos');
          setSelecionado(larga || jaDevia ? d.id : null);
          setVersao((v) => v + 1);
          avisar(`Dívida de ${d.nome} anotada`);
        }}
      />
    )}
    {modal === 'pagar' && detalhe && (
      <Pagamento
        detalhe={detalhe}
        fechar={() => setModal(null)}
        aoAnotar={(r, valor) =>
          depoisDeAbater(r, (aindaDeve) => (aindaDeve ? `Pagamento de ${reais(valor)} anotado` : `${r.devedor.nome} quitou tudo`))
        }
      />
    )}
    {modal === 'menu' && detalhe && (
      <Menu
        detalhe={detalhe}
        fechar={() => setModal(null)}
        escolher={(acao) => {
          const abertasDaPessoa = detalhe.dividas.filter((d) => !d.quitada_em);
          setModal(null);
          if (semInternet && acao !== 'mostrar-dividas') return avisar(SEM_INTERNET);
          if (acao === 'renomear') setModal('renomear');
          else if (acao === 'quitar') setModal({ quitar: abertasDaPessoa.length > 1 ? 'tudo' : abertasDaPessoa[0].id });
          else if (acao === 'apagar') setModal({ apagar: abertasDaPessoa[0].id });
          else if (acao === 'editar') setModal({ editar: abertasDaPessoa[0].id });
          else setAbertas({ [abertasDaPessoa[0].id]: true }); // mostrar-dividas
        }}
      />
    )}
    {modal === 'renomear' && detalhe && dados && (
      <Renomear
        detalhe={detalhe}
        outrosNomes={dados.devedores.map((d) => d.nome)}
        fechar={() => setModal(null)}
        aoRenomear={(d) => {
          setModal(null);
          setDetalhe(d);
          setVersao((v) => v + 1);
          avisar(`Agora é ${d.nome} em ${plural(d.dividas.length, 'dívida', 'dívidas')}`);
        }}
      />
    )}
    {modal && typeof modal === 'object' && 'apagar' in modal && detalhe && (
      <Apagar
        divida={detalhe.dividas.find((d) => d.id === modal.apagar)!}
        pessoa={detalhe.nome}
        fechar={() => setModal(null)}
        aoApagar={() => {
          setModal(null);
          // Era a última dívida em aberto: a pessoa sai da lista, e o painel fecha.
          if (detalhe.dividas.filter((d) => !d.quitada_em).length === 1) setSelecionado(null);
          setVersao((v) => v + 1);
          avisar('Dívida apagada');
        }}
      />
    )}
    {modal && typeof modal === 'object' && 'editar' in modal && detalhe && dados && (
      <Editar
        divida={detalhe.dividas.find((d) => d.id === modal.editar)!}
        devedor={detalhe}
        pessoas={dados.devedores}
        fechar={() => setModal(null)}
        apagar={() => setModal({ apagar: modal.editar })}
        aoSalvar={(r, destino) => {
          const editada = r.devedor.dividas.find((d) => d.id === modal.editar);
          const quitou = !!editada?.quitada_em;
          const ficaNaOrigem = detalhe.dividas.some((d) => !d.quitada_em && d.id !== modal.editar);
          setModal(null);
          // Vai para quem ficou com a dívida; quitada, fica em quem ainda deve alguma coisa.
          setSelecionado(!quitou ? destino : ficaNaOrigem ? detalhe.id : null);
          setVersao((v) => v + 1);
          avisar(quitou ? 'Salvo — a dívida foi pra Quitados' : 'Alterações salvas', r.desfazer?.journal_id ?? null);
        }}
      />
    )}
    {modal && typeof modal === 'object' && 'quitar' in modal && detalhe && (
      <Quitar
        detalhe={detalhe}
        alvo={modal.quitar}
        fechar={() => setModal(null)}
        aoQuitar={(r) => depoisDeAbater(r, (aindaDeve) => (aindaDeve ? 'Dívida foi pra Quitados' : `${r.devedor.nome} foi pra Quitados`))}
      />
    )}
    {historico && (
      <Historico
        detalhe={historico}
        fechar={() => setHistorico(null)}
        verAberto={() => (setHistorico(null), irAba('inicio'), setSelecionado(historico.id))}
        novaDivida={() => (setHistorico(null), abrirNova(historico.nome))}
        compartilhar={() => (setHistorico(null), abrirExportar({ formato: 'pdf', pessoas: [historico.id] }))}
      />
    )}
    {teoAberto && dados && (
      <Teo
        pro={perfil.pro}
        nomeDoUsuario={perfil.nome}
        pessoas={dados.devedores.map((d) => d.nome)}
        estreita={estreita}
        fechar={() => setTeoAberto(false)}
        avisar={avisar}
        mudou={() => setVersao((v) => v + 1)}
        assinar={() => setModal('assinar')}
        verResumo={() => (setTeoAberto(false), irAba('resumo'))}
        verDetalhe={(id) => (setTeoAberto(false), irAba('inicio'), setSelecionado(id))}
        cobrar={(id) =>
          detalharDevedor(id).then(
            (d) => window.open('https://wa.me/?text=' + encodeURIComponent(d.mensagem_de_cobranca), '_blank', 'noopener'),
            (e: Error) => avisar(e.message),
          )
        }
      />
    )}
    {exportar && (
      <Exportar
        pessoas={exportar.pessoas}
        inicial={exportar.inicial}
        pro={perfil.pro}
        assinar={() => (setExportar(null), setModal('assinar'))}
        fechar={() => setExportar(null)}
      />
    )}
    {modal === 'assinar' && <Assinar email={perfil.email} fechar={() => setModal(null)} />}
    {modal === 'excluir' && (
      <ExcluirConta
        deFora={false}
        ehPro={perfil.pro}
        fechar={() => setModal(null)}
        aoExcluir={() => aoSair('Conta excluída. Seus dados foram apagados.')}
      />
    )}
    {toast && <Toast mensagem={toast} aoSumir={sumir} desfazer={journal ? desfazerUltima : undefined} />}
    </>
  );
}
