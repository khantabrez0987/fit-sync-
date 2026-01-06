#!/bin/bash

# Build App Bundle Script for Google Play Console
# App Bundles (AAB) are the preferred format for Google Play Store

echo "📦 Building Fit Sync App Bundle for Google Play Console..."
echo ""

# Check if Android SDK is available
if [ -z "$ANDROID_HOME" ]; then
    echo "❌ ANDROID_HOME is not set!"
    echo "Please install Android Studio or set ANDROID_HOME manually"
    exit 1
fi

if [ ! -d "$ANDROID_HOME" ]; then
    echo "❌ Android SDK not found at $ANDROID_HOME"
    echo "Please install Android Studio or set ANDROID_HOME to the correct path"
    exit 1
fi

echo "✓ Android SDK found at: $ANDROID_HOME"
echo ""

# Clean previous builds
echo "🧹 Cleaning previous builds..."
flutter clean
flutter pub get

echo ""
echo "📦 Building App Bundle (AAB) for Google Play Store..."
flutter build appbundle --release

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ App Bundle built successfully!"
    echo "📦 AAB location: build/app/outputs/bundle/release/app-release.aab"
    echo "📏 File size: $(du -h build/app/outputs/bundle/release/app-release.aab | cut -f1)"
    echo ""
    echo "🚀 Ready for Google Play Console upload!"
    echo ""
    echo "📋 Next steps:"
    echo "1. Go to Google Play Console (https://play.google.com/console)"
    echo "2. Create a new app or select existing app"
    echo "3. Go to 'Release' > 'Production' (or 'Internal testing' for testing)"
    echo "4. Click 'Create new release'"
    echo "5. Upload the AAB file: build/app/outputs/bundle/release/app-release.aab"
    echo "6. Fill in release notes and publish"
    echo ""
    echo "💡 Tip: Use Internal Testing first to test your app before production release"
else
    echo ""
    echo "❌ App Bundle build failed. Check the error messages above."
    exit 1
fi