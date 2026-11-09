import { useEffect, useState } from 'react';
import { exportarDados, previaDaExportacao, type Arquivo, type Recorte } from '../api/dados';
import { baixar } from '../baixar';
import { CabecaDoModal, Modal } from '../componentes/Modal';
import { iso, plural } from '../formato';
import './ajustes.css';
import './inicio.css';
import './nova-divida.css';

/** Quem pode entrar no arquivo: quem deve e quem já quitou. */
export type PessoaExportavel = { id: string; nome: string; info: string };

type Props = {
  pessoas: PessoaExportavel[];
  pro: boolean;
  /** "Compartilhar histórico" abre já com a pessoa escolhida e o PDF (`11f`). */
  inicial?: { formato: 'csv' | 'pdf'; pessoas: string[] };
  assinar: () => void;
  fechar: () => void;
};

const PERIODOS: [Recorte['periodo'], string][] = [['tudo', 'Tudo'], ['mes', 'Este mês'], ['ano', String(new Date().getFullYear())], ['datas', 'Escolher datas']];

/** Modais "Exportar dados" e "Arquivo pronto" de `design/Me Deve Web v2.dc.html` (`25b`). */
export function Exportar({ pessoas, pro, inicial, assinar, fechar }: Props) {
  const [formato, setFormato] = useState<'csv' | 'pdf'>(inicial?.formato ?? 'csv');
  const [periodo, setPeriodo] = useState<Recorte['periodo']>('tudo');
  const [de, setDe] = useState('');
  const [ate, setAte] = useState('');
  const [escolhendo, setEscolhendo] = useState(!!inicial);
  const [marcadas, setMarcadas] = useState<string[]>(inicial?.pessoas ?? []);
  const [previa, setPrevia] = useState('');
  const [vazio, setVazio] = useState(true);
  const [pronto, setPronto] = useState<Arquivo | null>(null);
  const [erro, setErro] = useState('');
  const hoje = iso(new Date());
  const csv = formato === 'csv';
  const erroDatas = periodo !== 'datas' ? '' : !de || !ate ? 'Escolha as duas datas.' : ate < de ? 'A data final não pode ser antes da inicial.' : '';
  const recorte: Recorte = { periodo, de, ate, pessoas: escolhendo ? marcadas : [] };

  useEffect(() => {
    // Escolher pessoas sem marcar ninguém não é "todo mundo": não sai nada.
    if (erroDatas || (escolhendo && !marcadas.length)) {
      setVazio(true);
      return setPrevia(erroDatas || 'Nada pra exportar nesse recorte. Troque o período ou as pessoas.');
    }
    let vivo = true;
    previaDaExportacao(recorte).then(
      (p) => {
        if (!vivo) return;
        setVazio(!p.dividas);
        setPrevia(
          !p.dividas
            ? 'Nada pra exportar nesse recorte. Troque o período ou as pessoas.'
            : csv
              ? `Vai sair 1 planilha com ${plural(p.dividas, 'dívida', 'dívidas')} e ${plural(p.pagamentos, 'pagamento', 'pagamentos')}, de ${plural(p.pessoas, 'pessoa', 'pessoas')} — nome, valor, data, o que foi pago, o que falta e sua observação.`
              : `Vai sair 1 relatório em PDF com ${plural(p.dividas, 'dívida', 'dívidas')} e ${plural(p.pagamentos, 'pagamento', 'pagamentos')}, de ${plural(p.pessoas, 'pessoa', 'pessoas')} — pronto pra imprimir ou mandar.`,
        );
      },
      (e: Error) => vivo && (setVazio(true), setPrevia(e.message)),
    );
    return () => void (vivo = false);
  }, [formato, periodo, de, ate, escolhendo, marcadas, erroDatas]);

  async function gerar() {
    if (vazio) return;
    try {
      const arquivo = await exportarDados(formato, recorte);
      baixar(arquivo);
      setPronto(arquivo);
    } catch (falha) {
      setErro((falha as Error).message);
    }
  }

  if (pronto) {
    return (
      <Modal fechar={fechar}>
        <div className="arquivo">
          <CabecaDoModal titulo={csv ? 'Planilha pronta' : 'Relatório pronto'} fechar={fechar} />
          <div className="arquivo__cartao">
            <span className="arquivo__selo">{csv ? 'CSV' : 'PDF'}</span>
            <span>
              <span>{pronto.nome}</span>
              <span>{pronto.resumo}</span>
            </span>
          </div>
          <span className="arquivo__nota">O download começou. O arquivo fica no seu computador — a gente não envia pra ninguém.</span>
          <div className="assinar__botoes">
            <button type="button" className="arquivo__de-novo" onClick={() => baixar(pronto)}>Baixar de novo</button>
            <button type="button" onClick={fechar}>Pronto</button>
          </div>
        </div>
      </Modal>
    );
  }

  const radio = (ativo: boolean, rotulo: string, escolher: () => void) => (
    <button key={rotulo} type="button" role="radio" className="chip" aria-checked={ativo} aria-pressed={ativo} onClick={escolher}>
      <span>{rotulo}</span>
    </button>
  );

  return (
    <Modal fechar={fechar}>
      <div className="exportar">
        <CabecaDoModal titulo="Exportar dados" fechar={fechar} />
        <div className="exportar__grupo">
          <span className="exportar__rotulo">Formato</span>
          <div role="radiogroup" aria-label="Formato" className="exportar__formatos">
            {([['csv', 'Planilha CSV', 'Abre no Excel e no Google Planilhas', 'table_view'], ['pdf', 'Relatório PDF', 'Pronto pra imprimir ou mandar', 'picture_as_pdf']] as const).map(([k, rotulo, desc, icone]) => (
              <button key={k} type="button" role="radio" aria-checked={formato === k} onClick={() => setFormato(k)}>
                <span><span aria-hidden="true" className="icone">{icone}</span>{rotulo}</span>
                <span>{desc}</span>
              </button>
            ))}
          </div>
        </div>
        <div className="exportar__grupo">
          <span className="exportar__rotulo">Período</span>
          <div role="radiogroup" aria-label="Período" className="nova__chips">
            {PERIODOS.map(([k, rotulo]) => radio(periodo === k, rotulo, () => setPeriodo(k)))}
          </div>
          {periodo === 'datas' && (
            <>
              <div className="exportar__datas">
                <label><span>De</span><input type="date" value={de} onChange={(e) => setDe(e.target.value)} max={hoje} /></label>
                <label><span>Até</span><input type="date" value={ate} onChange={(e) => setAte(e.target.value)} max={hoje} /></label>
              </div>
              {erroDatas && <span className="erro-do-formulario">{erroDatas}</span>}
            </>
          )}
        </div>
        <div className="exportar__grupo">
          <span className="exportar__rotulo">Quem</span>
          <div role="radiogroup" aria-label="Quem" className="nova__chips">
            {radio(!escolhendo, 'Todo mundo', () => setEscolhendo(false))}
            {radio(escolhendo, escolhendo && marcadas.length ? `Escolher pessoas · ${marcadas.length}` : 'Escolher pessoas', () => setEscolhendo(true))}
          </div>
          {escolhendo && (
            <div className="exportar__pessoas">
              {pessoas.map((p) => {
                const marcada = marcadas.includes(p.id);
                return (
                  <button key={p.id} type="button" role="checkbox" aria-checked={marcada} onClick={() => setMarcadas((m) => (marcada ? m.filter((x) => x !== p.id) : [...m, p.id]))}>
                    <span aria-hidden="true" className="icone" data-cheio={marcada} data-marcada={marcada}>{marcada ? 'check_box' : 'check_box_outline_blank'}</span>
                    <span>{p.nome}</span>
                    <span>{p.info}</span>
                  </button>
                );
              })}
            </div>
          )}
        </div>
        <div aria-live="polite" className="nova__resumo">
          <span>PRÉVIA</span>
          <span>{previa}</span>
        </div>
        {erro && <span className="erro-do-formulario" role="alert">{erro}</span>}
        {pro ? (
          <button type="button" className="exportar__gerar" aria-disabled={vazio} onClick={gerar}>
            {csv ? 'Gerar planilha' : 'Gerar relatório'}
          </button>
        ) : (
          <div className="exportar__pro">
            <span><span aria-hidden="true" className="icone">lock</span>Exportar é do Me Deve Pro</span>
            <span>A prévia acima é exatamente o que sairia. A assinatura é feita no app do celular — assinou lá, o botão de gerar aparece aqui.</span>
            <button type="button" onClick={assinar}>Como assinar o Pro</button>
          </div>
        )}
      </div>
    </Modal>
  );
}
