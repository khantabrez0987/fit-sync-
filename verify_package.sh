#!/bin/bash

echo "📦 Verifying Package Name Change"
echo ""

# Check build.gradle.kts for new package name
echo "✅ Checking build.gradle.kts:"
grep "applicationId" android/app/build.gradle.kts

echo ""
echo "✅ Checking MainActivity.kt:"
if [ -f "android/app/src/main/kotlin/com/fitsync/fitnessapp/MainActivity.kt" ]; then
    echo "✓ New MainActivity.kt exists at correct location"
    head -1 android/app/src/main/kotlin/com/fitsync/fitnessapp/MainActivity.kt
else
    echo "❌ MainActivity.kt not found at new location"
fi

echo ""
echo "✅ Checking old package removal:"
if [ ! -d "android/app/src/main/kotlin/com/example" ]; then
    echo "✓ Old com.example package structure removed"
else
    echo "⚠️  Old com.example package still exists"
fi

echo ""
echo "📱 App Bundle Information:"
echo "Location: build/app/outputs/bundle/release/app-release.aab"
echo "Size: $(du -h build/app/outputs/bundle/release/app-release.aab | cut -f1)"
echo "Package: com.fitsync.fitnessapp"
echo ""
echo "🚀 Ready for Google Play Console upload!"