# App Privacy answers (App Store Connect)

These are statements the owner makes, so check each against the build being sent. They must match
`ios/privacy.py` (the privacy manifest inside the app) and `store/privacy-policy.md`.

**Tracking:** No. No advertising, no analytics, no third-party tracking code.

## A build with internet play switched off

**Data Not Collected.** (Nothing leaves the phone except what the player shares.)

## A build with internet play (with or without sign-in)

"Yes, we collect data", then:

| Data type | What it is here | Used for | Linked to the user | Tracking |
| --- | --- | --- | --- | --- |
| Gameplay Content | plantings, resignations and rematches in online matches | App Functionality | Yes | No |
| User ID | the match key; with sign-in, the account and the chosen gardener name | App Functionality | Yes | No |

The server keeps no email, real name or picture. It uses the internet address for a moment to
limit abuse and does not store it. Declare that players see each other's gardener names (age
rating questions about user-generated content).
