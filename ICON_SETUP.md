# Fit Sync App Icon Setup Guide

## Overview
This guide will help you set up the Fit Sync logo as your app icon across all platforms (Android, iOS, Web, macOS).

## Prerequisites
- Your Fit Sync logo image files ready
- Flutter SDK installed

## Step 1: Prepare Your Icon Files

You need to create two icon files and place them in `assets/icons/`:

### 1. Main App Icon (`app_icon.png`)
- **Size:** 1024x1024 pixels (square)
- **Format:** PNG
- **Content:** The full Fit Sync logo (orange rounded square with dumbbell and sync arrows, plus "Fit Sync" text)
- **Background:** Can be transparent or solid

### 2. Adaptive Icon Foreground (`app_icon_foreground.png`)
- **Size:** 1024x1024 pixels (square)
- **Format:** PNG with transparent background
- **Content:** Just the icon part (orange rounded square with dumbbell and sync arrows)
- **Note:** This is used for Android adaptive icons. The text "Fit Sync" should NOT be included here, as it will be too small to read at icon sizes.

## Step 2: Place Files in Project

1. Save `app_icon.png` to: `assets/icons/app_icon.png`
2. Save `app_icon_foreground.png` to: `assets/icons/app_icon_foreground.png`

## Step 3: Generate Icons

Run the following command in your project root:

```bash
flutter pub run flutter_launcher_icons
```

This will automatically generate all required icon sizes for:
- ✅ Android (all mipmap densities: mdpi, hdpi, xhdpi, xxhdpi, xxxhdpi)
- ✅ iOS (all required sizes)
- ✅ Web icons
- ✅ macOS icons

## Step 4: Verify

After running the command, you should see:
- Android icons generated in `android/app/src/main/res/mipmap-*/`
- iOS icons generated in `ios/Runner/Assets.xcassets/AppIcon.appiconset/`
- Web icons generated in `web/icons/`

## Configuration Details

The icon configuration is set in `pubspec.yaml`:

```yaml
flutter_launcher_icons:
  android: true
  ios: true
  image_path: "assets/icons/app_icon.png"
  min_sdk_android: 21
  adaptive_icon_background: "#FF6B35"  # Orange color matching Fit Sync brand
  adaptive_icon_foreground: "assets/icons/app_icon_foreground.png"
```

The adaptive icon background color is set to **#FF6B35** (orange) to match the Fit Sync brand. You can adjust this in `pubspec.yaml` if needed.

## Troubleshooting

### Icons not showing up?
1. Make sure the image files are in the correct location
2. Verify the image sizes are exactly 1024x1024 pixels
3. Try cleaning and rebuilding:
   ```bash
   flutter clean
   flutter pub get
   flutter pub run flutter_launcher_icons
   ```

### Need to change the adaptive icon background color?
Edit `pubspec.yaml` and change the `adaptive_icon_background` value to your desired color (hex format).

## App Name Updated

The app display name has been updated to **"Fit Sync"** in:
- Android manifest
- iOS configuration
- Web manifest
- App constants

The package name remains `com.example.fitness_app` for compatibility.











