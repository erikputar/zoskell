-- ghcid --command="ghci app/Main.hs" --test=main
module Main where

import Data.Char (isSpace)
import Data.List (dropWhileEnd)
import Data.List.NonEmpty (NonEmpty ((:|)))

data Validator e a = Validator (String -> Either (NonEmpty e) a)

validate :: Validator e a -> String -> Either (NonEmpty e) a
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

-- Applicative = independent effects + combine results with a function.
instance Applicative (Validator e) where
    -- pure :: a -> Validator e a
    pure a = Validator (\_ -> Right a)

    -- (<*>) :: Validator e (a -> b) -> Validator e a -> Validator e b
    vg <*> vx =
        Validator
            -- Old implementation without error accumulation
            -- ( \xs -> case validate vg xs of
            --     Left e -> Left e
            --     Right g -> validate (fmap g vx) xs
            -- )
            ( \xs -> case (validate vg xs, validate vx xs) of
                (Left eg, Left ex) -> Left (eg <> ex)
                (Right g, Right x) -> Right $ g x
                (Left eg, Right _) -> Left eg
                (Right _, Left ex) -> Left ex
            )

-- I have to contstrain a to String, because I want to return the input value
-- if the validators pass. And currently the input type is hardcoded as String.
-- If I use a I get "Could not match expected type a with actual type String" when
-- I return xs!
instance Semigroup (Validator e String) where
    vg <> vx =
        Validator
            ( \xs -> case (validate vg xs, validate vx xs) of
                (Left eg, Left ex) -> Left (eg <> ex)
                (Right _, Right _) -> Right xs
                (Left eg, Right _) -> Left eg
                (Right _, Left ex) -> Left ex
            )

isNotEmpty :: Validator String String
isNotEmpty = Validator (\xs -> if null xs then Left ("Expected non-empty string" :| []) else Right xs)

minLength :: Int -> Validator String String
minLength n = Validator (\xs -> if length xs < n then Left ("Expected string with at least n length" :| []) else Right xs)

isTrimmed :: Validator String String
isTrimmed = Validator (\xs -> if length (trim xs) == length xs then Right xs else Left ("Expected trimmed string" :| []))

semiGroupTest :: Validator String String
semiGroupTest = isNotEmpty <> minLength 8

trim :: String -> String
trim = dropWhile isSpace . dropWhileEnd isSpace

example = (g <$> isTrimmed) <*> minLength 4
  where
    g x y = "x is: " ++ x ++ " and y is: " ++ y

main :: IO ()
main = do
    let input = "hello"
    let fmapped = fmap (++ " hello123") isTrimmed
    let test = validate example input
    let test2 = validate fmapped input
    let test3 = validate semiGroupTest "hello"
    print test
    print test2
    print test3
