import { useEffect } from 'react';
import './toast.css';

type Props = { mensagem: string; aoSumir: () => void };

/** O aviso de rodapé do desenho: some sozinho em 5 segundos. */
export function Toast({ mensagem, aoSumir }: Props) {
  useEffect(() => {
    const relogio = setTimeout(aoSumir, 5000);
    return () => clearTimeout(relogio);
  }, [mensagem, aoSumir]);

  return (
    <div className="toast" role="status">
      <span>{mensagem}</span>
    </div>
  );
}
