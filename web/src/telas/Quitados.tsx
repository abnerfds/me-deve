import type { Devedor, ListaDeQuitados } from '../api/dados';
import { dataDaApi, ddmm, partes, plural } from '../formato';
import './quitados.css';

const MESES = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

/** A aba "Quitados" de `design/Me Deve Web v2.dc.html` (`11c`, `27e`): agrupada pelo mês da quitação. */
export function Quitados({ lista, abrir }: { lista: ListaDeQuitados; abrir: (d: Devedor) => void }) {
  const hoje = new Date();
  const grupos: { mes: string; itens: Devedor[] }[] = [];
  for (const d of lista.devedores) {
    const quando = dataDaApi(d.data_de_referencia);
    const mes = (MESES[quando.getMonth()] + (quando.getFullYear() !== hoje.getFullYear() ? ` de ${quando.getFullYear()}` : '')).toUpperCase();
    const grupo = grupos.find((g) => g.mes === mes) ?? (grupos.push({ mes, itens: [] }), grupos[grupos.length - 1]);
    grupo.itens.push(d);
  }

  return (
    <div className="quitados">
      <span className="quitados__sub">
        {lista.devedores.length
          ? `${plural(lista.quantidade_de_dividas, 'dívida quitada', 'dívidas quitadas')} · ${lista.total_pago_formatado} · toque para ver o histórico`
          : 'Nada quitado ainda.'}
      </span>
      {grupos.map((g) => (
        <div key={g.mes} className="quitados__grupo">
          <span className="quitados__mes">{g.mes}</span>
          <div className="quitados__grade">
            {g.itens.map((d) => {
              const valor = partes(d.total_emprestado_formatado || d.total_pago_formatado);
              const contexto = [d.descricao, `${d.total_pago_centavos >= d.total_emprestado_centavos ? 'Pagou tudo' : 'Quitada'} em ${ddmm(dataDaApi(d.data_de_referencia))}`]
                .filter(Boolean)
                .join(' · ');
              return (
                <button key={d.id} type="button" className="quitados__cartao" onClick={() => abrir(d)}>
                  <span className="quitados__selo"><span aria-hidden="true" className="icone">check</span></span>
                  <span className="quitados__textos">
                    <span>{d.nome}</span>
                    <span>{contexto}</span>
                  </span>
                  <span className="quitados__valor">{valor.reais}<span>{valor.cent}</span></span>
                </button>
              );
            })}
          </div>
        </div>
      ))}
    </div>
  );
}
