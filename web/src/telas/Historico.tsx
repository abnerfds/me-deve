import type { Detalhe } from '../api/dados';
import { Modal } from '../componentes/Modal';
import { dataDaApi, ddmm, ddmmaa, partes, plural, primeiro, reais } from '../formato';
import './quitados.css';

type Props = {
  detalhe: Detalhe;
  verAberto: () => void;
  compartilhar: () => void;
  novaDivida: () => void;
  fechar: () => void;
};

/** Modal "Histórico de quem quitou" de `design/Me Deve Web v2.dc.html` (`11f`). */
export function Historico({ detalhe, verAberto, compartilhar, novaDivida, fechar }: Props) {
  const quitadas = detalhe.dividas.filter((d) => d.quitada_em).sort((a, b) => (a.quitada_em! < b.quitada_em! ? 1 : -1));
  const aindaDeve = detalhe.dividas.some((d) => !d.quitada_em);
  const sub =
    quitadas.length === 1
      ? `Quitou em ${ddmmaa(quitadas[0].quitada_em!)}`
      : `${plural(quitadas.length, 'dívida quitada', 'dívidas quitadas')} · ${reais(quitadas.reduce((t, d) => t + d.valor_centavos, 0))}`;

  return (
    <Modal fechar={fechar}>
      <div className="historico">
        <div className="historico__cabeca">
          <span className="historico__selo"><span aria-hidden="true" className="icone">check</span></span>
          <span className="historico__quem">
            <span>{detalhe.nome}</span>
            <span>{sub}</span>
          </span>
          <button type="button" className="modal__fechar" aria-label="Fechar" onClick={fechar}>
            <span aria-hidden="true" className="icone">close</span>
          </button>
        </div>
        <div className="historico__lista">
          <div className="historico__titulo">DÍVIDAS QUITADAS</div>
          {quitadas.map((d) => {
            const v = partes(d.valor_formatado);
            const pagos = d.pagamentos.filter((p) => !p.desfeito).sort((a, b) => (a.pago_em < b.pago_em ? -1 : 1));
            return (
              <div key={d.id} className="historico__divida">
                <div className="historico__linha">
                  <span>{d.descricao || `Dívida de ${ddmm(dataDaApi(d.emprestado_em))}`}</span>
                  <span className="historico__valor">{v.reais}<span>{v.cent}</span></span>
                </div>
                <span className="historico__sub">
                  Emprestei em {ddmmaa(d.emprestado_em)} · quitada em {ddmmaa(d.quitada_em!)} · {plural(pagos.length, 'pagamento', 'pagamentos')}
                </span>
                {pagos.map((p) => (
                  <span key={p.id} className="historico__pago">
                    <span>+{p.valor_formatado}</span>
                    <span>{ddmmaa(p.pago_em)}</span>
                  </span>
                ))}
              </div>
            );
          })}
        </div>
        {aindaDeve && (
          <button type="button" className="historico__aberto" onClick={verAberto}>
            <span>{primeiro(detalhe.nome)} ainda te deve {detalhe.total_aberto_formatado} em outra dívida. Ver o que está em aberto</span>
            <span aria-hidden="true" className="icone">chevron_right</span>
          </button>
        )}
        <div className="historico__acoes">
          <button type="button" className="historico__compartilhar" onClick={compartilhar}>
            <span aria-hidden="true" className="icone">ios_share</span>Compartilhar histórico
          </button>
          <span className="historico__nota">Sai um PDF só com as dívidas de {detalhe.nome}, pronto pra mandar.</span>
          {!aindaDeve && (
            <button type="button" className="historico__nova" onClick={novaDivida}>Emprestou de novo? Anotar nova dívida</button>
          )}
        </div>
      </div>
    </Modal>
  );
}
