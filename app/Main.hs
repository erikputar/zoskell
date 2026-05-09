-- ghcid --command="ghci app/Main.hs" --test=main
module Main where

import Data.Char (isSpace)
import Data.List (dropWhileEnd)

data Validator e a = Validator (String -> Either e a)

instance Functor (Validator e) where
    -- fmap :: (a -> b) -> Validator _ a -> Validator _ b
    fmap g (Validator f) =
        Validator
            -- ( \xs -> do
            --     result <- f xs
            --     return $ g result
            -- )
            ( \xs -> case f xs of
                Left m -> Left m
                Right result -> Right (g result)
            )

isNotEmpty :: Validator String String
isNotEmpty = Validator (\xs -> if null xs then Left "Expected non-empty string" else Right xs)

minLength :: Int -> Validator String String
minLength n = Validator (\xs -> if length xs < n then Left "Expected string with at least n length" else Right xs)

isTrimmed :: Validator String String
isTrimmed = Validator (\xs -> if length (trim xs) == length xs then Right xs else Left "Expected trimmed string")

trim :: String -> String
trim = dropWhile isSpace . dropWhileEnd isSpace

validate :: Validator e a -> String -> Either e a
validate (Validator f) = f

main :: IO ()
main = do
    let input = "hello"
    let fmapped = fmap (++ " hello123") isTrimmed
    let test = validate fmapped input
    print test
