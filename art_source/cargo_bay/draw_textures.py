"""Рисует текстуры грузового отсека. Нужны Python, numpy и Pillow, шрифт Bahnschrift из Windows.

python art_source/cargo_bay/draw_textures.py <папка для png> [какие: hull deck ...]
Потом: godot --headless --path game -s res://tools/bake_textures.gd -- <та же папка>

Каждая текстура собирается из слоёв: высота в метрах, цвет, шероховатость, металл, свечение.
Из высоты получаются нормали, грязь в углублениях и стёртая краска на кромках.
На выходе: NAME_col (цвет, в альфе свечение) и NAME_dat (нормаль XY, шероховатость, металл).
"""
import copy, os, sys, zlib
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
F = np.float32
STEEL = (0.50, 0.52, 0.54)
YELLOW = (0.86, 0.60, 0.10)
BLACK = (0.07, 0.07, 0.08)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Tex:
    def __init__(self, name, w, h, px_w, px_h):
        self.name, self.w, self.h, self.pw, self.ph = name, w, h, px_w, px_h
        self.ppm = px_w / w
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))
        s = (px_h, px_w)
        self.x = ((np.arange(px_w) + 0.5) / px_w * w).astype(F)[None, :]
        self.y = ((px_h - np.arange(px_h) - 0.5) / px_h * h).astype(F)[:, None]  # вверх
        self.H = np.zeros(s, F)
        self.C = np.full(s + (3,), 0.4, F)
        self.R = np.full(s, 0.55, F)
        self.M = np.zeros(s, F)
        self.E = np.zeros(s, F)
        self.fy = (np.fft.fftfreq(px_h) * px_h / h).astype(F)[:, None]  # периодов на метр
        self.fx = (np.fft.rfftfreq(px_w) * px_w / w).astype(F)[None, :]

    # Все шумы и размытия замкнуты по краям: текстура повторяется без шва.
    def blur(self, a, rx, ry=None):
        ry = rx if ry is None else ry
        k = np.exp(-2 * np.pi ** 2 * ((self.fx * rx) ** 2 + (self.fy * ry) ** 2))
        return np.fft.irfft2(np.fft.rfft2(a) * k, s=a.shape).astype(F)

    def noise(self, size, sx=1.0, sy=1.0, rough=1.6):
        """Облака с размером пятна size метров, 0..1. sx, sy вытягивают пятна."""
        f = np.sqrt((self.fx * sx) ** 2 + (self.fy * sy) ** 2) * size
        spec = np.fft.rfft2(self.rng.standard_normal(self.H.shape)) / (1 + f ** 2) ** (rough / 2 + 0.3)
        spec[0, 0] = 0
        n = np.fft.irfft2(spec, s=self.H.shape)
        return np.clip(0.5 + n / n.std() * 0.2, 0, 1).astype(F)

    def sd(self, x0, y0, x1, y1, r=0.0):
        """Расстояние до скруглённого прямоугольника, внутри меньше нуля, с переходом через край."""
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        dx = np.abs((self.x - cx + self.w / 2) % self.w - self.w / 2) - (x1 - x0) / 2 + r
        dy = np.abs((self.y - cy + self.h / 2) % self.h - self.h / 2) - (y1 - y0) / 2 + r
        return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r

    def near(self, x0, y0, x1, y1, pad=0.04):
        """Куски текстуры вокруг фигуры (с переходом через край): рисуем в них, а не на всём листе."""
        def spans(a, b, size, n):
            a, b = int(np.floor((a - pad) / size * n)), int(np.ceil((b + pad) / size * n))
            if b - a >= n:
                return [slice(0, n)]
            a, b = a % n, a % n + b - a
            return [slice(a, b)] if b <= n else [slice(a, n), slice(0, b - n)]
        for sy in spans(self.h - y1, self.h - y0, self.h, self.ph):
            for sx in spans(x0, x1, self.w, self.pw):
                v = copy.copy(self)
                v.x, v.y = self.x[:, sx], self.y[sy]
                v.H, v.C, v.R, v.M, v.E = (a[sy, sx] for a in (self.H, self.C, self.R, self.M, self.E))
                yield v

    def disc(self, cx, cy, r):
        return self.sd(cx - r, cy - r, cx + r, cy + r, r)

    def aa(self, d):
        return np.clip(0.5 - d * self.ppm, 0, 1)

    def raise_(self, d, height, bevel=0.012):
        self.H += height * step(0, bevel, -d)

    def paint(self, m, color=None, rough=None, metal=None):
        if color is not None:
            self.C += (np.asarray(color, F) - self.C) * m[..., None]
        if rough is not None:
            self.R += (rough - self.R) * m
        if metal is not None:
            self.M += (metal - self.M) * m

    def plate(self, x0, y0, x1, y1, height=0.02, color=None, r=0.02, bevel=0.012, rough=None, metal=None):
        for v in self.near(x0, y0, x1, y1):
            d = v.sd(x0, y0, x1, y1, r)
            v.raise_(d, height, bevel)
            v.paint(v.aa(d), color, rough, metal)

    def groove(self, x0, y0, x1, y1, depth=0.012, dark=0.35):
        for v in self.near(x0, y0, x1, y1):
            d = v.sd(x0, y0, x1, y1)
            v.raise_(d, -depth, 0.006)
            v.C *= (1 - v.aa(d) * (1 - dark))[..., None]

    def bolts(self, pts, r=0.022):
        for cx, cy in pts:
            for v in self.near(cx - r, cy - r, cx + r, cy + r):
                d = v.disc(cx, cy, r)
                v.raise_(v.disc(cx, cy, r * 1.5), -0.004, 0.006)
                v.H += 0.012 * np.sqrt(np.clip(-d / r, 0, 1))
                v.paint(v.aa(d), STEEL, 0.4, 1.0)

    def pipe(self, axis, pos, r, color, a=-1e3, b=1e3, rough=0.4, metal=0.0):
        """Труба вдоль оси x или y с тенью на стене."""
        box = (0, pos - r, self.w, pos + r) if axis == "x" else (pos - r, 0, pos + r, self.h)
        for v in self.near(*box, pad=r * 1.2):
            v._pipe(axis, pos, r, color, a, b, rough, metal)

    def _pipe(self, axis, pos, r, color, a, b, rough, metal):
        size, c, along = (self.h, self.y, self.x) if axis == "x" else (self.w, self.x, self.y)
        d = np.abs((c - pos + size / 2) % size - size / 2)
        inside = (self.aa(d - r) * ((along > a) & (along < b))).astype(F)
        self.C *= (1 - 0.55 * (1 - step(r, r * 2.0, d)) * ((along > a) & (along < b)))[..., None]
        self.H += inside * (-self.H + 0.03 + np.sqrt(np.clip(r * r - d * d, 0, None)))
        self.paint(inside, color, rough, metal)

    def stripes(self, x0, y0, x1, y1, width=0.16):
        for v in self.near(x0, y0, x1, y1):
            v._stripes(x0, y0, x1, y1, width)

    def _stripes(self, x0, y0, x1, y1, width):
        m = self.aa(self.sd(x0, y0, x1, y1))
        s = ((self.x + self.y) / width) % 2
        s = np.clip((np.abs(s - 1) - 0.5) * width * self.ppm + 0.5, 0, 1)
        self.paint(m * s, YELLOW, 0.5, 0.0)
        self.paint(m * (1 - s), BLACK, 0.5, 0.0)

    def text(self, s, cx, cy, size, color, alpha=1.0):
        m = text_mask(s, size * self.ppm)
        ph, pw = m.shape
        x, y = int(cx * self.ppm - pw / 2), int((self.h - cy) * self.ppm - ph / 2)
        v = copy.copy(self)  # надписи целиком внутри листа
        v.C, v.R, v.M = (a[y:y + ph, x:x + pw] for a in (self.C, self.R, self.M))
        v.paint(m * alpha, color, 0.5, 0.0)

    def lamp(self, x0, y0, x1, y1, color, r=0.03):
        self.plate(x0 - 0.06, y0 - 0.06, x1 + 0.06, y1 + 0.06, 0.03, BLACK, 0.04, rough=0.4)
        for v in self.near(x0, y0, x1, y1):
            d = v.sd(x0, y0, x1, y1, r)
            v.raise_(d, -0.02, 0.015)
            v.paint(v.aa(d), color, 0.3, 0.0)
            v.E[:] = np.maximum(v.E, v.aa(d))

    def finish(self, wear=1.0, dirt=1.0, drips=0.0, rust=0.0, normal=1.0, scratches=0.4, ao=2.2):
        near = self.H - self.blur(self.H, 0.012)
        wide = self.H - self.blur(self.H, 0.06)
        grime, chips = self.noise(0.7), self.noise(0.10, rough=1.1)
        lit = 1 - self.E
        # Краска стёрта на кромках и кое-где сколота до металла.
        w = step(0.0012, 0.0035, near + (chips - 0.62) * 0.008) * step(0.35, 0.65, grime * 0.6 + chips * 0.4)
        w = np.maximum(w, 0.8 * step(0.86, 0.92, chips) * step(0.6, 0.8, grime)) * wear * lit
        self.paint(np.clip(w, 0, 1), STEEL, 0.36, 1.0)
        # Царапины: редкие тонкие длинные пятна.
        for sx, sy in ((14, 0.5), (0.5, 14)):
            s = self.noise(0.25, 1 / sx, 1 / sy * 8 if sy > 1 else 8, 0.9)
            self.C *= (1 + 0.16 * scratches * step(0.86, 0.95, s) * lit)[..., None]
        if rust:
            r = step(0.70, 0.86, self.blur(w, 0.03) * 0.8 + self.noise(0.3) * 0.7) * rust * lit
            self.paint(r, (0.30, 0.15, 0.08), 0.85, 0.0)
        # Грязь копится в углублениях.
        g = np.clip(step(0.002, 0.02, -wide) * 0.75 + step(0.5, 0.85, grime) * 0.4, 0, 1) * dirt * lit
        self.paint(g * 0.6, (0.075, 0.068, 0.06), 0.85, 0.0)
        if drips:
            top = self.blur(step(0.004, 0.02, np.abs(wide)), 0.02, 0.35)
            d = step(0.50, 0.85, self.noise(0.12, 1.0, 0.035, 1.3)) * np.clip(top * 2.0 + 0.15, 0, 1) * drips * lit
            self.paint(d * 0.55, (0.07, 0.06, 0.055), 0.8, 0.0)
        self.C *= (1 - (0.25 * (self.noise(0.9) - 0.5) + 0.10 * (self.noise(0.05) - 0.5)) * 1.2 * lit)[..., None]
        self.C *= (1 - lit * np.clip(-wide * ao * 10, 0, 0.65))[..., None]
        self.R = np.clip(self.R + (grime - 0.5) * 0.25 * lit, 0.22, 1)
        # Нормаль из наклона высоты.
        gx = (np.roll(self.H, -1, 1) - np.roll(self.H, 1, 1)) * self.ppm / 2 * normal
        gy = (np.roll(self.H, 1, 0) - np.roll(self.H, -1, 0)) * self.ppm / 2 * normal
        inv = 1 / np.sqrt(gx * gx + gy * gy + 1)
        save(self.name + "_col", np.dstack([self.C, self.E]))
        save(self.name + "_dat", np.dstack([0.5 - gx * inv / 2, 0.5 - gy * inv / 2, self.R, self.M]))


def save(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), compress_level=1)


def text_mask(s, px):
    f = ImageFont.truetype("bahnschrift.ttf", max(4, int(px)))
    try:
        f.set_variation_by_name("Bold SemiCondensed")
    except Exception:
        pass
    b = f.getbbox(s)
    im = Image.new("L", (b[2] - b[0] + 4, b[3] - b[1] + 4))
    ImageDraw.Draw(im).text((2 - b[0], 2 - b[1]), s, 255, f)
    return np.asarray(im, F) / 255


def corners(x0, y0, x1, y1, inset=0.09, nx=2, ny=2):
    return [(x, y) for x in np.linspace(x0 + inset, x1 - inset, nx) for y in np.linspace(y0 + inset, y1 - inset, ny)]


def deck():
    """Палуба 4 на 4 м: четыре плиты, рифление, гнёзда для крепления груза."""
    t = Tex("deck", 4, 4, 2048, 2048)
    t.C[:] = (0.05, 0.05, 0.055)
    tones = [(0.31, 0.33, 0.35), (0.27, 0.29, 0.31), (0.28, 0.30, 0.32), (0.32, 0.335, 0.35)]
    for i in range(4):
        x, y = i % 2 * 2, i // 2 * 2
        t.plate(x + 0.012, y + 0.012, x + 1.988, y + 1.988, 0.02, tones[i], 0.03, 0.012, 0.46, 0.55)
        if i in (0, 3):  # чечевичное рифление
            m = t.aa(t.sd(x + 0.2, y + 0.2, x + 1.8, y + 1.8, 0.02))
            for k in (0, 1):
                p = 0.085
                u, v = (t.x + t.y) / 1.41421, (t.x - t.y) / 1.41421
                # Шаг решётки подобран так, чтобы узор сходился внутри плиты.
                a = (u + k * p / 2) % p - p / 2
                b = (v + k * p / 2) % p - p / 2
                if k:
                    a, b = b, a
                e = np.sqrt((a / 0.036) ** 2 + (b / 0.010) ** 2)
                t.H += 0.0045 * step(1.0, 0.55, e) * m
                t.M += (0.95 - t.M) * step(1.0, 0.6, e) * m
                t.C += 0.07 * (step(1.0, 0.6, e) * m)[..., None]
        else:
            t.groove(x + 0.2, y + 0.99, x + 1.8, y + 1.01, 0.008)
            t.groove(x + 0.99, y + 0.2, x + 1.01, y + 1.8, 0.008)
        t.bolts(corners(x, y, x + 2, y + 2, 0.1, 3, 3)[:4] + corners(x, y, x + 2, y + 2, 0.1, 3, 3)[5:], 0.02)
    for cx, cy in ((3, 1), (1, 3)):  # гнездо со скобой
        t.plate(cx - 0.2, cy - 0.2, cx + 0.2, cy + 0.2, 0.008, (0.24, 0.25, 0.27), 0.06, rough=0.45, metal=0.6)
        d = t.disc(cx, cy, 0.13)
        t.raise_(d, -0.04, 0.03)
        t.paint(t.aa(d), (0.09, 0.09, 0.1), 0.5, 0.8)
        bar = t.sd(cx - 0.13, cy - 0.018, cx + 0.13, cy + 0.018, 0.01)
        t.raise_(bar, 0.035, 0.018)
        t.paint(t.aa(bar), STEEL, 0.35, 1.0)
    t.finish(wear=0.7, dirt=0.9, scratches=0.8)


def hull():
    """Борт 8 на 14 м: шпангоут, отбойник, панели, световая линия, трубы, верхние фермы."""
    t = Tex("hull", 8, 14, 2048, 3584)
    low, mid, light, dark = (0.20, 0.225, 0.245), (0.40, 0.43, 0.44), (0.52, 0.53, 0.51), (0.13, 0.14, 0.155)
    t.C[:] = dark
    # Низ: толстые листы отбойника.
    for x in (0.4, 2.8, 5.2):
        t.plate(x + 0.02, 0.05, x + 2.38, 1.15, 0.05, low, 0.05, 0.03, 0.5, 0.2)
        t.bolts(corners(x, 0.05, x + 2.4, 1.15, 0.12, 4, 2), 0.028)
    t.plate(0.4, 1.2, 7.6, 1.42, 0.07, None, 0.02)
    t.stripes(0.4, 1.2, 7.6, 1.42, 0.2)
    # Жилой пояс: светлые панели.
    for x, w in ((0.4, 3.0), (3.42, 1.16), (4.6, 3.0)):
        t.plate(x + 0.02, 1.5, x + w - 0.02, 3.5, 0.035, mid, 0.06, 0.02, 0.52)
        t.bolts(corners(x, 1.5, x + w, 3.5, 0.12, 2, 2), 0.018)
        if w > 2:
            t.plate(x + 0.3, 1.8, x + w - 0.3, 3.2, 0.015, light, 0.08, 0.015, 0.55)
            t.groove(x + 0.3, 2.49, x + w - 0.3, 2.51, 0.01)
        else:  # щиток с вентиляцией
            for i in range(9):
                t.groove(x + 0.2, 1.8 + i * 0.09, x + w - 0.2, 1.845 + i * 0.09, 0.03, 0.2)
            t.plate(x + 0.2, 2.75, x + w - 0.2, 3.25, 0.03, (0.62, 0.30, 0.08), 0.03, rough=0.45)
            for i, c in enumerate(((0.9, 0.25, 0.1), (0.95, 0.7, 0.2), (0.2, 0.9, 0.5))):
                d = t.disc(x + 0.38 + i * 0.2, 3.0, 0.03)
                t.paint(t.aa(d), c, 0.3, 0.0)
                t.E = np.maximum(t.E, 0.6 * t.aa(d))
    t.text("ГРУЗОВОЙ ОТСЕК", 1.9, 2.86, 0.25, (0.16, 0.18, 0.2), 0.85)
    t.text("НЕ ЗАГРОМОЖДАТЬ ПРОХОД", 1.9, 2.62, 0.105, (0.62, 0.24, 0.06), 0.9)
    t.text("С-07", 6.1, 2.16, 0.46, (0.16, 0.18, 0.2), 0.8)
    t.text("BADTRIP LINES", 6.1, 2.86, 0.2, (0.62, 0.24, 0.06), 0.9)
    # Световая линия по всему борту.
    t.lamp(0.55, 3.72, 7.45, 3.84, (0.8, 0.93, 1.0))
    # Трубы и кабели.
    t.pipe("x", 4.30, 0.11, (0.55, 0.27, 0.09), 0.35, 7.65)
    t.pipe("x", 4.62, 0.07, (0.42, 0.44, 0.45), 0.35, 7.65, 0.35, 1.0)
    t.pipe("x", 4.84, 0.05, (0.10, 0.10, 0.11), 0.35, 7.65)
    for x in (1.6, 4.0, 6.4):
        t.plate(x - 0.06, 4.12, x + 0.06, 4.95, 0.09, low, 0.02, rough=0.4, metal=0.4)
        t.bolts([(x, 4.17), (x, 4.9)], 0.02)
    # Средний ярус: гофрированные щиты в рамах.
    for x in (0.4, 4.02):
        t.plate(x + 0.02, 5.1, x + 3.56, 8.3, 0.04, low, 0.05, 0.03, 0.5, 0.2)
        d = t.sd(x + 0.25, 5.33, x + 3.33, 8.07, 0.05)
        t.raise_(d, -0.03, 0.02)
        m = t.aa(d)
        t.paint(m, mid, 0.55, 0.0)
        t.H += 0.022 * m * step(-0.5, 0.5, np.sin((t.y - 5.33) * 2 * np.pi / 0.274))
        t.bolts(corners(x, 5.1, x + 3.58, 8.3, 0.13, 5, 4), 0.022)
    # Пояс жёсткости.
    t.plate(0, 8.45, 8, 9.05, 0.10, low, 0.0, 0.03, 0.45, 0.3)
    t.stripes(0.6, 8.62, 2.2, 8.88, 0.22)
    t.stripes(5.8, 8.62, 7.4, 8.88, 0.22)
    t.text("ГРУЗ НЕ ВЫШЕ 9 М", 4.0, 8.75, 0.26, (0.75, 0.75, 0.7), 0.9)
    # Верх: тёмная ниша с раскосами и воздуховодом.
    for x in (0.4, 2.2, 4.0, 5.8):
        t.plate(x + 0.03, 9.2, x + 1.77, 13.6, 0.02, dark, 0.03, rough=0.6)
        t.groove(x + 0.2, 11.3, x + 1.6, 11.33)
    for sgn in (1, -1):
        d = np.abs((t.x - 4) * 0.5215 * sgn + (t.y - 11.35) * 0.8533 - 0.0) - 0.15
        d = np.maximum(d, np.abs(t.y - 11.35) - 2.2)
        d = np.maximum(d, np.abs(t.x - 4) - 3.6)
        t.raise_(d, 0.07, 0.025)
        t.paint(t.aa(d), low, 0.45, 0.3)
    t.plate(3.4, 10.75, 4.6, 11.95, 0.11, low, 0.1, 0.03, 0.45, 0.3)
    t.bolts(corners(3.4, 10.75, 4.6, 11.95, 0.18, 3, 3), 0.035)
    t.plate(0, 13.45, 8, 14, 0.10, low, 0.0, 0.03, 0.45, 0.3)
    # Шпангоут на стыке пролётов.
    t.plate(-0.36, 0, 0.36, 14, 0.14, low, 0.0, 0.05, 0.45, 0.3)
    t.plate(-0.18, 0.4, 0.18, 13.6, -0.06, dark, 0.06, 0.03)
    for y in np.arange(0.9, 13.6, 1.4):
        t.bolts([(-0.27, y), (0.27, y)], 0.026)
    for y in np.arange(1.6, 13, 2.8):
        d = t.disc(0, y, 0.12)
        t.raise_(d, -0.05, 0.03)
        t.paint(t.aa(d), BLACK, 0.7, 0.0)
    t.finish(wear=0.8, dirt=0.9, drips=1.0, rust=0.25)


def ceiling():
    """Потолок 8 на 8 м: балки, короба, кабели и большой светильник посередине."""
    t = Tex("ceiling", 8, 8, 2048, 2048)
    base, beam = (0.15, 0.165, 0.18), (0.25, 0.27, 0.29)
    t.C[:] = (0.08, 0.085, 0.095)
    for i in range(4):
        for j in range(4):
            t.plate(i * 2 + 0.05, j * 2 + 0.05, i * 2 + 1.95, j * 2 + 1.95, 0.02, base, 0.04, rough=0.6)
    for p, r, c, m in ((1.35, 0.17, (0.36, 0.38, 0.39), 0.9), (1.75, 0.07, (0.50, 0.25, 0.08), 0.0), (1.95, 0.05, BLACK, 0.0), (6.7, 0.24, (0.36, 0.38, 0.39), 0.9)):
        t.pipe("y", p, r, c, rough=0.4, metal=m)
    for y in (1.3, 2.7, 5.3, 6.7):
        for x0, x1 in ((1.1, 2.1), (6.4, 7.0)):
            t.plate(x0, y - 0.05, x1, y + 0.05, 0.12, beam, 0.02, rough=0.45, metal=0.4)
    for a, b in ((-0.3, 0.3), (3.8, 4.2)):
        t.plate(0, a, 8, b, 0.16, beam, 0.0, 0.05, 0.45, 0.3)
    t.plate(-0.3, 0, 0.3, 8, 0.2, beam, 0.0, 0.05, 0.45, 0.3)
    for k in np.arange(0.5, 8, 0.5):
        t.bolts([(k, -0.2), (k, 0.2), (-0.2, k), (0.2, k)], 0.03)
    t.plate(2.5, 2.5, 5.5, 5.5, 0.2, beam, 0.15, 0.05, 0.4, 0.3)
    t.bolts(corners(2.5, 2.5, 5.5, 5.5, 0.17, 5, 5)[:5] + corners(2.5, 2.5, 5.5, 5.5, 0.17, 5, 5)[-5:], 0.035)
    for k in range(3):
        t.lamp(2.95 + k * 0.75, 2.95, 3.55 + k * 0.75, 5.05, (0.85, 0.94, 1.0), 0.05)
    t.finish(wear=0.4, dirt=1.0, rust=0.2)


def container_frame(t, w, h):
    rail = (0.46, 0.46, 0.46)
    t.C[:] = rail
    t.H[:] = 0.05
    for x in (0, w):
        t.plate(x - 0.11, 0, x + 0.11, h, 0.03, rail, 0.0, 0.02, 0.5)
    t.plate(0, 0, w, 0.18, 0.03, rail, 0.0, 0.02, 0.5)
    t.plate(0, h - 0.13, w, h, 0.03, rail, 0.0, 0.02, 0.5)
    for x in (0, w):
        for y in (0.09, h - 0.09):  # угловые фитинги
            t.plate(x - 0.17, y - 0.12, x + 0.17, y + 0.12, 0.03, (0.36, 0.37, 0.38), 0.02, rough=0.45, metal=0.7)
            for s in (-0.09, 0.09):
                d = t.sd(x + s - 0.035, y - 0.045, x + s + 0.035, y + 0.045, 0.03)
                t.raise_(d, -0.05, 0.02)
                t.paint(t.aa(d), BLACK, 0.8, 0.0)


def container():
    """Борт контейнера 5 на 3,5 м. Краска серая, цвет задаёт игра."""
    t = Tex("container", 5, 3.5, 2048, 1432)
    container_frame(t, 5, 3.5)
    d = t.sd(0.11, 0.18, 4.89, 3.37)
    m = t.aa(d)
    period = 4.78 / 17
    wave = np.abs(((t.x - 0.11) / period) % 1 - 0.5) * 2
    t.H += m * (-0.045 + 0.045 * step(0.30, 0.62, wave))
    t.paint(m, (0.50, 0.50, 0.50), 0.5)
    t.text("BADTRIP", 1.55, 2.55, 0.66, (0.97, 0.97, 0.95), 0.92)
    t.text("CARGO LINES", 1.55, 2.12, 0.24, (0.97, 0.97, 0.95), 0.92)
    t.text("BTCU 407 218 5", 3.95, 2.95, 0.19, (0.97, 0.97, 0.95), 0.9)
    t.text("45G1", 4.25, 2.70, 0.19, (0.97, 0.97, 0.95), 0.9)
    for i, s in enumerate(("МАКС 30480 КГ", "ТАРА 3870 КГ", "НЕТТО 26610 КГ")):
        t.text(s, 4.1, 1.0 - i * 0.14, 0.10, (0.97, 0.97, 0.95), 0.85)
    t.finish(wear=1.0, dirt=0.7, drips=1.0, rust=0.8)


def door():
    """Торец контейнера 4 на 3,5 м: две створки, запорные штанги."""
    t = Tex("door", 4, 3.5, 1536, 1344)
    container_frame(t, 4, 3.5)
    for x in (0.14, 2.01):
        t.plate(x, 0.2, x + 1.85, 3.35, 0.02, (0.50, 0.50, 0.50), 0.03, rough=0.5)
        for i in range(4):
            d = t.sd(x + 0.12, 0.34 + i * 0.75, x + 1.73, 0.92 + i * 0.75, 0.04)
            t.raise_(d, -0.03, 0.04)
    t.groove(1.985, 0.2, 2.015, 3.35, 0.05, 0.15)
    for x in (0.55, 1.6, 2.4, 3.45):
        t.pipe("y", x, 0.032, (0.52, 0.53, 0.54), 0.2, 3.36, 0.38, 1.0)
        for y in (0.32, 1.2, 2.2, 3.2):
            t.plate(x - 0.085, y - 0.05, x + 0.085, y + 0.05, 0.05, (0.45, 0.46, 0.47), 0.01, rough=0.4, metal=0.9)
        s = 1 if x in (0.55, 2.4) else -1
        t.plate(min(x, x + s * 0.55), 1.42, max(x, x + s * 0.55), 1.48, 0.06, (0.52, 0.53, 0.54), 0.02, rough=0.35, metal=1.0)
    t.text("BTCU 407 218 5", 2.92, 2.85, 0.13, (0.97, 0.97, 0.95), 0.9)
    t.text("BADTRIP", 1.07, 2.72, 0.25, (0.97, 0.97, 0.95), 0.9)
    t.plate(2.62, 1.75, 3.22, 2.05, 0.004, YELLOW, 0.02, rough=0.45)
    t.text("НЕ ВСКРЫВАТЬ", 2.92, 1.95, 0.07, BLACK)
    t.text("В ВАКУУМЕ", 2.92, 1.85, 0.07, BLACK)
    t.finish(wear=1.0, dirt=0.8, drips=1.0, rust=0.7)


def crate():
    """Армейский ящик 2 на 1,2 м: ставятся друг на друга."""
    t = Tex("crate", 2, 1.2, 1280, 768)
    t.C[:] = (0.07, 0.07, 0.075)
    grey = (0.50, 0.50, 0.50)
    t.plate(0.01, 0.01, 1.99, 1.19, 0.05, grey, 0.05, 0.03, 0.55)
    d = t.sd(0.16, 0.14, 1.84, 1.06, 0.05)
    t.raise_(d, -0.03, 0.025)
    for x in (0.28, 1.36):
        t.plate(x, 0.22, x + 0.36, 0.98, 0.025, (0.44, 0.44, 0.44), 0.03, 0.02, 0.55)
        for i in range(5):
            t.groove(x + 0.05, 0.32 + i * 0.12, x + 0.31, 0.36 + i * 0.12, 0.012, 0.5)
    for x in (0.0, 1.88):  # резиновые углы
        for y in (0.0, 1.08):
            t.plate(x + 0.01, y + 0.01, x + 0.11, y + 0.11, 0.015, (0.09, 0.09, 0.095), 0.03, rough=0.8)
    for x in (0.5, 1.5):  # защёлки
        t.plate(x - 0.07, 1.0, x + 0.07, 1.17, 0.03, STEEL, 0.015, rough=0.35, metal=1.0)
        t.groove(x - 0.045, 1.07, x + 0.045, 1.085, 0.012)
    t.plate(0.78, 0.28, 1.22, 0.40, 0.03, (0.1, 0.1, 0.11), 0.05, rough=0.6)
    t.text("07-BT", 1.0, 0.78, 0.17, (0.92, 0.92, 0.88), 0.9)
    t.text("ХРУПКОЕ", 1.0, 0.60, 0.09, (0.92, 0.92, 0.88), 0.9)
    t.bolts(corners(0, 0, 2, 1.2, 0.15, 2, 2) + [(1, 0.08), (1, 1.12)], 0.014)
    t.finish(wear=0.9, dirt=0.8, drips=0.5, rust=0.3)


def pillar():
    """Опора 1,5 на 7 м: сварная балка, жёлтый отбойник, вертикальная подсветка."""
    t = Tex("pillar", 1.5, 7, 768, 3584)
    body, dark = (0.33, 0.355, 0.37), (0.12, 0.13, 0.14)
    t.C[:] = body
    t.R[:] = 0.5
    t.plate(0, 0, 0.3, 7, 0.06, body, 0.0, 0.03, 0.48, 0.2)
    t.plate(1.2, 0, 1.5, 7, 0.06, body, 0.0, 0.03, 0.48, 0.2)
    for y in np.arange(0.25, 7, 0.5):
        t.bolts([(0.15, y), (1.35, y)], 0.024)
    d = t.sd(0.42, 2.2, 1.08, 6.6, 0.08)
    t.raise_(d, -0.06, 0.03)
    t.paint(t.aa(d), dark, 0.6, 0.0)
    for x, r, c in ((0.55, 0.05, (0.50, 0.25, 0.08)), (0.95, 0.045, BLACK)):
        t.pipe("y", x, r, c, 2.3, 6.5)
    t.lamp(0.72, 2.6, 0.78, 6.2, (1.0, 0.72, 0.38), 0.02)
    for y in (3.5, 5.0):
        t.plate(0.36, y, 1.14, y + 0.14, 0.10, body, 0.02, 0.02, 0.4, 0.5)
        t.bolts([(0.41, y + 0.07), (1.09, y + 0.07)], 0.02)
    t.plate(0, 0, 1.5, 0.35, 0.08, dark, 0.0, 0.03, 0.5, 0.4)
    t.plate(0, 0.4, 1.5, 1.45, 0.05, None, 0.0, 0.03)
    t.stripes(0, 0.4, 1.5, 1.45, 0.375 / 1.0)
    t.text("07", 0.75, 1.82, 0.42, (0.85, 0.85, 0.8), 0.9)
    t.plate(0, 6.75, 1.5, 7, 0.08, dark, 0.0, 0.03, 0.5, 0.4)
    t.finish(wear=1.0, dirt=0.9, drips=0.9, rust=0.3)


def trench():
    """Стенка технической траншеи 3 на 3 м: трубы и красный аварийный свет."""
    t = Tex("trench", 3, 3, 1024, 1024)
    low = (0.20, 0.21, 0.225)
    t.C[:] = (0.10, 0.105, 0.11)
    for x in (0, 1.5):
        t.plate(x + 0.03, 0.1, x + 1.47, 1.1, 0.03, low, 0.04, rough=0.55, metal=0.2)
        t.bolts(corners(x, 0.1, x + 1.5, 1.1, 0.12, 3, 2), 0.022)
    t.pipe("x", 1.38, 0.15, (0.36, 0.17, 0.07))
    t.pipe("x", 1.72, 0.09, (0.40, 0.42, 0.43), rough=0.35, metal=1.0)
    t.pipe("x", 1.95, 0.06, BLACK)
    for x in (0.4, 1.9):
        t.plate(x, 1.18, x + 0.1, 2.08, 0.16, low, 0.02, rough=0.45, metal=0.4)
    t.lamp(0.25, 2.27, 2.75, 2.34, (1.0, 0.25, 0.10), 0.02)
    t.plate(0, 2.52, 3, 3, 0.10, low, 0.0, 0.03, 0.5, 0.3)
    t.stripes(0, 2.62, 3, 2.9, 0.25)
    t.finish(wear=0.9, dirt=1.0, drips=1.0, rust=0.7)


def grate():
    """Решётка на дне траншеи 2 на 2 м, под ней тлеет красный свет."""
    t = Tex("grate", 2, 2, 1024, 1024)
    t.C[:] = (0.035, 0.03, 0.03)
    t.E[:] = 0.10 * (0.5 + 0.5 * t.noise(0.9))
    bars = np.minimum(np.abs((t.x + 0.05) % 0.1 - 0.05) - 0.016, np.abs((t.y + 0.125) % 0.25 - 0.125) - 0.014)
    for x in (0, 2):
        bars = np.minimum(bars, t.sd(x - 0.06, 0, x + 0.06, 2))
        bars = np.minimum(bars, t.sd(0, x - 0.06, 2, x + 0.06))
    m = t.aa(bars)
    t.raise_(bars, 0.04, 0.010)
    t.E *= 1 - m
    t.paint(m, (0.30, 0.31, 0.32), 0.45, 0.8)
    t.bolts([(0, 0), (1, 0), (0, 1)], 0.03)
    t.finish(wear=0.6, dirt=0.6, rust=0.6)


def detail():
    """Общая мелочь: зерно, крупные пятна, царапины. Прибавляется ко всем поверхностям."""
    t = Tex("detail", 1, 1, 512, 512)
    s = np.maximum(step(0.75, 0.95, t.noise(0.2, 0.06, 7, 0.8)), step(0.78, 0.95, t.noise(0.2, 7, 0.06, 0.8)))
    save("detail", np.dstack([t.noise(0.01, rough=0.8), t.noise(0.35), s]))


def decals():
    """Надписи на палубе и стенах. Краска местами стёрта."""
    t = Tex("wear", 4, 4, 1024, 1024)
    worn = np.clip(1 - step(0.60, 0.72, t.noise(0.12, rough=1.1) * 0.6 + t.noise(0.8) * 0.4 + 0.02), 0, 1)

    def out(name, draw, w, h, color):
        im = Image.new("L", (w * 2, h * 2))
        draw(ImageDraw.Draw(im), im)
        m = np.asarray(im.resize((w, h), Image.LANCZOS), F) / 255 * worn[:h, :w] * 0.9
        save("decal_" + name, np.dstack([np.broadcast_to(np.asarray(color, F), m.shape + (3,)), m]))

    def paste(im, s, cx, cy, px):
        m = Image.fromarray((text_mask(s, px) * 255).astype(np.uint8))
        im.paste(255, (int(cx - m.width / 2), int(cy - m.height / 2)), m)

    def bay(d, im):
        d.rectangle((30, 30, 2018, 994), outline=255, width=36)
        paste(im, "ОТСЕК 07", 1024, 420, 520)
        paste(im, "ЗОНА ПОГРУЗКИ", 1024, 810, 190)

    def arrow(d, im):
        for y in (60, 380, 700):
            d.polygon([(512, y), (964, y + 230), (964, y + 400), (512, y + 170), (60, y + 400), (60, y + 230)], fill=255)

    def ring(d, im):
        d.ellipse((40, 40, 2008, 2008), outline=255, width=60)
        for a in range(0, 360, 30):
            d.arc((160, 160, 1888, 1888), a, a + 14, 255, 90)
        paste(im, "H2", 1024, 1024, 900)

    def stain(d, im):
        im.paste(255, (0, 0) + im.size)

    out("bay", bay, 1024, 512, (0.80, 0.80, 0.76))
    out("arrow", arrow, 512, 600, YELLOW)
    out("ring", ring, 1024, 1024, YELLOW)
    # Масляное пятно.
    r = np.hypot(t.x - 2, t.y - 2) / 2
    a = step(0.45, 0.62, t.noise(0.9) * 0.55 + (1 - r) * 0.42) * step(1.0, 0.75, r) * 0.75
    save("decal_oil", np.dstack([np.full(a.shape + (3,), 0.02, F), a])[::2, ::2])


ALL = [hull, ceiling, deck, pillar, container, door, trench, grate, crate, decals, detail]


def run(i):
    ALL[i]()
    return ALL[i].__name__


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with Pool(min(5, os.cpu_count() or 1)) as p:
        for n in p.imap_unordered(run, [i for i, f in enumerate(ALL) if not sys.argv[2:] or f.__name__ in sys.argv[2:]]):
            print(n, flush=True)
