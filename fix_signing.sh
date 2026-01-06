#!/bin/bash

echo "🔐 Fixing Release Signing for Google Play Console"
echo ""

# Check if keystore exists
if [ ! -f "android/app/upload-keystore.jks" ]; then
    echo "❌ Keystore not found! Creating new keystore..."
    echo "You'll be prompted for passwords - remember them!"
    keytool -genkey -v -keystore android/app/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
fi

echo "📝 Please enter your keystore passwords:"
echo "(These should be the passwords you used when creating the keystore)"
echo ""

read -s -p "Enter keystore password: " STORE_PASSWORD
echo ""
read -s -p "Enter key password (can be same as keystore): " KEY_PASSWORD
echo ""

# Update key.properties with actual passwords
cat > android/app/key.properties << EOF
storePassword=$STORE_PASSWORD
keyPassword=$KEY_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
EOF

echo "✅ Updated key.properties with your passwords"
echo ""

# Clean and build
echo "🧹 Cleaning previous builds..."
flutter clean

echo "📦 Building signed app bundle..."
flutter build appbundle --release

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ SUCCESS! Signed app bundle created!"
    echo "📍 Location: build/app/outputs/bundle/release/app-release.aab"
    echo ""
    echo "🚀 This AAB is now properly signed for Google Play Console!"
    echo ""
    
    # Verify signing
    echo "🔍 Verifying signature..."
    jarsigner -verify build/app/outputs/bundle/release/app-release.aab
    
    if [ $? -eq 0 ]; then
        echo "✅ Signature verified successfully!"
    else
        echo "⚠️  Signature verification failed, but AAB was built"
    fi
    
else
    echo "❌ Build failed. Check the error messages above."
    exit 1
fi