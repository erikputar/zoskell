module Zoskell.Validator (Validator, ValidatorA (..), validateA, field, ValidatorM (..), validateM, toA, toM) where

import Control.Category (Category (id, (.)))
import Data.Coerce (coerce)
import Data.List.NonEmpty (NonEmpty)

type Validator e i a = i -> Either (NonEmpty e) a

-- ValidatorA (applicative style, error accumulation)
newtype ValidatorA e i a = ValidatorA (Validator e i a)

validateA :: ValidatorA e i a -> i -> Either (NonEmpty e) a
validateA (ValidatorA f) = f

instance Functor (ValidatorA e i) where
    fmap g (ValidatorA f) =
        ValidatorA
            ( \xs -> case f xs of
                Left m -> Left m
                Right result -> Right (g result)
            )

instance Applicative (ValidatorA e i) where
    pure a = ValidatorA (\_ -> Right a)

    vg <*> vx =
        ValidatorA
            ( \xs -> case (validateA vg xs, validateA vx xs) of
                (Left eg, Left ex) -> Left (eg <> ex)
                (Right g, Right x) -> Right $ g x
                (Left eg, Right _) -> Left eg
                (Right _, Left ex) -> Left ex
            )

instance Semigroup (ValidatorA e i i) where
    vg <> vx =
        ValidatorA
            ( \xs -> case (validateA vg xs, validateA vx xs) of
                (Left eg, Left ex) -> Left (eg <> ex)
                (Right _, Right _) -> Right xs
                (Left eg, Right _) -> Left eg
                (Right _, Left ex) -> Left ex
            )

field :: (i -> f) -> ValidatorA e f a -> ValidatorA e i a
field extract (ValidatorA v) = ValidatorA (v Prelude.. extract)

-- ValidatorM (monad style, error short circuiting)
newtype ValidatorM e i a = ValidatorM (Validator e i a)

validateM :: ValidatorM e i a -> i -> Either (NonEmpty e) a
validateM (ValidatorM f) = f

instance Functor (ValidatorM e i) where
    fmap g (ValidatorM f) =
        ValidatorM
            ( \xs -> case f xs of
                Left m -> Left m
                Right result -> Right (g result)
            )

instance Applicative (ValidatorM e i) where
    pure a = ValidatorM (\_ -> Right a)

    vg <*> vx =
        ValidatorM
            ( \xs -> case validateM vg xs of
                Left e -> Left e
                Right g -> validateM (fmap g vx) xs
            )

instance Category (ValidatorM e) where
    id = ValidatorM Right
    (.) (ValidatorM fb) (ValidatorM fa) =
        ValidatorM (\i -> fa i >>= fb)

instance Monad (ValidatorM e i) where
    return = pure
    (ValidatorM f) >>= g =
        ValidatorM
            ( \i -> case f i of
                Right a -> validateM (g a) i
                Left e -> Left e
            )

-- Conversions
toA :: ValidatorM e i a -> ValidatorA e i a
-- toA (ValidatorM f) = ValidatorA f
toA = coerce

toM :: ValidatorA e i a -> ValidatorM e i a
-- toM (ValidatorA f) = ValidatorM f
toM = coerce
