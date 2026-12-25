# Getting Shared Garden onto the App Store

Everything that needs no Apple account is built and checked by GitHub. The steps below are the
owner's: they cost money, accept Apple's terms or use secret keys. Never put a key, password or
personal detail in this repository (it is public).

## Before you start

- **Money:** the Apple Developer Program is $99 a year. GitHub's Mac computers are free while
  this repository is public.
- **An iPhone or iPad** is needed to try the app through TestFlight. Apple expects apps to be
  tested on a real device before they are sent for review.
- **Internet play must be live first**, or hidden: reviewers reject a button that does nothing.
  See "Going live" in [../docs/HANDOFF.md](../docs/HANDOFF.md).

## 1. Join Apple

1. Go to <https://developer.apple.com/programs/enroll/> and enrol as an **individual**. You need
   an Apple Account with two-factor sign-in, your legal name (it is shown as the seller) and the
   $99. Apple can take a day or two to approve.

## 2. Register the app

1. <https://developer.apple.com/account> > **Certificates, IDs & Profiles** > **Identifiers** >
   **+** > **App IDs** > **App**.
2. Description `Shared Garden`, Bundle ID **Explicit** `app.sharedgarden.game`, tick
   **Sign in with Apple**, then **Register**.
3. <https://appstoreconnect.apple.com> > **Apps** > **+** > **New App**: platform iOS, name
   `Shared Garden` (pick another if Apple says it is taken), language English, the bundle ID
   above, SKU `shared-garden`, Full Access.

## 3. Make the upload key

1. App Store Connect > **Users and Access** > **Integrations** > **App Store Connect API**.
   The first time, request access.
2. **+** (Generate API Key): name `GitHub upload`, access **Admin** (needed so Apple can sign
   the app for you).
3. Download the `.p8` file (Apple allows this once). Note the **Key ID** and the **Issuer ID**
   on the same page.
4. Note your **Team ID**: <https://developer.apple.com/account> > **Membership details**.

## 4. Give GitHub the four secrets

1. In this repository on github.com: **Settings** > **Environments** > **New environment**, name
   it `appstore`.
2. In it, tick **Required reviewers**, add yourself and leave "Prevent self-review" unticked.
3. Under **Deployment branches and tags** choose **Selected branches and tags**, then add a
   **tag** rule `ios-*` and a **branch** rule `main`.
4. Still in it, **Add environment secret** four times:

| Name | Value |
| --- | --- |
| `APPLE_TEAM_ID` | the Team ID |
| `ASC_KEY_ID` | the Key ID |
| `ASC_ISSUER_ID` | the Issuer ID |
| `ASC_KEY_P8` | the whole text of the `.p8` file, including the BEGIN and END lines |

Only you should type these. With the environment, no other branch or pull request can read them,
and nothing uses them until you approve that run. Do not add them as ordinary repository secrets:
code on any branch could read those.

## 5. Upload to TestFlight

1. In the repository: **Releases** > **Draft a new release** > **Choose a tag**: type `ios-1`,
   create it, **Target** `shared-garden` > **Publish release**. Next time use `ios-2`, and so on.
2. **Actions** tab > "Shared Garden iPhone upload" > **Review deployments** > approve. A red run
   says why.
3. App Store Connect > your app > **TestFlight**: after Apple has processed the build, add
   yourself under **Internal Testing**, then install it with the TestFlight app on the iPhone.

This workflow has never run with real keys, so the first try may need a fix.

## 6. Send it for review

In App Store Connect, under the app:

1. **Version 1.0:** paste the texts from [store/listing.md](store/listing.md), and upload the
   pictures from the branch `sg/ios-screens` (folders `iPhone-17-Pro` and `iPhone-17-Pro-Max`;
   leave out `first-start`, `share_sheet`, `web_page`, `back_from_web_page` and any picture of a
   screen that is not ready, such as `friends` before internet play is live).
2. **App Privacy:** answer as in [store/privacy-answers.md](store/privacy-answers.md), and give
   the privacy policy address there.
3. **Age rating**, **price** (Free) and **Digital Services Act** status: see
   [store/review-check.md](store/review-check.md). These are statements only you can make.
4. Choose the build, **Add for Review**, **Submit**. Nothing in this repository submits for you.

## For developers

- `.github/workflows/shared-garden-ios.yml`: simulator run with screen pictures (Intel Mac,
  because Godot 4.7.2's simulator library is x86_64 only) and an unsigned device archive.
- `ios/build.sh` makes the Xcode project; `ios/native/` is the share sheet, a small GDExtension;
  `ios/export_preset.cfg` holds the iPhone settings. iPhone only (iPads run it in iPhone mode).
