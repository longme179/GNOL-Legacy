#!/usr/bin/env python3
"""GNOL Legacy - shared pure-stdlib pixel-art canvas & palette primitives (P4-T1).

Used by ``tools/generate_placeholders.py`` and ``tools/generate_p3_sprites.py``
to render deterministic, hand-drawn-grade HD-2D pixel art with crisp 1px
outlines, binary alpha (0 or 255), periodic seamless tile math, and strict
RGB dye-mask separation matching ``assets/shaders/paper_doll_dye.gdshader``.
"""
from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path
from typing import Callable, Dict, Iterable, List, Optional, Sequence, Tuple

Color = Tuple[int, int, int, int]
Ramp3 = Tuple[Color, Color, Color]
Ramp4 = Tuple[Color, Color, Color, Color]

PNG_SIGNATURE: bytes = b"\x89PNG\r\n\x1a\n"

# --------------------------------------------------------------------------- #
# Canonical Authoring Swatches (preserved vs. R/G/B dye masks)
# --------------------------------------------------------------------------- #
TRANSPARENT: Color = (0, 0, 0, 0)
OUTLINE: Color = (26, 20, 32, 255)
OUTLINE_SOFT: Color = (44, 34, 52, 255)  # lin max <= 0.035 < 0.04 (preserved)
WHITE: Color = (250, 250, 246, 255)
CREAM: Color = (238, 228, 210, 255)
MOUTH: Color = (150, 95, 85, 255)
BLUSH: Color = (240, 165, 150, 255)

SKIN: Ramp3 = ((252, 214, 180, 255), (240, 190, 150, 255), (205, 148, 115, 255))
SKIN_4: Ramp4 = ((254, 224, 192, 255), (252, 214, 180, 255), (240, 190, 150, 255), (205, 148, 115, 255))
METAL: Ramp3 = ((196, 198, 208, 255), (150, 152, 164, 255), (104, 106, 120, 255))
METAL_4: Ramp4 = ((222, 226, 238, 255), (196, 198, 208, 255), (150, 152, 164, 255), (104, 106, 120, 255))
WOOD: Ramp3 = ((150, 112, 76, 255), (120, 90, 60, 255), (88, 64, 44, 255))
WOOD_4: Ramp4 = ((172, 130, 88, 255), (150, 112, 76, 255), (120, 90, 60, 255), (88, 64, 44, 255))
BRASS_4: Ramp4 = ((242, 212, 134, 255), (222, 186, 106, 255), (186, 148, 76, 255), (138, 104, 52, 255))

# Strict R / G / B dye masks (second_c / max_c < 0.10 in linear space)
MASK_R: Ramp3 = ((240, 64, 64, 255), (200, 40, 40, 255), (150, 28, 28, 255))
MASK_R4: Ramp4 = ((250, 76, 76, 255), (240, 64, 64, 255), (200, 40, 40, 255), (150, 28, 28, 255))
MASK_G: Ramp3 = ((64, 240, 64, 255), (40, 200, 40, 255), (28, 150, 28, 255))
MASK_G4: Ramp4 = ((76, 250, 76, 255), (64, 240, 64, 255), (40, 200, 40, 255), (28, 150, 28, 255))
MASK_B: Ramp3 = ((64, 64, 240, 255), (40, 40, 200, 255), (28, 28, 150, 255))
MASK_B4: Ramp4 = ((76, 76, 250, 255), (64, 64, 240, 255), (40, 40, 200, 255), (28, 28, 150, 255))


# --------------------------------------------------------------------------- #
# PNG I/O
# --------------------------------------------------------------------------- #
def _chunk(tag: bytes, data: bytes) -> bytes:
    crc: int = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def write_rgba_png(path: Path, width: int, height: int, buf: bytearray) -> None:
    """Write an 8-bit RGBA, non-interlaced PNG (filter type 0 on every row)."""
    stride: int = width * 4
    raw = bytearray((stride + 1) * height)
    for y in range(height):
        dst: int = y * (stride + 1)
        src: int = y * stride
        raw[dst] = 0
        raw[dst + 1 : dst + 1 + stride] = buf[src : src + stride]
    ihdr: bytes = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    payload: bytes = (
        PNG_SIGNATURE
        + _chunk(b"IHDR", ihdr)
        + _chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + _chunk(b"IEND", b"")
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(payload)


def read_png_size(path: Path) -> Tuple[int, int]:
    data: bytes = path.read_bytes()[:33]
    if len(data) < 24 or data[:8] != PNG_SIGNATURE or data[12:16] != b"IHDR":
        raise ValueError(f"{path} is not a valid PNG")
    width, height = struct.unpack(">II", data[16:24])
    return int(width), int(height)


# --------------------------------------------------------------------------- #
# Deterministic periodic noise & shading helpers
# --------------------------------------------------------------------------- #
def hash2(x: int, y: int, seed: int) -> int:
    h: int = (x * 374761393 + y * 668265263 + seed * 982451653) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFF


def wrap_hash(x: int, y: int, seed: int, period: int = 32) -> int:
    return hash2(x % period, y % period, seed)


def wrap_noise(x: int, y: int, scale: int, seed: int, period: int = 32) -> float:
    """Smooth periodic 2D value noise in [0.0, 1.0] wrapping on ``period``."""
    cells: int = max(1, period // scale)
    gx: float = ((x % period) / float(scale))
    gy: float = ((y % period) / float(scale))
    x0: int = int(math.floor(gx)) % cells
    y0: int = int(math.floor(gy)) % cells
    x1: int = (x0 + 1) % cells
    y1: int = (y0 + 1) % cells
    fx: float = gx - math.floor(gx)
    fy: float = gy - math.floor(gy)
    ux: float = fx * fx * (3.0 - 2.0 * fx)
    uy: float = fy * fy * (3.0 - 2.0 * fy)
    v00: float = hash2(x0, y0, seed) / 65535.0
    v10: float = hash2(x1, y0, seed) / 65535.0
    v01: float = hash2(x0, y1, seed) / 65535.0
    v11: float = hash2(x1, y1, seed) / 65535.0
    nx0: float = v00 + (v10 - v00) * ux
    nx1: float = v01 + (v11 - v01) * ux
    return nx0 + (nx1 - nx0) * uy


def wrap_delta(a: int, b: int, period: int = 32) -> int:
    d: int = (a - b) % period
    if d > period // 2:
        d -= period
    return d


def hue_jitter(base: Color, amount: int, x: int, y: int, seed: int, period: int = 32) -> Color:
    """Subtle hue-shifted periodic jitter (warm highlights, cool shadows)."""
    r_v: int = wrap_hash(x, y, seed, period) % (amount * 2 + 1) - amount
    cool: int = -r_v // 3 if r_v < 0 else r_v // 4
    return (
        max(0, min(255, base[0] + r_v + cool)),
        max(0, min(255, base[1] + r_v)),
        max(0, min(255, base[2] + r_v - cool)),
        base[3],
    )


def shade_color(ramp: Sequence[Color], t: float) -> Color:
    """Pick discrete pixel-art ramp color for lighting factor t in [-1, 1]."""
    if len(ramp) >= 4:
        if t >= 0.45:
            return ramp[0]
        if t >= 0.05:
            return ramp[1]
        if t >= -0.38:
            return ramp[2]
        return ramp[3]
    if t >= 0.25:
        return ramp[0]
    if t >= -0.25:
        return ramp[1]
    return ramp[2]


# --------------------------------------------------------------------------- #
# Pixel Canvas
# --------------------------------------------------------------------------- #
class ArtCanvas:
    def __init__(self, width: int, height: int, fill: Color = TRANSPARENT) -> None:
        self.w: int = width
        self.h: int = height
        self.buf: bytearray = bytearray(width * height * 4)
        if fill != TRANSPARENT:
            r, g, b, a = fill
            row = bytes((r, g, b, a)) * width
            for y in range(height):
                self.buf[y * width * 4 : (y + 1) * width * 4] = row

    def set(self, x: int, y: int, c: Color) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            i: int = (y * self.w + x) * 4
            self.buf[i] = c[0]
            self.buf[i + 1] = c[1]
            self.buf[i + 2] = c[2]
            self.buf[i + 3] = c[3]

    def get(self, x: int, y: int) -> Color:
        if 0 <= x < self.w and 0 <= y < self.h:
            i: int = (y * self.w + x) * 4
            return (self.buf[i], self.buf[i + 1], self.buf[i + 2], self.buf[i + 3])
        return TRANSPARENT

    def is_opaque(self, x: int, y: int) -> bool:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.buf[(y * self.w + x) * 4 + 3] > 0
        return False

    def rect(self, x0: int, y0: int, x1: int, y1: int, c: Color) -> None:
        xa, xb = min(x0, x1), max(x0, x1)
        ya, yb = min(y0, y1), max(y0, y1)
        for y in range(ya, yb + 1):
            for x in range(xa, xb + 1):
                self.set(x, y, c)

    def shaded_rect(self, x0: int, y0: int, x1: int, y1: int, ramp: Sequence[Color], corner: int = 0) -> None:
        hi = ramp[0]
        mid = ramp[1] if len(ramp) >= 2 else ramp[0]
        sh = ramp[-1]
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx: int = min(x - x0, x1 - x)
                dy: int = min(y - y0, y1 - y)
                if corner > 0 and dx + dy < corner:
                    continue
                if y == y1 or x == x1 or (x == x1 - 1 and x1 - x0 >= 4):
                    c = sh
                elif y == y0 or x == x0:
                    c = hi
                else:
                    c = mid
                self.set(x, y, c)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, c: Color) -> None:
        if rx <= 0 or ry <= 0:
            return
        x0, x1 = int(math.floor(cx - rx)), int(math.ceil(cx + rx))
        y0, y1 = int(math.floor(cy - ry)), int(math.ceil(cy + ry))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                nx: float = (x - cx) / rx
                ny: float = (y - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.set(x, y, c)

    def shaded_ellipse(self, cx: float, cy: float, rx: float, ry: float, ramp: Sequence[Color]) -> None:
        if rx <= 0 or ry <= 0:
            return
        x0, x1 = int(math.floor(cx - rx)), int(math.ceil(cx + rx))
        y0, y1 = int(math.floor(cy - ry)), int(math.ceil(cy + ry))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                nx: float = (x - cx) / rx
                ny: float = (y - cy) / ry
                d2: float = nx * nx + ny * ny
                if d2 <= 1.0:
                    light: float = -0.58 * nx - 0.78 * ny + 0.15 * (1.0 - d2)
                    self.set(x, y, shade_color(ramp, light))

    def capsule(self, x0: float, y0: float, x1: float, y1: float, r: float, c: Color) -> None:
        minx: int = int(math.floor(min(x0, x1) - r - 1))
        maxx: int = int(math.ceil(max(x0, x1) + r + 1))
        miny: int = int(math.floor(min(y0, y1) - r - 1))
        maxy: int = int(math.ceil(max(y0, y1) + r + 1))
        vx, vy = x1 - x0, y1 - y0
        len2: float = vx * vx + vy * vy
        for y in range(miny, maxy + 1):
            for x in range(minx, maxx + 1):
                t: float = 0.0 if len2 == 0 else max(0.0, min(1.0, ((x - x0) * vx + (y - y0) * vy) / len2))
                px, py = x0 + vx * t, y0 + vy * t
                if (x - px) ** 2 + (y - py) ** 2 <= r * r:
                    self.set(x, y, c)

    def shaded_capsule(
        self, x0: float, y0: float, x1: float, y1: float, r: float, ramp: Sequence[Color], r_end: Optional[float] = None
    ) -> None:
        re: float = r if r_end is None else r_end
        rmax: float = max(r, re)
        minx: int = int(math.floor(min(x0, x1) - rmax - 1))
        maxx: int = int(math.ceil(max(x0, x1) + rmax + 1))
        miny: int = int(math.floor(min(y0, y1) - rmax - 1))
        maxy: int = int(math.ceil(max(y0, y1) + rmax + 1))
        vx, vy = x1 - x0, y1 - y0
        len2: float = vx * vx + vy * vy
        for y in range(miny, maxy + 1):
            for x in range(minx, maxx + 1):
                t: float = 0.0 if len2 == 0 else max(0.0, min(1.0, ((x - x0) * vx + (y - y0) * vy) / len2))
                px, py = x0 + vx * t, y0 + vy * t
                rad: float = max(0.35, r + (re - r) * t)
                dx, dy = x - px, y - py
                if dx * dx + dy * dy <= rad * rad:
                    light: float = -0.60 * (dx / rad) - 0.78 * (dy / rad)
                    self.set(x, y, shade_color(ramp, light))

    def polygon(self, pts: Sequence[Tuple[float, float]], c: Color) -> None:
        if len(pts) < 3:
            return
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        minx, maxx = int(math.floor(min(xs))), int(math.ceil(max(xs)))
        miny, maxy = int(math.floor(min(ys))), int(math.ceil(max(ys)))
        n = len(pts)
        for y in range(miny, maxy + 1):
            for x in range(minx, maxx + 1):
                px, py = x + 0.1, y + 0.1
                inside = False
                j = n - 1
                for i in range(n):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if ((yi > py) != (yj > py)) and (px < (xj - xi) * (py - yi) / ((yj - yi) or 1e-9) + xi):
                        inside = not inside
                    j = i
                if inside:
                    self.set(x, y, c)

    def shaded_polygon(self, pts: Sequence[Tuple[float, float]], ramp: Sequence[Color]) -> None:
        mask = ArtCanvas(self.w, self.h)
        mask.polygon(pts, WHITE)
        for y in range(self.h):
            for x in range(self.w):
                if not mask.is_opaque(x, y):
                    continue
                tl_empty = (not mask.is_opaque(x - 1, y)) or (not mask.is_opaque(x, y - 1))
                br_empty = (not mask.is_opaque(x + 1, y)) or (not mask.is_opaque(x, y + 1))
                br2_empty = (not mask.is_opaque(x + 2, y)) or (not mask.is_opaque(x, y + 2))
                if br_empty and not tl_empty:
                    self.set(x, y, ramp[-1])
                elif tl_empty and not br_empty:
                    self.set(x, y, ramp[0])
                elif br2_empty and len(ramp) >= 4:
                    self.set(x, y, ramp[2])
                else:
                    self.set(x, y, ramp[1] if len(ramp) >= 2 else ramp[0])

    def line(self, x0: int, y0: int, x1: int, y1: int, c: Color) -> None:
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        x, y = x0, y0
        while True:
            self.set(x, y, c)
            if x == x1 and y == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x += sx
            if e2 <= dx:
                err += dx
                y += sy

    def bezier(
        self, p0: Tuple[float, float], p1: Tuple[float, float], p2: Tuple[float, float], r: float, c: Color, steps: int = 16
    ) -> None:
        prev = p0
        for i in range(1, steps + 1):
            t = i / float(steps)
            mt = 1.0 - t
            px = mt * mt * p0[0] + 2 * mt * t * p1[0] + t * t * p2[0]
            py = mt * mt * p0[1] + 2 * mt * t * p1[1] + t * t * p2[1]
            self.capsule(prev[0], prev[1], px, py, r, c)
            prev = (px, py)

    def shaded_bezier(
        self,
        p0: Tuple[float, float],
        p1: Tuple[float, float],
        p2: Tuple[float, float],
        r0: float,
        r2: float,
        ramp: Sequence[Color],
        steps: int = 18,
    ) -> None:
        prev = p0
        prev_r = r0
        for i in range(1, steps + 1):
            t = i / float(steps)
            mt = 1.0 - t
            px = mt * mt * p0[0] + 2 * mt * t * p1[0] + t * t * p2[0]
            py = mt * mt * p0[1] + 2 * mt * t * p1[1] + t * t * p2[1]
            cur_r = r0 + (r2 - r0) * t
            self.shaded_capsule(prev[0], prev[1], px, py, prev_r, ramp, r_end=cur_r)
            prev = (px, py)
            prev_r = cur_r

    def outline(self, color: Color = OUTLINE) -> None:
        """Add a crisp 1px 4-connected dark outline around opaque pixels."""
        targets: List[Tuple[int, int]] = []
        w, h, buf = self.w, self.h, self.buf
        for y in range(h):
            for x in range(w):
                if buf[(y * w + x) * 4 + 3] != 0:
                    continue
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ni: int = (ny * w + nx) * 4
                        if buf[ni + 3] != 0 and (buf[ni], buf[ni + 1], buf[ni + 2], buf[ni + 3]) != color:
                            targets.append((x, y))
                            break
        for x, y in targets:
            self.set(x, y, color)

    def blit_cell(self, cell: "ArtCanvas", col: int, row: int) -> None:
        ox: int = col * cell.w
        oy: int = row * cell.h
        for y in range(cell.h):
            src: int = y * cell.w * 4
            dst: int = ((oy + y) * self.w + ox) * 4
            self.buf[dst : dst + cell.w * 4] = cell.buf[src : src + cell.w * 4]

    def overlay(self, other: "ArtCanvas") -> None:
        """Alpha-binary composite ``other`` onto ``self``."""
        for y in range(min(self.h, other.h)):
            for x in range(min(self.w, other.w)):
                c = other.get(x, y)
                if c[3] > 0:
                    self.set(x, y, c)
