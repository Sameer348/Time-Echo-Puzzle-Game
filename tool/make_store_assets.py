"""Turns raw game captures (store/raw/<device>/*.png, from
tool/store_screenshots_test.dart) into captioned store screenshots and
draws the Play Store feature graphic. Run from the project root:
    python3 tool/make_store_assets.py
"""
import glob
import os
import subprocess

from PIL import Image, ImageDraw, ImageFilter, ImageFont

FLUTTER = os.path.dirname(os.path.dirname(os.path.realpath(subprocess.check_output(["which", "flutter"]).decode().strip())))
FONTS = f"{FLUTTER}/bin/cache/artifacts/material_fonts"
BLACK = f"{FONTS}/Roboto-Black.ttf"
MEDIUM = f"{FONTS}/Roboto-Medium.ttf"

CAPTIONS = {
    "1_echo_ladder": ("PLAY WITH YOUR PAST", "Record a move, rewind, and climb on your own Echo"),
    "2_rewind": ("RECORD · REWIND · REPLAY", "Your past self repeats every step you took"),
    "3_echo_tower": ("STACK YOUR ECHOES", "Two of you reach twice as high"),
    "4_lasers": ("OUTSMART THE TIME LAB", "Lasers, switches and timed gates"),
    "5_box_shield": ("PUSH, BLOCK, SURVIVE", "Crates and Echoes stop laser beams"),
    "6_lift": ("TIMING IS EVERYTHING", "Make your Echo wait for the perfect moment"),
    "7_complete": ("100 HANDCRAFTED PUZZLES", "Earn three stars on every level"),
    "8_worlds": ("5 WORLDS TO EXPLORE", "From The Beginning to The Final Paradox"),
    "9_home": ("NO ADS · NO LOGIN · OFFLINE", "Pure puzzle fun. Nothing is tracked."),
}

# Where each device's captioned set goes, and how many the store allows.
TARGETS = {
    "iphone_6.9": ("store/ios/screenshots/iphone_6.9", 9),
    "ipad_13": ("store/ios/screenshots/ipad_13", 9),
    "android_phone": ("store/android/screenshots/phone", 8),
    "android_tablet_7": ("store/android/screenshots/tablet_7", 8),
    "android_tablet_10": ("store/android/screenshots/tablet_10", 8),
}

CYAN = (77, 243, 255)
VIOLET = (155, 107, 255)


def gradient(w, h, top=(10, 12, 40), mid=(36, 18, 84), bottom=(8, 8, 24)):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(1, h - 1)
        a, b, k = (top, mid, t / 0.55) if t < 0.55 else (mid, bottom, (t - 0.55) / 0.45)
        d.line([(0, y), (w, y)], fill=tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3)))
    return img


def rings(img, cx, cy, r0, color, n=4):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i in range(n):
        r = r0 * (1 + i * 0.45)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=color + (40 - i * 8,), width=max(2, int(r0 / 60)))
    return Image.alpha_composite(img.convert("RGBA"), layer).convert("RGB")


def text_center(d, y, s, font, fill, w):
    tw = d.textlength(s, font=font)
    d.text(((w - tw) / 2, y), s, font=font, fill=fill)


def fit_font(path, size, s, max_w, d):
    while size > 10 and d.textlength(s, font=ImageFont.truetype(path, size)) > max_w:
        size -= 2
    return ImageFont.truetype(path, size)


def compose(raw_path, out_path, title, sub):
    shot = Image.open(raw_path).convert("RGB")
    w, h = shot.size
    canvas = gradient(w, h)
    canvas = rings(canvas, int(w * 0.85), int(h * 0.15), h * 0.25, CYAN)
    d = ImageDraw.Draw(canvas)
    band = int(h * 0.2)
    tf = fit_font(BLACK, int(band * 0.42), title, w * 0.9, d)
    sf = fit_font(MEDIUM, int(band * 0.2), sub, w * 0.9, d)
    text_center(d, band * 0.14, title, tf, (236, 244, 255), w)
    text_center(d, band * 0.14 + tf.size * 1.12, sub, sf, CYAN, w)

    # Screenshot below the caption, rounded, with a soft cyan glow.
    avail_w, avail_h = w * 0.92, h - band - h * 0.04
    s = min(avail_w / w, avail_h / h)
    sw, sh = int(w * s), int(h * s)
    small = shot.resize((sw, sh), Image.LANCZOS)
    x, y = (w - sw) // 2, band + int((h - band - sh) * 0.35)
    rad = max(12, int(sh * 0.035))
    glow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).rounded_rectangle([x - 6, y - 6, x + sw + 6, y + sh + 6], radius=rad + 6, fill=CYAN + (110,))
    glow = glow.filter(ImageFilter.GaussianBlur(max(8, sh // 40)))
    canvas = Image.alpha_composite(canvas.convert("RGBA"), glow)
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw - 1, sh - 1], radius=rad, fill=255)
    canvas.paste(small, (x, y), mask)
    ImageDraw.Draw(canvas).rounded_rectangle([x, y, x + sw, y + sh], radius=rad, outline=CYAN + (200,), width=max(2, sh // 400))
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    canvas.convert("RGB").save(out_path, optimize=True)


def feature_graphic():
    w, h = 1024, 500
    img = gradient(w, h, (8, 10, 34), (40, 20, 92), (10, 8, 30))
    img = rings(img, 760, 250, 150, CYAN, 4)
    shot = Image.open("store/raw/android_phone/3_echo_tower.png").convert("RGB")
    sw, sh = shot.size
    crop = shot.crop((int(sw * 0.36), int(sh * 0.2), int(sw * 0.92), int(sh * 0.9))).resize((470, 370), Image.LANCZOS)
    mask = Image.new("L", crop.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, crop.size[0] - 1, crop.size[1] - 1], radius=22, fill=255)
    img.paste(crop, (520, 65), mask)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([520, 65, 990, 435], radius=22, outline=CYAN, width=3)
    icon = Image.open("assets/images/icon_1024.png").convert("RGB").resize((120, 120), Image.LANCZOS)
    im = Image.new("L", (120, 120), 0)
    ImageDraw.Draw(im).rounded_rectangle([0, 0, 119, 119], radius=26, fill=255)
    img.paste(icon, (48, 70), im)
    d.text((48, 210), "TIME ECHO", font=ImageFont.truetype(BLACK, 66), fill=(236, 244, 255))
    d.text((52, 290), "PLAY WITH YOUR PAST", font=ImageFont.truetype(MEDIUM, 24), fill=CYAN)
    d.text((52, 340), "Record. Rewind. Replay.", font=ImageFont.truetype(MEDIUM, 26), fill=(190, 170, 255))
    d.text((52, 380), "100 time-loop puzzles · offline", font=ImageFont.truetype(MEDIUM, 20), fill=(154, 166, 214))
    os.makedirs("store/android", exist_ok=True)
    img.save("store/android/feature_graphic_1024x500.png", optimize=True)


def main():
    for device, (out_dir, limit) in TARGETS.items():
        for f in sorted(glob.glob(f"store/raw/{device}/*.png"))[:limit]:
            name = os.path.splitext(os.path.basename(f))[0]
            title, sub = CAPTIONS[name]
            compose(f, f"{out_dir}/{name}.png", title, sub)
    feature_graphic()
    print("Store assets written")


if __name__ == "__main__":
    main()
