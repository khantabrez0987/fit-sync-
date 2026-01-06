#!/usr/bin/env python3
"""
Create a Flutter-style blue icon PNG file
"""
try:
    from PIL import Image, ImageDraw, ImageFont
    import os
    
    # Create a 1024x1024 image
    size = 1024
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    
    # Create rounded rectangle background with blue gradient effect
    # Using a solid blue color since PIL doesn't easily support gradients
    blue_color = (66, 165, 245, 255)  # Flutter blue
    
    # Draw rounded rectangle background
    corner_radius = 180
    draw.rounded_rectangle(
        [(0, 0), (size, size)], 
        radius=corner_radius, 
        fill=blue_color
    )
    
    # Try to draw the "F" letter
    try:
        # Try to use a system font
        font_size = 400
        try:
            font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", font_size)
        except:
            try:
                font = ImageFont.truetype("/System/Library/Fonts/Arial.ttf", font_size)
            except:
                font = ImageFont.load_default()
                font_size = 200  # Smaller for default font
        
        # Calculate text position to center it
        text = "F"
        bbox = draw.textbbox((0, 0), text, font=font)
        text_width = bbox[2] - bbox[0]
        text_height = bbox[3] - bbox[1]
        
        x = (size - text_width) // 2
        y = (size - text_height) // 2 - 50  # Adjust vertical position
        
        # Draw white "F" with shadow effect
        shadow_offset = 8
        draw.text((x + shadow_offset, y + shadow_offset), text, font=font, fill=(0, 0, 0, 100))
        draw.text((x, y), text, font=font, fill=(255, 255, 255, 255))
        
    except Exception as e:
        print(f"Font error: {e}")
        # Fallback: draw a simple white circle
        circle_size = 300
        circle_x = (size - circle_size) // 2
        circle_y = (size - circle_size) // 2
        draw.ellipse(
            [(circle_x, circle_y), (circle_x + circle_size, circle_y + circle_size)],
            fill=(255, 255, 255, 255)
        )
    
    # Save the image
    output_path = os.path.expanduser("~/Desktop/flutter_blue_icon_1024.png")
    img.save(output_path, "PNG")
    print(f"✅ Created Flutter blue icon: {output_path}")
    print(f"📐 Size: {size}x{size} pixels")
    
except ImportError:
    print("❌ PIL (Pillow) not available. Installing...")
    import subprocess
    try:
        subprocess.check_call(["pip3", "install", "Pillow"])
        print("✅ Pillow installed. Please run the script again.")
    except:
        print("❌ Could not install Pillow. Please install manually: pip3 install Pillow")
except Exception as e:
    print(f"❌ Error creating icon: {e}")