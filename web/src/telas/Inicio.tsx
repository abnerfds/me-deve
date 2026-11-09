import type { Devedor, PaginaDeDevedores } from '../api/dados';
import { ddmm, emDias, normalizar, partes, plural, prazo } from '../formato';
import './inicio.css';

export type Filtro = 'todos' | 'atrasados' | 'emdia';

type Props = {
  dados: PaginaDeDevedores;
  filtro: Filtro;
  escolherFiltro: (f: Filtro) => void;
  busca: string;
  setBusca: (b: string) => void;
  /** Só na faixa estreita: a busca abre dentro da lista, pela lupa da faixa verde. */
  estreita: boolean;
  buscaAberta: boolean;
  compacta: boolean;
  selecionado: string | null;
  abrir: (id: string) => void;
  irQuitados: () => void;
  abrirNova: () => void;
};

/** A caixa "Buscar pessoa" — no cabeçalho da folha, ou dentro da lista na faixa estreita. */
export function Busca({ valor, mudar, foco = false }: { valor: string; mudar: (v: string) => void; foco?: boolean }) {
  return (
    <label className="busca">
      <span aria-hidden="true" className="icone">search</span>
      <input type="search" value={valor} onChange={(e) => mudar(e.target.value)} placeholder="Buscar pessoa" aria-label="Buscar pessoa" autoFocus={foco} />
    </label>
  );
}

function linha(d: Devedor) {
  const p = prazo(d.dias_de_atraso, d.dias_para_vencer);
  const multi = d.quantidade_de_dividas > 1;
  // O vencimento da linha de uma dívida só: o que já passou, ou o que vem.
  const vence = d.dias_de_atraso > 0 ? emDias(-d.dias_de_atraso) : d.dias_para_vencer != null ? emDias(d.dias_para_vencer) : null;
  const sub = multi
    ? plural(d.quantidade_de_dividas, 'dívida', 'dívidas') + (d.quantidade_atrasadas ? ' · ' + plural(d.quantidade_atrasadas, 'atrasada', 'atrasadas') : '')
    : [vence ? 'vence ' + ddmm(vence) : '', d.descricao ?? ''].filter(Boolean).join(' · ') || 'sem data combinada';
  return { p, multi, sub, ...partes(d.saldo_formatado) };
}

/** A tela "Início" de `design/Me Deve Web v2.dc.html`: uma linha por pessoa (`5a`, `27a`). */
export function Inicio(p: Props) {
  const { dados } = p;
  const pessoas = dados.devedores;
  const atrasados = dados.quantidade_atrasados ?? 0;
  const emDia = dados.quantidade_em_dia ?? 0;
  const q = normalizar(p.busca);
  const visiveis = pessoas.filter((d) => {
    const atraso = d.dias_de_atraso > 0;
    const passa = p.filtro === 'todos' || (p.filtro === 'atrasados' ? atraso : !atraso);
    return passa && (!q || normalizar(d.nome).includes(q));
  });
  const chips: [Filtro, string, string | null][] = [
    ['todos', `Todos · ${atrasados + emDia}`, null],
    ['atrasados', `Atrasados · ${atrasados}`, 'var(--cor-erro)'],
    ['emdia', `Em dia · ${emDia}`, 'var(--cor-texto-secundario)'],
  ];
  const quitados = (
    <button type="button" className={p.estreita ? 'inicio__quitados-estreito' : 'inicio__quitados'} onClick={p.irQuitados}>
      Quitados · {dados.quantidade_quitados} →
    </button>
  );

  if (!pessoas.length) {
    return (
      <div className="inicio__conta-nova">
        <span aria-hidden="true" className="icone">handshake</span>
        <h2>Ninguém te deve nada — ainda.</h2>
        <p>Anote o primeiro empréstimo: quem e quanto. O prazo é opcional. Leva uns 15 segundos.</p>
        <button type="button" onClick={p.abrirNova}>Anotar primeira dívida</button>
      </div>
    );
  }

  return (
    <div className="inicio">
      {p.estreita && (
        <>
          <div className="inicio__topo-estreito">
            <span>Quem me deve</span>
            {quitados}
          </div>
          {p.buscaAberta && <Busca valor={p.busca} mudar={p.setBusca} foco />}
        </>
      )}
      <div className="inicio__chips">
        {chips.map(([f, rotulo, ponto]) => (
          <button key={f} type="button" className="chip" aria-pressed={p.filtro === f} onClick={() => p.escolherFiltro(f)}>
            <span>
              {ponto && <span className="chip__ponto" style={{ background: ponto }} />}
              {rotulo}
            </span>
          </button>
        ))}
        {!p.estreita && quitados}
      </div>

      {visiveis.length === 0 ? (
        <div className="inicio__vazio">
          <span>{q ? 'Ninguém com esse nome' : p.filtro === 'atrasados' ? 'Ninguém atrasado' : 'Ninguém em dia'}</span>
          <span>
            {q ? 'Confira a grafia ou limpe a busca.' : p.filtro === 'atrasados' ? 'Tudo em dia. Bom sinal.' : 'Todo mundo que te deve está atrasado.'}
          </span>
        </div>
      ) : p.compacta ? (
        <div className="lista-compacta">
          {visiveis.map((d) => {
            const l = linha(d);
            return (
              <button key={d.id} type="button" className="lista-compacta__linha" aria-current={d.id === p.selecionado} onClick={() => p.abrir(d.id)}>
                <span className="avatar" data-atraso={l.p.atraso}>{d.inicial}</span>
                <span className="lista-compacta__meio">
                  <span className="lista__nome">{d.nome}</span>
                  <span className="lista-compacta__valores">
                    <span className="lista__valor">{l.reais}<span>{l.cent}</span></span>
                    <span className="prazo prazo--pequeno" style={{ color: l.p.cor, fontWeight: l.p.peso }}>
                      <span style={{ background: l.p.ponto }} />
                      {l.p.texto}
                    </span>
                  </span>
                  {l.multi && <span className="lista-compacta__sub">{l.sub}</span>}
                </span>
              </button>
            );
          })}
        </div>
      ) : (
        <>
          <div className="lista-larga__cabeca">
            <span />
            <span>PESSOA</span>
            <span className="lista-larga__direita">FALTA RECEBER</span>
            <span>VENCIMENTO</span>
            <span />
          </div>
          <div className="lista-larga">
            {visiveis.map((d) => {
              const l = linha(d);
              return (
                <button key={d.id} type="button" className="lista-larga__linha" aria-current={d.id === p.selecionado} onClick={() => p.abrir(d.id)}>
                  <span className="avatar" data-atraso={l.p.atraso}>{d.inicial}</span>
                  <span className="lista-larga__pessoa">
                    <span className="lista__nome">{d.nome}</span>
                    <span className="lista-larga__sub">{l.sub}</span>
                  </span>
                  <span className="lista__valor lista-larga__direita">{l.reais}<span>{l.cent}</span></span>
                  <span className="prazo" style={{ color: l.p.cor, fontWeight: l.p.peso }}>
                    <span style={{ background: l.p.ponto }} />
                    {l.p.texto}
                  </span>
                  <span aria-hidden="true" className="icone lista-larga__seta">chevron_right</span>
                </button>
              );
            })}
          </div>
        </>
      )}
    </div>
  );
}
