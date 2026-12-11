from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

RAW = Path.home() / "DraftLine/store_assets/raw"
OUT = Path.home() / "DraftLine/store_assets/out"
OUT.mkdir(parents=True, exist_ok=True)
for old in OUT.glob("0*.png"):
    old.unlink()

FILES = {
    "raw_pdf": "Screenshot_20261211-200805.png",          # Sample Unformatted raw PDF
    "editor_clean": "Screenshot_20261211-200852.png",     # SAMPLE full-bleed editor
    "hub": "Screenshot_20261211-200859.png",              # Project Hub
    "pro_studio": "Screenshot_20261211-200905.png",       # DraftLine Pro Studio ($2 Lifetime)
    "import_modal": "Screenshot_20261211-200917.png",     # Import Script (.fdx / .fountain / .pdf)
    "editor_menu": "Screenshot_20261211-200927.png",      # Production & Studio Tools menu
    "export_formats": "Screenshot_20261211-200938.png",   # PDF, Fountain, FDX & Character Sides
    "export_title": "Screenshot_20261211-200941.png",     # WGA Title Page & Custom Watermark
}

W, H = 1080, 1920
BG = "#F4F4F5"
CARD_BG = "#FFFFFF"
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

FONT_TAG = load_font(24, bold=True)
FONT_H1 = load_font(54, bold=True)
FONT_SUB = load_font(29, bold=False)

def crop_shot(name, top_pct=0.036, bottom_pct=1.0, left_pct=0.0, right_pct=1.0):
    im = Image.open(RAW / name).convert("RGB")
    w, h = im.size
    return im.crop((int(w * left_pct), int(h * top_pct), int(w * right_pct), int(h * bottom_pct)))

def framed_card(shot, tag, headline, subline, out_name):
    canvas = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(canvas)

    tag_w = int(draw.textlength(tag, font=FONT_TAG)) + 40
    draw.rounded_rectangle([80, 76, 80 + tag_w, 122], radius=8, fill=CARD_BG, outline=INK, width=2)
    draw.text((100, 86), tag, fill=INK, font=FONT_TAG)
    draw.multiline_text((80, 146), headline, fill=INK, font=FONT_H1, spacing=10)
    draw.multiline_text((80, 286), subline, fill=MUTED, font=FONT_SUB, spacing=8)

    max_h = 1445
    target_h = max_h
    target_w = int(shot.width * (target_h / shot.height))
    if target_w > 900:
        target_w = 900
        target_h = int(shot.height * (target_w / shot.width))

    resized = shot.resize((target_w, target_h), Image.Resampling.LANCZOS)
    x0 = (W - target_w) // 2
    y0 = 395
    canvas.paste(resized, (x0, y0))
    draw.rectangle([x0 - 2, y0 - 2, x0 + target_w + 2, y0 + target_h + 2], outline=BORDER, width=2)
    canvas.save(OUT / out_name, "PNG")

# 1. Hero: Clean Full-Bleed Screenplay Editor
framed_card(
    crop_shot(FILES["editor_clean"]),
    "OFFLINE SCREENPLAY STUDIO",
    "Write WGA-Formatted\nScripts Anywhere.",
    "12pt Courier Prime, live eighth-page count & one-tap elements.",
    "01_screenplay_editor.png",
)

# 2. Before & After Collage: Raw PDF -> Formatted DraftLine Editor
collage = Image.new("RGB", (W, H), BG)
cdraw = ImageDraw.Draw(collage)
tag2 = "SMART AUTO-FORMAT"
cdraw.rounded_rectangle([80, 76, 80 + int(cdraw.textlength(tag2, font=FONT_TAG)) + 40, 122], radius=8, fill=CARD_BG, outline=INK, width=2)
cdraw.text((100, 86), tag2, fill=INK, font=FONT_TAG)
cdraw.multiline_text((80, 146), "Raw PDFs to Formatted\nScripts in One Tap.", fill=INK, font=FONT_H1, spacing=10)
cdraw.multiline_text((80, 286), "Import plain-text notes or PDFs into clean sluglines & dialogue.", fill=MUTED, font=FONT_SUB, spacing=8)

raw_page = crop_shot(FILES["raw_pdf"], top_pct=0.13, bottom_pct=0.86, left_pct=0.05, right_pct=0.95)
rw = 550
rh = int(raw_page.height * (rw / raw_page.width))
collage.paste(raw_page.resize((rw, rh), Image.Resampling.LANCZOS), (72, 410))
cdraw.rectangle([70, 408, 72 + rw + 2, 410 + rh + 2], outline=BORDER, width=2)

fmt_shot = crop_shot(FILES["editor_clean"])
fh = 1230
fw = int(fmt_shot.width * (fh / fmt_shot.height))
fx, fy = W - fw - 72, 610
collage.paste(fmt_shot.resize((fw, fh), Image.Resampling.LANCZOS), (fx, fy))
cdraw.rectangle([fx - 3, fy - 3, fx + fw + 3, fy + fh + 3], outline=INK, width=3)
collage.save(OUT / "02_before_after_collage.png", "PNG")

# 3. Multi-Format Import (.FDX, .Fountain, WGA PDF & Plain Text)
framed_card(
    crop_shot(FILES["import_modal"]),
    "SEAMLESS IMPORT",
    "Open .FDX, .Fountain &\nWGA PDFs Offline.",
    "Bring existing Final Draft or Fountain scripts straight to mobile.",
    "03_import_formats.png",
)

# 4. Production & Breakdown Tools Menu
framed_card(
    crop_shot(FILES["editor_menu"]),
    "PRODUCTION TOOLSET",
    "Break Down & Revise\nLike a Studio Pro.",
    "Beat Board, scene locking (4A/4B), breakdowns & draft snapshots.",
    "04_production_tools.png",
)

# 5. Export Formats & Character Sides
framed_card(
    crop_shot(FILES["export_formats"]),
    "ZERO LOCK-IN",
    "Export Hollywood PDF,\nFDX & Character Sides.",
    "Generate US Letter PDFs, .fdx XML, .fountain & audition sides.",
    "05_export_formats.png",
)

# 6. WGA Title Page & Custom PDF Watermarks
framed_card(
    crop_shot(FILES["export_title"]),
    "SUBMISSION READY",
    "Configure WGA Title Pages\n& Custom Watermarks.",
    "Set draft dates, credits, WGA registration & revision colors.",
    "06_wga_title_page.png",
)

# 7. Offline Project Hub
framed_card(
    crop_shot(FILES["hub"]),
    "OFFLINE LIBRARY",
    "Manage Every Draft\nWithout Internet.",
    "Track page eighths, scene counts, and instant local search.",
    "07_project_hub.png",
)

# 8. Pro Studio & Fair Pricing
framed_card(
    crop_shot(FILES["pro_studio"]),
    "NO SUBSCRIPTIONS",
    "Export Free or Own\nPro Forever for $2.",
    "Unlock Final Draft (.fdx), Beat Board, scene locking & zero ads.",
    "08_pro_studio.png",
)

print("Generated slides:", sorted(p.name for p in OUT.glob("*.png")))
