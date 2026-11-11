import type { ReactNode } from 'react';
import { partes } from '../formato';
import { Orbe } from './Orbe';
import { useFaixa } from './useFaixa';
import '../telas/detalhe.css';
import './casca.css';

export type Aba = 'inicio' | 'resumo' | 'ajustes' | 'quitados';

/** O topo verde: total a receber, recebido e atrasado. `null` enquanto não há dados. */
export type Topo = { aberto: string; recebido: string; atrasado: string; pessoasAtrasadas: number };

type Props = {
  nome: string;
  pro: boolean;
  aba: Aba;
  irAba: (aba: Aba) => void;
  topo: Topo | null;
  carregando: boolean;
  semInternet: boolean;
  verAtrasados: () => void;
  abrirNova: () => void;
  abrirTeo: () => void;
  /** O botão "Nova dívida" encolhe para o ícone quando o espaço aperta (desenho). */
  novaComTexto: boolean;
  busca?: ReactNode;
  /** A lupa da faixa estreita, que abre a busca dentro da lista. */
  alternarBusca: () => void;
  mostraFab: boolean;
  /** O painel da pessoa escolhida: ao lado da lista na larga, por cima nas outras. */
  detalhe?: ReactNode;
  fecharDetalhe: () => void;
  children: ReactNode;
};

const TITULO: Record<Aba, string> = { inicio: 'Quem me deve', resumo: 'Resumo', ajustes: 'Ajustes', quitados: 'Quitados' };
const NAV: [Aba, string, string][] = [['inicio', 'Início', 'home'], ['resumo', 'Resumo', 'data_usage'], ['ajustes', 'Ajustes', 'tune']];

function Selo() {
  return (
    <div className="casca__marca">
      <div className="casca__selo">
        <span className="casca__md">md</span>
        <span className="casca__ponto" />
      </div>
      <span className="casca__nome-do-app">Me Deve</span>
    </div>
  );
}

function Valores({ topo, carregando, verAtrasados, faixa }: { topo: Topo | null; carregando: boolean; verAtrasados: () => void; faixa: string }) {
  if (!topo) {
    return (
      <div className={`casca__esqueleto casca__esqueleto--${faixa}`} data-pulsando={carregando} aria-hidden="true">
        <span />
        <span />
        <span />
      </div>
    );
  }
  const total = partes(topo.aberto);
  const aberto = (
    <div className="casca__total">
      {total.reais}
      <span>{total.cent}</span>
    </div>
  );
  const resto = (
    <>
      <div>
        <div className="casca__rotulo-pequeno">Recebi</div>
        <div className="casca__valor-pequeno">{topo.recebido}</div>
      </div>
      <button type="button" className="casca__atraso" onClick={verAtrasados}>
        <div className="casca__rotulo-pequeno">
          {topo.pessoasAtrasadas ? `Atrasado · ${topo.pessoasAtrasadas} ${topo.pessoasAtrasadas === 1 ? 'pessoa' : 'pessoas'}` : 'Atrasado'}
        </div>
        <div className="casca__valor-pequeno">{topo.atrasado}</div>
      </button>
    </>
  );
  if (faixa === 'media') {
    return (
      <div className="casca__valores-media">
        <div>
          <div className="casca__rotulo">Ainda tenho a receber</div>
          {aberto}
        </div>
        {resto}
      </div>
    );
  }
  return (
    <>
      {aberto}
      <div className="casca__grade">{resto}</div>
    </>
  );
}

/** A moldura do app logado de `design/Me Deve Web v2.dc.html`, nas três faixas. */
export function Casca(p: Props) {
  const { larga, media, estreita } = useFaixa();
  const naInicio = p.aba === 'inicio' || p.aba === 'quitados';
  const teo = p.topo?.pessoasAtrasadas ? 'aviso' : 'repouso';
  const teoAria = p.topo?.pessoasAtrasadas ? 'Falar com o Téo — há atrasos' : 'Falar com o Téo';
  const raio = larga ? '28px 0 0 28px' : media || p.aba === 'inicio' ? '28px 28px 0 0' : '0';
  const voltar = (
    <button type="button" className="casca__voltar" aria-label="Voltar" onClick={() => p.irAba('inicio')}>
      <span aria-hidden="true" className="icone">arrow_back</span>
    </button>
  );

  return (
    <div className="casca">
      {larga && (
        <nav aria-label="Principal" className="casca__lateral">
          <Selo />
          <div className="casca__topo-lateral">
            <div className="casca__rotulo">Ainda tenho a receber</div>
            <Valores topo={p.topo} carregando={p.carregando} verAtrasados={p.verAtrasados} faixa="larga" />
          </div>
          <div className="casca__itens">
            {NAV.map(([aba, rotulo, icone]) => {
              const atual = aba === p.aba || (aba === 'inicio' && naInicio);
              return (
                <button key={aba} type="button" className="casca__item" aria-current={atual ? 'page' : undefined} onClick={() => p.irAba(aba)}>
                  <span aria-hidden="true" className="icone" data-cheio={atual}>{icone}</span>
                  <span>{rotulo}</span>
                </button>
              );
            })}
          </div>
          <div className="casca__vao" />
          <button type="button" className="casca__usuario" onClick={() => p.irAba('ajustes')}>
            <span className="casca__inicial">{p.nome[0].toUpperCase()}</span>
            <span className="casca__quem">
              <span>{p.nome}</span>
              <span>{p.pro ? 'Me Deve Pro' : 'Plano grátis'}</span>
            </span>
          </button>
        </nav>
      )}

      <div className="casca__coluna">
        {media && (
          <div className="casca__faixa-media">
            <div className="casca__linha-media">
              <Selo />
              <div className="casca__pilulas">
                {NAV.map(([aba, rotulo, icone]) => {
                  const atual = aba === p.aba || (aba === 'inicio' && naInicio);
                  return (
                    <button key={aba} type="button" className="casca__pilula" aria-current={atual ? 'page' : undefined} onClick={() => p.irAba(aba)}>
                      <span aria-hidden="true" className="icone" data-cheio={atual}>{icone}</span>
                      <span>{rotulo}</span>
                    </button>
                  );
                })}
              </div>
            </div>
            {p.aba === 'inicio' && <Valores topo={p.topo} carregando={p.carregando} verAtrasados={p.verAtrasados} faixa="media" />}
          </div>
        )}

        {estreita && p.aba === 'inicio' && (
          <div className="casca__faixa-estreita">
            <div className="casca__linha-estreita">
              <Selo />
              <button type="button" className="casca__lupa" aria-label="Buscar pessoa" onClick={p.alternarBusca}>
                <span aria-hidden="true" className="icone">search</span>
              </button>
            </div>
            <div className="casca__rotulo casca__rotulo--estreita">Ainda tenho a receber</div>
            <Valores topo={p.topo} carregando={p.carregando} verAtrasados={p.verAtrasados} faixa="estreita" />
          </div>
        )}

        <div className="casca__folha" style={{ borderRadius: raio }}>
          <div className="casca__principal">
            {p.semInternet && (
              <div role="status" className="casca__sem-internet">
                <span aria-hidden="true" className="icone">wifi_off</span>
                <span>
                  Você está sem internet. Suas anotações continuam salvas na nuvem — a lista volta a
                  atualizar quando a conexão voltar. Até lá, dá pra consultar, mas não dá pra anotar.
                </span>
              </div>
            )}
            {!estreita && (
              <header className="casca__cabeca">
                {p.aba === 'quitados' && voltar}
                <h1 className="casca__titulo">{TITULO[p.aba]}</h1>
                {p.aba === 'inicio' && p.busca}
                <button type="button" className="casca__nova" aria-label="Nova dívida" data-com-texto={p.novaComTexto} onClick={p.abrirNova}>
                  <span aria-hidden="true" className="icone">add</span>
                  {p.novaComTexto && <span>Nova dívida</span>}
                </button>
                <button type="button" className="casca__teo" aria-label={teoAria} onClick={p.abrirTeo}>
                  <Orbe lado={48} estado={teo} />
                </button>
              </header>
            )}
            <div className="casca__rolagem">
              <div className="casca__conteudo">
                {estreita && p.aba !== 'inicio' && (
                  <div className="casca__titulo-no-conteudo">
                    {p.aba === 'quitados' && voltar}
                    <h1 className="casca__titulo">{TITULO[p.aba]}</h1>
                  </div>
                )}
                {p.children}
              </div>
            </div>
          </div>
          {p.detalhe &&
            (larga ? (
              <aside aria-label="Detalhe da pessoa" className="detalhe-lateral">{p.detalhe}</aside>
            ) : (
              <>
                <div className="detalhe-veu" onClick={p.fecharDetalhe} />
                <aside aria-label="Detalhe da pessoa" className="detalhe-sobreposto">{p.detalhe}</aside>
              </>
            ))}
        </div>

        {estreita && (
          <nav aria-label="Principal" className="casca__barra">
            {NAV.slice(0, 2).map(([aba, rotulo, icone]) => {
              const atual = aba === p.aba || (aba === 'inicio' && naInicio);
              return (
                <button key={aba} type="button" className="casca__aba" aria-current={atual ? 'page' : undefined} onClick={() => p.irAba(aba)}>
                  <span aria-hidden="true" className="icone" data-cheio={atual}>{icone}</span>
                  <span>{rotulo}</span>
                </button>
              );
            })}
            <button type="button" className="casca__aba" aria-label={teoAria} onClick={p.abrirTeo}>
              <Orbe lado={56} estado={teo} />
            </button>
            <button type="button" className="casca__aba" aria-current={p.aba === 'ajustes' ? 'page' : undefined} onClick={() => p.irAba('ajustes')}>
              <span aria-hidden="true" className="icone" data-cheio={p.aba === 'ajustes'}>tune</span>
              <span>Ajustes</span>
            </button>
          </nav>
        )}
      </div>

      {p.mostraFab && (
        <button type="button" className="casca__fab" aria-label="Nova dívida" onClick={p.abrirNova}>
          <span aria-hidden="true" className="icone">add</span>
        </button>
      )}
    </div>
  );
}
