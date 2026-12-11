# Getting Tap Keyboard onto TestFlight

Everything on the code side is ready. These are the steps for the day the Apple Developer account is approved.
Bill does the website parts (about 15 minutes); Claude does the rest.

## 1. Bill: when the approval email arrives

1. **Sign in** at [developer.apple.com/account](https://developer.apple.com/account) and accept any agreements it shows.
2. **Find the Team ID**: Account → Membership details → *Team ID* (10 letters and numbers). It isn't secret.
3. **Make an API key** so GitHub can upload builds:
   - Go to [appstoreconnect.apple.com](https://appstoreconnect.apple.com) → **Users and Access** → **Integrations** tab → **App Store Connect API**.
   - The first time, click **Request Access** and accept.
   - Under **Team Keys**, click **+**. Name: `GitHub`. Access: **Admin**. Click **Generate**.
   - Note the **Issuer ID** (above the list) and the new key's **Key ID**. Neither is secret.
   - Click **Download** next to the key. It saves `AuthKey_XXXXXXXXXX.p8` to Downloads. **Apple only lets you download it once.** Don't open it or paste it anywhere.
4. Tell Claude the Team ID, Issuer ID and Key ID, and that the `.p8` file is in Downloads.

## 2. Claude: store the secrets

Straight from the files into GitHub's secret store, never printed:

```sh
gh secret set APPLE_TEAM_ID --body "<team id>"
gh secret set ASC_ISSUER_ID --body "<issuer id>"
gh secret set ASC_KEY_ID --body "<key id>"
base64 -w0 ~/Downloads/AuthKey_<key id>.p8 | gh secret set ASC_KEY_P8_BASE64
```

Then move the `.p8` to `%USERPROFILE%\.keys\` and run **Apple setup** (`gh workflow run apple-setup.yml`). It checks the key works
and registers the bundle IDs `com.billroth.tapkeyboard` and `com.billroth.tapkeyboard.keyboard`.

## 3. Bill: create the app record (the one step Apple keeps website-only)

App Store Connect → **Apps** → **+** → **New App**:
- Platform: **iOS**
- Name: **Tap Keyboard** (it must be unique on the App Store; if taken, try *Tap Keyboard: Learns You*. It can change later.)
- Primary language: **English (U.S.)**
- Bundle ID: **com.billroth.tapkeyboard**
- SKU: **tapkeyboard**
- User access: **Full Access**

## 4. Claude: first TestFlight build

1. Run **Apple setup** again with Bill's Apple ID email (`gh workflow run apple-setup.yml -f tester_email=...`): it makes an
   internal TestFlight group that gets every build and adds Bill to it.
2. Run **TestFlight upload** (`gh workflow run testflight.yml`). It builds, signs (Apple makes the certificates automatically
   through the API key) and uploads. Apple then takes 5 to 30 minutes to process the build.

## 5. Bill: install it

1. Install **TestFlight** from the App Store on the iPhone and sign in with the same Apple ID.
2. Accept the invite email (or open TestFlight) and tap **Install** on Tap Keyboard.
3. Open Tap Keyboard → **Open Settings** → **Keyboards** → switch on **Tap Keyboard**. Leave *Allow Full Access* off.
4. In any app, tap the globe key until Tap Keyboard appears.

Every later build is one command (`gh workflow run testflight.yml`), and TestFlight offers the update on the phone.
