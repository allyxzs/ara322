-- | Codificação JSON manual (sem aeson): o ARA 322 não usa
-- nenhuma dependência além de @base@ e @network@.
module ODE.Json where

import ODE.Types (State)

-- | Escapa uma string para JSON (aspas, barra invertida e controles).
jsonEscape :: String -> String
jsonEscape s = '"' : concatMap esc s ++ "\""
  where
    esc '"'  = "\\\""
    esc '\\' = "\\\\"
    esc '\n' = "\\n"
    esc '\r' = "\\r"
    esc '\t' = "\\t"
    esc c
      | c < ' '   = "\\u" ++ hex4 (fromEnum c)
      | otherwise = [c]
    hex4 n =
      let h = "0123456789abcdef"
          d3 = h !! ((n `div` 4096) `mod` 16)
          d2 = h !! ((n `div` 256) `mod` 16)
          d1 = h !! ((n `div` 16) `mod` 16)
          d0 = h !! (n `mod` 16)
      in [d3, d2, d1, d0]

-- | Formata um número como JSON: @4@ em vez de @4.0@ quando inteiro.
fmtNum :: Double -> String
fmtNum x
  | isNaN x || isInfinite x = "null"
  | x == fromIntegral (round x :: Integer) && abs x < 1e15
      = show (round x :: Integer)
  | otherwise = show x

-- | Lista de números em JSON.
jsonDoubles :: [Double] -> String
jsonDoubles xs = "[" ++ join "," (map fmtNum xs) ++ "]"

-- | Lista de strings em JSON.
jsonStrings :: [String] -> String
jsonStrings xs = "[" ++ join "," (map jsonEscape xs) ++ "]"

-- | Amostra no máximo @n@ pontos de uma lista, mantendo o primeiro
-- e o último e espaçando os demais de forma uniforme.
sampleTo :: Int -> [a] -> [a]
sampleTo n xs
  | length xs <= n = xs
  | n <= 1         = [last xs]
  | otherwise      =
      let total = length xs
          idx i = (i * (total - 1)) `div` (n - 1)
      in [ xs !! idx i | i <- [0 .. n - 1] ]

-- | Solução (lista de (tempo, estado)) em JSON, com no máximo
-- 1000 pontos amostrados.
jsonSolution :: [(Double, State)] -> String
jsonSolution pts =
  let sampled = sampleTo 1000 pts
      point (t, y) =
        "{\"t\":" ++ fmtNum t ++ ",\"y\":" ++ jsonDoubles y ++ "}"
  in "{\"pontos\":" ++ show (length pts)
     ++ ",\"amostrados\":" ++ show (length sampled)
     ++ ",\"points\":[" ++ join "," (map point sampled) ++ "]}"

-- | Junta strings com um separador.
join :: String -> [String] -> String
join _ []     = ""
join _ [x]    = x
join s (x:xs) = x ++ s ++ join s xs
