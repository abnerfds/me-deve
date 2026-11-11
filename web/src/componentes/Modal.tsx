import { useEffect, type ReactNode } from 'react';
import './modal.css';

type Props = { fechar: () => void; children: ReactNode };

/** A moldura dos modais do desenho: véu, caixa no centro e, abaixo de 720px, folha de baixo. */
export function Modal({ fechar, children }: Props) {
  useEffect(() => {
    const tecla = (e: KeyboardEvent) => e.key === 'Escape' && fechar();
    window.addEventListener('keydown', tecla);
    return () => window.removeEventListener('keydown', tecla);
  }, [fechar]);

  return (
    <>
      <div className="modal__veu" onClick={fechar} />
      <div className="modal" role="dialog" aria-modal="true">
        {children}
      </div>
    </>
  );
}

/** Título com o "X" de fechar, como em todo modal do desenho. */
export function CabecaDoModal({ titulo, fechar, subtitulo }: { titulo: string; fechar: () => void; subtitulo?: string }) {
  return (
    <div className="modal__cabeca" data-com-subtitulo={!!subtitulo}>
      <div>
        <h2 className="modal__titulo">{titulo}</h2>
        {subtitulo && <div className="modal__subtitulo">{subtitulo}</div>}
      </div>
      <button type="button" className="modal__fechar" aria-label="Fechar" onClick={fechar}>
        <span aria-hidden="true" className="icone">close</span>
      </button>
    </div>
  );
}
