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

# Category

Generalizes function composition to any arrow-like type, not just `(->)`.

Two methods to implement:

```haskell
class Category cat where
  id  :: cat a a
  (.) :: cat b c -> cat a b -> cat a c
```

`>>>` is derived for free: `f >>> g = g . f`. Not on the class — once `(.)` exists, `>>>` needs no instance.

Laws: left identity, right identity, associativity.

## What is `cat`?

`cat` is a type variable — but constrained by the method signatures to kind `* -> * -> *`. GHC sees `cat a a`, `cat b c`, `cat a b` — `cat` always applied to two types. Infers `cat :: * -> * -> *`. You cannot pass a plain `*` type like `Int` as `cat`.

## Why method signatures force the kind

No explicit constraint written. GHC unifies all uses of `cat` across the method signatures. Every occurrence has two type arguments applied → `cat` must accept two → kind `* -> * -> *`. Same mechanism as how `instance Functor (Either e)` forces `Either e :: * -> *`.

## `(.)` argument order

`f . g` runs `g` first, then `f`. So `f :: cat b c` is the first argument, `g :: cat a b` second. Right-to-left. `>>>` flips this to left-to-right for pipeline readability.

## What does "arrow-like" mean?

Anything with input and output type slots that can be composed.

`(->)` is the prototype: `a -> b` takes an `a`, produces a `b`. Compose two: output of first matches input of second.

"Arrow-like" = same shape. Two type slots. Can chain. `Category` abstracts over that shape — `Validator e i o` fits because it also has "takes `i`, produces `o`" semantics, even though it's not a raw function.

## Why `Validator e i a` not `Validator i e a`

`Category` needs a type of kind `* -> * -> *` — two free holes representing input and output. Partial application in Haskell is left-to-right, so only the *rightmost* args become the holes.

With `Validator i e a`:
- Partial application gives `Validator i e` — exposes `a` only. Kind `* -> *`. Wrong.

With `Validator e i a`:
- Partial application gives `Validator e` — exposes `i` and `a`. Kind `* -> * -> *`. Correct.

`e` moves to front so it gets locked in, leaving `i` (input) and `a` (output) as the two free holes that `Category` expects.

---

# Semigroup

What it is: Set + binary operation that's closed and associative.

Closed: combining two a values produces another a. No escaping the type.

Associative: (a <> b) <> c == a <> (b <> c). Grouping doesn't matter.

One function to implement:

(<>) :: a -> a -> a

Called mappend in older Haskell, <> in modern. Combines two values.
