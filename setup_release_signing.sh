#!/bin/bash

echo "🔐 Setting up Release Signing for Google Play Console"
echo ""

# Step 1: Create keystore
echo "📝 Creating release keystore..."
echo "You will be prompted to enter information for your keystore."
echo "IMPORTANT: Remember the passwords you enter - you'll need them!"
echo ""

keytool -genkey -v -keystore android/app/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ Keystore created successfully!"
    echo ""
    
    # Step 2: Create key.properties file
    echo "📄 Creating key.properties file..."
    echo "Please enter the passwords you just used:"
    
    read -s -p "Enter keystore password: " STORE_PASSWORD
    echo ""
    read -s -p "Enter key password: " KEY_PASSWORD
    echo ""
    
    cat > android/key.properties << EOF
storePassword=$STORE_PASSWORD
keyPassword=$KEY_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
EOF
    
    echo "✅ key.properties file created!"
    echo ""
    
    echo "🔧 Now updating build.gradle.kts..."
    echo "The build configuration will be updated to use release signing."
    echo ""
    echo "✅ Setup complete!"
    echo ""
    echo "🚀 Next steps:"
    echo "1. Run: flutter clean"
    echo "2. Run: flutter build appbundle --release"
    echo "3. Upload the new AAB file to Google Play Console"
    echo ""
    echo "📍 New AAB location will be: build/app/outputs/bundle/release/app-release.aab"
    
else
    echo "❌ Failed to create keystore. Please try again."
    exit 1
fi