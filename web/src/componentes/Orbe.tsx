/** O Téo: dois anéis que respiram e um núcleo com olhos — a função `orbe()` do desenho. */
export type EstadoDoTeo = 'repouso' | 'aviso' | 'ouvindo' | 'pensando' | 'falando' | 'anotado' | 'naoEntendi';

const RITMO: Record<string, number> = { aviso: 1.4, ouvindo: 0.8, falando: 1.4 };
const NUCLEO: Record<string, string> = {
  pensando: 'teoSquash 1.2s ease-in-out infinite',
  falando: 'teoTalk .45s ease-in-out infinite',
};
const CORPO: Record<string, string> = {
  anotado: 'teoJump 1.4s ease-in-out infinite',
  naoEntendi: 'teoShake 1.4s ease-in-out infinite',
};

export function Orbe({ lado, estado }: { lado: number; estado: EstadoDoTeo }) {
  const r = RITMO[estado] ?? 3.4;
  const atrasoExterno = r === 3.4 ? 0.4 : r * 0.25;
  const centro = { transformOrigin: '50px 50px' };
  const anel = (raio: number, atraso: number) => (
    <g style={{ ...centro, animation: `teoRing ${r}s ease-in-out ${atraso}s infinite` }}>
      <circle cx={50} cy={50} r={raio} fill="none" strokeWidth={4} style={{ stroke: 'var(--cor-acao)' }} />
    </g>
  );
  const olho = (x: number) => <rect x={x} y={43} width={5} height={14} rx={2.5} style={{ fill: 'var(--cor-sobre-acao)' }} />;
  const olhos = estado === 'falando' ? 'teoTalkEye .45s ease-in-out infinite' : 'teoBlink 6s ease-in-out infinite';

  return (
    <svg width={lado} height={lado} viewBox="0 0 100 100" aria-hidden="true" style={{ display: 'block', overflow: 'visible' }}>
      <g style={{ ...centro, animation: CORPO[estado] ?? 'none' }}>
        {anel(42, atrasoExterno)}
        {anel(32, 0)}
        <g style={{ ...centro, animation: NUCLEO[estado] ?? `teoBreath ${r}s ease-in-out infinite` }}>
          <circle cx={50} cy={50} r={23} style={{ fill: 'var(--cor-acao)' }} />
          <g style={{ ...centro, animation: olhos }}>
            {olho(41)}
            {olho(54)}
          </g>
        </g>
      </g>
    </svg>
  );
}
