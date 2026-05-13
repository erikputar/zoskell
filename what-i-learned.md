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


# Applicative vs Semigroup vs Category in this app
I think I get it:
  - Applicative: <$> (or pure) + <*> used for combining values within a context and encapsulating the result of the combination within that same context
  - Semigroup: <> for building validators from other validators, where the validators are independent and errors accumulate. The input/output types are the same, since the validators all independently work on the same input!
  - Category: >>> chaining validators in a pipeline, where the result of a validator gets passed to the next one. This is also "building validators from other validators", with the difference that these validators are dependendent, since the result gets passed from the previous to the next one! >>> is basically "validate AND possibly transform", then pass the result forward.


# Kinds

Kind = type of a type. Types classify values. Kinds classify types.

```
5        :: Int          -- 5 is a value, its type is Int
"hello"  :: String
True     :: Bool
```

```
Int      :: *            -- Int is a type, its kind is *
Bool     :: *
String   :: *
```

`*` means "complete type, can have values."

Type constructors have kinds with arrows:

```
Maybe     :: * -> *       -- give it one type, get a type back
[]        :: * -> *       -- List
Either    :: * -> * -> *  -- give it two types, get a type back
Validator :: * -> * -> *  -- same
```

Just like functions: `Int -> Int` takes value, returns value. `* -> *` takes type, returns type.

```
Maybe Int         :: *   -- applied, complete, can have values
Either String Int :: *   -- applied, complete
Validator e a     :: *   -- applied, complete
```

Why it matters for type classes:

- `Functor` / `Applicative` expect `f :: * -> *` — so `Validator e` fits, `Validator` alone does not
- `Semigroup` expects `a :: *` — complete type only, so `Validator e String` fits, `Validator e` does not

Kinds are Haskell's type system for the type level.

---

# Semigroup

What it is: Set + binary operation that's closed and associative.

Closed: combining two a values produces another a. No escaping the type.

Associative: (a <> b) <> c == a <> (b <> c). Grouping doesn't matter.

One function to implement:

(<>) :: a -> a -> a

Called mappend in older Haskell, <> in modern. Combines two values.
