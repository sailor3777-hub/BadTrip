"""План грузового отсека сверху для обсуждения правок. Нужны Python и Pillow.

python art_source/map_plan/draw_plan.py   ->   docs/map_plan.png и docs/map_plan_lower.png

Размеры переписаны из game/world/test_room.gd, точки появления из director.gd и deathmatch.gd:
после правок карты менять и здесь.
"""
import os, re
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
S = 36                       # пикселей в метре
LEFT, TOP, SIDE, BOTTOM = 110, 190 + 12 * S, 760, 110 # сверху место под коридор
W, H = LEFT + 48 * S + SIDE, TOP + 64 * S + BOTTOM
INK, SOFT = (28, 32, 38), (110, 118, 128)
FLOOR, WALL, PIT = (240, 242, 244), (60, 66, 74), (226, 120, 104)
STEEL, SAND, OLIVE = (196, 202, 208), (240, 214, 160), (178, 196, 146)

img = Image.new("RGB", (W, H), "white")
d = ImageDraw.Draw(img)


def font(size, bold=False):
    return ImageFont.truetype("segoeuib.ttf" if bold else "segoeui.ttf", size)


def P(x, z):
    return LEFT + (x + 24) * S, TOP + (z + 32) * S


def box(x0, z0, x1, z1, fill, line=INK, width=4):
    d.rectangle([P(x0, z0), P(x1, z1)], fill=fill, outline=line, width=width)


def text(x, z, s, size=30, bold=True, fill=INK):
    d.multiline_text(P(x, z), s, font=font(size, bold), fill=fill, anchor="mm", align="center", spacing=2)


def arrow(x0, z0, x1, z1):
    """Стрелка показывает, куда подъём."""
    a, b = P(x0, z0), P(x1, z1)
    d.line([a, b], fill=INK, width=6)
    n = max(abs(b[0] - a[0]), abs(b[1] - a[1]))
    ux, uy = (b[0] - a[0]) / n, (b[1] - a[1]) / n
    d.polygon([(b[0] + ux * 16, b[1] + uy * 16), (b[0] - ux * 12 - uy * 16, b[1] - uy * 12 + ux * 16),
               (b[0] - ux * 12 + uy * 16, b[1] - uy * 12 - ux * 16)], fill=INK)


def medkit(cx, cy):
    d.rectangle([cx - 19, cy - 19, cx + 19, cy + 19], fill="white", outline=(20, 140, 70), width=4)
    d.rectangle([cx - 4, cy - 12, cx + 4, cy + 12], fill=(20, 140, 70))
    d.rectangle([cx - 12, cy - 4, cx + 12, cy + 4], fill=(20, 140, 70))


def spawn(cx, cy):
    d.ellipse([cx - 15, cy - 15, cx + 15, cy + 15], fill=(40, 96, 210), outline="white", width=3)


# Стены и пол
d.rectangle([P(-25, -33), P(25, 33)], fill=WALL)
d.rectangle([P(-24, -32), P(24, 32)], fill=FLOOR)
# Коридор второго этажа за северной стеной: окна, ворота, мостики
d.rectangle([P(-25, -43), P(25, -33)], fill=WALL)
d.rectangle([P(-24, -42), P(24, -33)], fill=(214, 206, 236))
for x in (-11.5, 4.5):
    d.rectangle([P(x, -33), P(x + 7, -32)], fill=(120, 214, 240), outline=INK, width=3)
for x in (-20.5, 17.5):
    d.rectangle([P(x, -33), P(x + 3, -32)], fill=(250, 200, 40), outline=INK, width=3)
    box(x, -32, x + 3, -30, STEEL)
box(17, -36, 21, -33, STEEL)
box(13, -36, 17, -33, STEEL)
arrow(13.8, -34.5, 15.8, -34.5)
# Яма и выезд
box(-6, -13, 12, -4, PIT)
arrow(-4, -6, 9.5, -6)
# Платформы
box(-24, -30, -14, -16, (246, 176, 120))
for i in range(9):
    box(-22, -16, -16, -11.5 - 0.5 * i, STEEL, width=2)
box(-22, -16, -16, -11.5, None)
box(14, -30, 24, -18, (134, 204, 208))
box(16, -18, 22, -7, STEEL)
arrow(19, -8.2, 19, -11)
for x, c in ((-8, (240, 214, 110)), (0, (226, 140, 128)), (8, (150, 184, 228))):
    box(x - 2, -26, x + 2, -22, c)
# Блоки, крутая рампа, колонны
for i in range(4):
    z = 20 - 5 * i
    box(-22, z - 3, -18, z, OLIVE)
box(17, 10, 22, 14.3, STEEL)
arrow(19.5, 14, 19.5, 12.9)
box(17, 5, 22, 10, (206, 208, 210))
for z in (4, 12):
    for x in (-7, 7):
        box(x - .75, z - .75, x + .75, z + .75, WALL)
# Лаз, ящик, стенки
box(9.5, 17, 13.5, 21, SAND)
box(-16, 14, -11, 21, SAND)
for x in (-15, -12):
    for k in range(14):
        d.line([P(x, 14 + k * .5), P(x, 14.25 + k * .5)], fill=INK, width=4)
box(-2.5, 7, -1, 7.6, SAND)
box(10, 0, 13, .6, SAND)

# Сетка 8 на 8 метров
grid = Image.new("RGBA", img.size, (0, 0, 0, 0))
g = ImageDraw.Draw(grid)
for i in range(1, 6):
    g.line([P(-24 + 8 * i, -32), P(-24 + 8 * i, 32)], fill=(20, 60, 140, 90), width=3)
for i in range(1, 8):
    g.line([P(-24, -32 + 8 * i), P(24, -32 + 8 * i)], fill=(20, 60, 140, 90), width=3)
img.paste(grid, (0, 0), grid)
for i in range(6):
    for z in (-44, 34):
        text(-20 + 8 * i, z, "ABCDEF"[i], 46, fill=(40, 80, 160))
for i in range(8):
    text(-26.1, -28 + 8 * i, str(i + 1), 46, fill=(40, 80, 160))

# Подписи
text(-2, -38, "КОРИДОР, ВТОРОЙ ЭТАЖ  +3 м", 36)
text(19, -34.5, "+4 м", 26)
text(-19, -34.2, "ВОРОТА", 24)
text(19, -36.8, "ВОРОТА", 24)
text(-8, -34.2, "ОКНО", 24)
text(8, -34.2, "ОКНО", 24)
text(-19, -31, "МОСТИК", 22)
text(19, -31, "МОСТИК", 22)
text(-19, -20.5, "ОРАНЖЕВЫЙ\n+3 м", 34)
box(-21.7, -14.4, -16.3, -13.1, STEEL, None, 0)
text(-19, -13.8, "ЛЕСТНИЦА", 28)
text(19, -22.6, "БИРЮЗОВЫЙ\n+4 м", 34)
text(19, -13.6, "ДЛИННАЯ\nРАМПА", 30)
text(-8, -24, "ЖЁЛТЫЙ\n+3,5", 27)
text(0, -24, "КРАСНЫЙ\n+3,5", 27)
text(8, -24, "СИНИЙ\n+3,5", 27)
text(3, -9.6, "РАМПА ВНИЗ\nв нижний ангар, −14 м", 38)
for i, h in enumerate(("+1,2", "+2,4", "+3,6", "+4,8")):
    text(-20, 18.5 - 5 * i, "БЛОК %d\n%s" % (i + 1, h), 28)
text(19.5, 7.5, "СЕРЫЙ\n+3 м", 32)
text(19.5, 11.5, "КРУТАЯ РАМПА", 21)
text(11.5, 19, "ЯЩИК\n+1,8", 30)
text(-13.5, 17.5, "ЛАЗ\n1,3 м", 28)
text(-1.75, 8.5, "СТЕНКА 1", 24)
text(11.5, 1.5, "СТЕНКА 2", 24)
text(0, 27.4, "СТАРТ", 34, fill=SOFT)
text(0, 12, "КОЛОННЫ", 24, fill=SOFT)

# Точки читаются из кода игры
src = open(os.path.join(ROOT, "game/enemies/director.gd"), encoding="utf8").read().split("const SPAWNS", 1)[1].split("\n]", 1)[0]
src += open(os.path.join(ROOT, "game/core/deathmatch.gd"), encoding="utf8").read().split("const MORE_SPAWNS", 1)[1].split("\n", 1)[0]
points = [tuple(map(float, m)) for m in re.findall(r"Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)", src)]
for x, _, z in points:
    spawn(*P(x, z))
for x, z in ((-13.5, 12), (17, 1), (-9, -30), (21, -28)):
    medkit(*P(x, z))
assert len(points) == 11

# Шапка и легенда
d.text((LEFT, 22), "BadTrip: грузовой отсек (нулевой и второй этаж), вид сверху", font=font(58, True), fill=INK)
X, y = LEFT + 48 * S + 90, TOP - 11 * S


def line(s, size=30, bold=False, gap=14, dx=0):
    global y
    d.multiline_text((X + dx, y), s, font=font(size, bold), fill=INK, spacing=6)
    y += (s.count("\n") + 1) * int(size * 1.4) + gap


line("Обозначения", 40, True)
spawn(X + 22, y + 22); line("здесь появляются бойцы", dx=64)
medkit(X + 22, y + 22); line("аптечка", dx=64)
d.rectangle([X + 6, y + 6, X + 38, y + 38], fill=WALL); line("стена или колонна до потолка", dx=64)
d.rectangle([X + 6, y + 6, X + 38, y + 38], fill=PIT, outline=INK, width=3); line("ниже пола", dx=64)
d.line([X + 4, y + 22, X + 30, y + 22], fill=INK, width=6)
d.polygon([(X + 44, y + 22), (X + 26, y + 9), (X + 26, y + 35)], fill=INK); line("подъём, вверх по стрелке", dx=64)
d.rectangle([X + 6, y + 6, X + 38, y + 38], fill=(120, 214, 240), outline=INK, width=3); line("бронестекло", dx=64)
d.rectangle([X + 6, y + 6, X + 38, y + 38], fill=(250, 200, 40), outline=INK, width=3); line("герметичные ворота", dx=64, gap=36)
line("Размеры", 40, True)
line("Клетка сетки: 8 × 8 м\nВесь отсек: 48 × 64 м\nКоридор: 48 × 9 м\nПотолок: 14 м\n+3 м: высота верха над полом", gap=36)
line("Для ориентира", 40, True)
line("Прыжок с места: 1,4 м\nПрыжок с приседом: до 2 м\nРост бойца: около 1,8 м\nПроём 9 м: нужен разгон", gap=36)
line("Твои заметки", 40, True)
d.rectangle([X, y, W - 50, TOP + 64 * S], outline=SOFT, width=3)

img.save(os.path.join(ROOT, "docs", "map_plan.png"), optimize=True)
print(img.size)

# --- Нижний ангар: тот же масштаб и та же сетка ---
TOP = 190
H = TOP + 64 * S + BOTTOM
img = Image.new("RGB", (W, H), "white")
d = ImageDraw.Draw(img)
d.rectangle([P(-25, -33), P(25, 33)], fill=WALL)
d.rectangle([P(-24, -32), P(24, 32)], fill=FLOOR)
box(-18, -13, 12, -4, STEEL)
arrow(-16, -6, 9.5, -6)
for a in range(-6, 12): # проём над рампой
    for z in (-13, -4):
        d.line([P(a + .1, z), P(a + .6, z)], fill=(210, 60, 40), width=9)
for k in range(-13, -4):
    d.line([P(-6, k + .1), P(-6, k + .6)], fill=(210, 60, 40), width=9)
for i in range(4):
    z = -24.5 + 16 * i
    d.rectangle([P(-25, z - 5), P(-24, z + 5)], fill=(250, 200, 40), outline=INK, width=3)
    text(-20.6, z, "ПРИЧАЛ %d" % (i + 1), 32)
grid = Image.new("RGBA", img.size, (0, 0, 0, 0))
g = ImageDraw.Draw(grid)
for i in range(1, 6):
    g.line([P(-24 + 8 * i, -32), P(-24 + 8 * i, 32)], fill=(20, 60, 140, 90), width=3)
for i in range(1, 8):
    g.line([P(-24, -32 + 8 * i), P(24, -32 + 8 * i)], fill=(20, 60, 140, 90), width=3)
img.paste(grid, (0, 0), grid)
for i in range(6):
    for z in (-34, 34):
        text(-20 + 8 * i, z, "ABCDEF"[i], 46, fill=(40, 80, 160))
for i in range(8):
    text(-26.1, -28 + 8 * i, str(i + 1), 46, fill=(40, 80, 160))
text(-3, -9.6, "РАМПА НАВЕРХ", 40)
text(4, 14, "ПУСТО", 60, fill=SOFT)
d.text((LEFT, 22), "BadTrip: нижний ангар, пол на −14 м", font=font(58, True), fill=INK)
y = TOP
line("Обозначения", 40, True)
d.rectangle([X + 6, y + 6, X + 38, y + 38], fill=(250, 200, 40), outline=INK, width=3); line("грузовые ворота для кораблей", dx=64)
d.line([X + 4, y + 22, X + 40, y + 22], fill=(210, 60, 40), width=9); line("проём в потолке над рампой", dx=64)
d.line([X + 4, y + 22, X + 30, y + 22], fill=INK, width=6)
d.polygon([(X + 44, y + 22), (X + 26, y + 9), (X + 26, y + 35)], fill=INK); line("подъём, вверх по стрелке", dx=64, gap=36)
line("Размеры", 40, True)
line("Клетка сетки: 8 × 8 м\nАнгар: 48 × 64 м\nПотолок: 11 м от пола\nВорота: 10 × 7 м\nРампа: 9 м в ширину", gap=36)
line("Твои заметки", 40, True)
d.rectangle([X, y, W - 50, TOP + 64 * S], outline=SOFT, width=3)
img.save(os.path.join(ROOT, "docs", "map_plan_lower.png"), optimize=True)
