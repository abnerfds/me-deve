import { useState } from 'react';
import { quitar, type Detalhe, type PagamentoRegistrado } from '../api/dados';
import { Modal } from '../componentes/Modal';
import { dataDaApi, ddmm } from '../formato';
import './quitar.css';

type Props = {
  detalhe: Detalhe;
  /** `'tudo'` encerra todas as dívidas abertas da pessoa; um id, só aquela. */
  alvo: string;
  aoQuitar: (r: PagamentoRegistrado) => void;
  fechar: () => void;
};

/** Modal "Marcar como quitado" de `design/Me Deve Web v2.dc.html` (`4c`). */
export function Quitar({ detalhe, alvo, aoQuitar, fechar }: Props) {
  const [erro, setErro] = useState('');
  const abertas = detalhe.dividas.filter((d) => !d.quitada_em);
  const divida = abertas.find((d) => d.id === alvo) ?? abertas[0];
  const tudo = alvo === 'tudo';
  const titulo = tudo ? 'Marcar tudo como quitado?' : 'Marcar como quitado?';
  const texto = tudo
    ? `As ${abertas.length} dívidas de ${detalhe.nome} saem de “Quem me deve” e vão pra Quitados. O que falta (${detalhe.total_aberto_formatado}) deixa de ser cobrado.`
    : `${abertas.length > 1 ? `A dívida “${divida.descricao || `Dívida de ${ddmm(dataDaApi(divida.emprestado_em))}`}” de ${detalhe.nome}` : detalhe.nome} sai de “Quem me deve” e vai pra Quitados. O que falta (${divida.saldo_formatado}) deixa de ser cobrado.`;

  async function confirmar() {
    try {
      aoQuitar(await quitar(tudo ? { devedor: detalhe.id } : { divida: divida.id }));
    } catch (falha) {
      setErro((falha as Error).message);
    }
  }

  return (
    <Modal fechar={fechar}>
      <div className="quitar">
        <h2 className="modal__titulo">{titulo}</h2>
        <p>{texto}</p>
        {erro && <span className="erro-do-formulario" role="alert">{erro}</span>}
        <div className="quitar__botoes">
          <button type="button" className="quitar__cancelar" onClick={fechar}>Cancelar</button>
          <button type="button" className="quitar__confirmar" onClick={confirmar}>
            {tudo ? 'Marcar tudo como quitado' : 'Marcar como quitado'}
          </button>
        </div>
      </div>
    </Modal>
  );
}
