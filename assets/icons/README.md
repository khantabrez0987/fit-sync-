# App Icon Setup

To use the Fit Sync logo as your app icon:

1. **Create the base icon file:**
   - Save your Fit Sync logo as `app_icon.png` in this directory (`assets/icons/`)
   - The image should be **1024x1024 pixels** (square)
   - Format: PNG with transparent background (if needed)

2. **Create the adaptive icon foreground (Android):**
   - Save the icon part (without background) as `app_icon_foreground.png`
   - This should be the orange square with the dumbbell and sync arrows
   - Size: **1024x1024 pixels**
   - Format: PNG with transparent background

3. **Generate the icons:**
   ```bash
   flutter pub get
   flutter pub run flutter_launcher_icons
   ```

The package will automatically generate all required icon sizes for:
- Android (all mipmap densities)
- iOS (all required sizes)
- Web icons
- macOS icons

**Note:** The adaptive icon background color is set to orange (#FF6B35) to match the Fit Sync brand. You can adjust this in `pubspec.yaml` if needed.




