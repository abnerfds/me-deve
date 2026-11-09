import { useState, type FormEvent } from 'react';
import {
  apagarPagamento,
  editarDivida,
  editarPagamento,
  registrarPagamento,
  type Devedor,
  type Divida,
  type DividaEditada,
} from '../api/dados';
import { CabecaDoModal, Modal } from '../componentes/Modal';
import { ddmmaa, emDias, iso, normalizar, paraCentavos, partes, plural, reais } from '../formato';
import './de-fora.css';
import './editar.css';
import './nova-divida.css';

type Pago = { id: string; centavos: number; data: string; novo?: boolean };
type Linha = { id: string; valor: string; data: string; erro: string };
type Erros = Partial<Record<'pessoa' | 'valor' | 'criado' | 'vence' | 'geral', string>>;

type Props = {
  divida: Divida;
  devedor: { id: string; nome: string };
  /** Para quem a dívida pode ir em "Trocar" (RN-111: só quem já está na lista). */
  pessoas: Devedor[];
  aoSalvar: (r: DividaEditada, destino: string) => void;
  apagar: () => void;
  fechar: () => void;
};

const virgula = (c: number) => (c / 100).toFixed(2).replace('.', ',');

/** Modal "Editar dívida" de `design/Me Deve Web v2.dc.html` (`11d`, RN-110 a RN-115). */
export function Editar({ divida, devedor, pessoas, aoSalvar, apagar, fechar }: Props) {
  const hoje = iso(new Date());
  const originais = divida.pagamentos.filter((p) => !p.desfeito).map((p) => ({ id: p.id, centavos: p.valor_centavos, data: p.pago_em }));
  const [trocando, setTrocando] = useState(false);
  const [pessoa, setPessoa] = useState(devedor.nome);
  const [valor, setValor] = useState(virgula(divida.valor_centavos));
  const [criado, setCriado] = useState(divida.emprestado_em);
  const [vence, setVence] = useState(divida.vence_em ?? '');
  const [prazoAberto, setPrazoAberto] = useState(!!divida.vence_em);
  const [obs, setObs] = useState(divida.descricao ?? '');
  const [pagos, setPagos] = useState<Pago[]>(originais);
  const [linha, setLinha] = useState<Linha | null>(null);
  const [erros, setErros] = useState<Erros>({});
  const [enviando, setEnviando] = useState(false);

  const total = paraCentavos(valor);
  const pago = pagos.reduce((t, p) => t + p.centavos, 0);
  const alvo = normalizar(pessoa);
  const outra = pessoas.find((p) => normalizar(p.nome) === alvo && p.id !== devedor.id);
  const sugestoes = trocando && alvo
    ? pessoas.filter((p) => p.id !== devedor.id && normalizar(p.nome) !== alvo && (normalizar(p.nome).split(' ').some((w) => w.startsWith(alvo)) || normalizar(p.nome).startsWith(alvo))).slice(0, 3)
    : [];
  const nota = !alvo
    ? 'Escreva o nome de quem pegou emprestado.'
    : alvo === normalizar(devedor.nome)
      ? `Continua com ${devedor.nome}. Pra corrigir só a grafia do nome em todas as dívidas, use “Renomear pessoa” no menu ⋯.`
      : outra
        ? `A dívida passa pra ${outra.nome} e entra junto com as que já estão lá.`
        : 'Escolha alguém da sua lista.';
  const limpar = (campo: keyof Erros) => setErros((e) => ({ ...e, [campo]: '', geral: '' }));

  /** Confere a linha de pagamento aberta e a guarda na lista. Devolve a lista nova, ou null se
   *  tiver erro — quem salva usa essa lista, e não o estado, que só muda no próximo render. */
  function confirmarLinha(): Pago[] | null {
    if (!linha) return pagos;
    const v = paraCentavos(linha.valor);
    const outros = pagos.filter((p) => p.id !== linha.id).reduce((t, p) => t + p.centavos, 0);
    const erro = !(v > 0)
      ? 'Digite o valor pago.'
      : !linha.data
        ? 'Escolha a data do pagamento.'
        : linha.data > hoje
          ? 'A data não pode estar no futuro.'
          : linha.data < criado
            ? 'O pagamento não pode ser antes do empréstimo.'
            : total > 0 && outros + v > total
              ? `Passa do valor da dívida (${reais(total)}).`
              : '';
    if (erro) return setLinha({ ...linha, erro }), null;
    const guardado = { id: linha.id, centavos: v, data: linha.data, novo: linha.id.startsWith('novo') };
    const lista = pagos.some((p) => p.id === linha.id) ? pagos.map((p) => (p.id === linha.id ? guardado : p)) : [guardado, ...pagos];
    setPagos(lista);
    setLinha(null);
    return lista;
  }

  const abrirLinha = (l: Linha) => confirmarLinha() && setLinha(l);

  async function salvar(evento: FormEvent) {
    evento.preventDefault();
    const lista = confirmarLinha();
    if (!lista) return;
    const recebido = lista.reduce((t, p) => t + p.centavos, 0);
    const achados: Erros = {
      pessoa: !pessoa.trim() ? 'Escreva o nome de quem pegou emprestado.' : trocando && alvo !== normalizar(devedor.nome) && !outra ? 'Escolha alguém da sua lista.' : '',
      valor: !(total > 0) ? 'Digite um valor maior que zero.' : total < recebido ? `Já recebeu ${reais(recebido)} desta dívida — o valor não pode ser menor que isso.` : '',
      criado: !criado ? 'Escolha quando emprestou.' : criado > hoje ? 'A data não pode estar no futuro.' : lista.some((p) => p.data < criado) ? 'Tem pagamento antes dessa data. Confira os pagamentos abaixo.' : '',
      vence: vence && vence < criado ? 'A data de pagamento não pode ser antes do empréstimo.' : '',
    };
    if (Object.values(achados).some(Boolean)) return setErros(achados), setTrocando(trocando || !!achados.pessoa);
    setEnviando(true);
    // ponytail: uma chamada por pagamento mexido; a API junta só um pagamento à edição (RN-113).
    // Se uma falhar no meio, o que já foi salvo fica, e a tela relê a dívida.
    try {
      const mudados = lista.filter((p) => !p.novo && originais.some((o) => o.id === p.id && (o.centavos !== p.centavos || o.data !== p.data)));
      for (const o of originais) if (!lista.some((p) => p.id === o.id)) await apagarPagamento(o.id);
      const [primeiro, ...resto] = mudados;
      const r = await editarDivida(divida.id, {
        valor_centavos: total,
        emprestado_em: criado,
        descricao: obs.trim() || null,
        ...(vence ? { vence_em: vence, limpar_vencimento: false } : { limpar_vencimento: true }),
        ...(outra ? { devedor_id: outra.id } : {}),
        ...(primeiro ? { pagamento: { id: primeiro.id, valor_centavos: primeiro.centavos, pago_em: primeiro.data } } : {}),
      });
      for (const p of resto) await editarPagamento(p.id, { valor_centavos: p.centavos, pago_em: p.data });
      const destino = outra?.id ?? devedor.id;
      for (const p of lista.filter((x) => x.novo)) await registrarPagamento(destino, { valor_centavos: p.centavos, pago_em: p.data, divida_id: divida.id });
      aoSalvar(r, destino);
    } catch (falha) {
      setErros({ geral: (falha as Error).message });
      setEnviando(false);
    }
  }

  const itens = [...(linha?.id.startsWith('novo') ? [{ id: linha.id, centavos: 0, data: hoje, novo: true }] : []), ...[...pagos].sort((a, b) => (a.data < b.data ? 1 : -1))];

  return (
    <Modal fechar={fechar}>
      <form className="nova" onSubmit={salvar} noValidate>
        <CabecaDoModal titulo="Editar dívida" fechar={fechar} />
        <div className="nova__grupo">
          <span className="campo__rotulo">Quem pegou emprestado</span>
          {trocando ? (
            <>
              <input className="campo__entrada" value={pessoa} onChange={(e) => (setPessoa(e.target.value), limpar('pessoa'))} aria-label="Pessoa" autoComplete="off" autoFocus aria-invalid={!!erros.pessoa} />
              {sugestoes.map((p) => (
                <button key={p.id} type="button" className="editar__sugestao" onClick={() => (setPessoa(p.nome), limpar('pessoa'))}>
                  <span className="nova__inicial">{p.inicial}</span>
                  <span className="nova__nome">{p.nome}</span>
                  <span className="nova__deve">deve {p.saldo_formatado}</span>
                </button>
              ))}
              <span className="editar__nota">{nota}</span>
              {erros.pessoa && <span className="erro-do-formulario">{erros.pessoa}</span>}
            </>
          ) : (
            <div className="editar__pessoa">
              <span className="nova__inicial">{devedor.nome[0].toUpperCase()}</span>
              <span>{devedor.nome}</span>
              <button type="button" onClick={() => setTrocando(true)}>Trocar</button>
            </div>
          )}
        </div>
        <label className="nova__grupo">
          <span className="campo__rotulo">Quanto emprestei?</span>
          <span className="nova__valor" data-erro={!!erros.valor}>
            <span>R$</span>
            <input value={valor} onChange={(e) => (setValor(e.target.value), limpar('valor'))} inputMode="decimal" placeholder="0,00" aria-label="Quanto emprestei?" />
          </span>
          <span className="editar__nota">{pago > 0 ? `já recebeu ${reais(pago)} · faltam ${reais(Math.max(0, total - pago))}` : 'nada recebido ainda'}</span>
          {erros.valor && <span className="erro-do-formulario">{erros.valor}</span>}
        </label>
        <label className="nova__grupo">
          <span className="campo__rotulo">Quando emprestei</span>
          <input type="date" className="campo__entrada nova__data" value={criado} onChange={(e) => (setCriado(e.target.value), limpar('criado'))} max={hoje} aria-label="Quando emprestei" aria-invalid={!!erros.criado} />
          {erros.criado && <span className="erro-do-formulario">{erros.criado}</span>}
        </label>
        <div className="nova__grupo">
          <span className="campo__rotulo">
            Vai pagar até <span className="nova__opcional">(opcional)</span>
          </span>
          {vence || prazoAberto ? (
            <div className="editar__prazo">
              <input type="date" className="campo__entrada nova__data" value={vence} onChange={(e) => (setVence(e.target.value), limpar('vence'))} min={criado} aria-label="Vai pagar até" aria-invalid={!!erros.vence} />
              <button type="button" onClick={() => (setVence(''), setPrazoAberto(false), limpar('vence'))}>
                <span aria-hidden="true" className="icone">close</span>Tirar prazo
              </button>
            </div>
          ) : (
            <div className="editar__sem-prazo">
              <span>Sem prazo</span>
              <button type="button" onClick={() => (setPrazoAberto(true), setVence(iso(emDias(7)) < criado ? criado : iso(emDias(7))))}>Escolher data</button>
            </div>
          )}
          {erros.vence && <span className="erro-do-formulario">{erros.vence}</span>}
        </div>
        <label className="nova__grupo">
          <span className="campo__rotulo">
            Observação <span className="nova__opcional">(opcional)</span>
          </span>
          <input className="campo__entrada nova__obs" value={obs} onChange={(e) => setObs(e.target.value)} placeholder="Pra que foi o dinheiro" />
        </label>
        <div className="editar__pagamentos">
          <div className="editar__titulo-pagamentos">
            <span>PAGAMENTOS</span>
            <span>{pagos.length ? `${plural(pagos.length, 'pagamento', 'pagamentos')} · ${reais(pago)}` : ''}</span>
            <button type="button" onClick={() => abrirLinha({ id: `novo-${Date.now()}`, valor: '', data: hoje, erro: '' })}>
              <span aria-hidden="true" className="icone">add</span>Registrar
            </button>
          </div>
          {itens.map((p) =>
            linha?.id === p.id ? (
              <div key={p.id} className="editar__linha-aberta">
                <div className="editar__linha-campos">
                  <span className="editar__linha-valor">
                    <span>R$</span>
                    <input value={linha.valor} onChange={(e) => setLinha({ ...linha, valor: e.target.value, erro: '' })} inputMode="decimal" placeholder="0,00" aria-label="Valor pago" autoFocus />
                  </span>
                  <input type="date" value={linha.data} onChange={(e) => setLinha({ ...linha, data: e.target.value, erro: '' })} max={hoje} aria-label="Data do pagamento" />
                </div>
                {linha.erro && <span className="erro-do-formulario" role="alert">{linha.erro}</span>}
                <div className="editar__linha-botoes">
                  <button type="button" className="editar__remover" onClick={() => (setPagos((ps) => ps.filter((x) => x.id !== p.id)), setLinha(null))}>
                    {p.novo && !pagos.some((x) => x.id === p.id) ? 'Cancelar' : 'Remover'}
                  </button>
                  <button type="button" className="editar__pronto" onClick={confirmarLinha}>Pronto</button>
                </div>
              </div>
            ) : (
              <div key={p.id} className="editar__linha">
                <span className="detalhe__mais editar__mais">+{partes(reais(p.centavos)).reais}<span>{partes(reais(p.centavos)).cent}</span></span>
                <span className="editar__data">{ddmmaa(p.data)}</span>
                <button type="button" onClick={() => abrirLinha({ id: p.id, valor: virgula(p.centavos), data: p.data, erro: '' })}>Editar</button>
              </div>
            ),
          )}
          {!itens.length && <span className="detalhe__nenhum">Nenhum pagamento registrado.</span>}
        </div>
        {erros.geral && <span className="erro-do-formulario" role="alert">{erros.geral}</span>}
        <button type="submit" className="botao-principal nova__salvar" disabled={enviando}>Salvar alterações</button>
        <button type="button" className="editar__apagar" onClick={apagar}>Apagar esta dívida</button>
      </form>
    </Modal>
  );
}
