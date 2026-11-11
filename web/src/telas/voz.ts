import { useEffect, useRef, useState } from 'react';

/** Os estados do microfone que o desenho mostra (`Téo — microfone`). */
export type EstadoDoMic = 'permitido' | 'naoPerguntado' | 'pedindo' | 'negado' | 'semSuporte';

type Reconhecimento = {
  lang: string;
  interimResults: boolean;
  onresult: ((e: { results: ArrayLike<ArrayLike<{ transcript: string }> & { isFinal: boolean }> }) => void) | null;
  onerror: ((e: { error: string }) => void) | null;
  onend: (() => void) | null;
  start: () => void;
};
type Construtor = new () => Reconhecimento;

/**
 * A voz do Téo no navegador: Web Speech (Chrome, Edge, Safari). Sem ela, o Téo continua pela
 * caixa de texto — o desenho troca o botão do microfone pelo de enviar.
 */
export function useVoz(aoOuvir: (frase: string) => void) {
  const Classe = (window as unknown as { SpeechRecognition?: Construtor; webkitSpeechRecognition?: Construtor }).SpeechRecognition ??
    (window as unknown as { webkitSpeechRecognition?: Construtor }).webkitSpeechRecognition;
  const [estado, setEstado] = useState<EstadoDoMic>(Classe ? 'naoPerguntado' : 'semSuporte');
  const [ouvindo, setOuvindo] = useState<string | null>(null);
  const ouvir = useRef(aoOuvir);
  ouvir.current = aoOuvir;

  useEffect(() => {
    if (!Classe) return;
    // O Firefox não conhece "microphone" aqui; fica "não perguntado" até o primeiro toque.
    navigator.permissions
      ?.query({ name: 'microphone' as PermissionName })
      .then((p) => setEstado(p.state === 'granted' ? 'permitido' : p.state === 'denied' ? 'negado' : 'naoPerguntado'))
      .catch(() => undefined);
  }, [Classe]);

  function falar() {
    if (!Classe || estado === 'negado' || estado === 'pedindo') return;
    const r = new Classe();
    r.lang = 'pt-BR';
    r.interimResults = true;
    if (estado === 'naoPerguntado') setEstado('pedindo');
    setOuvindo('');
    r.onresult = (e) => {
      const ultimo = e.results[e.results.length - 1];
      setEstado('permitido');
      setOuvindo(ultimo[0].transcript);
      if (ultimo.isFinal) {
        setOuvindo(null);
        ouvir.current(ultimo[0].transcript);
      }
    };
    r.onerror = (e) => {
      setOuvindo(null);
      setEstado(e.error === 'not-allowed' || e.error === 'service-not-allowed' ? 'negado' : 'permitido');
    };
    r.onend = () => setOuvindo(null);
    r.start();
  }

  return { estado, ouvindo, falar };
}
