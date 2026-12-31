#!/usr/bin/env python3
"""Builds assets/data/body_map.json from the MuscleMap path data (MIT licence).

Usage: python3 -I tool/build_body_map.py <MuscleMap checkout> assets/data/body_map.json

Source: https://github.com/melihcolpan/MuscleMap, (c) 2026 Melih Colpan. The
licence text ships with the app in assets/licenses/musclemap.txt.

The Swift files hold SVG path strings that use every shorthand SVG allows. To
keep the app's own parser tiny, this turns each one into absolute M, L, C and Z
commands, moves it to a (0, 0) origin and renames the parts to PAL's muscles.
"""
import json
import math
import re
import sys
from pathlib import Path

# View boxes from MuscleMap's BodyPathData.swift: x, y, width, height.
VIEWS = {
    ("male", "front"): ("MaleFrontPaths.swift", (0, 95, 727, 1280)),
    ("male", "back"): ("MaleBackPaths.swift", (718, 95, 727, 1280)),
    ("female", "front"): ("FemaleFrontPaths.swift", (0, 0, 650, 1450)),
    ("female", "back"): ("FemaleBackPaths.swift", (823, 0, 650, 1450)),
}

# MuscleMap part -> PAL muscle. "" is drawn but never highlighted; parts that
# are missing here repeat an area that another part already covers.
FRONT = {
    "chest": "chest", "abs": "abs", "biceps": "biceps", "triceps": "triceps",
    "deltoids": "side_delts", "obliques": "obliques", "quadriceps": "quads",
    "calves": "calves", "adductors": "adductors", "trapezius": "traps",
    "forearm": "forearms", "neck": "", "hands": "", "knees": "", "tibialis": "",
    "ankles": "", "feet": "", "serratus": "", "head": "",
    "hair": "hair", "innerQuad": "quads", "outerQuad": "quads",
}
BACK = {
    "trapezius": "traps", "deltoids": "rear_delts", "upperBack": "lats",
    "triceps": "triceps", "lowerBack": "lower_back", "forearm": "forearms",
    "gluteal": "glutes", "adductors": "adductors", "hamstring": "hamstrings",
    "calves": "calves", "neck": "", "ankles": "", "feet": "", "hands": "",
    "head": "", "hair": "hair",
}
# Drawn on top of the parts above, which they cut into smaller muscles.
FRONT_OVER = {"frontDeltoid": "front_delts"}
BACK_OVER = {"rotatorCuff": "upper_back", "rhomboids": "upper_back",
             "lowerTrapezius": "upper_back"}

ARGS = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4, "T": 2, "A": 7, "Z": 0}
NUMBER = re.compile(r"[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")


def tokens(d):
    """Yields (command, args). Arc flags may be glued to the next number."""
    i, command = 0, None
    while True:
        while i < len(d) and d[i] in " ,\n\t":
            i += 1
        if i >= len(d):
            return
        if d[i].isalpha():
            command = d[i]
            i += 1
            if command in "zZ":
                yield command, []
                continue
        args = []
        while len(args) < ARGS[command.upper()]:
            while d[i] in " ,\n\t":
                i += 1
            if command in "aA" and len(args) % 7 in (3, 4):
                args.append(float(d[i]))
                i += 1
                continue
            m = NUMBER.match(d, i)
            args.append(float(m.group()))
            i = m.end()
        yield command, args
        if command == "M":
            command = "L"
        elif command == "m":
            command = "l"


def arc(x1, y1, rx, ry, angle, large, sweep, x2, y2):
    """SVG elliptical arc as cubic curves (SVG 1.1, appendix F.6)."""
    if (x1, y1) == (x2, y2):
        return []
    if not rx or not ry:
        return [(x1, y1, x2, y2, x2, y2)]
    phi = math.radians(angle)
    cos, sin = math.cos(phi), math.sin(phi)
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    px, py = cos * dx + sin * dy, -sin * dx + cos * dy
    rx, ry = abs(rx), abs(ry)
    grow = (px / rx) ** 2 + (py / ry) ** 2
    if grow > 1:
        rx, ry = rx * math.sqrt(grow), ry * math.sqrt(grow)
    top = (rx * ry) ** 2 - (rx * py) ** 2 - (ry * px) ** 2
    k = math.sqrt(max(0, top / ((rx * py) ** 2 + (ry * px) ** 2)))
    k = -k if large == sweep else k
    qx, qy = k * rx * py / ry, -k * ry * px / rx
    cx = cos * qx - sin * qy + (x1 + x2) / 2
    cy = sin * qx + cos * qy + (y1 + y2) / 2
    a1 = math.atan2((py - qy) / ry, (px - qx) / rx)
    a2 = math.atan2((-py - qy) / ry, (-px - qx) / rx)
    span = a2 - a1
    if sweep and span < 0:
        span += 2 * math.pi
    if not sweep and span > 0:
        span -= 2 * math.pi
    steps = max(1, math.ceil(abs(span) / (math.pi / 2) - 1e-9))
    step = span / steps
    t = 4 / 3 * math.tan(step / 4)
    out = []
    for n in range(steps):
        b1, b2 = a1 + n * step, a1 + (n + 1) * step

        def at(u, v):
            return (cos * rx * u - sin * ry * v + cx, sin * rx * u + cos * ry * v + cy)

        c1 = at(math.cos(b1) - t * math.sin(b1), math.sin(b1) + t * math.cos(b1))
        c2 = at(math.cos(b2) + t * math.sin(b2), math.sin(b2) - t * math.cos(b2))
        out.append((*c1, *c2, *at(math.cos(b2), math.sin(b2))))
    return out


def simplify(d, ox, oy):
    out, x, y, sx, sy, last, control = [], 0.0, 0.0, 0.0, 0.0, "", None

    def emit(command, *points):
        shifted = []
        for n, value in enumerate(points):
            text = f"{value - (oy if n % 2 else ox):.1f}"
            shifted.append(text[:-2] if text.endswith(".0") else text)
        out.append(command + " ".join(shifted))

    for command, a in tokens(d):
        up, rel = command.upper(), command.islower()
        bx, by = (x, y) if rel else (0.0, 0.0)
        if up == "M":
            x, y = bx + a[0], by + a[1]
            sx, sy = x, y
            emit("M", x, y)
        elif up in "LHV":
            if up == "L":
                x, y = bx + a[0], by + a[1]
            elif up == "H":
                x = bx + a[0]
            else:
                y = by + a[0]
            emit("L", x, y)
        elif up in "CS":
            if up == "C":
                c1 = (bx + a[0], by + a[1])
                a = a[2:]
            else:
                c1 = (2 * x - control[0], 2 * y - control[1]) if last in "CS" and control else (x, y)
            c2 = (bx + a[0], by + a[1])
            x, y = bx + a[2], by + a[3]
            emit("C", *c1, *c2, x, y)
            control = c2
        elif up in "QT":
            if up == "Q":
                q = (bx + a[0], by + a[1])
                a = a[2:]
            else:
                q = (2 * x - control[0], 2 * y - control[1]) if last in "QT" and control else (x, y)
            nx, ny = bx + a[0], by + a[1]
            emit("C", x + 2 / 3 * (q[0] - x), y + 2 / 3 * (q[1] - y),
                 nx + 2 / 3 * (q[0] - nx), ny + 2 / 3 * (q[1] - ny), nx, ny)
            x, y, control = nx, ny, q
        elif up == "A":
            nx, ny = bx + a[5], by + a[6]
            for curve in arc(x, y, a[0], a[1], a[2], bool(a[3]), bool(a[4]), nx, ny):
                emit("C", *curve)
            x, y = nx, ny
        else:
            out.append("Z")
            x, y = sx, sy
        last = up
    return "".join(out)


def parts(source):
    for block in re.finditer(r"BodyPartPathData\(\s*slug: \.(\w+),(.*?)\n        \)", source, re.S):
        yield block.group(1), re.findall(r'"([^"]+)"', block.group(2))


def main(checkout, target):
    data = {"source": "MuscleMap, (c) 2026 Melih Colpan, MIT licence"}
    for (figure, side), (name, (ox, oy, w, h)) in VIEWS.items():
        source = (Path(checkout) / "Sources/MuscleMap/Data" / name).read_text()
        base, over = (FRONT, FRONT_OVER) if side == "front" else (BACK, BACK_OVER)
        found = list(parts(source))
        view = []
        for table in (base, over):
            merged = {}
            for slug, paths in found:
                if slug in table:
                    merged.setdefault(table[slug], []).extend(simplify(p, ox, oy) for p in paths)
            view += [{"m": m, "d": "".join(p)} for m, p in merged.items()]
        data.setdefault(figure, {})[side] = {"w": w, "h": h, "parts": view}
    Path(target).write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
