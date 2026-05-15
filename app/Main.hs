-- ghcid --command="ghci app/Main.hs" --test=main
module Main where

import Prelude hiding (id, (.))

main :: IO ()
main = do
    putStrLn "hello my dear friends!"
