<div align="center">
  <img src="assets/logo.svg" width="560" alt="ARA 322 — ODE Agent">
  <p><strong>🌀 O futuro, uma derivada de cada vez.</strong></p>
  <p>Equações diferenciais ordinárias em Haskell puro: Euler, Heun e Runge-Kutta 4, com modelos clássicos, comparação com a solução exata e gráficos SVG no navegador.</p>
  <p>
    <img src="https://img.shields.io/badge/vers%C3%A3o-1.0.0-7c4dff?style=flat-square" alt="versão 1.0.0">
    <img src="https://img.shields.io/badge/GHC-9.4.7%2B-5e5086?style=flat-square&logo=haskell&logoColor=white" alt="GHC 9.4.7+">
    <img src="https://img.shields.io/badge/licen%C3%A7a-MIT-00c853?style=flat-square" alt="licença MIT">
    <img src="https://github.com/allyxzs/ara322/actions/workflows/ci.yml/badge.svg" alt="CI">
  </p>
</div>

---

## ✨ O que é o ARA 322?

Uma equação diferencial é uma receita que diz **como uma quantidade muda** — e o futuro é só a soma de todas essas pequenas mudanças. O ARA 322 é um agente que vive nesse mundo: ele pega a receita, integra passo a passo e desenha o futuro como uma curva.

> 🧭 **Pense nele como um cronista do tempo:** dada a regra da mudança, ele conta o que acontece depois — quantos infectados no pico da epidemia, quando o pêndulo volta, se as presas e os predadores entram em equilíbrio.

![Prévia ilustrativa do retrato de fase do Lotka-Volterra](assets/phase.svg)

Tudo em **Haskell, só `base` + `network`** — nenhuma dependência externa. As funções são puras, os testes conferem cada número com a solução exata e o servidor web desenha as curvas em SVG.

## 🧮 Modelos

| Modelo | Equação | Estado inicial | Até |
| --- | --- | --- | --- |
| **Decaimento** | y' = −y | y(0) = 1 | t = 1 |
| **Logística** | y' = y (1 − y) | y(0) = 0,1 | t = 5 |
| **Resfriamento** | T' = −0,1 (T − 20) | T(0) = 100 | t = 10 |
| **Circuito RC** | V' = 5 − V | V(0) = 0 | t = 1 |
| **Queda com arrasto** | v' = 9,81 − 0,1 v | v(0) = 0 | t = 10 |
| **Pêndulo** | θ'' = −9,81 sin θ | θ(0) = 0,5, ω(0) = 0 | t = 10 |
| **Lotka-Volterra** | x' = 1,1x − 0,4xy, y' = 0,1xy − 0,4y | x(0) = 10, y(0) = 5 | t = 20 |
| **SIR** | S' = −0,3SI/1000, I' = 0,3SI/1000 − 0,1I, R' = 0,1I | S(0) = 999, I(0) = 1, R(0) = 0 | t = 100 |

Valores que o projeto garante: **RK4 no decaimento erra 3,3×10⁻⁷** em t = 1 (o Euler erra 0,019 — mais de 50 mil vezes pior), **o pêndulo conserva a energia** (deriva de 1,5×10⁻⁸ em 10 s), **o Lotka-Volterra conserva seu invariante** (deriva de 1,4×10⁻¹⁰ em 20 s) e **o SIR conserva S + I + R = 1000** (deriva de 8×10⁻¹³ em 100 dias).

## 🔢 Solvers

| Método | Ordem de convergência | Ideia |
| --- | --- | --- |
| **Euler** | 1 | Um passo na direção da derivada atual |
| **Heun** | 2 | Prediz com Euler e corrige com a média das derivadas |
| **Runge-Kutta 4** | 4 | Quatro avaliações por passo, erro O(h⁴) |

Dividir o passo por 2 no decaimento com RK4 reduz o erro por um fator maior que 8 — a assinatura da ordem 4, conferida nos testes.

## 🏗️ Como funciona

```mermaid
flowchart LR
    A[CLI ou Web] --> B[Model]
    B --> C[Solvers]
    C --> D[JSON / texto]
    C --> E[SVG]
    D --> F[Terminal]
    E --> G[Navegador]
```

1. **Modela:** cada `Model` guarda a derivada, o estado inicial, o tempo final e o passo padrão.
2. **Integra:** as funções de `Solvers` são puras sobre a derivada — fáceis de testar e reutilizar.
3. **Confere:** onde existe fórmula fechada, `Exact` compara a aproximação com a solução exata.
4. **Mostra:** a CLI imprime o relatório em texto e o servidor web desenha as curvas em SVG.

## 🖼️ O retrato de fase

No Lotka-Volterra, presas e predadores nunca se estabilizam — eles giram para sempre em uma órbita fechada ao redor do equilíbrio (4, 2,75):

![Retrato de fase do Lotka-Volterra](assets/print.png)

![Animação: curva logística e órbita do Lotka-Volterra](assets/demo.gif)

## 📦 Instalação

Requer GHC **9.4.7+** (só `base` e `network`, nenhuma dependência externa). No Ubuntu, o GHC do apt já traz tudo:

```bash
sudo apt install ghc libghc-network-dev
git clone https://github.com/allyxzs/ara322.git
cd ara322
ghc --make -isrc -O2 app/Main.hs -o ara322
```

O CI compila do mesmo jeito, direto com o GHC — sem action de setup e sem cabal, porque o `cabal update` quebrava com erro de assinatura do `root.json` do Hackage. O arquivo `ara322.cabal` continua no projeto para quem já usa cabal com o índice local populado.

## 🚀 Uso

```bash
./ara322 --version   # ARA 322 1.0.0
./ara322             # relatório demo (padrão)
./ara322 demo        # o mesmo, explícito
./ara322 solve --modelo logistica --metodo rk4 --t1 5 --passo 0.1
./ara322 serve       # web em http://127.0.0.1:3220
./ara322 serve --port 8080
```

### Relatório demo

```bash
$ ./ara322 demo
ARA 322 — Equações Diferenciais Ordinárias (demo)
Solvers de passo fixo: Euler, Heun, Runge-Kutta 4

Decaimento y' = -y, y(0) = 1 — valor em t = 1 (exata: 0.36787944117144233)
  Euler: 0.348678  erro 0.019201
  Heun: 0.368541  erro 0.000662
  RK4: 0.36788  erro 3.3324105608301124e-7

RK4 (h = 0.1) vs. solução exata:
  logistica em t = 5: RK4 0.942826  exata 0.942826  erro 7.274513824651052e-8
  resfriamento em t = 10: RK4 49.430355  exata 49.430355  erro 2.4730297809583135e-9
  rc em t = 1: RK4 3.160601  exata 3.160603  erro 1.6662052804150562e-6
  queda em t = 10: RK4 62.011027  exata 62.011027  erro 3.0325821853693924e-9

Pendulo (RK4, h = 0.01, 10 s): deriva de energia 1.4896595956770398e-8 (energia inicial -8.609085)
  theta oscila entre -0.5 e 0.5

Lotka-Volterra (RK4, h = 0.01, 20 s): deriva da quantidade conservada 1.3994722047883101e-10
  presas oscilam entre 0.50853 e 13.675981; predadores entre 0.915765 e 6.155406
  equilibrio em (4, 2.75)

SIR (RK4, h = 0.1, 100 dias): pico de infectados 300.793363 no dia 38.4
  S + I + R conservado: deriva maxima 7.958078640513122e-13
  em t = 100: S = 60.342629, I = 4.085377, R = 935.571994

Web: ara322 serve  (http://127.0.0.1:3220)
```

### Resolver um modelo

```bash
$ ./ara322 solve --modelo logistica --metodo rk4 --t1 5 --passo 0.1
ARA 322 — logistica (RK4, h = 0.1, t1 = 5)
Modelo: Crescimento logistico: y' = y (1 - y), y(0) = 0.1
Pontos: 51
t	y
0	0.1
0.1	0.109367
0.2	0.119495
0.3	0.130423
0.4	0.142189
  ...
4.6	0.917039
4.7	0.924336
4.8	0.93104
4.9	0.93719
5	0.942826
Exata em t = 5: 0.942826
Erro: 7.274513824651052e-8
```

## 🌐 Servidor web

```bash
./ara322 serve   # http://127.0.0.1:3220
```

A página tem um seletor de modelo, botões de método e mostra a curva em SVG e a solução em JSON:

| Método | Rota | Retorno |
| --- | --- | --- |
| `GET` | `/` | Página com seletor de modelo e gráficos |
| `GET` | `/api/models` | Modelos disponíveis em JSON |
| `GET` | `/api/solve?modelo=logistica&metodo=rk4&t1=5&passo=0.1` | Solução em JSON (até 1000 pontos) |
| `GET` | `/api/curve.svg?modelo=lotka&metodo=rk4&var=0` | Curva da variável em SVG |
| `GET` | `/api/phase.svg` | Retrato de fase do Lotka-Volterra |
| `GET` | `/api/compare?modelo=decaimento` | Erros de Euler/Heun/RK4 vs. exata |

```bash
$ curl -s "http://127.0.0.1:3220/api/compare?modelo=decaimento"
{"modelo":"decaimento","t":1,"exata":[0.36787944117144233],"erros":{"euler":1.9201001071442347e-2,"heun":6.615436621095205e-4,"rk4":3.3324105608301124e-7}}
```

## 🗂️ Estrutura do projeto

```text
ara322.cabal            pacote ara322 1.0.0, só base + network
src/
  ODE/Types.hs         State, Derivative, Method, parseMethod
  ODE/Solvers.hs       Euler, Heun, RK4, solve
  ODE/Models.hs        8 modelos prontos + energia e invariante
  ODE/Exact.hs         soluções exatas com fórmula fechada
  ODE/Json.hs          JSON manual (sem aeson)
  ODE/SVG.hs           curvas de solução e retrato de fase
  ODE/Web.hs           servidor HTTP com network + API JSON
app/
  Main.hs              CLI: demo, solve, serve, --version
test/
  Main.hs              51 testes, runner próprio (só base)
assets/                logo.svg, phase.svg, demo.gif, print.png
tools/make_gifs.py     gera demo.gif, print.png e phase.svg com PIL
LICENSE                licença MIT
CHANGELOG.md           histórico de versões
```

## ✅ Testes

```bash
ghc --make -isrc -O2 test/Main.hs -o test-ara322
./test-ara322
ghc --make -isrc -O2 app/Main.hs -o ara322
./ara322 demo
```

A suíte cobre um passo de cada solver com valores conferidos à mão (Euler 0,9; Heun 0,905; RK4 0,9048375 no decaimento), a precisão do RK4 contra a exata nos cinco modelos com fórmula fechada, o erro do Euler mais de 100× o do RK4, a ordem de convergência (fator > 8 ao dividir o passo por 2), a conservação de energia do pêndulo, do invariante do Lotka-Volterra e de S + I + R no SIR, o equilíbrio do Lotka-Volterra, JSON, SVG e a API web rota a rota — incluindo 400, 404 e 405.

## 🗺️ Roadmap

- Passo adaptativo (RK45 com controle de erro)
- Método dos eventos: detectar o instante exato do pico e dos cruzamentos
- Importar modelos de um arquivo (equação como texto)
- Layout com sliders de parâmetros no navegador

## 📄 Licença

MIT — veja [LICENSE](LICENSE).
