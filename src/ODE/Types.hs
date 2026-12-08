-- | Tipos centrais do ARA 322.
--
-- Um sistema de EDOs de primeira ordem é descrito por uma derivada
-- @f t y@ (tempo e estado atual) que devolve a derivada do estado.
-- O estado é um vetor de 'Double': sistemas de ordem maior (como o
-- pêndulo) viram sistemas de primeira ordem com mais variáveis.
module ODE.Types where

-- | Estado do sistema: um vetor de valores reais.
type State = [Double]

-- | Derivada: dado o tempo e o estado atual, devolve dy/dt.
type Derivative = Double -> State -> State

-- | Método de integração de passo fixo.
data Method = Euler | Heun | RK4
  deriving (Eq, Show)

-- | Um solver: método, derivada, tempo inicial, estado inicial,
-- passo h e tempo final. Devolve a lista de (tempo, estado),
-- incluindo o ponto inicial e o ponto final exato em tFinal.
type Solver = Method -> Derivative -> Double -> State -> Double -> Double
            -> [(Double, State)]

-- | Lê o nome de um método a partir da CLI ou da API.
-- Aceita "euler", "heun" e "rk4" (insensível a maiúsculas).
parseMethod :: String -> Maybe Method
parseMethod s = case map toLowerAscii s of
  "euler" -> Just Euler
  "heun"  -> Just Heun
  "rk4"   -> Just RK4
  _       -> Nothing
  where
    toLowerAscii c
      | c >= 'A' && c <= 'Z' = toEnum (fromEnum c + 32)
      | otherwise            = c
