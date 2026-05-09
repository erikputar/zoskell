# Functor Instance Kind Mismatch

## The Problem

`Functor` requires its type argument to have kind `* -> *` — exactly one free type slot:

```haskell
class Functor f where
    fmap :: (a -> b) -> f a -> f b
```

`f a` means `f` must accept exactly one type argument.

## Why `Validator` Broke It

```haskell
data Validator e a = Validator (String -> Either e a)
```

`Validator` has **two** type parameters, so its kind is `* -> * -> *`. Writing `instance Functor Validator` fails because `Validator` doesn't fit the `f :: * -> *` slot.

Same reason `instance Functor Either` is illegal — `Either` also takes two arguments.

## The Fix: Partial Application

Lock in the first type parameter, leaving only one free:

```haskell
instance Functor (Validator e) where
```

`(Validator e)` has kind `* -> *`. `fmap` maps over `a` while `e` (the error type) stays fixed — which is the correct semantics anyway.

## Analogy

`Either` works the same way:

```haskell
instance Functor (Either e) where  -- valid
instance Functor Either where       -- invalid, kind * -> * -> *
```

Partial application of type constructors is how Haskell expresses "fix all but the last type parameter."

---

# How GHC Derives Functor

```haskell
data Validator e a = Validator (String -> Either e a)
      deriving Functor
```

`deriving Functor` uses `DeriveFunctor` (on by default). GHC analyzes the type structure mechanically:

1. **Find the target param** — last type param (`a`) is what `fmap` maps over
2. **Walk each constructor field** — for `Validator`: `String -> Either e a`
3. **Generate mapping code per layer:**
   - `String ->` is the function domain — `a` is in the codomain, so compose after: `\xs -> [map over result]`
   - `Either e a` — `a` in `Right`, generate the case split

For `Validator`, the derived output is identical to writing it by hand:

```haskell
fmap g (Validator f) = Validator (\xs -> case f xs of
    Left e  -> Left e
    Right a -> Right (g a))
```

## Covariant vs Contravariant Positions

GHC enforces that `a` only appears in **covariant** (positive) positions. If `a` were in the domain of a function — e.g.:

```haskell
data Foo a = Foo (a -> String)
```

`DeriveFunctor` would reject it. You'd need `contramap` (from `Contravariant`), not `fmap`.

`Validator` is safe: `a` only appears inside `Right`, behind a function output — both positive positions.
