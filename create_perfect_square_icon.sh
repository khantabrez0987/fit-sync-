#!/bin/bash

echo "🎯 Creating Perfect Square Icon for Google Play Console..."

# Create a new 1024x1024 canvas with the icon centered
# This ensures perfect square aspect ratio with proper padding

# Method 1: Create with padding using sips
echo "📐 Creating 1024x1024 square icon with proper padding..."

# First, let's create a white background and overlay the icon
sips -z 900 900 ~/Desktop/flutter_blue_icon.png --out ~/Desktop/temp_icon_900.png

# Create a 1024x1024 white canvas and place the 900x900 icon in center
sips -c 1024 1024 -p 1024 1024 --padColor FFFFFF ~/Desktop/temp_icon_900.png --out ~/Desktop/flutter_icon_perfect_square.png

# Clean up temp file
rm ~/Desktop/temp_icon_900.png

echo "✅ Created: flutter_icon_perfect_square.png"
echo "📐 Size: 1024x1024 pixels (perfect square)"
echo "🎯 Ready for Google Play Console with proper aspect ratio!"

# Verify the dimensions
echo ""
echo "🔍 Verifying dimensions:"
sips -g pixelWidth -g pixelHeight ~/Desktop/flutter_icon_perfect_square.png