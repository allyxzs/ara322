-- | Testes do ARA 322 — runner próprio, só @base@.
--
-- Cada teste é um par (nome, passou?). O runner imprime
-- @[OK]@/@[FALHOU]@ por teste e, no fim, o total; sai com
-- erro se algum teste falhar.
module Main (main) where

import Data.List (isInfixOf)
import System.Exit (exitFailure, exitSuccess)

import ODE.Types (Method(..))
import ODE.Models
  ( Model(..), allModels, modelByName
  , pendulumEnergy, lotkaInvariant )
import ODE.Exact (exactValue)
import ODE.Solvers (eulerStep, heunStep, rk4Step, solve, finalState)
import ODE.Json (jsonEscape, jsonSolution)
import ODE.SVG (plotCurve, phasePortrait)
import ODE.Web (handleRequest)

-- | Aproximação com tolerância absoluta.
approx :: Double -> Double -> Double -> Bool
approx tol a b = abs (a - b) < tol

-- | Derivada do decaimento, para os testes de um passo.
decF :: Double -> [Double] -> [Double]
decF _ [y] = [-y]
decF _ _    = [0]

-- | Trajetória do pêndulo (RK4, h = 0.01, 10 s).
pendulumTraj :: [(Double, [Double])]
pendulumTraj =
  let m = head [x | x <- allModels, modelName x == "pendulo"]
  in solve RK4 (modelDeriv m) 0 (modelY0 m) 0.01 10.0

-- | Trajetória do Lotka-Volterra (RK4, h = 0.01, 20 s).
lotkaTraj :: [(Double, [Double])]
lotkaTraj =
  let m = head [x | x <- allModels, modelName x == "lotka"]
  in solve RK4 (modelDeriv m) 0 (modelY0 m) 0.01 20.0

-- | Trajetória do SIR (RK4, h = 0.1, 100 dias).
sirTraj :: [(Double, [Double])]
sirTraj =
  let m = head [x | x <- allModels, modelName x == "sir"]
  in solve RK4 (modelDeriv m) 0 (modelY0 m) 0.1 100.0

-- | Primeiro máximo local de theta após t = 1.5 s (pêndulo).
firstThetaPeak :: Maybe (Double, Double)
firstThetaPeak =
  let pts = [ (t, head y) | (t, y) <- pendulumTraj, t >= 1.5, t <= 3.0 ]
      triples = zip3 pts (drop 1 pts) (drop 2 pts)
      peaks = [ b | (a, b, c) <- triples
                  , snd b >= snd a && snd b >= snd c ]
  in case peaks of
       (t, v) : _ -> Just (t, v)
       []         -> Nothing

tests :: [(String, Bool)]
tests =
  -- Um passo de cada solver no decaimento (h = 0.1, y0 = 1).
  [ ("euler um passo: 0.9"
    , approx 1e-12 (head (eulerStep decF 0 [1.0] 0.1)) 0.9)
  , ("heun um passo: 0.905"
    , approx 1e-12 (head (heunStep decF 0 [1.0] 0.1)) 0.905)
  , ("rk4 um passo: 0.9048375"
    , approx 1e-9 (head (rk4Step decF 0 [1.0] 0.1)) 0.9048375)
  -- RK4 vs. solução exata nos modelos com fórmula fechada.
  , ("rk4 decaimento t=1 erro < 1e-6"
    , let v = head (finalState RK4 decF 0 [1.0] 0.1 1.0)
      in abs (v - exp (-1)) < 1e-6)
  , ("rk4 logistica t=5 erro < 1e-4"
    , let m = head [x | x <- allModels, modelName x == "logistica"]
          v = head (finalState RK4 (modelDeriv m) 0 (modelY0 m) 0.1 5.0)
          e = 1 / (1 + 9 * exp (-5))
      in abs (v - e) < 1e-4)
  , ("rk4 resfriamento t=10 erro < 1e-4"
    , let m = head [x | x <- allModels, modelName x == "resfriamento"]
          v = head (finalState RK4 (modelDeriv m) 0 (modelY0 m) 0.1 10.0)
          e = 20 + 80 * exp (-1)
      in abs (v - e) < 1e-4)
  , ("rk4 rc t=1 erro < 1e-4"
    , let m = head [x | x <- allModels, modelName x == "rc"]
          v = head (finalState RK4 (modelDeriv m) 0 (modelY0 m) 0.1 1.0)
          e = 5 * (1 - exp (-1))
      in abs (v - e) < 1e-4)
  , ("rk4 queda t=10 erro < 1e-3"
    , let m = head [x | x <- allModels, modelName x == "queda"]
          v = head (finalState RK4 (modelDeriv m) 0 (modelY0 m) 0.1 10.0)
          e = 98.1 * (1 - exp (-1))
      in abs (v - e) < 1e-3)
  -- Comparação de erros e ordem de convergência.
  , ("erro euler > 100x erro rk4 (decaimento)"
    , let eE = abs (head (finalState Euler decF 0 [1.0] 0.1 1.0) - exp (-1))
          eR = abs (head (finalState RK4 decF 0 [1.0] 0.1 1.0) - exp (-1))
      in eE > 100 * eR)
  , ("heun melhor que euler (decaimento)"
    , let eE = abs (head (finalState Euler decF 0 [1.0] 0.1 1.0) - exp (-1))
          eH = abs (head (finalState Heun decF 0 [1.0] 0.1 1.0) - exp (-1))
      in eH < eE)
  , ("convergencia rk4: fator > 8 ao dividir h por 2"
    , let e1 = abs (head (finalState RK4 decF 0 [1.0] 0.1 1.0) - exp (-1))
          e2 = abs (head (finalState RK4 decF 0 [1.0] 0.05 1.0) - exp (-1))
      in e1 / e2 > 8)
  -- Pêndulo: energia e oscilação.
  , ("pendulo: deriva de energia < 1e-3"
    , let e0 = pendulumEnergy [0.5, 0.0]
          drift = maximum
            [ abs (pendulumEnergy y - e0) | (_, y) <- pendulumTraj ]
      in drift < 1e-3)
  , ("pendulo: theta oscila (min < 0, max > 0.4)"
    , let ths = [head y | (_, y) <- pendulumTraj]
      in minimum ths < 0 && maximum ths > 0.4)
  , ("pendulo: theta volta a 0.5 entre 1.9 e 2.2 s"
    , case firstThetaPeak of
        Just (t, v) -> t >= 1.9 && t <= 2.2 && v > 0.49
        Nothing     -> False)
  -- Lotka-Volterra: invariante, positividade, oscilação, equilíbrio.
  , ("lotka: deriva do invariante < 1e-2"
    , let v0 = lotkaInvariant [10.0, 5.0]
          drift = maximum
            [ abs (lotkaInvariant y - v0) | (_, y) <- lotkaTraj ]
      in drift < 1e-2)
  , ("lotka: x e y permanecem positivos"
    , all (\(_, y) -> head y > 0 && y !! 1 > 0) lotkaTraj)
  , ("lotka: x oscila (max > 10, min < 10)"
    , let xs = [head y | (_, y) <- lotkaTraj]
      in maximum xs > 10 && minimum xs < 10)
  , ("lotka: derivada no equilibrio (4, 2.75) ~ zero"
    , let m = head [x | x <- allModels, modelName x == "lotka"]
          [dx, dy] = modelDeriv m 0 [4.0, 2.75]
      in abs dx < 1e-12 && abs dy < 1e-12)
  -- SIR: conservação, pico e declínio.
  , ("sir: S+I+R conservado (< 1e-9)"
    , maximum [abs (sum y - 1000) | (_, y) <- sirTraj] < 1e-9)
  , ("sir: pico de I > 100"
    , maximum [y !! 1 | (_, y) <- sirTraj] > 100)
  , ("sir: I decresce depois do pico"
    , let peak = maximum [y !! 1 | (_, y) <- sirTraj]
          finalI = (snd (last sirTraj)) !! 1
      in finalI < peak)
  , ("sir: R final > 100"
    , (snd (last sirTraj)) !! 2 > 100)
  -- Queda: faixa e velocidade terminal.
  , ("queda: v(10) entre 60 e 70"
    , let m = head [x | x <- allModels, modelName x == "queda"]
          v = head (finalState RK4 (modelDeriv m) 0 (modelY0 m) 0.1 10.0)
      in v > 60 && v < 70)
  , ("queda: v(100) > 90 (perto da terminal 98.1)"
    , let m = head [x | x <- allModels, modelName x == "queda"]
          v = head (finalState RK4 (modelDeriv m) 0 (modelY0 m) 0.1 100.0)
      in v > 90)
  -- Soluções exatas.
  , ("exata decaimento t=1 = e^-1"
    , case exactValue "decaimento" 1.0 of
        Just [v] -> approx 1e-12 v (exp (-1))
        _        -> False)
  , ("exata logistica t=5 ~ 0.9428"
    , case exactValue "logistica" 5.0 of
        Just [v] -> approx 1e-3 v 0.9428
        _        -> False)
  , ("exata resfriamento t=10 ~ 49.4304"
    , case exactValue "resfriamento" 10.0 of
        Just [v] -> approx 1e-3 v 49.4304
        _        -> False)
  , ("exata rc t=1 ~ 3.1606"
    , case exactValue "rc" 1.0 of
        Just [v] -> approx 1e-3 v 3.1606
        _        -> False)
  , ("exata queda t=10 ~ 62.01"
    , case exactValue "queda" 10.0 of
        Just [v] -> approx 1e-2 v 62.01
        _        -> False)
  , ("exata pendulo = Nothing"
    , exactValue "pendulo" 1.0 == Nothing)
  , ("exata lotka = Nothing"
    , exactValue "lotka" 1.0 == Nothing)
  , ("exata sir = Nothing"
    , exactValue "sir" 1.0 == Nothing)
  -- Modelos.
  , ("modelByName decaimento existe"
    , case modelByName "decaimento" of
        Just m  -> modelName m == "decaimento"
        Nothing -> False)
  , ("modelByName desconhecido = Nothing"
    , case modelByName "nada" of
        Nothing -> True
        Just _  -> False)
  , ("allModels tem 8 modelos"
    , length allModels == 8)
  -- JSON.
  , ("jsonSolution contem t e y"
    , let j = jsonSolution [(0.0, [1.0]), (0.1, [0.9])]
      in "\"t\":0" `isInfixOf` j && "\"y\":[1]" `isInfixOf` j)
  , ("jsonEscape escapa aspas"
    , jsonEscape "a\"b" == "\"a\\\"b\"")
  -- SVG.
  , ("plotCurve contem svg e polyline"
    , let s = plotCurve [(0.0, [1.0]), (1.0, [0.5])] 0
      in "<svg" `isInfixOf` s && "polyline" `isInfixOf` s)
  , ("phasePortrait contem svg e equilibrio"
    , let s = phasePortrait lotkaTraj
      in "<svg" `isInfixOf` s && "equilibrio" `isInfixOf` s)
  -- Web (handleRequest pura).
  , ("GET / -> 200 com ARA 322"
    , let (st, _, body) = handleRequest "GET" "/"
      in st == 200 && "ARA 322" `isInfixOf` body)
  , ("GET /api/models -> 200 com decaimento"
    , let (st, _, body) = handleRequest "GET" "/api/models"
      in st == 200 && "decaimento" `isInfixOf` body)
  , ("GET /api/solve sem modelo -> 400"
    , let (st, _, _) = handleRequest "GET" "/api/solve"
      in st == 400)
  , ("GET /api/solve modelo desconhecido -> 400"
    , let (st, _, _) = handleRequest "GET" "/api/solve?modelo=nada"
      in st == 400)
  , ("GET /api/solve decaimento rk4 -> 200"
    , let (st, _, body) =
            handleRequest "GET"
              "/api/solve?modelo=decaimento&metodo=rk4&t1=1&passo=0.1"
      in st == 200 && "\"modelo\":\"decaimento\"" `isInfixOf` body)
  , ("GET rota desconhecida -> 404"
    , let (st, _, _) = handleRequest "GET" "/api/nada"
      in st == 404)
  , ("POST / -> 405"
    , let (st, _, _) = handleRequest "POST" "/"
      in st == 405)
  , ("GET /api/compare decaimento -> 200 com rk4"
    , let (st, _, body) =
            handleRequest "GET" "/api/compare?modelo=decaimento"
      in st == 200 && "\"rk4\"" `isInfixOf` body)
  , ("GET /api/curve.svg -> 200 com svg"
    , let (st, _, body) =
            handleRequest "GET" "/api/curve.svg?modelo=logistica&metodo=rk4&var=0"
      in st == 200 && "<svg" `isInfixOf` body)
  , ("GET /api/phase.svg -> 200 com svg"
    , let (st, _, body) = handleRequest "GET" "/api/phase.svg"
      in st == 200 && "<svg" `isInfixOf` body)
  -- solve: contagem de pontos e tempo final exato.
  , ("solve decaimento h=0.1 t=1 tem 11 pontos"
    , length (solve RK4 decF 0 [1.0] 0.1 1.0) == 11)
  , ("solve ultimo tempo exatamente tFinal"
    , let pts = solve RK4 decF 0 [1.0] 0.1 1.0
      in fst (last pts) == 1.0)
  ]

main :: IO ()
main = do
  results <- mapM runTest tests
  let passed = length (filter id results)
      failed = length results - passed
  putStrLn ("")
  putStrLn (show passed ++ " passed, " ++ show failed ++ " failed")
  if failed > 0 then exitFailure else exitSuccess
  where
    runTest (name, ok) = do
      putStrLn ((if ok then "[OK] " else "[FALHOU] ") ++ name)
      return ok
