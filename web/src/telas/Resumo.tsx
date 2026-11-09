import { useState } from 'react';
import type { Extrato } from '../api/dados';
import { dataDaApi, ddmm, partes, plural } from '../formato';
import './inicio.css';
import './resumo.css';

const MES = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
const CURTO = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];

type Props = {
  extrato: Extrato;
  /** Na larga o total mora na barra lateral; aqui ele aparece nas outras. */
  comTotal: boolean;
  verAtrasados: () => void;
  /** O movimento de quem ainda deve abre o painel; o de quem quitou, o histórico. */
  abrir: (devedorId: string) => void;
  abrirNova: () => void;
};

/** A aba "Resumo" de `design/Me Deve Web v2.dc.html` (`45b`): os seis meses, as barras e o extrato. */
export function Resumo({ extrato, comTotal, verAtrasados, abrir, abrirNova }: Props) {
  const ano = new Date().getFullYear();
  const meses = [...extrato.meses].sort((a, b) => a.ano - b.ano || a.mes - b.mes).slice(-6);
  const [sel, setSel] = useState(meses.length - 1);
  // Sem movimento nenhum não há mês (`45k`): o mesmo convite do Início.
  if (!meses.length) {
    return (
      <div className="inicio__conta-nova">
        <span aria-hidden="true" className="icone">handshake</span>
        <h2>Ninguém te deve nada — ainda.</h2>
        <p>Anote o primeiro empréstimo: quem e quanto. O prazo é opcional. Leva uns 15 segundos.</p>
        <button type="button" onClick={abrirNova}>Anotar primeira dívida</button>
      </div>
    );
  }
  const nome = (m: (typeof meses)[number]) => MES[m.mes - 1] + (m.ano !== ano ? ` de ${m.ano}` : '');
  const maior = Math.max(...meses.map((m) => m.recebido_centavos), 1);
  const atual = meses[sel];
  const total = partes(extrato.total_aberto_formatado);

  return (
    <div className="resumo">
      {comTotal && (
        <div>
          <div className="resumo__rotulo">Ainda tenho a receber</div>
          <div className="resumo__total">{total.reais}<span>{total.cent}</span></div>
          {extrato.devedores_atrasados > 0 && (
            <button type="button" className="resumo__atraso" onClick={verAtrasados}>
              <span />
              <span>{extrato.total_atrasado_formatado} atrasados com {plural(extrato.devedores_atrasados, 'pessoa', 'pessoas')}</span>
            </button>
          )}
        </div>
      )}
      <div className="resumo__colunas">
        <section aria-label="Mês" className="resumo__mes">
          <div className="resumo__chips">
            {meses.map((m, i) => (
              <button key={`${m.ano}-${m.mes}`} type="button" className="chip" aria-pressed={i === sel} onClick={() => setSel(i)}>
                <span>{CURTO[m.mes - 1] + (m.ano !== ano ? ` ${String(m.ano).slice(2)}` : '')}</span>
              </button>
            ))}
          </div>
          <div className="resumo__titulo-grafico">Recebi por mês</div>
          <div className="resumo__barras">
            {meses.map((m, i) => (
              <button key={`${m.ano}-${m.mes}`} type="button" aria-label={`Recebi em ${nome(m)}: ${m.recebido_formatado}`} onClick={() => setSel(i)}>
                {i === sel && <span className="resumo__valor-da-barra">{m.recebido_formatado}</span>}
                <span
                  className="resumo__barra"
                  data-escolhida={i === sel}
                  style={{ height: m.recebido_centavos > 0 ? `${Math.max(4, Math.round((m.recebido_centavos / maior) * 130))}px` : '0px' }}
                />
              </button>
            ))}
          </div>
          <div className="resumo__rotulos">
            {meses.map((m, i) => (
              <span key={`${m.ano}-${m.mes}`} data-escolhido={i === sel}>{CURTO[m.mes - 1]}</span>
            ))}
          </div>
          <div className="resumo__rotulo resumo__rotulo--recebi">Recebi em {nome(atual)}</div>
          <div className="resumo__recebi">{partes(atual.recebido_formatado).reais}<span>{partes(atual.recebido_formatado).cent}</span></div>
          <div className="resumo__rotulo resumo__rotulo--emprestei">Emprestei em {nome(atual)}</div>
          <div className="resumo__emprestei">{partes(atual.emprestado_formatado).reais}<span>{partes(atual.emprestado_formatado).cent}</span></div>
          <div className="resumo__contagem">
            {plural(atual.pagamentos, 'pagamento', 'pagamentos')} · {plural(atual.dividas_novas, 'dívida nova', 'dívidas novas')}
          </div>
        </section>
        <section aria-label="Extrato" className="resumo__extrato">
          {meses
            .slice(0, sel + 1)
            .reverse()
            .filter((m, i) => i === 0 || m.movimentos.length)
            .map((m, i) => (
              <div key={`${m.ano}-${m.mes}`}>
                {i > 0 && (
                  <div className="resumo__cabeca-do-mes">
                    <div>{nome(m)[0].toUpperCase() + nome(m).slice(1)}</div>
                    <div>Recebi {m.recebido_formatado} · emprestei {m.emprestado_formatado}</div>
                  </div>
                )}
                {m.movimentos.map((e, j) => {
                  const v = partes(e.valor_formatado);
                  return (
                    <button key={`${e.devedor_id}-${e.data}-${j}`} type="button" className="resumo__movimento" onClick={() => abrir(e.devedor_id)}>
                      <span className="resumo__data">{ddmm(dataDaApi(e.data))}</span>
                      <span className="resumo__meio">
                        <span>
                          <span>{e.nome}</span>
                          <span data-pagamento={e.pagamento}>{(e.pagamento ? '+' : '') + v.reais}<span>{v.cent}</span></span>
                        </span>
                        <span data-pagamento={e.pagamento}>
                          {e.pagamento ? (e.quitou ? 'Pagou tudo' : 'Pagou parte') : `Emprestei · ${e.vence_em ? `vence ${ddmm(dataDaApi(e.vence_em))}` : 'sem prazo'}`}
                        </span>
                      </span>
                    </button>
                  );
                })}
                {!m.movimentos.length && <div className="resumo__vazio">Nada anotado neste mês.</div>}
              </div>
            ))}
        </section>
      </div>
    </div>
  );
}
