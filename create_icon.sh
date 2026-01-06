#!/bin/bash

echo "🎨 Creating Flutter Blue Icon (1024x1024)..."

# Create a simple blue square PNG using sips (macOS built-in tool)
# First, let's try to use the existing small icon and resize it

if command -v sips &> /dev/null; then
    echo "✅ Using sips to resize existing icon..."
    
    # Resize the existing small icon to 1024x1024
    sips -z 1024 1024 ~/Desktop/flutter_blue_icon.png --out ~/Desktop/flutter_blue_icon_1024_resized.png
    
    if [ $? -eq 0 ]; then
        echo "✅ Created resized icon: ~/Desktop/flutter_blue_icon_1024_resized.png"
        echo "📐 Size: 1024x1024 pixels"
        echo "🎯 Ready for Google Play Console!"
    else
        echo "❌ Failed to resize icon"
    fi
else
    echo "❌ sips not available"
fi

# Alternative: Create using AppleScript and Preview
echo ""
echo "🔄 Alternative method using AppleScript..."

osascript << 'EOF'
try
    -- This will open the existing icon in Preview and you can export it at a larger size
    tell application "Preview"
        open POSIX file "/Users/tabrezkhan/Desktop/flutter_blue_icon.png"
        activate
    end tell
    
    display dialog "Preview opened with the icon. To resize:
1. Go to Tools → Adjust Size
2. Change width/height to 1024
3. Export as PNG
4. Save as flutter_blue_icon_1024.png" buttons {"OK"} default button "OK"
    
on error
    display dialog "Could not open Preview" buttons {"OK"} default button "OK"
end try
EOF

echo "📋 Instructions provided via dialog box."