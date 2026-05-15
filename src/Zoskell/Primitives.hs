module Zoskell.Primitives (isNotEmpty, minLength, maxLength, isTrimmed, isInt, min, max, err) where

import Data.List.NonEmpty (NonEmpty ((:|)))

import Data.Char (isSpace)
import Data.List (dropWhileEnd)
import Zoskell.Validator (Validator)
import Prelude hiding (max, min)

-- String input
isNotEmpty :: Validator String String String
isNotEmpty i =
    if null i
        then err "Expected non-empty string"
        else Right i

minLength :: Int -> Validator String String String
minLength n i =
    if length i < n
        then err "Expected string with at least n length"
        else Right i

maxLength :: Int -> Validator String String String
maxLength n i =
    if length i > n
        then err "Expected string with at most n length"
        else Right i

isTrimmed :: Validator String String String
isTrimmed i =
    if length (trim i) == length i
        then Right i
        else err "Expected trimmed string"

isInt :: Validator String String Int
isInt i = case reads i of
    [(n, "")] -> Right n
    _ -> err "Expected numeric string"

-- Int input
min :: Int -> Validator String Int Int
min n i =
    if i < n
        then err "Expected int to be at least the specified value"
        else Right i

max :: Int -> Validator String Int Int
max n i =
    if i > n
        then err "Expected int to be at most the specified value"
        else Right i

-- utilities
err :: e -> Either (NonEmpty e) a
err e = Left (e :| [])

trim :: String -> String
trim = dropWhile isSpace . dropWhileEnd isSpace
