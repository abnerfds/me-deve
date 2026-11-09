import { useEffect, useState } from 'react';

/** As três faixas do desenho: larga (≥ 1080), média (≥ 720) e estreita. Medida em JS porque a
 *  lista e o botão "Nova dívida" mudam de forma com a largura e com o detalhe aberto. */
export function useFaixa() {
  const [w, setW] = useState(() => window.innerWidth);
  useEffect(() => {
    const medir = () => setW(window.innerWidth);
    window.addEventListener('resize', medir);
    return () => window.removeEventListener('resize', medir);
  }, []);
  return { w, larga: w >= 1080, media: w >= 720 && w < 1080, estreita: w < 720 };
}
