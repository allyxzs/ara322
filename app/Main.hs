-- | ARA 322 — agente de equações diferenciais ordinárias em Haskell.
--
-- CLI sem dependências externas:
-- * @ara322 --version@ — imprime a versão
-- * @ara322@ ou @ara322 demo@ — relatório completo nos modelos
-- * @ara322 solve --modelo <nome> --metodo <euler|heun|rk4> --t1 <t> --passo <h>@
-- * @ara322 serve [--port 3220]@ — servidor web local
module Main (main) where

import System.Environment (getArgs)
import System.Exit (ExitCode(..), exitWith)
import System.IO (hSetEncoding, stdout, utf8)

import ODE.Types (Method(..), parseMethod)
import ODE.Models
  ( Model(..), allModels, modelByName
  , pendulumEnergy, lotkaInvariant )
import ODE.Exact (exactValue, exactError)
import ODE.Solvers (solve, finalState)
import ODE.Web (serve)

version :: String
version = "1.0.0"

-- | Formata um Double em decimal simples: @14@ em vez de @14.0@
-- quando inteiro, e @0.01@ em vez de @1.0e-2@ (o 'show' do Haskell
-- usa notação científica para decimais pequenos). Até 6 casas.
fmt :: Double -> String
fmt x
  | x == fromIntegral (round x :: Integer) && abs x < 1e15
      = show (round x :: Integer)
  | abs x >= 1e-6 && abs x < 1e15
      = let sign = if x < 0 then "-" else ""
            scaled = round (abs x * 1e6) :: Integer
            ip = scaled `div` 1000000
            fp = scaled `mod` 1000000
            frac = reverse (dropWhile (== '0')
                     (reverse (pad6 fp)))
        in sign ++ show ip ++ if null frac then "" else "." ++ frac
  | otherwise = show x
  where
    pad6 n = let s = show n in replicate (6 - length s) '0' ++ s

-- | Formata um tempo com até 6 casas decimais (evita
-- 0.30000000000000004 na tabela do solve).
fmtT :: Double -> String
fmtT t =
  let r = fromIntegral (round (t * 1e6) :: Integer) / 1e6 :: Double
  in fmt r

-- | Formata em notação científica curta para erros pequenos.
fmtErr :: Double -> String
fmtErr x
  | x == 0    = "0"
  | x < 1e-4  = show x
  | otherwise = fmt x

usage :: String
usage = unlines
  [ "ARA 322 " ++ version ++ " — agente de equações diferenciais ordinárias"
  , ""
  , "Uso:"
  , "  ara322                  relatório demo (padrão)"
  , "  ara322 demo             relatório completo nos modelos"
  , "  ara322 solve --modelo <nome> --metodo <euler|heun|rk4> --t1 <t> --passo <h>"
  , "  ara322 serve [--port 3220]    servidor web em 127.0.0.1"
  , "  ara322 --version        imprime a versão"
  , "  ara322 --help           esta ajuda"
  , ""
  , "Modelos: " ++ unwords (map modelName allModels)
  ]

-- | Valor final de um modelo com um método, passo e tempo final.
finalOf :: Method -> Model -> Double -> Double -> [Double]
finalOf mt m h t = finalState mt (modelDeriv m) 0 (modelY0 m) h t

-- | Erro vs. exata do valor final de um modelo.
errorOf :: Method -> Model -> Double -> Double -> Maybe Double
errorOf mt m h t =
  exactError (modelName m) t (finalOf mt m h t)

-- | Relatório completo nos modelos fixos.
cmdDemo :: IO ExitCode
cmdDemo = do
  putStrLn "ARA 322 — Equações Diferenciais Ordinárias (demo)"
  putStrLn "Solvers de passo fixo: Euler, Heun, Runge-Kutta 4"
  putStrLn ""
  -- Decaimento: tabela de erros em t = 1.
  let dec = head [m | m <- allModels, modelName m == "decaimento"]
      ex  = case exactValue "decaimento" 1.0 of Just [v] -> v; _ -> 0
  putStrLn "Decaimento y' = -y, y(0) = 1 — valor em t = 1 (exata: 0.36787944117144233)"
  mapM_ (\mt -> do
    let v = head (finalOf mt dec 0.1 1.0)
        e = abs (v - ex)
    putStrLn ("  " ++ show mt ++ ": " ++ fmt v
              ++ "  erro " ++ fmtErr e)) [Euler, Heun, RK4]
  putStrLn ""
  -- Modelos com solução exata.
  let showExact name t = case [m | m <- allModels, modelName m == name] of
        [m] -> do
          let v  = head (finalOf RK4 m 0.1 t)
              ev = case exactValue name t of Just [x] -> x; _ -> 0
          putStrLn ("  " ++ name ++ " em t = " ++ fmt t
                    ++ ": RK4 " ++ fmt v
                    ++ "  exata " ++ fmt ev
                    ++ "  erro " ++ fmtErr (abs (v - ev)))
        _ -> return ()
  putStrLn "RK4 (h = 0.1) vs. solução exata:"
  showExact "logistica" 5.0
  showExact "resfriamento" 10.0
  showExact "rc" 1.0
  showExact "queda" 10.0
  putStrLn ""
  -- Pêndulo: conservação de energia.
  let pen = head [m | m <- allModels, modelName m == "pendulo"]
      trajPen = solve RK4 (modelDeriv pen) 0 (modelY0 pen) 0.01 10.0
      e0 = pendulumEnergy (modelY0 pen)
      eDrift = maximum
        [ abs (pendulumEnergy y - e0) | (_, y) <- trajPen ]
      thetas = [head y | (_, y) <- trajPen]
  putStrLn ("Pendulo (RK4, h = 0.01, 10 s): deriva de energia "
            ++ fmtErr eDrift ++ " (energia inicial " ++ fmt e0 ++ ")")
  putStrLn ("  theta oscila entre " ++ fmt (minimum thetas)
            ++ " e " ++ fmt (maximum thetas))
  putStrLn ""
  -- Lotka-Volterra: quantidade conservada e oscilação.
  let lk = head [m | m <- allModels, modelName m == "lotka"]
      trajLk = solve RK4 (modelDeriv lk) 0 (modelY0 lk) 0.01 20.0
      v0 = lotkaInvariant (modelY0 lk)
      vDrift = maximum
        [ abs (lotkaInvariant y - v0) | (_, y) <- trajLk ]
      xs = [head y | (_, y) <- trajLk]
      ys = [y !! 1 | (_, y) <- trajLk]
  putStrLn ("Lotka-Volterra (RK4, h = 0.01, 20 s): deriva da quantidade "
            ++ "conservada " ++ fmtErr vDrift)
  putStrLn ("  presas oscilam entre " ++ fmt (minimum xs)
            ++ " e " ++ fmt (maximum xs)
            ++ "; predadores entre " ++ fmt (minimum ys)
            ++ " e " ++ fmt (maximum ys))
  putStrLn ("  equilibrio em (4, 2.75)")
  putStrLn ""
  -- SIR: pico de infectados e conservação.
  let sirM = head [m | m <- allModels, modelName m == "sir"]
      trajSir = solve RK4 (modelDeriv sirM) 0 (modelY0 sirM) 0.1 100.0
      sums = [sum y | (_, y) <- trajSir]
      sumDrift = maximum [abs (s - 1000) | s <- sums]
      peakI = maximum [y !! 1 | (_, y) <- trajSir]
      tPeak = fst (head [(t, y) | (t, y) <- trajSir, y !! 1 == peakI])
      (tEnd, yEnd) = last trajSir
  putStrLn ("SIR (RK4, h = 0.1, 100 dias): pico de infectados "
            ++ fmt peakI ++ " no dia " ++ fmtT tPeak)
  putStrLn ("  S + I + R conservado: deriva maxima " ++ fmtErr sumDrift)
  putStrLn ("  em t = " ++ fmtT tEnd ++ ": S = " ++ fmt (yEnd !! 0)
            ++ ", I = " ++ fmt (yEnd !! 1)
            ++ ", R = " ++ fmt (yEnd !! 2))
  putStrLn ""
  putStrLn "Web: ara322 serve  (http://127.0.0.1:3220)"
  return ExitSuccess

-- | Resolve um modelo e imprime a tabela resumida.
cmdSolve :: [(String, String)] -> IO ExitCode
cmdSolve opts = do
  let mName = lookup "modelo" opts
      mMet  = lookup "metodo" opts
      mT1   = lookup "t1" opts
      mH    = lookup "passo" opts
  case mName of
    Nothing -> do
      putStrLn "erro: --modelo <nome> é obrigatório"
      putStrLn "Modelos: decaimento logistica resfriamento rc queda pendulo lotka sir"
      return (ExitFailure 2)
    Just name -> case modelByName name of
      Nothing -> do
        putStrLn ("erro: modelo desconhecido: " ++ name)
        return (ExitFailure 2)
      Just m -> do
        let metodo = case mMet of
              Nothing -> Just RK4
              Just s  -> parseMethod s
        case metodo of
          Nothing -> do
            putStrLn "erro: --metodo deve ser euler, heun ou rk4"
            return (ExitFailure 2)
          Just mt -> do
            let t1 = maybe (modelT1 m) id (mT1 >>= readMaybeDouble)
                h  = maybe (modelH m) id (mH >>= readMaybeDouble)
            if h <= 0 || t1 <= 0
              then do
                putStrLn "erro: t1 e passo devem ser positivos"
                return (ExitFailure 2)
              else do
                let pts = solve mt (modelDeriv m) 0 (modelY0 m) h t1
                putStrLn ("ARA 322 — " ++ name ++ " (" ++ show mt
                          ++ ", h = " ++ fmt h ++ ", t1 = " ++ fmt t1 ++ ")")
                putStrLn ("Modelo: " ++ modelDesc m)
                putStrLn ("Pontos: " ++ show (length pts))
                putStrLn ("t\t" ++ unwords (modelVars m))
                let showRow (t, y) =
                      fmtT t ++ "\t" ++ unwords (map fmt y)
                    first5 = take 5 pts
                    last5  = drop (length pts - 5) pts
                mapM_ (putStrLn . showRow) first5
                when (length pts > 10) (putStrLn "  ...")
                mapM_ (putStrLn . showRow) last5
                case exactValue name t1 of
                  Just ex -> do
                    let approx = snd (last pts)
                        err = maximum
                          (zipWith (\a b -> abs (a - b)) approx ex)
                    putStrLn ("Exata em t = " ++ fmt t1 ++ ": "
                              ++ unwords (map fmt ex))
                    putStrLn ("Erro: " ++ fmtErr err)
                  Nothing -> return ()
                return ExitSuccess
  where
    readMaybeDouble s = case reads s of
      [(v, "")] -> Just v
      _         -> Nothing
    when True  a = a
    when False _ = return ()

-- | Extrai pares --chave valor da lista de argumentos.
parseFlags :: [String] -> [(String, String)]
parseFlags [] = []
parseFlags ("--modelo":v:rest) = ("modelo", v) : parseFlags rest
parseFlags ("--metodo":v:rest) = ("metodo", v) : parseFlags rest
parseFlags ("--t1":v:rest)     = ("t1", v) : parseFlags rest
parseFlags ("--passo":v:rest)  = ("passo", v) : parseFlags rest
parseFlags (_:rest)            = parseFlags rest

-- | Extrai a porta de --port N (padrão 3220).
parsePort :: [String] -> Either String Int
parsePort [] = Right 3220
parsePort ("--port":v:rest) = case reads v of
  [(p, "")] -> if p > 0 && p < 65536
                 then parsePortRest rest p
                 else Left ("porta inválida: " ++ v)
  _         -> Left ("porta inválida: " ++ v)
  where
    parsePortRest [] p = Right p
    parsePortRest _  _ = Left "argumento desconhecido em serve"
parsePort (x:_) = Left ("argumento desconhecido: " ++ x)

main :: IO ()
main = do
  -- Saída em UTF-8 mesmo com locale C (o demo usa travessão e acentos).
  hSetEncoding stdout utf8
  args <- getArgs
  code <- case args of
    [] -> cmdDemo
    ["--version"] -> do
      putStrLn ("ARA 322 " ++ version)
      return ExitSuccess
    ["--help"] -> do
      putStr usage
      return ExitSuccess
    ["-h"] -> do
      putStr usage
      return ExitSuccess
    ["demo"] -> cmdDemo
    ("solve":rest) -> cmdSolve (parseFlags rest)
    ("serve":rest) -> case parsePort rest of
      Left err -> do
        putStrLn ("erro: " ++ err)
        return (ExitFailure 2)
      Right port -> do
        serve port
        return ExitSuccess
    (other:_) -> do
      putStrLn ("erro: comando desconhecido: " ++ other)
      putStr usage
      return (ExitFailure 2)
  exitWith code
