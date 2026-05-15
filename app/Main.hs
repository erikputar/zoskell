module Main where

import Control.Category ((>>>))
import Data.Char (isDigit, isUpper)
import Data.List (isSuffixOf)
import Prelude hiding (max, min)

import Zoskell.Zoskell

field :: (i -> f) -> ValidatorA e f a -> ValidatorA e i a
field extract (ValidatorA v) = ValidatorA (v . extract)

-- example 1: password validation

hasUppercase :: ValidatorA String String String
hasUppercase = ValidatorA (\s -> if any isUpper s then Right s else err "Must contain uppercase letter")

hasDigit :: ValidatorA String String String
hasDigit = ValidatorA (\s -> if any isDigit s then Right s else err "Must contain digit")

hasSpecialChar :: ValidatorA String String String
hasSpecialChar = ValidatorA (\s -> if any (`elem` ("!@#$%^&*" :: String)) s then Right s else err "Must contain special character")

passwordStrength :: ValidatorA String String String
passwordStrength = ValidatorA (minLength 8) <> hasUppercase <> hasDigit <> hasSpecialChar

-- example 2: registration form

data RegistrationInput = RegistrationInput
    { regName :: String
    , regEmail :: String
    , regAge :: String
    }
    deriving (Show)

newtype Email = Email String deriving (Show)

data User = User String Email Int deriving (Show)

isEmail :: Validator String String Email
isEmail i = if '@' `elem` i then Right (Email i) else err "Must be a valid email"

ageRange :: ValidatorM String String Int
ageRange = ValidatorM isInt >>> ValidatorM (min 0) >>> ValidatorM (max 150)

registrationForm :: ValidatorA String RegistrationInput User
registrationForm =
    User
        <$> field regName (ValidatorA isNotEmpty <> ValidatorA (minLength 2))
        <*> field regEmail (ValidatorA isEmail)
        <*> field regAge (toA ageRange)

-- example 3: email pipeline

newtype GmailEmail = GmailEmail String deriving (Show)

isGmailEmail :: Validator String Email GmailEmail
isGmailEmail (Email e) =
    if "gmail.com" `isSuffixOf` e
        then Right (GmailEmail e)
        else err "Must be a gmail.com address"

emailPipeline :: ValidatorM String String GmailEmail
emailPipeline =
    ValidatorM isTrimmed
        >>> ValidatorM isNotEmpty
        >>> ValidatorM isEmail
        >>> ValidatorM isGmailEmail

-- example 3: password form

data PasswordForm = PasswordForm
    { password :: String
    , confirmPassword :: String
    }
    deriving (Show)

passwordsMatch :: ValidatorA String PasswordForm PasswordForm
passwordsMatch =
    ValidatorA
        ( \f ->
            if password f == confirmPassword f
                then Right f
                else err "Passwords do not match"
        )

passwordFormValidator :: ValidatorA String PasswordForm PasswordForm
passwordFormValidator = field password passwordStrength *> passwordsMatch

-- example 5: score grading

scoreGrade :: ValidatorM String String String
scoreGrade = do
    score <- ValidatorM isInt
    if score >= 90
        then return "A"
        else
            if score >= 80
                then return "B"
                else
                    if score >= 70
                        then return "C"
                        else ValidatorM (\_ -> err "Below passing grade (70)")

main :: IO ()
main = do
    putStrLn "=== Example 1: Password Strength (ValidatorA Semigroup) ==="
    print $ validateA passwordStrength "weak"
    print $ validateA passwordStrength "StrongPass1!"

    putStrLn "\n=== Example 2: Registration Form (ValidatorA Applicative + toA) ==="
    print $ validateA registrationForm (RegistrationInput "" "notanemail" "999")
    print $ validateA registrationForm (RegistrationInput "Erik" "erik@example.com" "30")

    putStrLn "\n=== Example 3: Email Pipeline (ValidatorM Category >>>) ==="
    print $ validateM emailPipeline "  notanemail  "
    print $ validateM emailPipeline "user@gmail.com"

    putStrLn "\n=== Example 4: Password Form (ValidatorA cross-field) ==="
    print $ validateA passwordFormValidator (PasswordForm "weak" "different")
    print $ validateA passwordFormValidator (PasswordForm "StrongPass1!" "different")
    print $ validateA passwordFormValidator (PasswordForm "StrongPass1!" "StrongPass1!")

    putStrLn "\n=== Example 5: Score Grading (ValidatorM Monad >>=) ==="
    print $ validateM scoreGrade "notanumber"
    print $ validateM scoreGrade "65"
    print $ validateM scoreGrade "85"
    print $ validateM scoreGrade "95"
