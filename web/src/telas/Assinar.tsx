import { Modal } from '../componentes/Modal';
import './ajustes.css';

export const PLAY = 'https://play.google.com/store/apps/details?id=br.com.medeve.app';

/**
 * Modal "Assinar pelo celular" de `design/Me Deve Web v2.dc.html`. A web não cobra: a assinatura
 * é só pelo Google Play (decisão do dono, 2026-11-05).
 *
 * O selo "1º MÊS GRÁTIS" não aparece: só o Play sabe se a pessoa já usou o mês grátis, e a web
 * não pode prometer o que talvez não valha.
 */
export function Assinar({ email, fechar }: { email: string; fechar: () => void }) {
  return (
    <Modal fechar={fechar}>
      <div className="assinar">
        <div className="assinar__cabeca">
          <h2 className="modal__titulo">Me Deve Pro</h2>
          <button type="button" className="modal__fechar" aria-label="Fechar" onClick={fechar}>
            <span aria-hidden="true" className="icone">close</span>
          </button>
        </div>
        <p>A assinatura é feita no app Me Deve, no celular Android, pelo Google Play. Aqui na web não tem cobrança nenhuma.</p>
        <Beneficios />
        <span className="assinar__preco">R$ 7,99/mês · cancele quando quiser</span>
        <ol>
          <li>Abra o Me Deve no celular</li>
          <li>Vá em Ajustes › Me Deve Pro</li>
          <li>Use a mesma conta daqui: {email}</li>
        </ol>
        <span className="assinar__nota">Assim que a assinatura começar, o Pro libera aqui também, sem você fazer nada.</span>
        <div className="assinar__botoes">
          <a href={PLAY} target="_blank" rel="noopener">Baixar o app no Google Play</a>
          <button type="button" onClick={fechar}>Entendi</button>
        </div>
      </div>
    </Modal>
  );
}

export function Beneficios({ web = false }: { web?: boolean }) {
  const itens = [web ? 'Téo sem limite de comandos, aqui e no celular' : 'Téo sem limite de comandos', web ? 'Exportar planilha (CSV) e relatório (PDF)' : 'Exportar planilha e relatório', 'Sem anúncios no app do celular'];
  return (
    <div className="beneficios">
      {itens.map((t) => (
        <span key={t}>
          <span aria-hidden="true" className="icone">check</span>
          {t}
        </span>
      ))}
    </div>
  );
}
