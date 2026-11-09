import './inicio.css';

/** "Carregando" do desenho: três chips e seis linhas pulsando. */
export function Carregando() {
  const larguras = [['42%', '28%'], ['55%', '22%'], ['38%', '30%'], ['48%', '26%'], ['35%', '20%'], ['50%', '24%']];
  return (
    <div className="carregando" aria-busy="true" aria-label="Carregando">
      <div className="carregando__chips">
        <span style={{ width: 96 }} />
        <span style={{ width: 120 }} />
        <span style={{ width: 104 }} />
      </div>
      {larguras.map(([a, b]) => (
        <div key={a} className="carregando__linha">
          <span />
          <span className="carregando__textos">
            <span style={{ width: a, height: 14 }} />
            <span style={{ width: b, height: 11 }} />
          </span>
          <span />
        </div>
      ))}
    </div>
  );
}

/** "Erro do servidor" do desenho; da segunda falha em diante, o atalho para o suporte. */
export function ErroDoServidor({ tentarDeNovo, falhas }: { tentarDeNovo: () => void; falhas: number }) {
  return (
    <div className="estado" role="alert">
      <span aria-hidden="true" className="icone">cloud_off</span>
      <h2>Ops, algo deu errado</h2>
      <p>Não conseguimos falar com a nuvem agora. Suas anotações estão salvas lá — nada se perdeu.</p>
      <button type="button" onClick={tentarDeNovo}>Tentar de novo</button>
      {falhas > 1 && <a href="/suporte">Falar com o suporte</a>}
    </div>
  );
}
