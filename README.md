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

## Phase 7 — ergonomic combinator (Semigroup)
Problem: combining validators with `<*>` requires `(,) <$> v1 <*> v2 <*> v3` — tuple arity grows, awkward. Desired: `v1 <> v2 <> v3` producing a single `Validator e a`, not a nested tuple. Write a `Semigroup` instance for `Validator e a`. Semantics: run both on same input, accumulate errors, return single result if both pass. Constraint: only works when input and output types are the same — these are parallel, independent checks on the same value.

## Phase 8 — parameterize input type
Problem: current type `Validator e a = Validator (String -> Either (NonEmpty e) a)` hardcodes input as `String`. A validator that parses a `String` into an `Email` newtype cannot then feed its output into a validator that expects an `Email`. Desired: `Validator e i o = Validator (i -> Either (NonEmpty e) o)`. This makes the input type explicit and enables typed transforms — `parseEmail :: Validator e String Email` is now expressible. Refactor all existing validators and instances to the new type.

## Phase 9 — sequential composition (Category)
Problem: with parameterized input/output types, we want to chain validators in a pipeline — output of one becomes input of the next, short-circuiting on first failure. Desired: `v1 >>> v2` where `v1 :: Validator e i m` and `v2 :: Validator e m o` gives `Validator e i o`. Write a `Category` instance. Semantics: run `v1`, if it fails short-circuit, if it passes feed result into `v2`. Contrast with Phase 7: `<>` is parallel (same types, accumulate), `>>>` is sequential (types chain, short-circuit).

## Phase 11 — split accumulating vs sequential (ValidatorA / ValidatorM)
Problem: `Applicative` with error accumulation and `Monad` cannot coexist lawfully — `Monad` requires `(<*>) = ap`, but `ap` is sequential and never accumulates. Desired: keep both semantics, each in the right place. Split into two newtypes over the same underlying function: `ValidatorA e i a` (accumulating, has `Applicative`/`Semigroup`, no `Monad`) and `ValidatorM e i a` (short-circuiting, has `Monad`/`Category`/`Applicative`). Provide `toA`/`toM` conversions — zero cost since the underlying type is identical. Define primitive validators once as plain functions `i -> Either (NonEmpty e) a`, lift into either newtype at use site. Use `ValidatorA` for independent parallel checks (form fields, collect all errors). Use `ValidatorM` for dependent pipelines where output of one feeds the next.

## Extra — field combinator (ergonomic multi-field Applicative)
Problem: validating a record with `<$>`/`<*>` requires manually composing each field accessor — `(validateName . Validator (Right . name)) <*> ...` — noise that scales badly. Desired: `field name validateName` that lifts a field extractor and a validator into a validator over the parent record. Write `field :: (i -> f) -> Validator e f a -> Validator e i a`. Semantics: extract the field from input `i`, run the validator on it. Result: `ValidUser <$> field username validateUsername <*> field email validateEmail` — clean Applicative syntax, error accumulation, no boilerplate. Shows how a single combinator unlocks an entire use pattern.

## Extra — cross-field validation
Problem: `field` extracts one field and validates it in isolation — can't express constraints that span multiple fields (e.g. `password == confirmPassword`). Desired: a validator that receives the whole record and checks a relationship between fields. Write it as a plain `Validator e Form ()` that ignores output and signals failure via `Left`. Compose with `<*>` alongside per-field validators: `const <$> validateFields <*> passwordsMatch`. Applicative runs both, accumulates errors from field failures and cross-field failures together. Shows that not all validators need to produce output — some exist only for their error effect.

## Extra — collection validation (validateEach)
Problem: validating a list of inputs requires running a validator on every element and collecting all failures. Desired: `validateEach :: Validator e i a -> Validator e [i] [a]` — run the same validator across a list, accumulate all errors. Falls out directly from `traverse` and the `Applicative` instance: `Validator (traverse (validate v))`. Works because `Either (NonEmpty e)` is `Applicative` and `traverse` threads it through the list. Shows that a lawful `Applicative` instance gives you `traverse` for free — no extra work required.

## Phase 10 — refined types ("parse don't validate")
Problem: newtypes like `Email` or `NonEmptyText` can still be constructed directly, bypassing validation. Desired: make invalid state unrepresentable — the only way to obtain an `Email` is through a validator that checks it. Define newtypes with unexported constructors. Validators become the sole construction path. Compose pipelines: `parseNonEmpty >>> parseEmail >>> extractDomain`. At each step the type proves what has been validated.
