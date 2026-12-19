"""Draws the Time Echo app icon and launch image (original art) and writes
every size Android and iOS need. Run from the project root:
    python3 tool/make_icons.py
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

S = 1024


def runner(d, cx, feet, h, fill, visor):
    """Simple running figure: helmet, torso, legs, arm. h = height in px."""
    w = h * 0.36
    lw = max(2, int(h * 0.12))
    hip = (cx, feet - h * 0.36)
    d.line([hip, (cx + h * 0.2, feet)], fill=fill, width=lw)
    d.line([hip, (cx - h * 0.18, feet - h * 0.04)], fill=fill, width=lw)
    d.rounded_rectangle([cx - w / 2, feet - h * 0.76, cx + w / 2, feet - h * 0.32], radius=int(w * 0.35), fill=fill)
    r = h * 0.21
    hc = (cx + h * 0.02, feet - h * 0.8)
    d.ellipse([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], fill=fill)
    d.rounded_rectangle([hc[0], hc[1] - r * 0.45, hc[0] + r * 1.05, hc[1] + r * 0.25], radius=int(r * 0.3), fill=visor)
    d.line([(cx, feet - h * 0.62), (cx + h * 0.28, feet - h * 0.5)], fill=fill, width=lw)


def emblem(size, with_bg):
    c = size / 2
    if with_bg:
        img = Image.new("RGBA", (size, size))
        px = img.load()
        for y in range(size):
            t = y / size
            col = (int(8 + 18 * t), int(10 + 4 * t), int(36 + 30 * t), 255)
            for x in range(size):
                px[x, y] = col
    else:
        img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    r = size * 0.36
    g.ellipse([c - r, c - r, c + r, c + r], outline=(77, 243, 255, 255), width=max(3, size // 28))
    glow = glow.filter(ImageFilter.GaussianBlur(size / 40))
    img = Image.alpha_composite(img, glow)
    d = ImageDraw.Draw(img)
    d.ellipse([c - r, c - r, c + r, c + r], outline=(77, 243, 255, 255), width=max(2, size // 60))
    for k in range(12):
        a = k * math.pi / 6
        r0 = r * (0.86 if k % 3 == 0 else 0.92)
        d.line([(c + math.cos(a) * r0, c + math.sin(a) * r0), (c + math.cos(a) * r, c + math.sin(a) * r)],
               fill=(155, 107, 255, 255), width=max(2, size // 90))
    # Two Echoes behind the runner.
    feet = c + size * 0.2
    h = size * 0.42
    for k, alpha in [(2, 70), (1, 130)]:
        layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        runner(ImageDraw.Draw(layer), c - k * size * 0.085, feet, h, (77, 243, 255, alpha), (77, 243, 255, alpha))
        img = Image.alpha_composite(img, layer)
    d = ImageDraw.Draw(img)
    runner(d, c + size * 0.03, feet, h, (232, 238, 255, 255), (18, 22, 55, 255))
    return img


def main():
    icon = emblem(S, True).convert("RGB")
    os.makedirs("assets/images", exist_ok=True)
    icon.save("assets/images/icon_1024.png")

    # iOS: every entry in the AppIcon set, no alpha channel.
    iset = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    meta = json.load(open(f"{iset}/Contents.json"))
    for im in meta["images"]:
        if "filename" not in im:
            continue
        px = round(float(im["size"].split("x")[0]) * float(im["scale"][:-1]))
        icon.resize((px, px), Image.LANCZOS).save(f"{iset}/{im['filename']}")

    # Android legacy + round launcher icons.
    for name, px in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)]:
        out = f"android/app/src/main/res/mipmap-{name}"
        icon.resize((px, px), Image.LANCZOS).save(f"{out}/ic_launcher.png")

    # Android 8+ adaptive icon: orb foreground inside the 66/108 safe zone on
    # the dark cave background, plus a white silhouette for themed icons.
    bg = emblem(432, True)
    fg_src = emblem(432, False)
    for name, px in [("mdpi", 108), ("hdpi", 162), ("xhdpi", 216), ("xxhdpi", 324), ("xxxhdpi", 432)]:
        out = f"android/app/src/main/res/mipmap-{name}"
        canvas = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        inner = int(px * 0.62)
        canvas.paste(fg_src.resize((inner, inner), Image.LANCZOS), ((px - inner) // 2,) * 2)
        canvas.save(f"{out}/ic_launcher_foreground.png")
        bg.convert("RGB").resize((px, px), Image.LANCZOS).save(f"{out}/ic_launcher_background.png")
        a = canvas.split()[3].point(lambda v: 255 if v > 90 else 0)
        mono = Image.new("RGBA", (px, px), (255, 255, 255, 0))
        mono.putalpha(a)
        mono.save(f"{out}/ic_launcher_monochrome.png")
    anydpi = "android/app/src/main/res/mipmap-anydpi-v26"
    os.makedirs(anydpi, exist_ok=True)
    with open(f"{anydpi}/ic_launcher.xml", "w") as f:
        f.write("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
""")

    # Store icons.
    os.makedirs("store/android", exist_ok=True)
    os.makedirs("store/ios", exist_ok=True)
    icon.resize((512, 512), Image.LANCZOS).save("store/android/icon_512.png")
    icon.save("store/ios/app_store_icon_1024.png")

    # Launch image: the orb on transparent, drawn over the dark launch colour.
    launch = emblem(512, False)
    launch.resize((160, 160), Image.LANCZOS).save("android/app/src/main/res/drawable/launch_image.png")
    lset = "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    for scale, name in [(1, "LaunchImage.png"), (2, "LaunchImage@2x.png"), (3, "LaunchImage@3x.png")]:
        launch.resize((160 * scale, 160 * scale), Image.LANCZOS).save(f"{lset}/{name}")
    print("Icons written")


if __name__ == "__main__":
    main()
