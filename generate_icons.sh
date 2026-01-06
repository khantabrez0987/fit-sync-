#!/bin/bash

echo "🎨 Generating Fit Sync App Icons..."
echo ""

# Check if icon files exist
if [ ! -f "assets/icons/app_icon.png" ]; then
    echo "❌ app_icon.png not found in assets/icons/"
    echo "Please save your Fit Sync icon (with text) as assets/icons/app_icon.png (1024x1024 pixels)"
    exit 1
fi

if [ ! -f "assets/icons/app_icon_foreground.png" ]; then
    echo "❌ app_icon_foreground.png not found in assets/icons/"
    echo "Please save your Fit Sync icon (without text) as assets/icons/app_icon_foreground.png (1024x1024 pixels)"
    exit 1
fi

echo "✓ Icon files found"
echo ""

# Generate icons
echo "Generating icons for all platforms..."
flutter pub run flutter_launcher_icons

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ Icons generated successfully!"
    echo "📱 Android icons: android/app/src/main/res/mipmap-*/"
    echo "🍎 iOS icons: ios/Runner/Assets.xcassets/AppIcon.appiconset/"
    echo "🌐 Web icons: web/icons/"
    echo "💻 macOS icons: macos/Runner/Assets.xcassets/AppIcon.appiconset/"
    echo ""
    echo "🔄 Now rebuild your app to see the new Fit Sync icon:"
    echo "   flutter clean && flutter build appbundle --release"
    echo ""
    echo "📋 Next steps:"
    echo "1. Test the app to see the new icon"
    echo "2. Rebuild the app bundle for Google Play Console"
    echo "3. Upload the new AAB with matching icon"
else
    echo ""
    echo "❌ Icon generation failed. Check the error messages above."
    exit 1
fi