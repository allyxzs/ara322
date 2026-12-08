-- | Soluções exatas dos modelos que têm fórmula fechada.
-- Servem para medir o erro dos solvers numéricos.
module ODE.Exact where

-- | Solução exata do modelo no tempo @t@, quando existe fórmula
-- fechada. 'Nothing' para pêndulo, Lotka-Volterra e SIR.
exactValue :: String -> Double -> Maybe [Double]
exactValue "decaimento"   t = Just [exp (-t)]
exactValue "logistica"    t = Just [1 / (1 + 9 * exp (-t))]
exactValue "resfriamento" t = Just [20 + 80 * exp (-0.1 * t)]
exactValue "rc"           t = Just [5 * (1 - exp (-t))]
exactValue "queda"        t = Just [98.1 * (1 - exp (-0.1 * t))]
exactValue _              _ = Nothing

-- | Erro absoluto entre a aproximação e a exata em @t@.
-- 'Nothing' quando o modelo não tem solução exata.
exactError :: String -> Double -> [Double] -> Maybe Double
exactError name t approx = case exactValue name t of
  Just exact -> Just (maximum (zipWith (\a b -> abs (a - b)) approx exact))
  Nothing    -> Nothing
