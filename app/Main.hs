-- ghcid --command="ghci app/Main.hs" --test=main
module Main where

import Data.Char (isSpace)
import Data.List (dropWhileEnd)

data Validator e a = Validator (String -> Either e a)

validate :: Validator e a -> String -> Either e a
validate (Validator f) = f

instance Functor (Validator e) where
    -- fmap :: (a -> b) -> Validator _ a -> Validator _ b
    -- fmap g v =
    fmap g (Validator f) =
        Validator
            -- ( \xs -> do
            --     result <- f xs
            --     return $ g result
            -- )
            ( \xs -> case f xs of
                -- ( \xs -> case validate v xs of
                Left m -> Left m
                Right result -> Right (g result)
            )

instance Applicative (Validator e) where
    -- pure :: a -> Validator e a
    pure a = Validator (\_ -> Right a)

    -- (<*>) :: Validator e (a -> b) -> Validator e a -> Validator e b
    vg <*> vx =
        Validator
            ( \xs -> case validate vg xs of
                Left e -> Left e
                Right g -> validate (fmap g vx) xs
            )

isNotEmpty :: Validator String String
isNotEmpty = Validator (\xs -> if null xs then Left "Expected non-empty string" else Right xs)

minLength :: Int -> Validator String String
minLength n = Validator (\xs -> if length xs < n then Left "Expected string with at least n length" else Right xs)

isTrimmed :: Validator String String
isTrimmed = Validator (\xs -> if length (trim xs) == length xs then Right xs else Left "Expected trimmed string")

trim :: String -> String
trim = dropWhile isSpace . dropWhileEnd isSpace

main :: IO ()
main = do
    let input = "hello"
    let fmapped = fmap (++ " hello123") isTrimmed
    let test = validate fmapped input
    print test
