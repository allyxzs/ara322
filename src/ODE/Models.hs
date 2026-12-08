-- | Modelos prontos do ARA 322: sistemas de EDOs de primeira ordem
-- com parâmetros fixos, usados pela CLI, pela web e pelos testes.
module ODE.Models where

import ODE.Types

-- | Um modelo: nome, descrição em pt-BR, derivada, estado inicial,
-- tempo final padrão, passo padrão e nomes das variáveis.
data Model = Model
  { modelName  :: String
  , modelDesc  :: String
  , modelDeriv :: Derivative
  , modelY0    :: State
  , modelT1    :: Double
  , modelH     :: Double
  , modelVars  :: [String]
  }

-- | Decaimento exponencial: y' = -y, y(0) = 1.
decaimento :: Model
decaimento = Model
  "decaimento"
  "Decaimento exponencial: y' = -y, y(0) = 1"
  (\_ y -> [ - head y ])
  [1.0] 1.0 0.1 ["y"]

-- | Crescimento logístico: y' = y (1 - y), y(0) = 0.1 (r = 1, K = 1).
logistica :: Model
logistica = Model
  "logistica"
  "Crescimento logistico: y' = y (1 - y), y(0) = 0.1"
  (\_ y -> let v = head y in [ v * (1 - v) ])
  [0.1] 5.0 0.1 ["y"]

-- | Resfriamento de Newton: T' = -0.1 (T - 20), T(0) = 100.
resfriamento :: Model
resfriamento = Model
  "resfriamento"
  "Resfriamento de Newton: T' = -0.1 (T - 20), T(0) = 100"
  (\_ y -> [ -0.1 * (head y - 20) ])
  [100.0] 10.0 0.1 ["T"]

-- | Circuito RC: V' = (5 - V) / 1, V(0) = 0.
rc :: Model
rc = Model
  "rc"
  "Circuito RC: V' = (5 - V), V(0) = 0"
  (\_ y -> [ 5 - head y ])
  [0.0] 1.0 0.1 ["V"]

-- | Queda com arrasto linear: v' = 9.81 - 0.1 v, v(0) = 0.
-- Velocidade terminal: 98.1.
queda :: Model
queda = Model
  "queda"
  "Queda com arrasto: v' = 9.81 - 0.1 v, v(0) = 0"
  (\_ y -> [ 9.81 - 0.1 * head y ])
  [0.0] 10.0 0.1 ["v"]

-- | Pêndulo simples: theta'' = -9.81 sin(theta), estado [theta, omega].
-- Energia E = 0.5 omega^2 - 9.81 cos(theta) é conservada.
pendulo :: Model
pendulo = Model
  "pendulo"
  "Pendulo simples: theta'' = -9.81 sin(theta), theta(0) = 0.5"
  (\_ y -> case y of
             [th, om] -> [om, -9.81 * sin th]
             _        -> [0, 0])
  [0.5, 0.0] 10.0 0.01 ["theta", "omega"]

-- | Lotka-Volterra (predador-presa):
-- x' = 1.1 x - 0.4 x y, y' = 0.1 x y - 0.4 y.
-- Equilíbrio em (4, 2.75). A quantidade
-- V = 0.1 x - 0.4 ln x + 0.4 y - 1.1 ln y é conservada.
lotka :: Model
lotka = Model
  "lotka"
  "Lotka-Volterra: x' = 1.1x - 0.4xy, y' = 0.1xy - 0.4y"
  (\_ y -> case y of
             [x, yy] -> [1.1 * x - 0.4 * x * yy, 0.1 * x * yy - 0.4 * yy]
             _       -> [0, 0])
  [10.0, 5.0] 20.0 0.01 ["presas", "predadores"]

-- | Modelo SIR: S' = -0.3 S I / 1000, I' = 0.3 S I / 1000 - 0.1 I,
-- R' = 0.1 I. S + I + R = 1000 é conservado.
sir :: Model
sir = Model
  "sir"
  "Modelo SIR: beta = 0.3, gama = 0.1, N = 1000"
  (\_ y -> case y of
             [s, i, _r] ->
               let inf = 0.3 * s * i / 1000
               in [-inf, inf - 0.1 * i, 0.1 * i]
             _ -> [0, 0, 0])
  [999.0, 1.0, 0.0] 100.0 0.1 ["S", "I", "R"]

-- | Todos os modelos, na ordem de apresentação.
allModels :: [Model]
allModels =
  [ decaimento, logistica, resfriamento, rc
  , queda, pendulo, lotka, sir
  ]

-- | Busca um modelo pelo nome.
modelByName :: String -> Maybe Model
modelByName name = lookup name [(modelName m, m) | m <- allModels]

-- | Nomes de todos os modelos.
modelNames :: [String]
modelNames = map modelName allModels

-- | Energia do pêndulo: E = 0.5 omega^2 - 9.81 cos(theta).
pendulumEnergy :: State -> Double
pendulumEnergy [th, om] = 0.5 * om * om - 9.81 * cos th
pendulumEnergy _        = 0

-- | Quantidade conservada do Lotka-Volterra:
-- V = 0.1 x - 0.4 ln x + 0.4 y - 1.1 ln y.
lotkaInvariant :: State -> Double
lotkaInvariant [x, y] = 0.1 * x - 0.4 * log x + 0.4 * y - 1.1 * log y
lotkaInvariant _      = 0
