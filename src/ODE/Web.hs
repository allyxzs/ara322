{-# LANGUAGE ScopedTypeVariables #-}
-- | Servidor web local (só @base@ + @network@) — 127.0.0.1:3220.
--
-- Rotas:
-- * @GET /@ — página HTML com seletor de modelo e gráficos SVG
-- * @GET /api/models@ — modelos disponíveis em JSON
-- * @GET /api/solve?modelo=...&metodo=rk4&t1=10&passo=0.1@ — solução em JSON
-- * @GET /api/curve.svg?modelo=...&metodo=rk4&var=0@ — curva em SVG
-- * @GET /api/phase.svg@ — retrato de fase do Lotka-Volterra
-- * @GET /api/compare?modelo=decaimento@ — erros vs. solução exata
--
-- A função 'handleRequest' é pura e testável; o loop de accept vive
-- em 'serve'.
module ODE.Web where

import Control.Exception (SomeException, catch)
import Control.Concurrent (forkIO)
import Data.List (isPrefixOf)
import Network.Socket
  ( Socket, Family(AF_INET), SocketType(Stream), SockAddr(SockAddrInet)
  , SocketOption(ReuseAddr), defaultProtocol, socket, setSocketOption
  , bind, listen, accept, close, socketToHandle, tupleToHostAddress
  , withSocketsDo )
import System.IO
  ( Handle, IOMode(ReadWriteMode), hGetLine, hPutStr, hClose
  , hSetBuffering, BufferMode(NoBuffering), hSetEncoding, utf8 )

import ODE.Types (Method(..), parseMethod)
import ODE.Models
  ( Model(..), allModels, modelByName, lotka )
import ODE.Exact (exactValue, exactError)
import ODE.Solvers (solve, finalState)
import ODE.Json (jsonEscape, fmtNum, jsonDoubles, jsonStrings, jsonSolution, join)
import ODE.SVG (plotCurve, phasePortrait)

-- | Página HTML do Studio (embutida, sem arquivos externos).
indexHtml :: String
indexHtml = unlines
  [ "<!doctype html>"
  , "<html lang=\"pt-BR\">"
  , "<head>"
  , "<meta charset=\"utf-8\">"
  , "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
  , "<title>ARA 322 · Equações Diferenciais</title>"
  , "<style>"
  , "*{box-sizing:border-box}"
  , "body{margin:0;background:#14101f;color:#e9e2f5;font-family:Inter,ui-sans-serif,system-ui,Arial,sans-serif}"
  , "header{padding:28px 32px 0}"
  , "header small{color:#a78bfa;letter-spacing:2px;font-weight:800;font-size:11px}"
  , "h1{font-family:Georgia,serif;font-size:40px;margin:8px 0 4px}"
  , "h1 em{color:#c9a9e9;font-style:normal}"
  , "p.sub{color:#9e8db2;margin:0 0 24px}"
  , "main{padding:0 32px 32px;max-width:1100px}"
  , ".card{background:#1e1830;border:1px solid #352b4d;border-radius:16px;padding:20px;margin-bottom:18px}"
  , ".card h2{margin:0 0 12px;font-size:18px;color:#d8c8f5}"
  , ".buttons{display:flex;flex-wrap:wrap;gap:8px}"
  , "button{background:#7c4dff;color:#fff;border:0;border-radius:9px;padding:11px 16px;font-weight:700;cursor:pointer}"
  , "button:hover{background:#6a3df0}"
  , "button.secondary{background:#2e2547;color:#d8c8f5}"
  , "select,input{background:#14101f;border:1px solid #453a5e;color:#e9e2f5;border-radius:9px;padding:10px 12px}"
  , "pre{background:#100c1a;border:1px solid #352b4d;border-radius:12px;padding:16px;overflow:auto;font-size:13px;line-height:1.5;min-height:60px}"
  , "img.graph{width:100%;max-width:640px;border-radius:12px}"
  , "footer{color:#6b5f80;font-size:12px;padding:0 32px 28px}"
  , "</style>"
  , "</head>"
  , "<body>"
  , "<header>"
  , "<small>ARA 322 · ODE AGENT · 1.0</small>"
  , "<h1>O futuro, <em>uma derivada de cada vez.</em></h1>"
  , "<p class=\"sub\">Escolha um modelo e um método: o ARA 322 integra a equação e desenha a solução.</p>"
  , "</header>"
  , "<main>"
  , "<section class=\"card\">"
  , "<h2>Modelo</h2>"
  , "<p>"
  , "<select id=\"modelo\">"
  , "<option value=\"decaimento\">Decaimento exponencial</option>"
  , "<option value=\"logistica\">Crescimento logístico</option>"
  , "<option value=\"resfriamento\">Resfriamento de Newton</option>"
  , "<option value=\"rc\">Circuito RC</option>"
  , "<option value=\"queda\">Queda com arrasto</option>"
  , "<option value=\"pendulo\">Pêndulo simples</option>"
  , "<option value=\"lotka\" selected>Lotka-Volterra (predador-presa)</option>"
  , "<option value=\"sir\">SIR (epidemiologia)</option>"
  , "</select>"
  , "<select id=\"metodo\">"
  , "<option value=\"euler\">Euler</option>"
  , "<option value=\"heun\">Heun</option>"
  , "<option value=\"rk4\" selected>Runge-Kutta 4</option>"
  , "</select>"
  , "<button onclick=\"mostrar()\">Integrar e desenhar</button>"
  , "<button class=\"secondary\" onclick=\"fase()\">Retrato de fase</button>"
  , "</p>"
  , "<img class=\"graph\" id=\"grafico\" src=\"/api/phase.svg\" alt=\"Retrato de fase do Lotka-Volterra\">"
  , "</section>"
  , "<section class=\"card\">"
  , "<h2>Resultado (JSON)</h2>"
  , "<pre id=\"out\">Clique em \"Integrar e desenhar\" para ver a solução.</pre>"
  , "</section>"
  , "<section class=\"card\">"
  , "<h2>API</h2>"
  , "<pre>GET /api/models"
  , "GET /api/solve?modelo=logistica&amp;metodo=rk4&amp;t1=5&amp;passo=0.1"
  , "GET /api/curve.svg?modelo=lotka&amp;metodo=rk4&amp;var=0"
  , "GET /api/phase.svg"
  , "GET /api/compare?modelo=decaimento</pre>"
  , "</section>"
  , "</main>"
  , "<footer>ARA 322 · equações diferenciais em Haskell · rode local: cabal run ara322 -- serve</footer>"
  , "<script>"
  , "function modelo(){return document.getElementById('modelo').value;}"
  , "function metodo(){return document.getElementById('metodo').value;}"
  , "async function mostrar(){"
  , "  const m = modelo(), mt = metodo();"
  , "  document.getElementById('grafico').src = '/api/curve.svg?modelo='+m+'&metodo='+mt+'&var=0';"
  , "  const r = await fetch('/api/solve?modelo='+m+'&metodo='+mt);"
  , "  document.getElementById('out').textContent = await r.text();"
  , "}"
  , "async function fase(){"
  , "  document.getElementById('grafico').src = '/api/phase.svg';"
  , "  const r = await fetch('/api/solve?modelo=lotka&metodo=rk4');"
  , "  document.getElementById('out').textContent = await r.text();"
  , "}"
  , "</script>"
  , "</body>"
  , "</html>"
  ]

-- | Decodifica %XX e '+' de um componente de query.
urlDecode :: String -> String
urlDecode [] = []
urlDecode ('%':a:b:rest)
  | Just h <- hexVal a, Just l <- hexVal b
  = toEnum (h * 16 + l) : urlDecode rest
  where
    hexVal c
      | c >= '0' && c <= '9' = Just (fromEnum c - fromEnum '0')
      | c >= 'a' && c <= 'f' = Just (fromEnum c - fromEnum 'a' + 10)
      | c >= 'A' && c <= 'F' = Just (fromEnum c - fromEnum 'A' + 10)
      | otherwise            = Nothing
urlDecode ('+':rest) = ' ' : urlDecode rest
urlDecode (c:rest)   = c : urlDecode rest

-- | Separa caminho e query: ("/api/solve", [("modelo", "x"), ...]).
parsePath :: String -> (String, [(String, String)])
parsePath raw =
  let (path, q) = break (== '?') raw
      query = case q of
        []      -> []
        (_:qs)  -> [ (urlDecode k, urlDecode v)
                   | pair <- splitOn '&' qs
                   , not (null pair)
                   , let (k, vv) = break (== '=') pair
                   , let v = drop 1 vv
                   ]
  in (path, query)
  where
    splitOn _ [] = [""]
    splitOn d (c:cs)
      | c == d    = "" : splitOn d cs
      | otherwise = let (x:xs) = splitOn d cs in (c : x) : xs

-- | Busca um parâmetro da query.
lookupQ :: String -> [(String, String)] -> Maybe String
lookupQ = lookup

-- | Lê um Double de um parâmetro; Nothing se inválido.
readDouble :: String -> Maybe Double
readDouble s = case reads s of
  [(v, "")] -> Just v
  _         -> Nothing

-- | Lê um Int de um parâmetro; Nothing se inválido.
readInt :: String -> Maybe Int
readInt s = case reads s of
  [(v, "")] -> Just v
  _         -> Nothing

-- | Erro JSON simples.
jsonError :: String -> String
jsonError msg = "{\"error\":" ++ jsonEscape msg ++ "}"

-- | Atende uma requisição: (status, content-type, corpo).
-- Não toca em rede — é a parte testável do servidor.
handleRequest :: String -> String -> (Int, String, String)
handleRequest method rawPath
  | method /= "GET" =
      (405, "text/plain; charset=utf-8", "Metodo nao permitido")
  | otherwise =
      let (path, query) = parsePath rawPath
      in route path query

-- | Roteamento das rotas GET.
route :: String -> [(String, String)] -> (Int, String, String)
route "/" _ = (200, "text/html; charset=utf-8", indexHtml)
route "/api/models" _ =
  (200, "application/json", modelsJson)
route "/api/solve" query = solveRoute query
route "/api/curve.svg" query = curveRoute query
route "/api/phase.svg" query = phaseRoute query
route "/api/compare" query = compareRoute query
route _ _ = (404, "application/json", jsonError "rota desconhecida")

-- | JSON com todos os modelos.
modelsJson :: String
modelsJson =
  "{\"models\":[" ++ join "," (map modelJson allModels) ++ "]}"
  where
    modelJson m =
      "{\"name\":" ++ jsonEscape (modelName m)
      ++ ",\"desc\":" ++ jsonEscape (modelDesc m)
      ++ ",\"vars\":" ++ jsonStrings (modelVars m)
      ++ ",\"t1\":" ++ fmtNum (modelT1 m)
      ++ ",\"passo\":" ++ fmtNum (modelH m) ++ "}"

-- | Rota /api/solve: integra o modelo pedido e devolve JSON.
solveRoute :: [(String, String)] -> (Int, String, String)
solveRoute query = case lookupQ "modelo" query of
  Nothing -> (400, "application/json",
              jsonError "parametro 'modelo' obrigatorio")
  Just name -> case modelByName name of
    Nothing -> (400, "application/json",
                jsonError ("modelo desconhecido: " ++ name))
    Just m  ->
      let metodo = case lookupQ "metodo" query of
            Nothing -> Just RK4
            Just s  -> parseMethod s
          t1 = case lookupQ "t1" query of
            Nothing -> Just (modelT1 m)
            Just s  -> readDouble s
          passo = case lookupQ "passo" query of
            Nothing -> Just (modelH m)
            Just s  -> readDouble s
      in case (metodo, t1, passo) of
        (Nothing, _, _) -> (400, "application/json",
                            jsonError "metodo deve ser euler, heun ou rk4")
        (_, Nothing, _) -> (400, "application/json",
                            jsonError "t1 invalido")
        (_, _, Nothing) -> (400, "application/json",
                            jsonError "passo invalido")
        (Just mt, Just t, Just h)
          | h <= 0 || t <= 0 ->
              (400, "application/json",
               jsonError "t1 e passo devem ser positivos")
          | otherwise ->
              let pts = solve mt (modelDeriv m) 0 (modelY0 m) h t
                  body = "{\"modelo\":" ++ jsonEscape name
                      ++ ",\"metodo\":" ++ jsonEscape (showMethod mt)
                      ++ ",\"t1\":" ++ fmtNum t
                      ++ ",\"passo\":" ++ fmtNum h
                      ++ ",\"vars\":" ++ jsonStrings (modelVars m)
                      ++ ",\"solucao\":" ++ jsonSolution pts ++ "}"
              in (200, "application/json", body)
  where
    showMethod Euler = "euler"
    showMethod Heun  = "heun"
    showMethod RK4   = "rk4"

-- | Rota /api/curve.svg: curva da variável @var@ em SVG.
curveRoute :: [(String, String)] -> (Int, String, String)
curveRoute query = case lookupQ "modelo" query of
  Nothing -> (400, "application/json",
              jsonError "parametro 'modelo' obrigatorio")
  Just name -> case modelByName name of
    Nothing -> (400, "application/json",
                jsonError ("modelo desconhecido: " ++ name))
    Just m  ->
      let metodo = case lookupQ "metodo" query of
            Nothing -> Just RK4
            Just s  -> parseMethod s
          var = case lookupQ "var" query of
            Nothing -> Just 0
            Just s  -> readInt s
          t1 = case lookupQ "t1" query of
            Nothing -> Just (modelT1 m)
            Just s  -> readDouble s
          passo = case lookupQ "passo" query of
            Nothing -> Just (modelH m)
            Just s  -> readDouble s
      in case (metodo, var, t1, passo) of
        (Nothing, _, _, _) -> (400, "application/json",
                               jsonError "metodo deve ser euler, heun ou rk4")
        (_, Nothing, _, _) -> (400, "application/json",
                               jsonError "var invalido")
        (_, Just v, _, _)
          | v < 0 || v >= length (modelVars m) ->
              (400, "application/json",
               jsonError "var fora do intervalo")
        (_, _, Nothing, _) -> (400, "application/json",
                               jsonError "t1 invalido")
        (_, _, _, Nothing) -> (400, "application/json",
                               jsonError "passo invalido")
        (Just mt, Just v, Just t, Just h)
          | h <= 0 || t <= 0 ->
              (400, "application/json",
               jsonError "t1 e passo devem ser positivos")
          | otherwise ->
              let pts = solve mt (modelDeriv m) 0 (modelY0 m) h t
              in (200, "image/svg+xml", plotCurve pts v)

-- | Rota /api/phase.svg: retrato de fase do Lotka-Volterra (RK4).
phaseRoute :: [(String, String)] -> (Int, String, String)
phaseRoute query =
  let metodo = case lookupQ "metodo" query of
        Nothing -> Just RK4
        Just s  -> parseMethod s
  in case metodo of
    Nothing -> (400, "application/json",
                jsonError "metodo deve ser euler, heun ou rk4")
    Just mt ->
      let pts = solve mt (modelDeriv lotka) 0 (modelY0 lotka)
                      (modelH lotka) (modelT1 lotka)
      in (200, "image/svg+xml", phasePortrait pts)

-- | Rota /api/compare: erros de Euler/Heun/RK4 vs. solução exata
-- no tempo t = 1 (passo 0.1) para modelos com fórmula fechada.
compareRoute :: [(String, String)] -> (Int, String, String)
compareRoute query = case lookupQ "modelo" query of
  Nothing -> (400, "application/json",
              jsonError "parametro 'modelo' obrigatorio")
  Just name -> case modelByName name of
    Nothing -> (400, "application/json",
                jsonError ("modelo desconhecido: " ++ name))
    Just m  -> case exactValue name 1.0 of
      Nothing -> (400, "application/json",
                  jsonError "modelo sem solucao exata")
      Just exact ->
        let err mt =
              let approx = finalState mt (modelDeriv m) 0 (modelY0 m) 0.1 1.0
              in case exactError name 1.0 approx of
                   Just e  -> e
                   Nothing -> 0
            body = "{\"modelo\":" ++ jsonEscape name
                ++ ",\"t\":1"
                ++ ",\"exata\":" ++ jsonDoubles exact
                ++ ",\"erros\":{\"euler\":" ++ fmtNum (err Euler)
                ++ ",\"heun\":" ++ fmtNum (err Heun)
                ++ ",\"rk4\":" ++ fmtNum (err RK4) ++ "}}"
        in (200, "application/json", body)

-- | Texto da resposta HTTP.
reason :: Int -> String
reason 200 = "OK"
reason 400 = "Bad Request"
reason 404 = "Not Found"
reason 405 = "Method Not Allowed"
reason _   = "OK"

-- | Atende uma conexão: lê a linha da requisição, descarta os
-- cabeçalhos e escreve a resposta.
handleConnection :: Socket -> IO ()
handleConnection sock = do
  h <- socketToHandle sock ReadWriteMode
  hSetBuffering h NoBuffering
  hSetEncoding h utf8
  let go = do
        line <- hGetLine h
        let first = words line
        case first of
          (method:path:_) -> do
            drainHeaders h
            let (status, ctype, body) =
                  handleRequest method path
                resp = "HTTP/1.1 " ++ show status ++ " " ++ reason status
                    ++ "\r\nContent-Type: " ++ ctype
                    ++ "\r\nConnection: close\r\n\r\n" ++ body
            hPutStr h resp
          _ -> return ()
      drainHeaders hh = do
        l <- hGetLine hh
        let t = dropWhile (== '\r') l
        if null t then return () else drainHeaders hh
  go `catch` (\(_ :: SomeException) -> return ())
  hClose h `catch` (\(_ :: SomeException) -> return ())

-- | Sobe o servidor em 127.0.0.1:porta e serve para sempre.
serve :: Int -> IO ()
serve port = withSocketsDo $ do
  sock <- socket AF_INET Stream defaultProtocol
  setSocketOption sock ReuseAddr 1
  bind sock (SockAddrInet (fromIntegral port) (tupleToHostAddress (127, 0, 0, 1)))
  listen sock 16
  putStrLn ("ARA 322 — servidor em http://127.0.0.1:" ++ show port)
  putStrLn "Pressione Ctrl+C para encerrar."
  let loop = do
        (conn, _) <- accept sock
        _ <- forkIO (handleConnection conn
                     `catch` (\(_ :: SomeException) -> return ()))
        loop
  loop `catch` (\(_ :: SomeException) -> close sock)
