# Mini Validation Library

Define `data Validator e a`. Write `Functor` and `Applicative` instances by hand. Compose validators. `Either e a` as core return type. Accumulate errors with `Semigroup`.

**Why first:** Forces implementing typeclass instances from scratch. Once `Functor`/`Applicative` click on a custom type, everything downstream is easier.

**Key concepts:** Functor/Applicative instances, Either, Semigroup/Monoid, "parse don't validate", type design.

# Phases

## Phase 1 — core type
Define data Validator e a = Validator (String -> Either e a). Get it compiling. Call runValidator on a hardcoded string in GHCi.

## Phase 2 — Functor by hand
Write fmap manually. No deriving. Test: transform the a side of a passing validator.

## Phase 3 — Applicative by hand
Write pure and <*>. This is the hard one — thread same input through both sides, combine results. Short-circuit for now (one Left kills it). Test in GHCi.

## Phase 4 — error accumulation
Change error type to Either [e] a (or NonEmpty e). Rewrite <*> so two Lefts merge via (<>). Now it accumulates. This is the Semigroup moment — feel thedifference from Phase 3.

## Phase 5 — primitive validators
Write notEmpty, minLength :: Int -> Validator String String, etc. Just functions returning Validator. No typeclass magic yet.

## Phase 6 — validate a record
Define data User = User { name :: String, email :: String }. Compose with User <$> nameV <*> emailV. Bad input → all errors at once. Good input → Right (User...). This is "parse don't validate" clicking.
