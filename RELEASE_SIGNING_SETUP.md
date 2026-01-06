# 🔐 Release Signing Setup for Google Play Console

## The Problem
Your app bundle was signed in debug mode, but Google Play Console requires release mode signing.

## Quick Fix Steps

### Step 1: Create a Keystore
Run this command in your terminal (from project root):

```bash
keytool -genkey -v -keystore android/app/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

**You'll be prompted for:**
- Keystore password (remember this!)
- Key password (remember this!)
- Your name and organization details

**IMPORTANT:** Write down the passwords - you'll need them!

### Step 2: Update key.properties
Edit the file `android/key.properties` with your actual passwords:

```properties
storePassword=YOUR_KEYSTORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

Replace `YOUR_KEYSTORE_PASSWORD` and `YOUR_KEY_PASSWORD` with the passwords you entered in Step 1.

### Step 3: Build Release App Bundle
```bash
flutter clean
flutter build appbundle --release
```

### Step 4: Upload to Google Play Console
The new signed AAB will be at:
```
build/app/outputs/bundle/release/app-release.aab
```

## Alternative: Use the Setup Script
Run the automated setup script:
```bash
./setup_release_signing.sh
```

## Verification
After building, you can verify the signing with:
```bash
jarsigner -verify -verbose -certs build/app/outputs/bundle/release/app-release.aab
```

## Security Notes
- **Never commit** your keystore file or key.properties to version control
- **Backup** your keystore file safely - if you lose it, you can't update your app
- **Keep passwords secure** - store them in a password manager

## Troubleshooting

### "Keystore file not found"
Make sure the keystore file is in `android/app/upload-keystore.jks`

### "Wrong password"
Check your `android/key.properties` file has the correct passwords

### "Build still fails"
Try:
```bash
flutter clean
flutter pub get
flutter build appbundle --release
```

## What Changed
✅ Updated `android/app/build.gradle.kts` to use release signing
✅ Created `android/key.properties` for keystore configuration
✅ Configured proper signing for Google Play Console

Your app will now be properly signed for release! 🚀