-- | Gráficos SVG puros: curvas de solução e retrato de fase.
-- Sem dependências externas; as funções só recebem os pontos
-- e devolvem o texto do SVG.
module ODE.SVG where

import ODE.Json (fmtNum)

-- | Cores do tema ARA 322.
bgColor, gridColor, axisColor, curveColor, phaseColor, eqColor :: String
bgColor    = "#1b1829"
gridColor  = "#2b2542"
axisColor  = "#6b5f80"
curveColor = "#00c853"
phaseColor = "#7c4dff"
eqColor    = "#00e5ff"

-- | Envelope de um SVG com fundo escuro.
svgWrap :: Int -> Int -> String -> String
svgWrap w h inner =
  "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" ++ show w
  ++ "\" height=\"" ++ show h
  ++ "\" viewBox=\"0 0 " ++ show w ++ " " ++ show h
  ++ "\" role=\"img\" aria-label=\"Grafico\">"
  ++ "<rect width=\"100%\" height=\"100%\" fill=\"" ++ bgColor ++ "\"/>"
  ++ inner
  ++ "</svg>"

-- | Formata uma coordenada com uma casa decimal.
f1 :: Double -> String
f1 x =
  let r = fromIntegral (round (x * 10) :: Integer) / 10 :: Double
  in if r == fromIntegral (round r :: Integer)
       then show (round r :: Integer)
       else show r

-- | Mapeia um valor de [vmin, vmax] para [pmin, pmax].
scaleTo :: Double -> Double -> Double -> Double -> Double -> Double
scaleTo vmin vmax pmin pmax v
  | vmax == vmin = (pmin + pmax) / 2
  | otherwise    = pmin + (v - vmin) / (vmax - vmin) * (pmax - pmin)

-- | Curva da variável @var@ da solução ao longo do tempo.
-- @pts@ é a lista de (tempo, estado). Inclui eixos, grade e rótulos.
plotCurve :: [(Double, [Double])] -> Int -> String
plotCurve pts var
  | null pts = svgWrap 640 360 ""
  | otherwise =
      let w = 640
          h = 360
          ml = 56 :: Double
          mr = 20 :: Double
          mt = 20 :: Double
          mb = 36 :: Double
          ts = map fst pts
          vs = map (\(_, y) -> if var < length y then y !! var else 0) pts
          tmin = minimum ts
          tmax = maximum ts
          vmin0 = minimum vs
          vmax0 = maximum vs
          pad = if vmax0 == vmin0 then 1 else (vmax0 - vmin0) * 0.1
          vmin = vmin0 - pad
          vmax = vmax0 + pad
          px t = scaleTo tmin tmax ml (fromIntegral w - mr) t
          py v = scaleTo vmin vmax (fromIntegral h - mb) mt v
          line = "<polyline fill=\"none\" stroke=\"" ++ curveColor
              ++ "\" stroke-width=\"2.5\" points=\""
              ++ unwords [ f1 (px t) ++ "," ++ f1 (py v)
                         | (t, v) <- zip ts vs ]
              ++ "\"/>"
          grid =
            concat
              [ "<line x1=\"" ++ f1 x ++ "\" y1=\"" ++ f1 mt
                ++ "\" x2=\"" ++ f1 x ++ "\" y2=\"" ++ f1 (fromIntegral h - mb)
                ++ "\" stroke=\"" ++ gridColor ++ "\" stroke-width=\"1\"/>"
              | i <- [0 .. 4 :: Int]
              , let x = ml + (fromIntegral w - ml - mr)
                        * fromIntegral i / 4
              ]
            ++ concat
              [ "<line x1=\"" ++ f1 ml ++ "\" y1=\"" ++ f1 y
                ++ "\" x2=\"" ++ f1 (fromIntegral w - mr) ++ "\" y2=\"" ++ f1 y
                ++ "\" stroke=\"" ++ gridColor ++ "\" stroke-width=\"1\"/>"
              | i <- [0 .. 4 :: Int]
              , let y = mt + (fromIntegral h - mt - mb)
                        * fromIntegral i / 4
              ]
          axis =
            "<line x1=\"" ++ f1 ml ++ "\" y1=\"" ++ f1 (fromIntegral h - mb)
            ++ "\" x2=\"" ++ f1 (fromIntegral w - mr)
            ++ "\" y2=\"" ++ f1 (fromIntegral h - mb)
            ++ "\" stroke=\"" ++ axisColor ++ "\" stroke-width=\"1.5\"/>"
            ++ "<line x1=\"" ++ f1 ml ++ "\" y1=\"" ++ f1 mt
            ++ "\" x2=\"" ++ f1 ml ++ "\" y2=\"" ++ f1 (fromIntegral h - mb)
            ++ "\" stroke=\"" ++ axisColor ++ "\" stroke-width=\"1.5\"/>"
          labels =
            "<text x=\"" ++ f1 (fromIntegral w / 2) ++ "\" y=\"" ++ f1 (fromIntegral h - 8)
            ++ "\" fill=\"#c9a9e9\" font-family=\"Arial\" font-size=\"13\" text-anchor=\"middle\">tempo t</text>"
            ++ "<text x=\"" ++ f1 (ml - 8) ++ "\" y=\"" ++ f1 mt
            ++ "\" fill=\"#c9a9e9\" font-family=\"Arial\" font-size=\"13\" text-anchor=\"end\">"
            ++ fmtNum vmax ++ "</text>"
            ++ "<text x=\"" ++ f1 (ml - 8) ++ "\" y=\"" ++ f1 (fromIntegral h - mb)
            ++ "\" fill=\"#c9a9e9\" font-family=\"Arial\" font-size=\"13\" text-anchor=\"end\">"
            ++ fmtNum vmin ++ "</text>"
            ++ "<text x=\"" ++ f1 (px tmin) ++ "\" y=\"" ++ f1 (fromIntegral h - mb + 18)
            ++ "\" fill=\"#c9a9e9\" font-family=\"Arial\" font-size=\"13\" text-anchor=\"middle\">"
            ++ fmtNum tmin ++ "</text>"
            ++ "<text x=\"" ++ f1 (px tmax) ++ "\" y=\"" ++ f1 (fromIntegral h - mb + 18)
            ++ "\" fill=\"#c9a9e9\" font-family=\"Arial\" font-size=\"13\" text-anchor=\"middle\">"
            ++ fmtNum tmax ++ "</text>"
      in svgWrap w h (grid ++ axis ++ line ++ labels)

-- | Retrato de fase do Lotka-Volterra: trajetória (x = presas,
-- y = predadores) com o ponto de equilíbrio (4, 2.75) marcado.
phasePortrait :: [(Double, [Double])] -> String
phasePortrait pts
  | null pts = svgWrap 640 440 ""
  | otherwise =
      let w = 640
          h = 440
          ml = 56 :: Double
          mr = 20 :: Double
          mt = 20 :: Double
          mb = 36 :: Double
          xs = map (\(_, y) -> y !! 0) pts
          ys = map (\(_, y) -> y !! 1) pts
          xmin = 0
          xmax = maximum xs * 1.1
          ymin = 0
          ymax = maximum ys * 1.1
          px x = scaleTo xmin xmax ml (fromIntegral w - mr) x
          py y = scaleTo ymin ymax (fromIntegral h - mb) mt y
          line = "<polyline fill=\"none\" stroke=\"" ++ phaseColor
              ++ "\" stroke-width=\"2.5\" points=\""
              ++ unwords [ f1 (px x) ++ "," ++ f1 (py y)
                         | (x, y) <- zip xs ys ]
              ++ "\"/>"
          eqX = px 4
          eqY = py 2.75
          eq = "<circle cx=\"" ++ f1 eqX ++ "\" cy=\"" ++ f1 eqY
             ++ "\" r=\"6\" fill=\"" ++ eqColor
             ++ "\" stroke=\"#ffffff\" stroke-width=\"1.5\"/>"
             ++ "<text x=\"" ++ f1 (eqX + 12) ++ "\" y=\"" ++ f1 (eqY + 4)
             ++ "\" fill=\"#c9a9e9\" font-family=\"Arial\" font-size=\"13\">equilibrio (4, 2.75)</text>"
          grid =
            concat
              [ "<line x1=\"" ++ f1 x ++ "\" y1=\"" ++ f1 mt
                ++ "\" x2=\"" ++ f1 x ++ "\" y2=\"" ++ f1 (fromIntegral h - mb)
                ++ "\" stroke=\"" ++ gridColor ++ "\" stroke-width=\"1\"/>"
              | i <- [0 .. 4 :: Int]
              , let x = ml + (fromIntegral w - ml - mr)
                        * fromIntegral i / 4
              ]
            ++ concat
              [ "<line x1=\"" ++ f1 ml ++ "\" y1=\"" ++ f1 y
                ++ "\" x2=\"" ++ f1 (fromIntegral w - mr) ++ "\" y2=\"" ++ f1 y
                ++ "\" stroke=\"" ++ gridColor ++ "\" stroke-width=\"1\"/>"
              | i <- [0 .. 4 :: Int]
              , let y = mt + (fromIntegral h - mt - mb)
                        * fromIntegral i / 4
              ]
          labels =
            "<text x=\"" ++ f1 (fromIntegral w / 2) ++ "\" y=\"" ++ f1 (fromIntegral h - 8)
            ++ "\" fill=\"#c9a9e9\" font-family=\"Arial\" font-size=\"13\" text-anchor=\"middle\">presas (x)</text>"
            ++ "<text x=\"14\" y=\"" ++ f1 (fromIntegral h / 2)
            ++ "\" fill=\"#c9a9e9\" font-family=\"Arial\" font-size=\"13\" text-anchor=\"middle\" transform=\"rotate(-90 14 "
            ++ f1 (fromIntegral h / 2) ++ ")\">predadores (y)</text>"
      in svgWrap w h (grid ++ line ++ eq ++ labels)
