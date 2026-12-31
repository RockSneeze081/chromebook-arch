#!/usr/bin/env python3
"""Genera los tres fondos (1366x768). Uso: python3 generate.py"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1366, 768
OUT = Path(__file__).parent


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def gradient(w, h, stops):
    ys = np.linspace(0, 1, h)
    pos = [s[0] for s in stops]
    cols = np.array([rgb(s[1]) for s in stops], float)
    row = np.stack([np.interp(ys, pos, cols[:, i]) for i in range(3)], 1)
    return np.repeat(row[:, None, :], w, 1)


def to_img(a, noise=1.2, seed=1):
    a = a + np.random.default_rng(seed).normal(0, noise, a.shape[:2])[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype("uint8"))


def ridge(w, base, amp, seed, rough=5):
    r, x = np.random.default_rng(seed), np.arange(w)
    y = np.zeros(w)
    for k in range(1, rough + 1):
        y += np.sin(x / w * np.pi * 2 * k * r.uniform(.6, 1.5) + r.uniform(0, 6.3)) / k
    return base + amp * y / 1.8


def pastel():
    im = to_img(gradient(W, H, [(0, "#1e1e2e"), (.4, "#45406b"), (.62, "#9a7bb5"),
                                (.76, "#eba0ac"), (1, "#fab387")]))
    glow = Image.new("RGB", (W, H))
    ImageDraw.Draw(glow).ellipse((330, 330, 610, 610), fill=(120, 80, 70))
    im = Image.fromarray(np.clip(np.asarray(im, int) + np.asarray(glow.filter(ImageFilter.GaussianBlur(70)), int),
                                 0, 255).astype("uint8"))
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(4)
    for _ in range(170):
        x, y = r.integers(0, W), int(r.beta(1, 2.4) * 360)
        c = tuple(int(v) for v in r.uniform(.5, 1) * np.array([225, 215, 245]))
        s = 1 if r.random() > .08 else 2
        d.ellipse((x, y, x + s, y + s), fill=c)
    d.ellipse((395, 395, 545, 545), fill=rgb("#fbe3d6"))
    for base, amp, col, seed in [(545, 38, "#a585b8", 3), (590, 34, "#7d6aa3", 8),
                                 (640, 30, "#564f82", 13), (700, 24, "#312f50", 21)]:
        y = ridge(W, base, amp, seed)
        d.polygon([(0, H), *zip(range(W), y), (W, H)], fill=rgb(col))
    # Mástil con antena Yagi en la última colina
    y = ridge(W, 700, 24, 21)
    x0 = 235
    top, foot, ink = 415, int(y[x0]) + 4, rgb("#1e1e2e")
    d.line((x0, foot, x0, top), fill=ink, width=5)
    d.line((x0, top + 60, x0 - 75, foot + 6), fill=ink, width=1)
    d.line((x0, top + 60, x0 + 75, foot + 6), fill=ink, width=1)
    d.line((x0 - 65, top + 12, x0 + 95, top + 12), fill=ink, width=3)
    for i, h in enumerate((34, 30, 27, 24, 22, 20)):
        xx = x0 - 60 + i * 30
        d.line((xx, top + 12 - h, xx, top + 12 + h), fill=ink, width=2)
    d.ellipse((x0 - 3, top - 7, x0 + 3, top - 1), fill=rgb("#f38ba8"))
    im.save(OUT / "pastel.png", optimize=True)


def neon():
    horizon = 520
    a = gradient(W, H, [(0, "#070817"), (.45, "#15163a"), (.68, "#3d1c5c"), (1, "#0a0b1c")])
    im = to_img(a, 1.5)
    r = np.random.default_rng(11)
    light = Image.new("RGB", (W, H))
    ld = ImageDraw.Draw(light)
    d = ImageDraw.Draw(im)
    neon_cols = ["#ff5fd2", "#38e8ff", "#a98bff", "#ff8a5c"]
    for depth, (col, lo, hi, wmin, wmax) in enumerate([
            ("#1b1a45", 170, 330, 40, 90), ("#121236", 110, 280, 55, 120), ("#0a0b20", 60, 210, 80, 170)]):
        x = -20
        while x < W:
            w, h = int(r.integers(wmin, wmax)), int(r.integers(lo, hi))
            top = horizon - h
            d.rectangle((x, top, x + w, horizon), fill=rgb(col))
            if r.random() > .55:
                d.line((x + w // 2, top - int(r.integers(12, 45)), x + w // 2, top), fill=rgb(col), width=2)
            step = 9 + depth * 3
            for wy in range(top + 10, horizon - 6, step):
                for wx in range(x + 7, x + w - 7, step):
                    if r.random() < .17 + .05 * depth:
                        c = rgb(["#ffd9a0", "#8fdcff", "#d6a8ff"][int(r.integers(0, 3))])
                        k = .35 + .2 * depth
                        d.rectangle((wx, wy, wx + 2 + depth, wy + 3 + depth), fill=tuple(int(v * k) for v in c))
            if depth and r.random() > .45:
                c = rgb(neon_cols[int(r.integers(0, 4))])
                sx, sh = x + int(r.integers(8, max(9, w - 14))), int(r.integers(35, 90))
                box = (sx, top + 18, sx + 7, min(top + 18 + sh, horizon - 8))
                d.rectangle(box, fill=c)
                ld.rectangle((box[0] - 4, box[1] - 4, box[2] + 4, box[3] + 4), fill=c)
            x += w + int(r.integers(-6, 14))
    lit = np.asarray(im, float) + np.asarray(light.filter(ImageFilter.GaussianBlur(26)), float) * 1.5
    # Suelo mojado: reflejo de la ciudad, estirado y ondulado
    src = lit[:horizon][::-1]
    rows = np.arange(H - horizon)
    refl = src[np.clip((rows * 1.25).astype(int), 0, horizon - 1)]
    for i in rows:
        refl[i] = np.roll(refl[i], int(np.sin(i / 3.1) * (1 + i / 22)), axis=0)
    blur = np.asarray(Image.fromarray(np.clip(refl, 0, 255).astype("uint8")).filter(ImageFilter.BoxBlur(3)), float)
    lit[horizon:] = blur * np.linspace(.62, .2, len(rows))[:, None, None] + np.array([6, 7, 20])
    im = Image.fromarray(np.clip(lit, 0, 255).astype("uint8"))
    rain = Image.new("RGBA", (W, H))
    rd = ImageDraw.Draw(rain)
    for _ in range(620):
        x, y, n = r.integers(-40, W), r.integers(-40, H), r.integers(10, 32)
        rd.line((x, y, x - n * .22, y + n), fill=(170, 200, 255, int(r.integers(18, 62))))
    Image.alpha_composite(im.convert("RGBA"), rain).convert("RGB").save(OUT / "neon.png", optimize=True)


def retro():
    s, w, h = 4, 342, 192
    im = Image.new("RGB", (w, h))
    p = im.load()
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16
    sky = [rgb(c) for c in ("#282828", "#3c2f2f", "#5a3a2e", "#8f3f20", "#d65d0e", "#fabd2f")]
    for y in range(h):
        t = min(y / 138, 1) ** 1.25 * (len(sky) - 1)
        for x in range(w):
            i = min(int(t + bayer[y % 4, x % 4]), len(sky) - 1)
            p[x, y] = sky[i]
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(7)
    for _ in range(60):
        p[int(r.integers(0, w)), int(r.integers(0, 60))] = rgb("#ebdbb2" if r.random() > .5 else "#a89984")
    d.ellipse((92, 88, 138, 134), fill=rgb("#fbf1c7"))
    for k, yy in enumerate(range(112, 136, 5)):
        d.rectangle((88, yy, 142, yy + k // 2), fill=sky[4 if yy < 125 else 5])
    for base, amp, col, seed in [(136, 11, "#7c4a2d", 2), (148, 9, "#4f3a2b", 5), (164, 6, "#32302f", 9)]:
        y = ridge(w, base, amp, seed).astype(int)
        d.polygon([(0, h), *zip(range(w), y.tolist()), (w, h)], fill=rgb(col))
    # Cabaña con luz, antena y pinos
    y = ridge(w, 164, 6, 9).astype(int)
    ink, x0 = rgb("#1d2021"), 40
    g = int(y[x0]) + 3
    d.rectangle((x0, g - 15, x0 + 27, g), fill=ink)
    d.polygon([(x0 - 3, g - 15), (x0 + 13, g - 26), (x0 + 30, g - 15)], fill=ink)
    d.rectangle((x0 + 5, g - 11, x0 + 10, g - 6), fill=rgb("#fabd2f"))
    d.rectangle((x0 + 17, g - 11, x0 + 22, g - 6), fill=rgb("#fabd2f"))
    d.line((x0 + 36, g, x0 + 36, g - 52), fill=ink)
    for i, n in enumerate((9, 7, 5)):
        d.line((x0 + 36 - n, g - 50 + i * 5, x0 + 36 + n, g - 50 + i * 5), fill=ink)
    p[x0 + 36, g - 53] = rgb("#fb4934")
    for x in [4, 16, 26, 92, 104, 121, 150, 163, 188, 214, 229, 251, 270, 288, 301, 322, 335]:
        t = int(r.integers(13, 27))
        b = int(y[min(x, w - 1)]) + 3
        for k in range(t):
            half = (k % 6) // 2 + k // 5
            d.line((x - half, b - t + k, x + half, b - t + k), fill=ink)
    d.rectangle((0, 186, w, h), fill=ink)
    im.resize((w * s, h * s), Image.NEAREST).crop((1, 0, W + 1, H)).save(OUT / "retro.png", optimize=True)


if __name__ == "__main__":
    pastel(), neon(), retro()
