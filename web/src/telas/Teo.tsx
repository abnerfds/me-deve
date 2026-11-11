import { useEffect, useRef, useState, type FormEvent } from 'react';
import { confirmarProposta, desfazer, exportarMes, falarComTeo, lerConversa, type Bloco, type Conversa } from '../api/dados';
import { baixar } from '../baixar';
import { Orbe } from '../componentes/Orbe';
import { primeiro } from '../formato';
import { useVoz } from './voz';
import './teo.css';

type Turno = Conversa['mensagens'][number];

type Props = {
  pro: boolean;
  nomeDoUsuario: string;
  /** Nomes de quem deve, para as sugestões falarem de gente de verdade. */
  pessoas: string[];
  estreita: boolean;
  fechar: () => void;
  verDetalhe: (devedorId: string) => void;
  cobrar: (devedorId: string) => void;
  verResumo: () => void;
  assinar: () => void;
  /** O Téo gravou ou desfez algo: a lista e o painel leem de novo. */
  mudou: () => void;
  avisar: (mensagem: string) => void;
};

type Momento = 'repouso' | 'pensando' | 'falando' | 'anotado';
const STATUS: Record<Momento | 'ouvindo', string> = { repouso: 'Pronto pra anotar', ouvindo: 'Ouvindo…', pensando: 'Pensando…', falando: 'Respondendo…', anotado: 'Anotado' };

/** O painel "Téo" de `design/Me Deve Web v2.dc.html`, com os blocos do jeito do app (`3b`, `4b`–`4f`). */
export function Teo(p: Props) {
  const [turnos, setTurnos] = useState<Turno[]>([]);
  const [restantes, setRestantes] = useState<number | null>(null);
  const [porDia, setPorDia] = useState(3);
  const [estado, setEstado] = useState<Momento>('repouso');
  const [entrada, setEntrada] = useState('');
  const [fechadas, setFechadas] = useState<Record<string, true>>({});
  const conversa = useRef<HTMLDivElement>(null);
  const voz = useVoz((frase) => dizer(frase));
  const ocupado = estado !== 'repouso';
  const esgotado = !p.pro && restantes === 0;

  useEffect(() => {
    lerConversa().then(
      (c) => (setTurnos(c.mensagens), setRestantes(c.comandos_gratis_restantes ?? null), setPorDia(c.comandos_gratis_por_dia)),
      (e: Error) => p.avisar(e.message),
    );
    // Só ao abrir: a conversa guardada vem uma vez, o resto chega pelas respostas.
  }, []);

  useEffect(() => {
    const el = conversa.current!;
    el.scrollTop = el.scrollHeight;
  }, [turnos, voz.ouvindo]);

  useEffect(() => {
    // Um modal aberto por cima (o "Assinar Pro") fecha primeiro; o Téo fica.
    const tecla = (e: KeyboardEvent) => e.key === 'Escape' && !document.querySelector('[role="dialog"]') && p.fechar();
    window.addEventListener('keydown', tecla);
    return () => window.removeEventListener('keydown', tecla);
  }, [p]);

  function responder(r: { blocos: Bloco[]; comandos_gratis_restantes?: number | null; mensagem_id: string }) {
    setTurnos((t) => [...t, { id: r.mensagem_id, papel: 'modelo', texto: '', blocos: r.blocos }]);
    setRestantes(r.comandos_gratis_restantes ?? null);
    const gravou = r.blocos.some((b) => b.tipo === 'feito');
    if (gravou) p.mudou();
    setEstado(gravou ? 'anotado' : 'falando');
    setTimeout(() => setEstado('repouso'), 1500);
  }

  async function dizer(frase: string) {
    const texto = frase.trim();
    if (!texto || ocupado || esgotado) return;
    setEntrada('');
    setTurnos((t) => [...t, { id: `eu-${Date.now()}`, papel: 'usuario', texto, blocos: [] }]);
    setEstado('pensando');
    try {
      responder(await falarComTeo(texto));
    } catch (falha) {
      setEstado('repouso');
      p.avisar((falha as Error).message);
    }
  }

  async function confirmar(id: string) {
    setFechadas((f) => ({ ...f, [id]: true }));
    setEstado('pensando');
    try {
      responder(await confirmarProposta(id));
    } catch (falha) {
      setFechadas(({ [id]: _, ...resto }) => resto);
      setEstado('repouso');
      p.avisar((falha as Error).message);
    }
  }

  async function desfazerDoTeo(journalId: string) {
    try {
      await desfazer(journalId);
      p.mudou();
      p.avisar('Desfeito');
    } catch (falha) {
      p.avisar((falha as Error).message);
    }
  }

  function bloco(b: Bloco, i: number, turno: string) {
    const chave = `${turno}-${i}`;
    if (b.tipo === 'texto') return <div key={chave} className="teo__balao teo__balao--teo">{b.texto}</div>;
    if (b.tipo === 'proposta' || b.tipo === 'confirmacao') {
      const id = b.proposta_id!;
      const destrutiva = b.tipo === 'confirmacao';
      return (
        <div key={chave} className="teo__card">
          <span className="teo__cabecalho">{b.titulo ?? (destrutiva ? 'Tem certeza?' : 'Entendi assim — confere?')}</span>
          {b.detalhe && (
            <div className="teo__pessoa">
              <span>{b.detalhe[0]}</span>
              <span>{b.detalhe}</span>
            </div>
          )}
          {b.campos?.map((c) => (
            <div key={c.rotulo} className="teo__campo">
              <span>{c.rotulo}</span>
              <span>{c.valor}{c.nota && <small>{c.nota}</small>}</span>
            </div>
          ))}
          {b.aviso && <span className="teo__aviso">{b.aviso}</span>}
          {!fechadas[id] && (
            <div className="teo__botoes">
              {/* Como no app: "Corrigir" tira o card; nada é gravado (RN-171). */}
              <button type="button" onClick={() => setFechadas((f) => ({ ...f, [id]: true }))}>{destrutiva ? 'Cancelar' : 'Corrigir'}</button>
              <button type="button" data-destrutiva={destrutiva} onClick={() => confirmar(id)}>
                {b.rotulo_da_acao ?? (destrutiva ? 'Apagar' : 'Confirmar')}
              </button>
            </div>
          )}
        </div>
      );
    }
    if (b.tipo === 'feito') {
      const acao = b.devedor
        ? { rotulo: b.rotulo_da_acao ?? 'Ver na lista', fazer: () => p.verDetalhe(b.devedor!.id) }
        : b.exportacao
          ? { rotulo: b.rotulo_da_acao ?? 'Compartilhar', fazer: () => exportarMes(b.exportacao!.ano, b.exportacao!.mes).then(baixar, (e: Error) => p.avisar(e.message)) }
          : b.journal_id
            ? { rotulo: 'Desfazer', fazer: () => desfazerDoTeo(b.journal_id!) }
            : null;
      return (
        <div key={chave} className="teo__card teo__feito">
          <div>
            <span aria-hidden="true" className="icone">check_circle</span>
            <span>
              <span>{b.titulo}</span>
              {b.detalhe && <span>{b.detalhe}</span>}
            </span>
            {acao && <button type="button" onClick={acao.fazer}>{acao.rotulo}</button>}
          </div>
        </div>
      );
    }
    if (b.tipo === 'devedor' && b.devedor) {
      const d = b.devedor;
      return (
        <div key={chave} className="teo__card">
          <div className="teo__pessoa">
            <span data-atraso={d.dias_de_atraso > 0}>{d.inicial}</span>
            <span>
              {d.nome}
              <small>falta {d.saldo_formatado} · {d.percentual_pago}% pago</small>
            </span>
          </div>
          <div className="teo__botoes teo__botoes--esquerda">
            <button type="button" className="teo__whatsapp" onClick={() => p.cobrar(d.id)}>Cobrar no WhatsApp</button>
            <button type="button" onClick={() => p.verDetalhe(d.id)}>Ver detalhe</button>
          </div>
        </div>
      );
    }
    if (b.tipo === 'resumo' && b.resumo) {
      return (
        <div key={chave} className="teo__card">
          {b.resumo.grafico.slice(-3).map((m) => (
            <div key={m.rotulo} className="teo__campo" data-corrente={m.rotulo === b.resumo!.mes_corrente}>
              <span>{m.rotulo}</span>
              <span>{m.recebido_formatado}</span>
            </div>
          ))}
          <div className="teo__botoes teo__botoes--esquerda">
            <button type="button" onClick={p.verResumo}>Ver resumo completo</button>
          </div>
        </div>
      );
    }
    return null;
  }

  const [a, b, c] = p.pessoas.map(primeiro);
  const sugestoes = [
    `${a ?? 'Rafa'} me pagou 100`,
    'Quem está atrasado?',
    'Anota: Léo me deve 50 até sexta',
    `Muda o prazo de ${b ?? a ?? 'Pedro'} pra segunda`,
    `Apaga a dívida de ${c ?? a ?? 'Ana'}`,
  ];
  const status = voz.estado === 'pedindo'
    ? 'Esperando o microfone…'
    : p.pro || ocupado
      ? STATUS[voz.ouvindo !== null ? 'ouvindo' : estado]
      : esgotado
        ? 'Comandos grátis de hoje: acabaram'
        : `Restam ${restantes ?? porDia} de ${porDia} comandos grátis hoje`;
  const avisos = {
    pedindo: ['mic', 'Permita o microfone no aviso do navegador', 'Ele aparece perto da barra de endereço. Se preferir, é só escrever.'],
    negado: ['mic_off', 'O microfone está bloqueado neste site', 'Pra falar com o Téo, clique no cadeado ao lado do endereço, libere o microfone e recarregue a página. Enquanto isso, escrevendo funciona igual.'],
    semSuporte: ['keyboard', 'Este navegador não reconhece voz', 'Escreva pro Téo — ele entende igual. Pra falar, use o Chrome, o Edge ou o Safari.'],
  } as Record<string, [string, string, string]>;
  const aviso = avisos[voz.estado];
  const negado = voz.estado === 'negado';
  const comTexto = !!entrada.trim();

  function enviar(e: FormEvent) {
    e.preventDefault();
    dizer(entrada);
  }

  return (
    <>
      <div className="teo__veu" onClick={p.fechar} />
      <section aria-label="Conversa com o Téo" className="teo" data-estreita={p.estreita}>
        <div className="teo__topo">
          <div>
            <div className="teo__nome">Téo</div>
            <div aria-live="polite" className="teo__status" data-esgotado={esgotado}>{status}</div>
          </div>
          {!p.pro && <button type="button" className="teo__assinar" onClick={p.assinar}>Assinar Pro</button>}
          <button type="button" className="modal__fechar teo__fechar" aria-label="Fechar" onClick={p.fechar}>
            <span aria-hidden="true" className="icone">close</span>
          </button>
        </div>
        <div className="teo__orbe">
          <Orbe lado={p.estreita ? 128 : 148} estado={esgotado ? 'repouso' : voz.ouvindo !== null ? 'ouvindo' : estado} />
        </div>
        <div ref={conversa} className="teo__conversa">
          <div className="teo__balao teo__balao--teo">
            Oi, {primeiro(p.nomeDoUsuario)}! Me conta quem pagou ou quem ficou te devendo.
            {!p.pro && ` Sem o Pro, são ${porDia} comandos grátis por dia — contados junto com o app do celular.`}
          </div>
          {turnos.map((t) =>
            t.papel === 'usuario' ? (
              <div key={t.id} className="teo__balao teo__balao--voce">{t.texto}</div>
            ) : t.blocos?.length ? (
              t.blocos.map((b, i) => bloco(b, i, t.id))
            ) : (
              <div key={t.id} className="teo__balao teo__balao--teo">{t.texto}</div>
            ),
          )}
          {voz.ouvindo !== null && <div className="teo__balao teo__ouvindo">{voz.ouvindo}…</div>}
        </div>
        {esgotado ? (
          <div className="teo__esgotado">
            <span>Seus {porDia} comandos grátis de hoje acabaram</span>
            <span>Amanhã tem mais {porDia} — o contador é o mesmo do celular. Com o Me Deve Pro, o Téo não tem limite. Até lá, tudo continua dando pra fazer com os botões.</span>
            <button type="button" onClick={p.assinar}>Como assinar o Pro</button>
          </div>
        ) : (
          <>
            <div className="teo__sugestoes">
              {sugestoes.map((s) => (
                <button key={s} type="button" onClick={() => dizer(s)}>{s}</button>
              ))}
            </div>
            {aviso && (
              <div role="status" className="teo__mic" data-estado={voz.estado}>
                <span aria-hidden="true" className="icone">{aviso[0]}</span>
                <span>
                  <span>{aviso[1]}</span>
                  <span>{aviso[2]}</span>
                </span>
              </div>
            )}
            <form className="teo__escrever" onSubmit={enviar}>
              <input
                value={entrada}
                onChange={(e) => setEntrada(e.target.value)}
                placeholder={negado || voz.estado === 'semSuporte' ? 'Escreva pro Téo' : 'Ou escreva pro Téo'}
                aria-label="Escrever pro Téo"
              />
              {comTexto || voz.estado === 'semSuporte' ? (
                <button type="submit" className="teo__enviar" aria-label="Enviar pro Téo">
                  <span aria-hidden="true" className="icone">arrow_upward</span>
                </button>
              ) : (
                <button
                  type="button"
                  className="teo__falar"
                  data-negado={negado}
                  aria-label={negado ? 'Microfone bloqueado neste site' : voz.estado === 'naoPerguntado' ? 'Falar — o navegador vai pedir o microfone' : voz.estado === 'pedindo' ? 'Esperando permissão do microfone' : 'Falar'}
                  onClick={() => (negado ? p.avisar('Libere o microfone no cadeado ao lado do endereço e recarregue a página.') : voz.falar())}
                >
                  <span aria-hidden="true" className="icone" data-cheio={!negado}>{negado ? 'mic_off' : 'mic'}</span>
                </button>
              )}
            </form>
          </>
        )}
      </section>
    </>
  );
}
