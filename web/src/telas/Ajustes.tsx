import { useState } from 'react';
import { atualizarConfiguracoes } from '../api/dados';
import type { Perfil } from '../api/sessao';
import { dataDaApi, ddmm } from '../formato';
import { Beneficios } from './Assinar';
import './ajustes.css';

type Props = {
  perfil: Perfil;
  aoMudarPerfil: (p: Perfil) => void;
  exportar: () => void;
  alterarSenha: () => void;
  sair: () => void;
  excluir: () => void;
  assinar: () => void;
  avisar: (mensagem: string) => void;
};

const TEMAS: [string, string][] = [['claro', 'Claro'], ['escuro', 'Escuro'], ['sistema', 'Sistema']];

/** A aba "Ajustes" de `design/Me Deve Web v2.dc.html` (`1l`, `16d`, `12b`). */
export function Ajustes({ perfil, aoMudarPerfil, exportar, alterarSenha, sair, excluir, assinar, avisar }: Props) {
  const [ocupado, setOcupado] = useState(false);
  const escuroNoSistema = matchMedia('(prefers-color-scheme: dark)').matches;
  const descTema =
    perfil.tema === 'sistema' ? `Seguindo o sistema: ${escuroNoSistema ? 'escuro' : 'claro'} agora` : perfil.tema === 'escuro' ? 'Verde Noite' : 'Verde Claro';

  async function mudar(pedido: Parameters<typeof atualizarConfiguracoes>[0]) {
    if (ocupado) return;
    setOcupado(true);
    try {
      aoMudarPerfil((await atualizarConfiguracoes(pedido)).perfil);
    } catch (falha) {
      avisar((falha as Error).message);
    }
    setOcupado(false);
  }

  // RN-147 — o lembrete diário depende do aviso de atraso.
  const toggles = [
    { campo: 'lembrete_atraso', titulo: 'Avisar quando alguém atrasar', descricao: 'Notificação no celular quando passar do prazo combinado', ligado: perfil.lembrete_atraso, pode: true, recuo: 18 },
    {
      campo: 'lembrete_diario',
      titulo: 'Lembrar todo dia às 9h',
      descricao: perfil.lembrete_atraso ? 'Só nos dias em que houver atraso' : 'Depende do aviso de atraso — ligue “Avisar quando alguém atrasar” primeiro',
      ligado: perfil.lembrete_atraso && perfil.lembrete_diario,
      pode: perfil.lembrete_atraso,
      recuo: 42,
    },
  ];
  const ate = perfil.pro_ate ? ddmm(dataDaApi(perfil.pro_ate.slice(0, 10))) : '';

  return (
    <div className="ajustes">
      <div className="ajustes__cartao ajustes__aparencia">
        <div className="ajustes__titulo">Aparência</div>
        <div className="ajustes__descricao">{descTema}</div>
        <div role="radiogroup" aria-label="Aparência" className="ajustes__temas">
          {TEMAS.map(([k, rotulo]) => (
            <button key={k} type="button" role="radio" aria-checked={perfil.tema === k} onClick={() => mudar({ tema: k })}>
              {rotulo}
            </button>
          ))}
        </div>
      </div>

      <div className="ajustes__secao">LEMBRETES DE COBRANÇA</div>
      <div className="ajustes__cartao ajustes__lista">
        <div className="ajustes__aviso">
          <span aria-hidden="true" className="icone">smartphone</span>
          <span>Os lembretes chegam como notificação no app Me Deve do celular Android. O navegador não recebe aviso. O que você muda aqui vale pro celular — é a mesma conta.</span>
        </div>
        {toggles.map((t) => (
          <button
            key={t.campo}
            type="button"
            role="switch"
            className="ajustes__toggle"
            aria-checked={t.ligado}
            aria-disabled={!t.pode}
            style={{ paddingLeft: t.recuo }}
            onClick={() => t.pode && mudar({ [t.campo]: !t.ligado })}
          >
            <span>
              <span>{t.titulo}</span>
              <span>{t.descricao}</span>
            </span>
            <span className="ajustes__trilho" aria-hidden="true"><span /></span>
          </button>
        ))}
      </div>

      <div className="ajustes__secao">SEUS DADOS</div>
      <div className="ajustes__cartao ajustes__lista">
        <button type="button" className="ajustes__linha-grande" onClick={exportar}>
          <span aria-hidden="true" className="icone">download</span>
          <span>
            <span>Exportar dados</span>
            <span>Planilha CSV ou relatório PDF — você escolhe o período e quem entra</span>
          </span>
          {!perfil.pro && <span className="selo-pro">PRO</span>}
          <span aria-hidden="true" className="icone">chevron_right</span>
        </button>
      </div>

      <div className="ajustes__secao">CONTA</div>
      <div className="ajustes__cartao ajustes__lista">
        <div className="ajustes__conta">
          <span>{perfil.nome[0].toUpperCase()}</span>
          <span>
            <span>{perfil.nome}</span>
            <span>{perfil.email} · dados na nuvem</span>
          </span>
        </div>
        <button type="button" className="ajustes__linha" onClick={alterarSenha}>
          <span>Alterar senha</span><span aria-hidden="true" className="icone">chevron_right</span>
        </button>
        <button type="button" className="ajustes__linha" onClick={sair}>
          <span>Sair da conta</span><span aria-hidden="true" className="icone">logout</span>
        </button>
        <button type="button" className="ajustes__linha" onClick={excluir}>
          <span>Excluir conta</span><span aria-hidden="true" className="icone">chevron_right</span>
        </button>
      </div>

      <div className="ajustes__pro">
        <div className="ajustes__pro-titulo">
          <span>Me Deve Pro</span>
          {perfil.pro && <span className="selo-pro">ATIVA</span>}
        </div>
        <Beneficios web />
        {perfil.pro ? (
          <span className="ajustes__pro-nota">
            {perfil.assinatura_cancelada
              ? `Assinatura cancelada · o Pro vale até ${ate}. Gerencie pelo Google Play, no celular.`
              : `Assinatura ativa · renova em ${ate} por R$ 7,99. Gerencie pelo Google Play, no celular.`}
          </span>
        ) : (
          <>
            <div className="ajustes__oferta">
              <span>
                <span>R$ 7,99<span>/mês</span></span>
                <span>Cancele quando quiser</span>
              </span>
              <button type="button" onClick={assinar}>
                <span aria-hidden="true" className="icone">smartphone</span>Assinar pelo celular
              </button>
            </div>
            <span className="ajustes__pro-texto">A assinatura é feita só no app do celular, pelo Google Play. A web não cobra nada — assinou lá, libera aqui sozinho.</span>
          </>
        )}
      </div>
      <div className="ajustes__links">
        <a href="/termos">Termos de Uso</a>
        <a href="/privacidade">Privacidade</a>
      </div>
    </div>
  );
}
