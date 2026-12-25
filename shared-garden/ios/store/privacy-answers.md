# App Privacy answers (App Store Connect)

These are statements the owner makes, so check each against the build being sent. They must match
`ios/privacy.py` (the privacy manifest inside the app) and `store/privacy-policy.md`.

**Tracking:** No. No advertising, no analytics, no third-party tracking code.

## A build with internet play switched off

**Data Not Collected.** (Nothing leaves the phone except what the player shares.)

## A build with internet play and no accounts

"Yes, we collect data", then:

| Data type | Used for | Linked to the user | Tracking |
| --- | --- | --- | --- |
| Gameplay Content (moves of a match) | App Functionality | No | No |
| User ID (the random key of a match) | App Functionality | No | No |

## A build with accounts and name search

To be filled from the accounts code when it is joined.
