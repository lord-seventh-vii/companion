# Companion

**Companion** is a FOSS AI handwriting board for Android tablets, forked from
[Saber](https://github.com/saber-notes/saber) under the **GPL-3.0** license.
All Saber features and credits are preserved. Companion uses its own Android
app ID (`app.companion.board`), so it installs right beside Saber.

## What’s in Version 1

1. **Write, draw, or import photos/PDFs** just like in Saber.
2. **Handwritten `?` trigger:** draw a `?` (hook + dot) at the end of a
   question and pause for **2 seconds**. If you keep writing, Companion waits.
3. **On-device detection:** `?` detection runs locally on your tablet. Nothing
   is sent over the internet until a `?` is detected.
4. **Question + context capture:** sends a compressed JPEG of the question and
   nearby page area (including pictures/diagrams) directly to your AI provider.
5. **Hindi, English & Hinglish:** replies match the language and script of your
   question.
6. **Handwriting-style replies:** shown below the question in the bundled
   `Dekko` handwriting font (OFL, supports Devanagari Hindi + Latin
   English/Hinglish) and deep blue ink (`#1565C0`). Never covers your work;
   moves to the next free space or creates a new page if full.
7. **One-tap remove & Undo:** tap `×` on any reply to remove it, or use Undo.
8. **Weak network friendly:** small floating `"Thinking…"` mark so writing
   stays smooth while waiting, with a **Retry** button if a request fails. Your
   ink is never lost.
9. **Encrypted API key:** stored with Android secure storage (`SecureStow`),
   never written to code, logs, backups (`allowBackup="false"`), or sync.
10. **Built-in Quick Guide:** short tutorial dialog shown once on first open
    and always available from **Settings → Companion AI → Show tutorial**.

## Planned Later (Not in Version 1)

- AI drawings: diagrams, graphs, and mind maps.

## Honest Limitations

- **`?` detection:** uses pure on-device geometry (no proprietary ML SDK) and
  expects a **two-stroke `?`** (curved hook followed by a dot). Single-stroke
  `?` marks, very tiny/slanted strokes, or overlapping strokes may be missed or
  occasionally misdetected.
- **Font:** uses `Dekko` (open-source handwriting font that covers Hindi and
  English/Hinglish). It does not copy your personal handwriting strokes.
- **Real tablet testing:** automated tests verify the `?` geometry, placement
  logic, image compression, and Gemini request/error handling with mock data.
  Real stylus feel, palm rejection, weak mobile data, and live Gemini responses
  must be tested on your tablet.

## How to Get the APK from GitHub Actions

1. Open this repository on GitHub in your browser.
2. Tap the **Actions** tab → **Build Companion APK (Android)**.
3. Tap the latest green run.
4. Under **Artifacts**, tap **Companion-Android-APK** to download the `.zip`.
5. Extract the `.zip` and install `Companion_v*.apk` on your tablet.

## How to Set Up Your Fixed Signing Key (So Updates Install Over the Old App)

Without a fixed signing key, GitHub Actions uses Saber's public fallback test
key (fine for a first test, not recommended long term). To use your own private
key:

1. Generate a keystore file once (e.g., in Termux on Android or on a PC):
   ```bash
   keytool -genkey -v -keystore companion.jks -keyalg RSA -keysize 2048 -validity 10000 -alias companion
   ```
   Remember your store password, key password, and alias (`companion`).
   **Keep a safe backup of `companion.jks` and your passwords!**
2. Convert it to base64 text:
   ```bash
   base64 -w 0 companion.jks > key_base64.txt
   ```
3. On GitHub, open your repo → **Settings** → **Secrets and variables** →
   **Actions** → **New repository secret**, and add these 4 secrets:
   - `SIGNING_KEY` — the full text from `key_base64.txt`
   - `KEY_STORE_PASSWORD` — your store password
   - `KEY_PASSWORD` — your key password
   - `ALIAS` — `companion`
4. Re-run **Build Companion APK (Android)** in the **Actions** tab.

## Credits & License

- Original app: **Saber** by Adil Hanney and contributors
  (`https://github.com/saber-notes/saber`), licensed under GPL-3.0.
- Modifications for **Companion** are also released under **GPL-3.0**
  (see `LICENSE.md`).
