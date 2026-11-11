import { useState, type FormEvent } from 'react';
import { criarDivida, type Detalhe, type Devedor } from '../api/dados';
import type { ErroDaApi } from '../api/sessao';
import { CabecaDoModal, Modal } from '../componentes/Modal';
import { ddmmaa, emDias, iso, normalizar, paraCentavos, plural, primeiro, reais } from '../formato';
import './de-fora.css';
import './inicio.css';
import './nova-divida.css';

type Props = {
  /** Quem já deve, para reconhecer o nome digitado (7a). */
  pessoas: Devedor[];
  nomeInicial?: string;
  aoAnotar: (detalhe: Detalhe, jaDevia: boolean) => void;
  fechar: () => void;
};

type Erros = Partial<Record<'nome' | 'valor' | 'criado' | 'vence' | 'geral', string>>;

/** Como o desenho resume quem já deve: "2 dívidas", ou "conserto, atrasada". */
function quemJaDeve(d: Devedor): string {
  if (d.quantidade_de_dividas > 1) return plural(d.quantidade_de_dividas, 'dívida', 'dívidas');
  const situacao = d.dias_de_atraso > 0 ? 'atrasada' : d.dias_para_vencer != null ? 'em dia' : 'sem prazo';
  return [d.descricao?.toLowerCase(), situacao].filter(Boolean).join(', ');
}

/** Modal "Nova dívida" de `design/Me Deve Web v2.dc.html` (`1d`, `7a`, RN-010). */
export function NovaDivida({ pessoas, nomeInicial = '', aoAnotar, fechar }: Props) {
  const hoje = iso(new Date());
  const [nome, setNome] = useState(nomeInicial);
  const [valor, setValor] = useState('');
  const [criado, setCriado] = useState(hoje);
  const [vence, setVence] = useState('');
  const [obs, setObs] = useState('');
  const [erros, setErros] = useState<Erros>({});
  const [enviando, setEnviando] = useState(false);

  const alvo = normalizar(nome);
  const existente = alvo ? pessoas.find((p) => normalizar(p.nome) === alvo) : undefined;
  const sugestoes =
    alvo.length >= 2 && !existente
      ? pessoas.filter((p) => normalizar(p.nome).split(' ').some((w) => w.startsWith(alvo)) || normalizar(p.nome).startsWith(alvo)).slice(0, 3)
      : [];
  const centavos = paraCentavos(valor);
  const nomeFinal = existente ? existente.nome : nome.trim();
  const chips = (opcoes: [string, string][], atual: string, escolher: (v: string) => void) =>
    opcoes.map(([rotulo, v]) => (
      <button key={rotulo} type="button" className="chip" aria-pressed={atual === v} onClick={() => escolher(v)}>
        <span>{rotulo}</span>
      </button>
    ));
  const mudar = (campo: keyof Erros, set: (v: string) => void) => (v: string) => {
    set(v);
    setErros((e) => ({ ...e, [campo]: '', geral: '' }));
  };

  async function salvar(evento: FormEvent) {
    evento.preventDefault();
    const achados: Erros = {
      nome: nome.trim() ? '' : 'Escreva o nome de quem te deve.',
      valor: centavos > 0 ? '' : 'Digite um valor maior que zero.',
      criado: !criado ? 'Escolha quando emprestou.' : criado > hoje ? 'A data não pode estar no futuro.' : '',
      vence: vence && criado && vence < criado ? 'A data de pagamento não pode ser antes do empréstimo.' : '',
    };
    if (Object.values(achados).some(Boolean)) return setErros(achados);
    setEnviando(true);
    try {
      const detalhe = await criarDivida({
        nome: nomeFinal,
        valor_centavos: centavos,
        emprestado_em: criado,
        vence_em: vence || null,
        descricao: obs.trim() || null,
      });
      aoAnotar(detalhe, !!existente);
    } catch (falha) {
      const { corpo, message } = falha as ErroDaApi;
      // A API diz qual campo recusou; o que não é de campo (rede, nuvem) fica acima do botão.
      const campo = { nome: 'nome', valor_centavos: 'valor', emprestado_em: 'criado', vence_em: 'vence' }[corpo?.campo ?? ''];
      setErros({ [campo ?? 'geral']: message });
      setEnviando(false);
    }
  }

  return (
    <Modal fechar={fechar}>
      <form className="nova" onSubmit={salvar} noValidate>
        <CabecaDoModal titulo="Nova dívida" fechar={fechar} />
        <div className="nova__grupo">
          <label htmlFor="nd-nome" className="campo__rotulo">Quem pegou emprestado?</label>
          <input
            id="nd-nome"
            className="campo__entrada"
            value={nome}
            onChange={(e) => mudar('nome', setNome)(e.target.value)}
            placeholder="Nome da pessoa"
            autoComplete="off"
            autoFocus
            aria-invalid={!!erros.nome}
          />
          {erros.nome && <span className="erro-do-formulario">{erros.nome}</span>}
          {sugestoes.length > 0 && (
            <div className="nova__sugestoes">
              <span>Já te deve — toque para escolher, ou continue digitando</span>
              {sugestoes.map((p) => (
                <button key={p.id} type="button" onClick={() => mudar('nome', setNome)(p.nome)}>
                  <span className="nova__inicial">{p.inicial}</span>
                  <span className="nova__nome">{p.nome}</span>
                  <span className="nova__deve">deve {p.saldo_formatado}</span>
                </button>
              ))}
            </div>
          )}
          {existente && (
            <div role="status" className="nova__existente">
              <span aria-hidden="true" className="icone">person</span>
              <span>
                {primeiro(existente.nome)} já te deve {existente.saldo_formatado} ({quemJaDeve(existente)}). A nova
                entra na lista dele(a), junto com as outras.
              </span>
            </div>
          )}
        </div>
        <label className="nova__grupo">
          <span className="campo__rotulo">Quanto?</span>
          <span className="nova__valor" data-erro={!!erros.valor}>
            <span>R$</span>
            <input value={valor} onChange={(e) => mudar('valor', setValor)(e.target.value)} inputMode="decimal" placeholder="0,00" aria-label="Quanto?" />
          </span>
          {erros.valor && <span className="erro-do-formulario">{erros.valor}</span>}
        </label>
        <div className="nova__grupo">
          <span className="campo__rotulo">Quando emprestou?</span>
          <div className="nova__chips">{chips([['Hoje', hoje], ['Ontem', iso(emDias(-1))]], criado, mudar('criado', setCriado))}</div>
          <input
            type="date"
            className="campo__entrada nova__data"
            value={criado}
            onChange={(e) => mudar('criado', setCriado)(e.target.value)}
            max={hoje}
            aria-label="Data do empréstimo"
            aria-invalid={!!erros.criado}
          />
          {erros.criado && <span className="erro-do-formulario">{erros.criado}</span>}
        </div>
        <div className="nova__grupo">
          <span className="campo__rotulo">
            Vai pagar até <span className="nova__opcional">(opcional)</span>
          </span>
          <div className="nova__chips">
            {chips([['Sem prazo', ''], ...[7, 15, 30].map((n): [string, string] => [`Em ${n} dias`, iso(emDias(n))])], vence, mudar('vence', setVence))}
          </div>
          <input
            type="date"
            className="campo__entrada nova__data"
            value={vence}
            onChange={(e) => mudar('vence', setVence)(e.target.value)}
            min={criado}
            aria-label="Data combinada para pagar"
            aria-invalid={!!erros.vence}
          />
          {erros.vence && <span className="erro-do-formulario">{erros.vence}</span>}
        </div>
        <label className="nova__grupo">
          <span className="campo__rotulo">
            Observação <span className="nova__opcional">(opcional)</span>
          </span>
          <input className="campo__entrada nova__obs" value={obs} onChange={(e) => setObs(e.target.value)} placeholder="Pra que foi o dinheiro" />
        </label>
        {nomeFinal && centavos > 0 && (
          <div className="nova__resumo">
            <span>VAI FICAR ASSIM</span>
            <span>
              {nomeFinal} te deve {reais(centavos)}, emprestados em {criado ? ddmmaa(criado) : '—'},{' '}
              {vence ? `pra pagar até ${ddmmaa(vence)}` : 'sem prazo pra pagar'}.
            </span>
          </div>
        )}
        {erros.geral && <span className="erro-do-formulario" role="alert">{erros.geral}</span>}
        <button type="submit" className="botao-principal nova__salvar" disabled={enviando}>
          {existente ? `Adicionar às dívidas de ${primeiro(existente.nome)}` : 'Anotar dívida'}
        </button>
      </form>
    </Modal>
  );
}
