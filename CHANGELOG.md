# Changelog — ARA 322

Todas as mudanças relevantes do projeto, em ordem cronológica inversa.

## 1.0.1 — 2026-12-08

Correção do CI: a action antiga (`haskell/actions/setup@v2`, sem manutenção desde 2023) instalava outro GHC/Cabal e o `cabal update` dela quebrava com `root.json does not have enough signatures signed with the appropriate keys` do Hackage — o mesmo erro acontecia com o cabal 3.8 do apt. O CI novo é direto e simples: instala o GHC 9.4.7 do apt com o pacote `network` pronto e compila com `ghc --make`, sem action de setup, sem cabal e sem tocar no Hackage. Build, 51 testes e smoke test do `demo` validados no Ubuntu 24.04. O `ara322.cabal` continua no projeto e o README passa a documentar o build direto com o GHC.

## 1.0.0 — 2026-12-08

Primeira versão estável: agente de equações diferenciais ordinárias
em Haskell, com CLI, servidor web local e gráficos SVG.

### Solvers

- Euler, Heun (Euler melhorado) e Runge-Kutta de 4ª ordem, de passo
  fixo, sobre sistemas de EDOs de primeira ordem.
- Passo efetivo ajustado para o último ponto cair exatamente em tFinal.

### Modelos

- Decaimento exponencial, crescimento logístico, resfriamento de
  Newton, circuito RC, queda com arrasto, pêndulo simples,
  Lotka-Volterra (predador-presa) e SIR.
- Soluções exatas com fórmula fechada para os cinco modelos de uma
  variável, para medir o erro dos solvers.

### CLI

- `--version`, `demo` (padrão), `solve --modelo --metodo --t1
  --passo` e `serve [--port 3220]`, sem dependências externas.

### Web

- Servidor HTTP em `127.0.0.1:3220` com `network` (`Socket`).
- Página com seletor de modelo e gráficos SVG (curvas de solução e
  retrato de fase).
- API JSON: `/api/models`, `/api/solve`, `/api/curve.svg`,
  `/api/phase.svg`, `/api/compare`.

### Testes / CI

- Mais de 35 testes: um passo de cada solver com valores conferidos
  à mão, precisão RK4 vs. exata, ordem de convergência, conservação
  de energia (pêndulo), do invariante (Lotka-Volterra) e de S+I+R
  (SIR), JSON, SVG e a API web rota a rota.
- CI com GHC 9.4.7 e Cabal 3.8: `cabal build`, `cabal test` e smoke
  test do `demo`.
