import { useState, type FormEvent } from 'react';
import { registrarPagamento, type Detalhe, type PagamentoRegistrado } from '../api/dados';
import { CabecaDoModal, Modal } from '../componentes/Modal';
import { dataDaApi, ddmm, iso, paraCentavos, reais } from '../formato';
import './de-fora.css';
import './inicio.css';
import './nova-divida.css';

type Props = { detalhe: Detalhe; aoAnotar: (r: PagamentoRegistrado, valor: number) => void; fechar: () => void };

/** Modal "Registrar pagamento" de `design/Me Deve Web v2.dc.html` (`1i`, `7c`, RN-081, RN-085). */
export function Pagamento({ detalhe, aoAnotar, fechar }: Props) {
  const abertas = detalhe.dividas.filter((d) => !d.quitada_em).sort((a, b) => (a.emprestado_em < b.emprestado_em ? -1 : 1));
  const multi = abertas.length > 1;
  const [valor, setValor] = useState('');
  const [alvo, setAlvo] = useState('antiga');
  const [erro, setErro] = useState('');
  const [enviando, setEnviando] = useState(false);
  const escolhida = abertas.find((d) => d.id === alvo);
  const falta = escolhida ? escolhida.saldo_centavos : detalhe.total_aberto_centavos;
  const atalhos: [string, number][] = [[`Tudo · ${reais(falta)}`, falta]];
  if (falta >= 200) atalhos.push([`Metade · ${reais(Math.round(falta / 2))}`, Math.round(falta / 2)]);
  const virgula = (c: number) => (c / 100).toFixed(2).replace('.', ',');

  async function salvar(evento: FormEvent) {
    evento.preventDefault();
    const centavos = paraCentavos(valor);
    if (centavos <= 0) return setErro('Digite quanto a pessoa pagou.');
    if (centavos > falta) return setErro(`É mais do que falta (${reais(falta)}).`);
    setEnviando(true);
    try {
      const dividaId = multi ? (alvo === 'antiga' ? null : alvo) : abertas[0].id;
      aoAnotar(await registrarPagamento(detalhe.id, { valor_centavos: centavos, pago_em: iso(new Date()), divida_id: dividaId }), centavos);
    } catch (falha) {
      setErro((falha as Error).message);
      setEnviando(false);
    }
  }

  return (
    <Modal fechar={fechar}>
      <form className="nova" onSubmit={salvar} noValidate>
        <CabecaDoModal titulo="Registrar pagamento" fechar={fechar} subtitulo={`${detalhe.nome} · falta ${reais(falta)}`} />
        <span className="nova__valor pagamento__valor" data-erro={!!erro}>
          <span>R$</span>
          <input
            value={valor}
            onChange={(e) => (setValor(e.target.value), setErro(''))}
            inputMode="decimal"
            placeholder="0,00"
            aria-label="Valor do pagamento"
            autoFocus
          />
        </span>
        {erro && <span className="erro-do-formulario pagamento__erro" role="alert">{erro}</span>}
        <div className="nova__chips">
          {atalhos.map(([rotulo, c]) => (
            <button key={rotulo} type="button" className="chip" onClick={() => (setValor(virgula(c)), setErro(''))}>
              <span>{rotulo}</span>
            </button>
          ))}
        </div>
        {multi && (
          <div className="nova__grupo">
            <span className="campo__rotulo">Abater de</span>
            <div role="radiogroup" aria-label="Abater de" className="nova__chips">
              {[['antiga', 'Mais antiga primeiro'], ...abertas.map((d) => [d.id, `${d.descricao || `Dívida de ${ddmm(dataDaApi(d.emprestado_em))}`} · ${d.saldo_formatado}`])].map(([k, rotulo]) => (
                <button key={k} type="button" role="radio" className="chip" aria-checked={alvo === k} aria-pressed={alvo === k} onClick={() => (setAlvo(k), setErro(''))}>
                  <span>{rotulo}</span>
                </button>
              ))}
            </div>
            <span className="pagamento__nota">
              {alvo === 'antiga' ? 'Abate primeiro da dívida mais antiga; se sobrar, passa pra próxima.' : 'Abate só desta dívida.'}
            </span>
          </div>
        )}
        <button type="submit" className="botao-principal nova__salvar" disabled={enviando}>
          Anotar pagamento
        </button>
      </form>
    </Modal>
  );
}
