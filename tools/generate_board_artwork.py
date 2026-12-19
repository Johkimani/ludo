from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "boards"
SIZE = 900
CELL = SIZE // 15

PALETTES = {
    "dragon_flame": {
        "yards": [(28, 102, 39), (225, 118, 20), (173, 35, 18), (18, 99, 174)],
        "accent": [(159, 245, 82), (255, 202, 44), (255, 92, 26), (69, 190, 255)],
        "motifs": ["leaf", "fire", "fire", "ice"],
        "stone": (225, 213, 184),
    },
    "flame": {
        "yards": [(47, 105, 50), (198, 139, 43), (126, 54, 35), (32, 132, 155)],
        "accent": [(125, 194, 81), (255, 206, 84), (206, 87, 48), (71, 201, 218)],
        "motifs": ["paw", "paw", "paw", "paw"],
        "stone": (227, 220, 193),
    },
    "weather": {
        "yards": [(94, 171, 75), (240, 193, 81), (164, 71, 42), (44, 142, 184)],
        "accent": [(176, 225, 93), (255, 223, 91), (244, 132, 48), (106, 211, 231)],
        "motifs": ["leaf", "sun", "leaf", "water"],
        "stone": (239, 228, 201),
    },
    "space": {
        "yards": [(24, 66, 116), (190, 105, 28), (116, 49, 39), (22, 72, 131)],
        "accent": [(68, 208, 221), (255, 205, 72), (238, 98, 56), (92, 161, 255)],
        "motifs": ["planet", "sun", "planet", "planet"],
        "stone": (30, 39, 78),
    },
}

TEAM = {
    "red": (229, 57, 53),
    "green": (67, 160, 71),
    "yellow": (253, 216, 53),
    "blue": (30, 136, 229),
}

TRACK = [
    (6, 1), (6, 2), (6, 3), (6, 4), (6, 5), (5, 6), (4, 6), (3, 6),
    (2, 6), (1, 6), (0, 6), (0, 7), (0, 8), (1, 8), (2, 8), (3, 8),
    (4, 8), (5, 8), (6, 9), (6, 10), (6, 11), (6, 12), (6, 13),
    (6, 14), (7, 14), (8, 14), (8, 13), (8, 12), (8, 11), (8, 10),
    (8, 9), (9, 8), (10, 8), (11, 8), (12, 8), (13, 8), (14, 8),
    (14, 7), (14, 6), (13, 6), (12, 6), (11, 6), (10, 6), (9, 6),
    (8, 5), (8, 4), (8, 3), (8, 2), (8, 1), (8, 0), (7, 0), (6, 0),
]
SAFE = {(2, 6), (6, 12), (12, 8), (8, 2)}
START = {(6, 1), (1, 8), (8, 13), (13, 6)}
YARDS = [
    (0, 0, "red", 2),
    (0, 9, "green", 0),
    (9, 0, "blue", 3),
    (9, 9, "yellow", 1),
]
LANES = [
    ([(7, c) for c in range(1, 6)], "red"),
    ([(r, 7) for r in range(1, 6)], "green"),
    ([(7, c) for c in range(9, 14)], "yellow"),
    ([(r, 7) for r in range(9, 14)], "blue"),
]


def lerp(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def textured_rect(size, base, accent, seed, amount=0.13):
    w, h = size
    rng = np.random.default_rng(seed)
    y = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None, None]
    a = np.array(base, dtype=np.float32)[None, None, :]
    b = np.array(accent, dtype=np.float32)[None, None, :]
    grad = a * (1.0 - y) + b * y
    noise = rng.normal(0.0, 1.0, (h, w, 1)).astype(np.float32)
    fine = rng.normal(0.0, 1.0, (h, w, 1)).astype(np.float32)
    glow = (np.sin(np.linspace(0, math.pi * 3, w))[None, :, None] + 1) * 2.2
    arr = grad + noise * (255 * amount * 0.12) + fine * 2.4 + glow
    return Image.fromarray(np.uint8(np.clip(arr, 0, 255)), "RGB")


def draw_paw(draw, x, y, r, color):
    draw.ellipse((x-r*0.62, y-r*0.22, x+r*0.62, y+r*0.55), fill=color)
    for dx, dy, rr in [(-0.56, -0.56, .28), (-.19, -.82, .25), (.22, -.82, .25), (.58, -.52, .27)]:
        draw.ellipse((x+(dx-rr)*r, y+(dy-rr)*r, x+(dx+rr)*r, y+(dy+rr)*r), fill=color)


def draw_leaf(draw, x, y, r, color, angle=0.0):
    points = []
    for i in range(17):
        t = i / 16
        xx = (t - .5) * 2 * r
        yy = math.sin(math.pi * t) * r * .62
        rx = xx * math.cos(angle) - yy * math.sin(angle)
        ry = xx * math.sin(angle) + yy * math.cos(angle)
        points.append((x + rx, y + ry))
    for i in range(16, -1, -1):
        t = i / 16
        xx = (t - .5) * 2 * r
        yy = -math.sin(math.pi * t) * r * .62
        rx = xx * math.cos(angle) - yy * math.sin(angle)
        ry = xx * math.sin(angle) + yy * math.cos(angle)
        points.append((x + rx, y + ry))
    draw.polygon(points, fill=color)
    draw.line((x-r*.8*math.cos(angle), y-r*.8*math.sin(angle), x+r*.8*math.cos(angle), y+r*.8*math.sin(angle)), fill=lerp(color, (25, 55, 25), .4), width=max(1, int(r*.06)))


def draw_flame(draw, x, y, r, color, core=None):
    outer = [(x, y-r), (x+r*.62, y-r*.2), (x+r*.48, y+r*.25), (x+r*.2, y+r*.72), (x-r*.18, y+r*.68), (x-r*.54, y+r*.22), (x-r*.42, y-r*.15)]
    draw.polygon(outer, fill=color)
    if core:
        inner = [(x, y-r*.52), (x+r*.24, y-r*.05), (x+r*.16, y+r*.32), (x-r*.04, y+r*.48), (x-r*.24, y+r*.12)]
        draw.polygon(inner, fill=core)


def draw_star(draw, x, y, r, color, points=5):
    coords = []
    for i in range(points * 2):
        a = -math.pi / 2 + i * math.pi / points
        rr = r if i % 2 == 0 else r * .42
        coords.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
    draw.polygon(coords, fill=color)


def draw_planet(draw, x, y, r, color):
    draw.ellipse((x-r, y-r, x+r, y+r), fill=color, outline=lerp(color, (255, 242, 180), .48), width=max(1, int(r*.08)))
    draw.arc((x-r*1.6, y-r*.42, x+r*1.6, y+r*.54), 195, 346, fill=lerp(color, (220, 205, 255), .55), width=max(2, int(r*.14)))


def draw_motif(draw, kind, x, y, r, color, seed=0):
    if kind == "paw":
        draw_paw(draw, x, y, r, color)
    elif kind == "leaf":
        draw_leaf(draw, x, y, r, color, angle=((seed % 7) - 3) * .16)
    elif kind == "fire":
        draw_flame(draw, x, y, r, color, lerp(color, (255, 230, 120), .55))
    elif kind == "ice":
        for angle in range(0, 180, 60):
            a = math.radians(angle)
            dx, dy = math.cos(a)*r, math.sin(a)*r
            draw.line((x-dx, y-dy, x+dx, y+dy), fill=color, width=max(2, int(r*.12)))
            for side in (-1, 1):
                ex, ey = x+side*dx, y+side*dy
                for branch in (-1, 1):
                    ba = a + side * math.pi + branch * .72
                    draw.line((ex, ey, ex+math.cos(ba)*r*.35, ey+math.sin(ba)*r*.35), fill=color, width=max(1, int(r*.07)))
    elif kind == "sun":
        draw.ellipse((x-r*.48, y-r*.48, x+r*.48, y+r*.48), fill=color)
        for i in range(12):
            a = math.pi*2*i/12
            draw.line((x+math.cos(a)*r*.65, y+math.sin(a)*r*.65, x+math.cos(a)*r, y+math.sin(a)*r), fill=color, width=max(2, int(r*.1)))
    elif kind == "water":
        for j in range(3):
            yy = y + (j-1)*r*.43
            pts = [(x-r, yy)]
            for k in range(9):
                xx = x-r+k*r/4
                pts.append((xx, yy+math.sin(k*math.pi/2+j)*r*.14))
            draw.line(pts, fill=color, width=max(2, int(r*.12)))
    elif kind == "planet":
        draw_planet(draw, x, y, r*.72, color)
    else:
        draw_star(draw, x, y, r, color)


def draw_yard(image, y0, x0, team, quadrant, theme, seed):
    pal = PALETTES[theme]
    base = pal["yards"][quadrant]
    accent = pal["accent"][quadrant]
    x, y = x0*CELL, y0*CELL
    texture = textured_rect((6*CELL, 6*CELL), lerp(base, (8, 8, 12), .17), lerp(base, accent, .35), seed)
    image.paste(texture, (x, y))
    draw = ImageDraw.Draw(image)
    rng = random.Random(seed)
    kind = pal["motifs"][quadrant]

    # Atmospheric details live in the border area around the token yard.
    for i in range(62):
        px = x + rng.randint(8, 6*CELL-8)
        py = y + rng.randint(8, 6*CELL-8)
        # Reserve a clean inset panel for pawn sockets.
        if x+CELL*.78 < px < x+CELL*5.22 and y+CELL*.78 < py < y+CELL*5.22:
            continue
        r = rng.randint(5, 18)
        col = lerp(accent, base, rng.uniform(.25, .65))
        draw_motif(draw, kind, px, py, r, col, i)

    inset = int(CELL*.82)
    panel = (x+inset, y+inset, x+6*CELL-inset, y+6*CELL-inset)
    shadow = (panel[0]+5, panel[1]+7, panel[2]+5, panel[3]+7)
    draw.rounded_rectangle(shadow, radius=18, fill=(0, 0, 0))
    panel_fill = lerp(base, (12, 17, 20), .38) if theme != "weather" else lerp(base, (255, 245, 210), .38)
    draw.rounded_rectangle(panel, radius=18, fill=panel_fill, outline=lerp(accent, (255, 240, 185), .42), width=5)
    inner = (panel[0]+8, panel[1]+8, panel[2]-8, panel[3]-8)
    draw.rounded_rectangle(inner, radius=14, outline=lerp(accent, (255, 255, 220), .28), width=2)

    # Pawn sockets align with BoardCoordinates.yardCenterFractions (.25/.75).
    for fx, fy in [(0.25, .25), (.75, .25), (.25, .75), (.75, .75)]:
        cx = int(x + CELL*.96 + fx*(CELL*4.08))
        cy = int(y + CELL*.96 + fy*(CELL*4.08))
        r = int(CELL*.49)
        socket_dark = lerp(base, (3, 9, 12), .68)
        draw.ellipse((cx-r+3, cy-r+5, cx+r+3, cy+r+5), fill=(0, 0, 0))
        draw.ellipse((cx-r-4, cy-r-4, cx+r+4, cy+r+4), fill=lerp(accent, (255, 241, 195), .34), outline=lerp(accent, (255, 255, 235), .45), width=3)
        draw.ellipse((cx-r, cy-r, cx+r, cy+r), fill=socket_dark, outline=lerp(accent, (255, 255, 255), .28), width=3)
        draw.ellipse((cx-r*.68, cy-r*.68, cx+r*.68, cy+r*.68), outline=lerp(accent, (0, 0, 0), .22), width=2)


def draw_tile(image, row, col, color, line, mark=None, mark_color=None, seed=0):
    x, y = col*CELL, row*CELL
    rng = random.Random(seed + row*29 + col*71)
    base = color
    # Warm dimensional tile wash and fine mineral flecks.
    draw = ImageDraw.Draw(image)
    draw.rectangle((x, y, x+CELL, y+CELL), fill=base)
    draw.line((x+2, y+2, x+CELL-3, y+2), fill=lerp(base, (255, 255, 255), .16), width=2)
    for _ in range(14):
        px, py = rng.randint(x+5, x+CELL-5), rng.randint(y+5, y+CELL-5)
        c = lerp(base, (255, 255, 255) if rng.random() > .5 else (70, 55, 40), rng.uniform(.05, .15))
        draw.ellipse((px, py, px+2, py+2), fill=c)
    draw.rectangle((x, y, x+CELL-1, y+CELL-1), outline=line, width=2)
    if mark:
        draw_motif(draw, mark, x+CELL/2, y+CELL/2, CELL*.22, mark_color or (120, 100, 70), row*15+col)


def make_board(theme):
    pal = PALETTES[theme]
    image = Image.new("RGB", (SIZE, SIZE), pal["stone"])
    draw = ImageDraw.Draw(image)
    # Textured field under the paths.
    field = textured_rect((SIZE, SIZE), pal["stone"], lerp(pal["stone"], (80, 68, 54), .14), 902 + len(theme), .06)
    image.paste(field)

    for y0, x0, team, quadrant in YARDS:
        draw_yard(image, y0, x0, team, quadrant, theme, 1200 + quadrant*77 + len(theme))

    track_set = set(TRACK)
    lane_owner = {cell: team for cells, team in LANES for cell in cells}
    for row, col in sorted(track_set):
        team = lane_owner.get((row, col))
        cell_color = pal["stone"] if team is None else lerp(TEAM[team], (255, 248, 218), .34)
        mark = None
        mark_color = None
        if theme == "dragon_flame" and team:
            mark = "fire" if team in ("red", "yellow") else ("ice" if team == "blue" else "leaf")
            mark_color = lerp(pal["accent"][{"green":0,"yellow":1,"red":2,"blue":3}[team]], cell_color, .20)
        elif theme == "flame" and team:
            mark, mark_color = ("leaf" if team == "green" else "paw", lerp(TEAM[team], (255,255,255), .18))
        elif theme == "weather" and team:
            mark = {"green":"leaf", "yellow":"sun", "red":"fire", "blue":"water"}[team]
            mark_color = lerp(TEAM[team], (255,255,255), .15)
        elif theme == "space" and team:
            mark, mark_color = "star", lerp(pal["accent"][{"green":0,"yellow":1,"red":2,"blue":3}[team]], (255,255,255), .12)
        if (row, col) in SAFE:
            mark = "star"
            mark_color = pal["accent"][{"green":0,"yellow":1,"red":2,"blue":3}["green"]]
        if (row, col) in START:
            mark = "star"
            mark_color = (255, 252, 224)
        draw_tile(image, row, col, cell_color, lerp(cell_color, (65, 50, 37), .42), mark, mark_color, 17)

    # Colored home lanes occupy the middle arms of the board.
    for cells, team in LANES:
        for row, col in cells:
            color = lerp(TEAM[team], (255, 250, 225), .27)
            draw_tile(image, row, col, color, lerp(TEAM[team], (40, 35, 32), .35), None, None, 42)
            d = ImageDraw.Draw(image)
            kind = {
                "dragon_flame": {"green":"leaf", "yellow":"fire", "red":"fire", "blue":"ice"},
                "flame": {"green":"leaf", "yellow":"sun", "red":"paw", "blue":"water"},
                "weather": {"green":"leaf", "yellow":"sun", "red":"fire", "blue":"water"},
                "space": {"green":"star", "yellow":"sun", "red":"planet", "blue":"star"},
            }[theme][team]
            if (row, col) not in [(7,1),(1,7),(7,13),(13,7)]:
                draw_motif(d, kind, col*CELL+CELL/2, row*CELL+CELL/2, CELL*.19, lerp(TEAM[team], (255,255,255), .20), row+col)

    # Start squares and the 3x3 four-way finish hub.
    for (row, col), team, direction in [
        ((6,1), "red", "right"), ((1,8), "green", "down"),
        ((8,13), "yellow", "left"), ((13,6), "blue", "up")
    ]:
        draw_tile(image, row, col, TEAM[team], lerp(TEAM[team], (255,255,220), .42), None, None, 93)
        cx, cy = col*CELL+CELL/2, row*CELL+CELL/2
        vec = {"right":(1,0), "left":(-1,0), "up":(0,-1), "down":(0,1)}[direction]
        tip = (cx+vec[0]*15, cy+vec[1]*15)
        left = (cx-vec[0]*8-vec[1]*9, cy-vec[1]*8+vec[0]*9)
        right = (cx-vec[0]*8+vec[1]*9, cy-vec[1]*8-vec[0]*9)
        ImageDraw.Draw(image).polygon([tip, left, right], fill=(255,255,231), outline=(65,50,40))

    # Center four triangles with a beveled gem-like hub.
    cx = cy = SIZE/2
    bounds = [(6*CELL,6*CELL),(9*CELL,6*CELL),(9*CELL,9*CELL),(6*CELL,9*CELL)]
    tri = [
        ([(cx,cy), bounds[0], bounds[1]], TEAM["green"]),
        ([(cx,cy), bounds[1], bounds[2]], TEAM["yellow"]),
        ([(cx,cy), bounds[2], bounds[3]], TEAM["blue"]),
        ([(cx,cy), bounds[3], bounds[0]], TEAM["red"]),
    ]
    d = ImageDraw.Draw(image)
    for points, color in tri:
        d.polygon(points, fill=lerp(color, (255,255,255), .12), outline=(52,42,38), width=3)
        d.line((points[0], points[1]), fill=lerp(color, (255,255,255), .38), width=2)
    d.ellipse((cx-13,cy-13,cx+13,cy+13), fill=(255,232,125), outline=(72,51,39), width=3)
    d.rectangle((0,0,SIZE-1,SIZE-1), outline=(32,26,34), width=7)
    image = image.filter(ImageFilter.UnsharpMask(radius=1.2, percent=125, threshold=2))
    return image


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for theme in PALETTES:
        output = OUT / f"{theme}.png"
        make_board(theme).save(output, format="PNG", optimize=True)
        print(output)


if __name__ == "__main__":
    main()
