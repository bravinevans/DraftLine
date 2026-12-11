from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

APP_DIR = Path.home() / "DraftLine/app"
RAW = Path.home() / "DraftLine/store_assets/raw"
OUT = Path.home() / "DraftLine/store_assets/out"
OUT.mkdir(parents=True, exist_ok=True)

BG = "#F4F4F5"
CARD = "#FFFFFF"
INK = "#18181B"
MUTED = "#52525B"
BORDER = "#D4D4D8"

def load_font(size, bold=False):
    candidates = [
        "/usr/share/fonts/noto/NotoSans-Bold.ttf" if bold else "/usr/share/fonts/noto/NotoSans-Regular.ttf",
        "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/TTF/DejaVuSans.ttf",
        "/usr/share/fonts/liberation/LiberationSans-Bold.ttf" if bold else "/usr/share/fonts/liberation/LiberationSans-Regular.ttf",
    ]
    for p in candidates:
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default(size=size)

# --- 1. 512x512 App Icon (Flat RGB, canonical D + nib branding) ---
def build_app_icon():
    canonical = Path.home() / "DraftLine/assets/branding/draftline_play_icon_512.png"
    assert canonical.exists(), f"Missing canonical icon: {canonical}"
    icon = Image.open(canonical).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
    icon.save(OUT / "app_icon_512x512.png", "PNG")

# --- 2. 1024x500 Feature Graphic ---
def build_feature_graphic():
    W, H = 1024, 500
    banner = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(banner)

    # Outer 1px border frame
    draw.rectangle([0, 0, W - 1, H - 1], outline=BORDER, width=2)

    f_tag = load_font(16, bold=True)
    f_brand = load_font(26, bold=True)
    f_h1 = load_font(44, bold=True)
    f_sub = load_font(20, bold=False)
    f_pill = load_font(16, bold=True)

    # Top badge
    tag = "OFFLINE SCREENPLAY STUDIO"
    tw = int(draw.textlength(tag, font=f_tag)) + 28
    draw.rounded_rectangle([56, 48, 56 + tw, 82], radius=6, fill=CARD, outline=INK, width=2)
    draw.text((70, 56), tag, fill=INK, font=f_tag)

    # Brand + Main Headline
    draw.text((56, 108), "DraftLine", fill=MUTED, font=f_brand)
    draw.multiline_text((56, 148), "Write WGA-Formatted\nScripts Anywhere.", fill=INK, font=f_h1, spacing=8)
    draw.multiline_text(
        (56, 272),
        "12pt Courier Prime editor, scene breakdowns,\nWGA title pages & offline backups.",
        fill=MUTED,
        font=f_sub,
        spacing=6,
    )

    # Bottom format pills
    px = 56
    for label in ("PDF", "FINAL DRAFT (.FDX)", "FOUNTAIN"):
        pw = int(draw.textlength(label, font=f_pill)) + 26
        draw.rounded_rectangle([px, 396, px + pw, 434], radius=6, fill=INK)
        draw.text((px + 13, 406), label, fill=CARD, font=f_pill)
        px += pw + 12

    # Right-side crisp editor card preview
    hero_path = RAW / "Screenshot_20261211-200852.png"
    card_x, card_y, card_w, card_h = 620, 44, 348, 412
    draw.rectangle([card_x - 2, card_y - 2, card_x + card_w + 2, card_y + card_h + 2], outline=INK, width=2)
    if hero_path.exists():
        shot = Image.open(hero_path).convert("RGB")
        sw, sh = shot.size
        cropped = shot.crop((0, int(sh * 0.043), sw, int(sh * 0.62)))
        resized = cropped.resize((card_w, card_h), Image.Resampling.LANCZOS)
        banner.paste(resized, (card_x, card_y))
    else:
        draw.rectangle([card_x, card_y, card_x + card_w, card_y + card_h], fill=CARD)

    banner.save(OUT / "feature_graphic_1024x500.png", "PNG")

build_app_icon()
build_feature_graphic()
print("Generated store graphics in:", OUT)
