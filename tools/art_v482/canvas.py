"""Core 32x32 painterly pixel-art canvas and hue-shifted material ramps for GNOL Legacy v4.8.2."""
import math
from PIL import Image

# 6-stop hue-shifted ramps: [0: outline, 1: deep_shadow, 2: shadow, 3: mid, 4: light, 5: specular]
PAL = {
    "wood":     [(36, 19, 14), (66, 36, 24), (108, 63, 37), (154, 99, 55), (201, 143, 85), (242, 198, 138)],
    "darkwood": [(26, 15, 13), (48, 28, 22), (76, 46, 33),  (110, 70, 46), (148, 101, 66), (190, 144, 102)],
    "leather":  [(31, 15, 12), (58, 28, 20), (94, 49, 31),  (138, 79, 48), (184, 122, 74), (227, 177, 126)],
    "copper":   [(45, 18, 16), (91, 37, 28), (145, 67, 38), (201, 110, 53),(240, 163, 94), (255, 225, 168)],
    "brass":    [(46, 24, 12), (92, 51, 20), (148, 92, 32), (204, 145, 48),(242, 196, 84), (255, 242, 173)],
    "iron":     [(25, 30, 46), (52, 61, 84), (88, 103, 130),(138, 155, 181),(197, 210, 227),(242, 247, 255)],
    "steel":    [(20, 26, 40), (44, 56, 78), (78, 96, 124), (126, 148, 176),(186, 208, 232),(245, 251, 255)],
    "gold":     [(51, 25, 12), (107, 55, 23),(168, 98, 28), (224, 155, 40),(255, 210, 87), (255, 247, 189)],
    "frost":    [(18, 35, 71), (28, 74, 133),(41, 128, 194),(76, 195, 240),(158, 240, 255),(240, 255, 255)],
    "ember":    [(41, 10, 18), (87, 19, 30), (153, 32, 36), (224, 72, 38), (255, 155, 56), (255, 243, 161)],
    "basalt":   [(17, 14, 26), (34, 29, 48), (58, 52, 76),  (88, 82, 110), (126, 120, 148),(172, 166, 194)],
    "astral":   [(29, 14, 59), (61, 30, 115),(107, 53, 184),(168, 94, 240),(227, 158, 255),(255, 240, 255)],
    "stone":    [(24, 24, 34), (50, 52, 66), (82, 85, 102), (118, 122, 140),(158, 163, 180),(206, 211, 224)],
    "leaf":     [(15, 36, 24), (26, 61, 36), (43, 102, 47), (75, 153, 56), (134, 204, 73), (216, 247, 139)],
    "emerald":  [(12, 36, 30), (20, 72, 56), (34, 122, 86), (58, 178, 118),(118, 232, 164),(214, 255, 226)],
    "ruby":     [(43, 7, 20),  (87, 13, 35), (150, 23, 53), (217, 43, 75), (255, 107, 125),(255, 209, 214)],
    "sapphire": [(11, 24, 59), (18, 44, 102),(27, 76, 163), (40, 130, 224),(100, 200, 255),(212, 245, 255)],
    "cloth":    [(26, 22, 34), (56, 48, 68), (94, 82, 108), (140, 126, 152),(188, 176, 196),(235, 228, 240)],
    "teal":     [(14, 34, 44), (26, 64, 80), (42, 104, 122),(66, 154, 170),(120, 208, 216),(206, 248, 248)],
    "cream":    [(54, 38, 28), (102, 74, 52),(152, 118, 84),(198, 166, 124),(232, 208, 168),(252, 242, 220)],
    "dirt":     [(30, 17, 14), (62, 35, 25), (96, 57, 38),  (132, 84, 55), (168, 116, 80), (206, 158, 118)],
    "slime":    [(14, 46, 42), (26, 92, 82), (48, 152, 130),(88, 212, 178),(156, 246, 216),(230, 255, 245)],
}


def rgba(rgb, a=255):
    return (rgb[0], rgb[1], rgb[2], a)


def sel_out_color(rgb):
    """Compute a dark hue-shifted selective outline color from an adjacent pixel."""
    r, g, b = rgb[0], rgb[1], rgb[2]
    # Darken strongly and shift slightly cool/deep purple-brown
    nr = max(14, int(r * 0.24 + 8))
    ng = max(10, int(g * 0.20 + 5))
    nb = max(16, int(b * 0.28 + 12))
    return (nr, ng, nb, 255)


class PixelCanvas:
    def __init__(self, w=32, h=32):
        self.w = w
        self.h = h
        self.grid = [[None for _ in range(w)] for _ in range(h)]
        self.mat = [[None for _ in range(w)] for _ in range(h)]

    def in_bounds(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def px(self, x, y, col, mat_name=None):
        ix, iy = int(round(x)), int(round(y))
        if self.in_bounds(ix, iy):
            if len(col) == 3:
                col = (col[0], col[1], col[2], 255)
            self.grid[iy][ix] = col
            if mat_name is not None:
                self.mat[iy][ix] = mat_name

    def get(self, x, y):
        if self.in_bounds(x, y):
            return self.grid[y][x]
        return None

    def clear_px(self, x, y):
        ix, iy = int(round(x)), int(round(y))
        if self.in_bounds(ix, iy):
            self.grid[iy][ix] = None
            self.mat[iy][ix] = None

    def ramp(self, name, idx):
        return PAL[name][max(0, min(5, idx))]

    def line(self, x0, y0, x1, y1, col, mat_name=None):
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx, dy = abs(x1 - x0), abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx - dy
        while True:
            self.px(x0, y0, col, mat_name)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 > -dy:
                err -= dy
                x0 += sx
            if e2 < dx:
                err += dx
                y0 += sy

    def thick_line(self, x0, y0, x1, y1, radius, col, mat_name=None):
        steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2.5))
        for i in range(steps + 1):
            t = i / steps
            cx = x0 + (x1 - x0) * t
            cy = y0 + (y1 - y0) * t
            self.circle(cx, cy, radius, col, mat_name)

    def circle(self, cx, cy, r, col, mat_name=None):
        r2 = r * r
        for y in range(int(math.floor(cy - r)), int(math.ceil(cy + r)) + 1):
            for x in range(int(math.floor(cx - r)), int(math.ceil(cx + r)) + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r2 + 0.15:
                    self.px(x, y, col, mat_name)

    def ellipse(self, cx, cy, rx, ry, col, mat_name=None):
        if rx <= 0 or ry <= 0:
            return
        for y in range(int(math.floor(cy - ry)), int(math.ceil(cy + ry)) + 1):
            for x in range(int(math.floor(cx - rx)), int(math.ceil(cx + rx)) + 1):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.04:
                    self.px(x, y, col, mat_name)

    def rect(self, x0, y0, x1, y1, col, mat_name=None):
        for y in range(int(round(y0)), int(round(y1)) + 1):
            for x in range(int(round(x0)), int(round(x1)) + 1):
                self.px(x, y, col, mat_name)

    def poly(self, pts, col, mat_name=None):
        if len(pts) < 3:
            return
        ys = [p[1] for p in pts]
        xs = [p[0] for p in pts]
        min_y, max_y = max(0, int(math.floor(min(ys)))), min(self.h - 1, int(math.ceil(max(ys))))
        min_x, max_x = max(0, int(math.floor(min(xs)))), min(self.w - 1, int(math.ceil(max(xs))))
        n = len(pts)
        for y in range(min_y, max_y + 1):
            for x in range(min_x, max_x + 1):
                px_c, py_c = x + 0.01, y + 0.01
                inside = False
                j = n - 1
                for i in range(n):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if ((yi > py_c) != (yj > py_c)) and (px_c < (xj - xi) * (py_c - yi) / (yj - yi + 1e-9) + xi):
                        inside = not inside
                    j = i
                if inside:
                    self.px(x, y, col, mat_name)

    def bezier(self, p0, p1, p2, col, radius=0.6, mat_name=None, steps=32):
        for i in range(steps + 1):
            t = i / steps
            u = 1.0 - t
            x = u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0]
            y = u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]
            if radius <= 0.65:
                self.px(x, y, col, mat_name)
            else:
                self.circle(x, y, radius, col, mat_name)

    def shade_material(self, mat_name, light_dir=(-0.7, -0.7), spec_thresh=0.72, dither=False):
        """Apply top-left directional bevel shading to all pixels tagged with mat_name."""
        coords = [(x, y) for y in range(self.h) for x in range(self.w) if self.mat[y][x] == mat_name]
        if not coords:
            return
        pset = set(coords)
        xs = [c[0] for c in coords]
        ys = [c[1] for c in coords]
        cx = sum(xs) / len(xs)
        cy = sum(ys) / len(ys)
        span = max(2.0, math.hypot(max(xs) - min(xs), max(ys) - min(ys)) * 0.55)
        ramp = PAL[mat_name]
        for (x, y) in coords:
            # Local normal from missing neighbors
            nx, ny = 0.0, 0.0
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1)]:
                if (x + dx, y + dy) not in pset:
                    nx += dx
                    ny += dy
            nlen = math.hypot(nx, ny)
            edge_dot = 0.0
            if nlen > 0.01:
                edge_dot = (nx / nlen) * light_dir[0] + (ny / nlen) * light_dir[1]
            # Global directional gradient
            grad = ((x - cx) * light_dir[0] + (y - cy) * light_dir[1]) / span
            score = 0.52 + grad * 0.42 + edge_dot * 0.36
            if dither and ((x + y) % 2 == 0):
                score += 0.06
            # Check if bottom-right edge (shadow rim)
            if (x + 1, y) not in pset and (x, y + 1) not in pset:
                score -= 0.25
            if (x - 1, y) not in pset and (x, y - 1) not in pset:
                score += 0.22
            if score >= spec_thresh:
                idx = 5
            elif score >= 0.56:
                idx = 4
            elif score >= 0.36:
                idx = 3
            elif score >= 0.20:
                idx = 2
            else:
                idx = 1
            self.grid[y][x] = rgba(ramp[idx])

    def apply_sel_out(self, corners=False):
        """Add crisp 1px selective colored outline around all opaque pixels."""
        to_draw = []
        dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)]
        if corners:
            dirs += [(-1, -1), (1, -1), (-1, 1), (1, 1)]
        for y in range(self.h):
            for x in range(self.w):
                if self.grid[y][x] is not None:
                    continue
                adj_cols = []
                adj_mats = []
                for dx, dy in dirs:
                    nx, ny = x + dx, y + dy
                    if self.in_bounds(nx, ny) and self.grid[ny][nx] is not None:
                        adj_cols.append(self.grid[ny][nx])
                        if self.mat[ny][nx] in PAL:
                            adj_mats.append(self.mat[ny][nx])
                if adj_cols:
                    if adj_mats:
                        c = rgba(PAL[adj_mats[0]][0])
                    else:
                        c = sel_out_color(adj_cols[0])
                    to_draw.append((x, y, c))
        for x, y, c in to_draw:
            self.grid[y][x] = c

    def add_glow(self, cx, cy, r, rgb, max_alpha=95):
        """Soft pixel-art outer aura strictly on empty pixels (for magical/astral/ember relics)."""
        for y in range(self.h):
            for x in range(self.w):
                if self.grid[y][x] is not None:
                    continue
                d = math.hypot(x - cx, y - cy)
                if d <= r:
                    a = int(max_alpha * (1.0 - d / r) ** 1.5)
                    if a >= 18:
                        self.grid[y][x] = (rgb[0], rgb[1], rgb[2], a)

    def add_sparkle(self, x, y, col=(255, 252, 224, 255), arms=1):
        self.px(x, y, col)
        if arms >= 1:
            dim = (col[0], col[1], col[2], 180)
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                if self.in_bounds(x + dx, y + dy) and self.grid[y + dy][x + dx] is None:
                    self.px(x + dx, y + dy, dim)

    def to_image(self):
        img = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        pxs = img.load()
        for y in range(self.h):
            for x in range(self.w):
                if self.grid[y][x] is not None:
                    pxs[x, y] = self.grid[y][x]
        return img

    def save(self, path):
        self.to_image().save(path)
