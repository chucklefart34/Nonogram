"""Generates icon.png (1024x1024) in the game's watercolour "field journal" style.

Usage (from the repo root):  python3 tools/make_icon.py
Needs Pillow. Uses the bundled Klee One font for the seal stamp.
"""
import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

S = 1024
random.seed(4)


def hill(img, base, amp, freq, seed, col, alpha):
    layer = Image.new("RGB", (S, S), col)
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    pts = [(x, base * S + amp * S * (0.7 * math.sin(x / S * math.tau * freq * 0.5 + seed)
                                     + 0.3 * math.sin(x / S * math.tau * freq * 1.3 + seed * 2)))
           for x in range(0, S + 8, 8)]
    d.polygon(pts + [(S, S), (0, S)], fill=alpha)
    img = Image.composite(layer, img, m.filter(ImageFilter.GaussianBlur(1.2)))
    edge = tuple(int(c * 0.62) for c in Image.new("RGB", (1, 1), col).getpixel((0, 0)))
    ImageDraw.Draw(img).line(pts, fill=edge, width=4)
    return img


def dragonfly(x, y, s, ang):
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    ca, sa = math.cos(ang), math.sin(ang)

    def T(px, py):
        return (x + px * ca - py * sa, y + px * sa + py * ca)

    for side in (-1, 1):
        for k in range(2):
            ox = s * (0.25 - 0.28 * k)
            pts = [T(ox, 0), T(ox + s * 0.16, side * s * 0.45), T(ox - s * 0.15, side * s * 0.95), T(ox - s * 0.22, side * s * 0.4)]
            ld.polygon(pts, fill=(255, 255, 255, 160), outline=(43, 39, 34, 150))
    ld.line([T(-s, 0), T(s * 0.35, 0)], fill=(194, 65, 45, 255), width=int(s * 0.09))
    hx, hy = T(s * 0.45, 0)
    ld.ellipse([hx - s * 0.09, hy - s * 0.09, hx + s * 0.09, hy + s * 0.09], fill=(160, 50, 35, 255))
    return lay


def main():
    img = Image.new("RGB", (S, S), "#efe6cf")
    # Sky wash
    sky = Image.new("RGB", (S, S), "#a9cbe0")
    mask = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mask)
    for y in range(S):
        md.line([(0, y), (S, y)], fill=int(255 * max(0, 1 - y / (S * 0.62)) ** 1.4 * 0.85))
    img = Image.composite(sky, img, mask)
    # Clouds
    cl = Image.new("L", (S, S), 0)
    cd = ImageDraw.Draw(cl)
    for cx, cy, sc in [(250, 200, 90), (760, 140, 70), (620, 300, 55)]:
        for _ in range(7):
            r = sc * random.uniform(0.45, 0.8)
            x = cx + random.uniform(-1.1, 1.1) * sc
            y = cy + random.uniform(-0.3, 0.25) * sc
            cd.ellipse([x - r, y - r, x + r, y + r], fill=170)
    img = Image.composite(Image.new("RGB", (S, S), "#ffffff"), img, cl.filter(ImageFilter.GaussianBlur(6)))
    # Hills
    img = hill(img, 0.62, 0.05, 1.3, 1.7, "#a9c4a0", 170)
    img = hill(img, 0.72, 0.045, 2.1, 4.2, "#86ad6a", 190)
    img = hill(img, 0.83, 0.04, 2.9, 8.9, "#63924a", 210)
    # Paper grain
    noise = Image.effect_noise((S, S), 28).filter(ImageFilter.GaussianBlur(0.8))
    img = ImageChops.multiply(img, Image.merge("RGB", [noise.point(lambda v: 200 + v // 5)] * 3))
    d = ImageDraw.Draw(img)
    # Picross card
    cx0, cy0, cs, n = 262, 262, 100, 5
    pic = ["01110", "11011", "11111", "01110", "00100"]
    pad = 26
    card = [cx0 - pad, cy0 - pad, cx0 + n * cs + pad, cy0 + n * cs + pad]
    d.rounded_rectangle([card[0] + 6, card[1] + 14, card[2] + 6, card[3] + 14], radius=28, fill="#b7ab8e")
    d.rounded_rectangle(card, radius=28, fill="#fbf6e6", outline="#3a342c", width=8)
    for y in range(n):
        for x in range(n):
            r = [cx0 + x * cs, cy0 + y * cs, cx0 + (x + 1) * cs, cy0 + (y + 1) * cs]
            d.rectangle(r, outline="#d6c7a3", width=3)
            if pic[y][x] == "1":
                t = random.uniform(0, 0.25)
                col = tuple(int(a + (b - a) * t) for a, b in zip((0x2D, 0x3A, 0x4F), (0x4F, 0x74, 0xA3)))
                d.rectangle([r[0] + 9, r[1] + 9, r[2] - 9, r[3] - 9], fill=col, outline="#1c2433", width=4)
            else:
                m = 30
                d.line([r[0] + m, r[1] + m, r[2] - m, r[3] - m], fill="#8a7d66", width=6)
                d.line([r[2] - m, r[1] + m, r[0] + m, r[3] - m], fill="#8a7d66", width=6)
    d.rectangle([cx0, cy0, cx0 + n * cs, cy0 + n * cs], outline="#3a342c", width=6)
    # Seal stamp: 墨 ("ink")
    seal = Image.new("RGBA", (230, 230), (0, 0, 0, 0))
    sd = ImageDraw.Draw(seal)
    sd.rounded_rectangle([0, 0, 229, 229], radius=26, fill=(194, 65, 45, 240))
    sd.rounded_rectangle([16, 16, 213, 213], radius=18, outline=(251, 246, 230, 235), width=8)
    f = ImageFont.truetype("assets/fonts/KleeOne-SemiBold.ttf", 160)
    bb = sd.textbbox((0, 0), "墨", font=f)
    sd.text(((230 - (bb[2] - bb[0])) / 2 - bb[0], (230 - (bb[3] - bb[1])) / 2 - bb[1]), "墨", font=f, fill=(251, 246, 230, 240))
    seal = seal.rotate(-6, resample=Image.BICUBIC, expand=True)
    img.paste(seal, (700, 690), seal)
    # Dragonfly in the open sky
    img = Image.alpha_composite(img.convert("RGBA"), dragonfly(150, 120, 80, 0.25)).convert("RGB")
    img.save("icon.png")


if __name__ == "__main__":
    main()
