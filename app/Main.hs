-- ghcid --command="ghci app/Main.hs" --test=main
module Main where

import Data.Char (isSpace)
import Data.List (dropWhileEnd, isInfixOf, isSuffixOf)
import Data.List.NonEmpty (NonEmpty ((:|)))

import Control.Category (Category, id, (.), (>>>))
import Prelude hiding (id, (.))

data Validator e i a = Validator (i -> Either (NonEmpty e) a)

validate :: Validator e i a -> i -> Either (NonEmpty e) a
validate (Validator f) = f

instance Functor (Validator e i) where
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
instance Applicative (Validator e i) where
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

instance Semigroup (Validator e i i) where
    vg <> vx =
        Validator
            ( \xs -> case (validate vg xs, validate vx xs) of
                (Left eg, Left ex) -> Left (eg <> ex)
                (Right _, Right _) -> Right xs
                (Left eg, Right _) -> Left eg
                (Right _, Left ex) -> Left ex
            )

instance Category (Validator e) where
    id = Validator Right
    (.) (Validator fb) (Validator fa) =
        -- ( \i -> do
        --     b <- fa i
        --     fb b
        Validator (\i -> fa i >>= fb)

instance Monad (Validator e i) where
    return = pure
    (Validator f) >>= g =
        Validator
            ( \i -> case f i of
                Right a -> validate (g a) i
                Left e -> Left e
            )

isNotEmpty :: Validator String String String
isNotEmpty = Validator (\xs -> if null xs then Left ("Expected non-empty string" :| []) else Right xs)

minLength :: Int -> Validator String String String
minLength n = Validator (\xs -> if length xs < n then Left ("Expected string with at least n length" :| []) else Right xs)

isTrimmed :: Validator String String String
isTrimmed = Validator (\xs -> if length (trim xs) == length xs then Right xs else Left ("Expected trimmed string" :| []))

trim :: String -> String
trim = dropWhile isSpace . dropWhileEnd isSpace

-- Applicative example
applicativeExample = (g <$> isTrimmed) <*> minLength 4
  where
    g x y = "x is: " ++ x ++ " and y is: " ++ y

-- Semigroup example
semigroupExample :: Validator String String String
semigroupExample = isNotEmpty <> minLength 8

-- Category example
data Email = Email String deriving (Show)
data GmailEmail = GmailEmail String deriving (Show)

isEmail :: Validator String String Email
isEmail = Validator (\i -> if '@' `elem` i then Right (Email i) else Left ("Expected string of type email" :| []))

isGmailEmail :: Validator String Email GmailEmail
isGmailEmail =
    Validator
        ( \(Email e) ->
            if "gmail.com" `isSuffixOf` e
                then Right (GmailEmail e)
                else Left ("Expected email to be a gmail.com email" :| [])
        )

categoryExample :: Validator String String GmailEmail
categoryExample = isEmail >>> isGmailEmail

main :: IO ()
main = do
    let input = "hello"
    let fmapped = fmap (++ " hello123") isTrimmed
    let test = validate applicativeExample input
    let test2 = validate fmapped input
    let test3 = validate semigroupExample "hello"
    let test4 = validate categoryExample "test@gmail.com"
    putStrLn "TEST:"
    print test
    putStrLn "TEST2:"
    print test2
    putStrLn "TEST3:"
    print test3
    putStrLn "TEST4:"
    print test4
