import { useState, type FormEvent } from 'react';
import { apagarDivida, renomearDevedor, type Detalhe, type Divida } from '../api/dados';
import { Modal } from '../componentes/Modal';
import { normalizar, plural } from '../formato';
import './de-fora.css';
import './mais-acoes.css';
import './quitar.css';

export type AcaoDoMenu = 'renomear' | 'quitar' | 'mostrar-dividas' | 'editar' | 'apagar';

type Item = [AcaoDoMenu, string, string, string];

/** Modal "Mais ações" (`4e`): o que dá pra fazer com a pessoa, por baixo do ⋯ do painel. */
export function Menu({ detalhe, escolher, fechar }: { detalhe: Detalhe; escolher: (a: AcaoDoMenu) => void; fechar: () => void }) {
  const abertas = detalhe.dividas.filter((d) => !d.quitada_em);
  const renomear: Item = ['renomear', 'badge', 'Renomear pessoa', 'corrige o nome em todas as dívidas dela'];
  const itens: Item[] =
    abertas.length > 1
      ? [
          renomear,
          ['quitar', 'task_alt', 'Marcar tudo como quitado', `encerra as ${abertas.length} dívidas com o que já foi pago`],
          ['mostrar-dividas', 'touch_app', 'Editar ou apagar uma dívida', 'toque na dívida, no detalhe'],
        ]
      : [
          ['editar', 'edit', 'Editar dívida', 'valor, datas, observação e pagamentos'],
          ['quitar', 'task_alt', 'Marcar como quitada', 'encerra com o que já foi pago'],
          renomear,
          ['apagar', 'delete', 'Apagar dívida', 'pede confirmação · não tem volta'],
        ];
  return (
    <Modal fechar={fechar}>
      <div className="menu">
        <div className="menu__cabeca">
          <span className="menu__inicial">{detalhe.inicial}</span>
          <span className="menu__quem">
            <span>{detalhe.nome}</span>
            <span>deve {detalhe.total_aberto_formatado}</span>
          </span>
          <button type="button" className="modal__fechar" aria-label="Fechar" onClick={fechar}>
            <span aria-hidden="true" className="icone">close</span>
          </button>
        </div>
        {itens.map(([acao, icone, titulo, desc]) => (
          <button key={acao} type="button" className="menu__item" data-perigo={acao === 'apagar'} onClick={() => escolher(acao)}>
            <span aria-hidden="true" className="icone">{icone}</span>
            <span>
              <span>{titulo}</span>
              <span>{desc}</span>
            </span>
          </button>
        ))}
      </div>
    </Modal>
  );
}

type PropsRenomear = { detalhe: Detalhe; outrosNomes: string[]; aoRenomear: (d: Detalhe) => void; fechar: () => void };

/** Modal "Renomear pessoa" (`4e`). */
export function Renomear({ detalhe, outrosNomes, aoRenomear, fechar }: PropsRenomear) {
  const [novo, setNovo] = useState(detalhe.nome);
  const [erro, setErro] = useState('');

  async function salvar(evento: FormEvent) {
    evento.preventDefault();
    const nome = novo.trim().replace(/\s+/g, ' ');
    if (!nome) return setErro('Escreva o nome.');
    if (nome === detalhe.nome) return fechar();
    const outro = outrosNomes.find((n) => n !== detalhe.nome && normalizar(n) === normalizar(nome));
    if (outro) return setErro(`Já tem alguém chamado ${outro}. Pra juntar as dívidas, use “Trocar” em Editar dívida.`);
    try {
      aoRenomear(await renomearDevedor(detalhe.id, nome));
    } catch (falha) {
      setErro((falha as Error).message);
    }
  }

  return (
    <Modal fechar={fechar}>
      <form className="quitar" onSubmit={salvar} noValidate>
        <h2 className="modal__titulo">Renomear pessoa</h2>
        <p className="renomear__texto">
          Corrige o nome em todas as dívidas de {detalhe.nome} — {plural(detalhe.dividas.length, 'dívida', 'dívidas')}, contando as quitadas.
        </p>
        <input
          className="campo__entrada"
          value={novo}
          onChange={(e) => (setNovo(e.target.value), setErro(''))}
          aria-label="Novo nome"
          aria-invalid={!!erro}
          autoFocus
        />
        {erro && <span className="erro-do-formulario" role="alert">{erro}</span>}
        <div className="quitar__botoes">
          <button type="button" className="quitar__cancelar" onClick={fechar}>Cancelar</button>
          <button type="submit" className="quitar__confirmar">Renomear</button>
        </div>
      </form>
    </Modal>
  );
}

type PropsApagar = { divida: Divida; pessoa: string; aoApagar: () => void; fechar: () => void };

/** Modal "Apagar dívida" (`4c`, RN-123): diz o que se perde, porque não tem volta. */
export function Apagar({ divida, pessoa, aoApagar, fechar }: PropsApagar) {
  const [erro, setErro] = useState('');
  const pagos = divida.pagamentos.filter((p) => !p.desfeito).length;
  const texto =
    `Isso apaga a dívida de ${divida.valor_formatado} de ${pessoa}` +
    (divida.descricao ? ` (${divida.descricao.toLowerCase()})` : '') +
    (pagos ? ` e ${plural(pagos, 'pagamento registrado', 'pagamentos registrados')}` : '') +
    '. Não dá pra desfazer.';

  async function confirmar() {
    try {
      await apagarDivida(divida.id);
      aoApagar();
    } catch (falha) {
      setErro((falha as Error).message);
    }
  }

  return (
    <Modal fechar={fechar}>
      <div className="quitar">
        <h2 className="modal__titulo">Apagar esta dívida?</h2>
        <p>{texto}</p>
        {erro && <span className="erro-do-formulario" role="alert">{erro}</span>}
        <div className="quitar__botoes">
          <button type="button" className="quitar__cancelar" onClick={fechar}>Cancelar</button>
          <button type="button" className="quitar__confirmar apagar__confirmar" onClick={confirmar}>Apagar dívida</button>
        </div>
      </div>
    </Modal>
  );
}
