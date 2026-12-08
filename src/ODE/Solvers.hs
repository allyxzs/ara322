-- | Solvers de passo fixo para EDOs: Euler, Heun (Euler melhorado)
-- e Runge-Kutta de 4ª ordem.
--
-- Todos operam sobre 'ODE.Types.Derivative' e estados @[Double]@,
-- de modo que sistemas de várias equações são tratados da mesma
-- forma que uma única equação.
module ODE.Solvers where

import ODE.Types

-- | Um passo de Euler: @y + h * f(t, y)@.
eulerStep :: Derivative -> Double -> State -> Double -> State
eulerStep f t y h = zipWith (+) y (map (* h) (f t y))

-- | Um passo de Heun (preditor-corretor):
-- prediz com Euler e corrige com a média das derivadas.
heunStep :: Derivative -> Double -> State -> Double -> State
heunStep f t y h =
  let k1    = f t y
      yPred = zipWith (+) y (map (* h) k1)
      k2    = f (t + h) yPred
      avg   = zipWith (\a b -> (a + b) / 2) k1 k2
  in zipWith (+) y (map (* h) avg)

-- | Um passo de Runge-Kutta clássico de 4ª ordem.
rk4Step :: Derivative -> Double -> State -> Double -> State
rk4Step f t y h =
  let k1 = f t y
      k2 = f (t + h / 2) (zipWith (+) y (map (* (h / 2)) k1))
      k3 = f (t + h / 2) (zipWith (+) y (map (* (h / 2)) k2))
      k4 = f (t + h)     (zipWith (+) y (map (* h) k3))
      comb = zipWith (+)
               (zipWith (+) k1 (map (* 2) k2))
               (zipWith (+) (map (* 2) k3) k4)
  in zipWith (+) y (map (* (h / 6)) comb)

-- | Aplica um passo do método escolhido.
step :: Method -> Derivative -> Double -> State -> Double -> State
step Euler = eulerStep
step Heun  = heunStep
step RK4   = rk4Step

-- | Integra de @t0@ até @tFinal@ com passo @h@.
-- O número de passos é @round((tFinal - t0) / h)@ e o passo efetivo
-- é ajustado para que o último ponto caia exatamente em @tFinal@.
-- A lista devolvida inclui o ponto inicial e o ponto final.
solve :: Method -> Derivative -> Double -> State -> Double -> Double
      -> [(Double, State)]
solve m f t0 y0 h tFinal =
  let n     = max 1 (round ((tFinal - t0) / h))
      hh    = (tFinal - t0) / fromIntegral n
      s     = step m f
      times = [ if i == n then tFinal else t0 + fromIntegral i * hh
              | i <- [0 .. n] ]
      states = scanl (\y t -> s t y hh) y0 (init times)
  in zip times states

-- | Estado final da integração (atalho para o último ponto).
finalState :: Method -> Derivative -> Double -> State -> Double -> Double
           -> State
finalState m f t0 y0 h tFinal = snd (last (solve m f t0 y0 h tFinal))
