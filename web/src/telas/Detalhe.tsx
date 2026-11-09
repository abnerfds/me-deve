import type { Detalhe as DadosDoDetalhe, Divida } from '../api/dados';
import { dataDaApi, ddmm, diasAte, partes, plural, prazo } from '../formato';
import './detalhe.css';

type Props = {
  detalhe: DadosDoDetalhe;
  /** Quais dívidas estão abertas na lista do painel — o menu ⋯ também abre uma. */
  abertas: Record<string, boolean>;
  alternar: (id: string) => void;
  fechar: () => void;
  abrirMenu: () => void;
  registrarPagamento: () => void;
  quitar: () => void;
  cobrar: () => void;
  editar: (divida: Divida) => void;
  apagar: (divida: Divida) => void;
};

/** O prazo de uma dívida aberta, a partir das datas que a API devolve. */
function prazoDa(d: Divida) {
  return prazo(d.dias_de_atraso, d.vence_em ? diasAte(dataDaApi(d.vence_em)) : null);
}

const tituloDa = (d: Divida) => d.descricao || `Dívida de ${ddmm(dataDaApi(d.emprestado_em))}`;

/** Pagamentos que valem, do mais novo para o mais velho. O desfeito não aparece (RN-032). */
const validos = (d: Divida) =>
  d.pagamentos.filter((p) => !p.desfeito).sort((a, b) => (a.pago_em < b.pago_em ? 1 : -1));

function Pagamentos({ divida, pequeno }: { divida: Divida; pequeno?: boolean }) {
  return validos(divida).map((p) => {
    const v = partes(p.valor_formatado);
    return (
      <div key={p.id} className={pequeno ? 'detalhe__pagamento detalhe__pagamento--pequeno' : 'detalhe__pagamento'}>
        <span className="detalhe__mais">+{v.reais}<span>{v.cent}</span></span>
        <span className="detalhe__quando">{ddmm(dataDaApi(p.pago_em))}</span>
      </div>
    );
  });
}

/** Painel "Detalhe" de `design/Me Deve Web v2.dc.html` (`1h`, `7b`). */
export function Detalhe({ detalhe, abertas, alternar, fechar, abrirMenu, registrarPagamento, quitar, cobrar, editar, apagar }: Props) {
  const dividas = detalhe.dividas.filter((d) => !d.quitada_em).sort((a, b) => (a.emprestado_em < b.emprestado_em ? -1 : 1));
  const multi = dividas.length > 1;
  const d0 = dividas[0];
  const p0 = prazoDa(d0);
  const nAtrasadas = dividas.filter((d) => d.dias_de_atraso > 0).length;
  const atraso = nAtrasadas > 0;
  const pago = detalhe.total_pago_centavos > 0;

  const status = multi
    ? `${plural(dividas.length, 'dívida', 'dívidas')} · ${nAtrasadas ? plural(nAtrasadas, 'atrasada', 'atrasadas') : 'em dia'}`
    : p0.atraso
      ? `Atrasado ${p0.texto === 'ontem' ? 'desde ontem' : p0.texto}`
      : p0.texto[0].toUpperCase() + p0.texto.slice(1);
  const corStatus = multi ? (atraso ? 'var(--cor-erro)' : 'var(--cor-texto-secundario)') : p0.cor;
  const falta = partes(detalhe.total_aberto_formatado);
  const metas = multi
    ? [['Emprestei no total', detalhe.total_emprestado_formatado], ['Primeiro empréstimo', ddmm(dataDaApi(d0.emprestado_em))]]
    : [['Vence', d0.vence_em ? ddmm(dataDaApi(d0.vence_em)) : 'Sem prazo'], ['Emprestei em', ddmm(dataDaApi(d0.emprestado_em))]];
  const pagos = validos(d0).length;

  return (
    <div className="detalhe">
      <div className="detalhe__cabeca">
        <span className="detalhe__avatar" data-atraso={atraso}>{detalhe.inicial}</span>
        <div className="detalhe__quem">
          <div className="detalhe__nome">{detalhe.nome}</div>
          <div className="detalhe__status" style={{ color: corStatus }}>
            <span style={{ background: multi ? corStatus : p0.ponto }} />
            {status}
          </div>
        </div>
        <button type="button" className="detalhe__menu" aria-label="Mais ações" onClick={abrirMenu}>
          <span aria-hidden="true" className="icone">more_horiz</span>
        </button>
        <button type="button" className="detalhe__fechar" aria-label="Fechar" onClick={fechar}>
          <span aria-hidden="true" className="icone">close</span>
        </button>
      </div>

      <div className="detalhe__cartao">
        <div className="detalhe__rotulo">{multi ? 'Falta receber no total' : 'Falta receber'}</div>
        <div className="detalhe__falta">{falta.reais}<span>{falta.cent}</span></div>
        <div className="detalhe__barra"><div style={{ width: `${detalhe.percentual_pago}%` }} /></div>
        <div className="detalhe__progresso">
          {pago
            ? `Recebi ${detalhe.total_pago_formatado} de ${detalhe.total_emprestado_formatado}${multi ? ' emprestados' : ''}`
            : `Emprestei ${detalhe.total_emprestado_formatado} · nada pago ainda`}
        </div>
        <div className="detalhe__metas">
          {metas.map(([rotulo, valor]) => (
            <div key={rotulo}>
              <div className="detalhe__meta-rotulo">{rotulo}</div>
              <div className="detalhe__meta">{valor}</div>
            </div>
          ))}
        </div>
      </div>

      {!multi && d0.descricao && (
        <div className="detalhe__obs">
          <span aria-hidden="true" className="icone">sticky_note_2</span>
          <span>{d0.descricao}</span>
        </div>
      )}

      {multi ? (
        <div className="detalhe__secao">
          <div className="detalhe__titulo-da-secao"><span>DÍVIDAS</span><span>{dividas.length}</span></div>
          {dividas.map((d) => {
            const p = prazoDa(d);
            const aberta = !!abertas[d.id];
            const v = partes(d.saldo_formatado);
            const vence = d.vence_em ? (p.atraso ? ' · era pra ' : ' · até ') + ddmm(dataDaApi(d.vence_em)) : '';
            return (
              <div key={d.id} className="detalhe__divida">
                <button type="button" className="detalhe__alternar" aria-expanded={aberta} onClick={() => alternar(d.id)}>
                  <span className="detalhe__divida-textos">
                    <span className="detalhe__divida-titulo">{tituloDa(d)}</span>
                    <span className="detalhe__divida-sub">Emprestei {d.valor_formatado} em {ddmm(dataDaApi(d.emprestado_em))}{vence}</span>
                  </span>
                  <span className="detalhe__divida-valores">
                    <span className="detalhe__divida-valor">{v.reais}<span>{v.cent}</span></span>
                    <span className="detalhe__divida-prazo" style={{ color: p.cor, fontWeight: p.peso }}>
                      <span style={{ background: p.ponto }} />
                      {p.atraso ? `atrasada ${p.texto}` : p.texto}
                    </span>
                  </span>
                  <span aria-hidden="true" className="icone detalhe__seta">{aberta ? 'expand_less' : 'expand_more'}</span>
                </button>
                {aberta && (
                  <div className="detalhe__dentro">
                    <Pagamentos divida={d} pequeno />
                    {!validos(d).length && <span className="detalhe__nenhum detalhe__nenhum--pequeno">Nenhum pagamento nesta dívida.</span>}
                    <div className="detalhe__acoes-da-divida">
                      <button type="button" className="detalhe__editar" onClick={() => editar(d)}>
                        <span aria-hidden="true" className="icone">edit</span>Editar
                      </button>
                      <button type="button" className="detalhe__apagar" onClick={() => apagar(d)}>
                        <span aria-hidden="true" className="icone">delete</span>Apagar
                      </button>
                    </div>
                  </div>
                )}
              </div>
            );
          })}
          <span className="detalhe__dica">Toque numa dívida para ver os pagamentos, editar ou apagar.</span>
        </div>
      ) : (
        <div className="detalhe__secao">
          <div className="detalhe__titulo-da-secao"><span>PAGAMENTOS</span><span>{pagos || ''}</span></div>
          <Pagamentos divida={d0} />
          {!pagos && <span className="detalhe__nenhum">Nenhum pagamento ainda.</span>}
        </div>
      )}

      <div className="detalhe__acoes">
        <button type="button" className="detalhe__pagar" onClick={registrarPagamento}>Registrar pagamento</button>
        <button type="button" className="detalhe__cobrar" onClick={cobrar}>
          <span aria-hidden="true" className="icone" data-cheio="true">chat</span>Cobrar pelo WhatsApp
        </button>
        <button type="button" className="detalhe__quitar" onClick={quitar}>
          {multi ? 'Marcar tudo como quitado' : 'Marcar como quitado'}
        </button>
      </div>
    </div>
  );
}
