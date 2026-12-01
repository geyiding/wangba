#!/usr/bin/env python3
"""
网吧搬砖模拟器 · 美术定调素材管线
=====================================

用体素搭场景，再用"一体素 = 一像素"的 2:1 等距投影渲染成像素画：
  * 逐像素光照：环境光 + 点光源（屏幕、霓虹、吊灯、冰箱、路灯）+ AO + 少量硬阴影
  * 结果映射到手工调色板（OKLab 最近色 + 4x4 Bayer 有序抖动），保证全场景色彩统一
  * 多帧渲染后自动比对差异区域，导出动画切片；静态部分合成一张背景
  * 自发光像素生成量化抖动的辉光层（引擎里叠加混合）

输出：
  assets/Textures/wangba/*.png      引擎素材
  scripts/wangba/ArtManifest.lua    素材清单（位置、帧数、发射点）
  docs/art/preview.png              合成预览（仅供查看美术方向）

运行：python3 art/build_art.py
"""
import os, math, json
import numpy as np
from PIL import Image, ImageFont, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_TEX = os.path.join(ROOT, "assets", "Textures", "wangba")
OUT_LUA = os.path.join(ROOT, "scripts", "wangba", "ArtManifest.lua")
OUT_DOC = os.path.join(ROOT, "docs", "art")
FONT = os.path.join(ROOT, "art", "fonts", "fusion-pixel-full.ttf")
TEX_PREFIX = "Textures/wangba/"
rng = np.random.default_rng(7)

# =====================================================================
# 调色板（深夜霓虹）。所有输出像素都落在这些颜色上。
# =====================================================================
PAL_HEX = """
07060d 0c0a17 120f22 19152e 211b3b 2a2249 352b58 433668 54447a 6a5a92 8878ae
0b1224 101a33 172645 1a2a40 24384f 30485e 3e5a70 506e82 6a8a9a 8eaab4
0e2a33 12404a 17575f 1f7276 2a9290 3eb4a6 62d4bc 98ecd4 d0fff0
1a2a66 243f8c 3460b4 4a84d8 72a8f0 a8ccff
2a0c2c 42123f 5e1854 7e1f66 a42876 cc3784 ee5294 ff86b4 ffc0d8
2c170f 47241a 663524 884a2c ad6430 d4843a f2a94a ffd27e fff2c8
3c0e18 5e1526 881d32 b22a3e d8444e
4c2e26 76483a a26a52 ca8e6a eab68c
0f2c1c 1a4628 2a6636 46944a 7ec86a c4f09a
6c5218 a27e24 d8ac3a f8de7c
5c2610 8c3c16 c6581e f27c2c ffaa62
1c1c26 2a2a38 3c3c4e 525266 6e6e84 9292a8 bcbccc e6e6f0 ffffff
""".split()
PAL = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in PAL_HEX], np.float32) / 255.0


def srgb_to_oklab(c):
    c = np.clip(c, 0, 1)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    l = 0.4122214708 * lin[..., 0] + 0.5363325363 * lin[..., 1] + 0.0514459929 * lin[..., 2]
    m = 0.2119034982 * lin[..., 0] + 0.6806995451 * lin[..., 1] + 0.1073969566 * lin[..., 2]
    s = 0.0883024619 * lin[..., 0] + 0.2817188376 * lin[..., 1] + 0.6299787005 * lin[..., 2]
    l, m, s = np.cbrt(l), np.cbrt(m), np.cbrt(s)
    return np.stack([0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                     1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                     0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s], -1)


PAL_LAB = srgb_to_oklab(PAL)
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) + 0.5) / 16.0


def to_palette(rgb, sx, sy, dither=None):
    """rgb: (N,3) 0..1；sx,sy: 屏幕坐标（保证跨图块抖动纹理对齐）；dither: (N,) bool。返回调色板索引。"""
    out = np.empty(len(rgb), np.int32)
    CH = 60000
    for a in range(0, len(rgb), CH):
        lab = srgb_to_oklab(rgb[a:a + CH])
        d = ((lab[:, None, :] - PAL_LAB[None, :, :]) ** 2).sum(-1)
        i1 = d.argmin(1)
        d1 = d[np.arange(len(d)), i1]
        d[np.arange(len(d)), i1] = 1e9
        i2 = d.argmin(1)
        d2 = d[np.arange(len(d)), i2]
        t = np.sqrt(d1) / (np.sqrt(d1) + np.sqrt(d2) + 1e-9)          # 0..0.5
        t = np.clip((t - 0.14) / 0.36, 0, 1) * 0.5
        thr = BAYER[sy[a:a + CH] % 4, sx[a:a + CH] % 4]
        use2 = thr < t
        if dither is not None:
            use2 &= dither[a:a + CH]
        out[a:a + CH] = np.where(use2, i2, i1)
    return out


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


# =====================================================================
# 像素字体位图（招牌、价目牌用）
# =====================================================================
_font_cache = {}


def text_bitmap(text, size=12):
    if size not in _font_cache:
        _font_cache[size] = ImageFont.truetype(FONT, size)
    f = _font_cache[size]
    w = int(f.getlength(text)) + 2
    img = Image.new("L", (w, size + 4), 0)
    d = ImageDraw.Draw(img)
    d.fontmode = "1"
    d.text((0, 0), text, font=f, fill=255)
    a = np.array(img) > 127
    ys, xs = np.nonzero(a)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


# =====================================================================
# 体素世界
# =====================================================================
X0, X1, Y0, Y1, Z0, Z1 = -10, 226, -12, 230, -16, 116
SX, SY, SZ = X1 - X0, Y1 - Y0, Z1 - Z0
OBJ_CHAR = 1


class World:
    def __init__(self):
        self.occ = np.zeros((SX, SY, SZ), bool)
        self.alb = np.zeros((SX, SY, SZ, 3), np.float16)
        self.emi = np.zeros((SX, SY, SZ, 3), np.float16)
        self.zoff = 0
        self.obj = np.zeros((SX, SY, SZ), np.uint8)
        self.wet = np.zeros((SX, SY, SZ), np.uint8)    # 1 = 湿地面（反光）
        self.flat = np.zeros((SX, SY, SZ), bool)       # 自发光像素：不抖动
        self.hid = np.zeros((SX, SY, SZ), bool)        # 隐藏体素：不画出来，但参与 AO / 阴影
        self.hidden = False

    @staticmethod
    def sl(x0, x1, y0, y1, z0, z1):
        return (slice(x0 - X0, x1 - X0), slice(y0 - Y0, y1 - Y0), slice(z0 - Z0, z1 - Z0))

    @staticmethod
    def grid(x0, x1, y0, y1, z0, z1):
        return np.meshgrid(np.arange(x0, x1), np.arange(y0, y1), np.arange(z0, z1), indexing="ij")

    def box(self, x0, x1, y0, y1, z0, z1, col, emi=None, obj=0, wet=0, noise=0.0):
        z0 += self.zoff
        z1 += self.zoff
        if x1 <= x0 or y1 <= y0 or z1 <= z0:
            return
        s = self.sl(x0, x1, y0, y1, z0, z1)
        self.occ[s] = True
        self.hid[s] = self.hidden
        self.obj[s] = obj
        self.wet[s] = wet
        if callable(col):
            X, Y, Z = self.grid(x0, x1, y0, y1, z0, z1)
            self.alb[s] = col(X, Y, Z)
        else:
            c = hexc(col) if isinstance(col, str) else np.asarray(col, np.float32)
            a = np.broadcast_to(c, self.alb[s].shape).copy()
            if noise:
                X, Y, Z = self.grid(x0, x1, y0, y1, z0, z1)
                n = (hash3(X, Y, Z) - 0.5) * noise
                a = a * (1 + n[..., None])
            self.alb[s] = a
        if emi is None:
            self.emi[s] = 0
            self.flat[s] = False
        else:
            if callable(emi):
                X, Y, Z = self.grid(x0, x1, y0, y1, z0, z1)
                e = emi(X, Y, Z)
            else:
                e = np.broadcast_to(hexc(emi) if isinstance(emi, str) else np.asarray(emi, np.float32), self.emi[s].shape)
            self.emi[s] = e
            self.flat[s] = e.max(-1) > 0.02

    def clear(self, x0, x1, y0, y1, z0, z1):
        s = self.sl(x0, x1, y0, y1, z0 + self.zoff, z1 + self.zoff)
        self.occ[s] = False
        self.emi[s] = 0
        self.flat[s] = False
        self.obj[s] = 0

    def paint_emi_face_y(self, x0, z0, y, bitmap, color, scale=1, bg=None):
        """在 +y 朝向的面上（固定 y）画位图，bitmap[row, col]，row 0 在上。"""
        h, w = bitmap.shape
        for r in range(h):
            for c in range(w):
                on = bitmap[r, c]
                if not on and bg is None:
                    continue
                xx = x0 + c * scale
                zz = z0 + (h - 1 - r) * scale
                self.box(xx, xx + scale, y, y + 1, zz, zz + scale, "#101018",
                         emi=color if on else bg)

    def paint_emi_face_x(self, y0, z0, x, bitmap, color, scale=1):
        """在 +x 朝向的面上（固定 x）画位图；位图从左到右对应 y 递减（从观察者看）。"""
        h, w = bitmap.shape
        for r in range(h):
            for c in range(w):
                if not bitmap[r, c]:
                    continue
                yy = y0 - c * scale
                zz = z0 + (h - 1 - r) * scale
                self.box(x, x + 1, yy - scale + 1, yy + 1, zz, zz + scale, "#101018", emi=color)


def hash3(x, y, z):
    v = (np.asarray(x, np.int64) * 73856093) ^ (np.asarray(y, np.int64) * 19349663) ^ (np.asarray(z, np.int64) * 83492791)
    v = (v ^ (v >> 13)) * 1274126177
    return ((v ^ (v >> 16)) & 0xFFFF).astype(np.float32) / 65535.0


# =====================================================================
# 场景参数
# =====================================================================
RX, RY, WALL_H = 192, 160, 72        # 房间尺寸（体素）
ROWS = [8, 54, 100]                    # 三排机位的桌子后沿 y
ST_W = 22                              # 机位宽度
ST_X = [8 + i * ST_W for i in range(5)]

# 机位分配：(排, 列) -> 角色/屏幕内容
SEATS = {
    (0, 0): dict(who="sleeper", screen="video"),
    (0, 1): None,
    (0, 2): dict(who="yellow", screen="fps"),
    (0, 3): dict(who="smoker", screen="dungeon"),
    (0, 4): None,
    (1, 0): dict(who="headset", screen="moba"),
    (1, 1): dict(who="vest", screen="fps"),
    (1, 2): None,
    (1, 3): dict(who="headset2", screen="moba"),
    (1, 4): dict(who="hoodup", screen="chat"),
    (2, 0): None,
    (2, 1): dict(who="player", screen="dungeon"),
    (2, 2): dict(who="glasses", screen="video"),
    (2, 3): None,
    (2, 4): dict(who="smoker2", screen="dungeon"),
}
SCREEN_COL = {"video": "#72a8f0", "fps": "#7ec86a", "dungeon": "#f2a94a", "moba": "#3eb4a6", "chat": "#e6e6f0",
              "login": "#4a84d8"}

CHAR_STYLE = {
    "player": dict(top="#f27c2c", top2="#c6581e", hair="#120f22", skin="#ca8e6a", spiky=True, hood=True),
    "sleeper": dict(top="#3c3c4e", top2="#2a2a38", hair="#19152e", skin="#a26a52", pose="sleep"),
    "yellow": dict(top="#1c1c26", top2="#0c0a17", hair="#d8ac3a", skin="#ca8e6a", spiky=True),
    "smoker": dict(top="#24384f", top2="#172645", hair="#120f22", skin="#a26a52", smoke=True),
    "headset": dict(top="#5e1854", top2="#42123f", hair="#120f22", skin="#ca8e6a", headset=True),
    "vest": dict(top="#e6e6f0", top2="#9292a8", hair="#2c170f", skin="#ca8e6a", arms_skin=True),
    "headset2": dict(top="#1f7276", top2="#17575f", hair="#47241a", skin="#eab68c", headset=True),
    "hoodup": dict(top="#3c3c4e", top2="#2a2a38", hair="#120f22", skin="#a26a52", hoodup=True),
    "glasses": dict(top="#2a6636", top2="#1a4628", hair="#19152e", skin="#eab68c"),
    "smoker2": dict(top="#881d32", top2="#5e1526", hair="#6c5218", skin="#a26a52", smoke=True, spiky=True),
}


# =====================================================================
# 屏幕内容（自发光小画面，w×h，按帧变化）
# =====================================================================
def screen_image(kind, w, h, f, seed):
    img = np.zeros((h, w, 3), np.float32)
    r = np.random.default_rng(seed * 31 + 5)
    if kind == "dungeon":
        img[:] = hexc("#2c170f")
        img[h - 3:] = hexc("#663524")
        img[h - 3, :] = hexc("#ad6430")
        for i in range(0, w, 4):
            img[1:3, i] = hexc("#47241a")
        hx = (2 + f * 2 + seed) % (w - 3)
        img[h - 6:h - 3, hx] = hexc("#ffd27e")
        img[h - 5, hx + 1] = hexc("#e6e6f0")
        ex = (w - 3 - f) % (w - 2)
        img[h - 5:h - 3, ex:ex + 2] = hexc("#d8444e")
        if f % 2 == 0:
            img[2 + (f % 3), (hx + 3) % w] = hexc("#fff2c8")
        img[0, 1:5] = hexc("#d8444e")
        img[0, 6:9] = hexc("#4a84d8")
    elif kind == "fps":
        img[:] = hexc("#24384f")
        img[h // 2:] = hexc("#30485e")
        img[h // 2 + 2:] = hexc("#1a4628")
        img[2:h // 2 + 1, 2:4] = hexc("#172645")
        img[1:h // 2 + 1, w - 5:w - 2] = hexc("#172645")
        cx, cy = w // 2, h // 2
        img[cy, cx - 2:cx + 3] = hexc("#ffffff")
        img[cy - 1:cy + 2, cx] = hexc("#ffffff")
        if f == 1:
            img[cy + 2:cy + 4, cx + 2:cx + 4] = hexc("#ffd27e")
        img[h - 2:, w - 6:w - 1] = hexc("#2a2a38")
        img[h - 2, 1:4] = hexc("#d8444e")
    elif kind == "moba":
        img[:] = hexc("#0e2a33")
        for i in range(w):
            j = h - 1 - int(i * (h - 1) / (w - 1))
            img[j, i] = hexc("#2a9290")
        img[h - 2:, :3] = hexc("#3460b4")
        img[:2, w - 3:] = hexc("#b22a3e")
        img[min(h - 2, 6 - f % 3 + 2), 3 + f] = hexc("#72a8f0")
        img[2 + f % 2, w - 5 - f] = hexc("#ee5294")
        img[h - 1, :] = hexc("#172645")
    elif kind == "video":
        cols = ["#4a84d8", "#cc3784", "#2a9290", "#d4843a"]
        img[:] = hexc(cols[(f + seed) % 4]) * 0.8
        img[h - 2, 1:w - 1] = hexc("#2a2a38")
        img[h - 2, 1:1 + (f + 2) * (w - 2) // 6] = hexc("#ee5294")
        img[2:5, w // 2 - 2:w // 2 + 2] = hexc("#e6e6f0") * (0.9 if f % 2 else 0.7)
    elif kind == "chat":
        img[:] = hexc("#bcbccc")
        img[:, :3] = hexc("#2a2a38")
        for k in range(3):
            y = 1 + k * 3
            L = 4 + ((k + f + seed) * 3) % (w - 8)
            img[y, 5:5 + L] = hexc("#46944a") if k % 2 else hexc("#ffffff")
        img[h - 2, 4:w - 1] = hexc("#ffffff")
    else:  # login
        img[:] = hexc("#1a2a66")
        img[h // 2 - 1:h // 2 + 2, w // 2 - 4:w // 2 + 4] = hexc("#a8ccff")
        img[h - 2, w // 2 - 1 + (f % 2)] = hexc("#ffffff")
    return img


# =====================================================================
# 场景搭建
# =====================================================================
def build(frame):
    W = World()
    F = frame
    emitters = {"smoke": [], "steam": [], "player": None, "sign": None}

    # ---------- 街道 / 人行道 / 楼板 ----------
    def road_col(X, Y, Z):
        c = np.broadcast_to(hexc("#1c1c26"), X.shape + (3,)).copy()
        n = hash3(X // 2, Y // 2, Z)
        c *= (0.85 + 0.3 * n)[..., None]
        lane = ((X // 10) % 2 == 0) & (np.abs(Y - 204) < 1)
        c[lane] = hexc("#bcbccc")
        return c

    W.box(X0, X1, RY + 22, Y1, -16, -12, road_col, wet=1)
    W.box(RX + 16, X1, Y0, RY + 22, -16, -12, road_col, wet=1)

    def walk_col(X, Y, Z):
        c = np.broadcast_to(hexc("#3c3c4e"), X.shape + (3,)).copy()
        grout = ((X % 8) == 0) | ((Y % 8) == 0)
        c[grout] *= 0.7
        c *= (0.9 + 0.2 * hash3(X // 8, Y // 8, 1))[..., None]
        return c

    W.box(-6, RX + 16, RY, RY + 22, -12, -8, walk_col, wet=1)
    W.box(RX, RX + 16, -6, RY, -12, -8, walk_col, wet=1)
    W.box(-6, RX + 16, RY + 20, RY + 22, -12, -7, "#525266")      # 路沿
    W.box(RX + 14, RX + 16, -6, RY + 22, -12, -7, "#525266")

    # 楼板（剖切面能看到厚度）
    def slab_col(X, Y, Z):
        c = np.broadcast_to(hexc("#3c3c4e"), X.shape + (3,)).copy()
        c[Z == -1] = hexc("#6e6e84")
        c *= (0.92 + 0.16 * hash3(X, Y, Z))[..., None]
        return c

    W.box(-6, RX, -6, RY, -12, 0, slab_col)

    # ---------- 地板：廉价瓷砖 ----------
    def floor_col(X, Y, Z):
        t = 16
        c = np.broadcast_to(hexc("#7a8ea0"), X.shape + (3,)).copy()
        chk = ((X // t + Y // t) % 2) == 0
        c[chk] = hexc("#64788c")
        dirt = hash3(X // t, Y // t, 3)
        c *= (0.82 + 0.18 * dirt)[..., None]
        grout = ((X % t) == 0) | ((Y % t) == 0)
        c[grout] = hexc("#3e5a70")
        speck = hash3(X, Y, 9) > 0.985
        c[speck] *= 0.75
        return c

    W.box(0, RX, 0, RY, -1, 0, floor_col)

    # ---------- 墙（后墙 y<0，左墙 x<0） ----------
    def wall_col(X, Y, Z):
        c = np.broadcast_to(hexc("#433668"), X.shape + (3,)).copy()
        low = Z < 18
        c[low] = hexc("#2a2249")
        c[Z == 18] = hexc("#6a5a92")
        c *= (0.94 + 0.12 * hash3(X // 3, Y // 3, Z // 3))[..., None]
        return c

    W.box(-6, RX, -6, 0, -1, WALL_H, wall_col)
    W.box(-6, 0, -6, RY, -1, WALL_H, wall_col)
    W.box(-6, RX, -6, 0, WALL_H, WALL_H + 2, "#6e6e84")            # 墙顶压顶
    W.box(-6, 0, -6, RY, WALL_H, WALL_H + 2, "#6e6e84")
    # 踢脚线
    W.box(0, RX, 0, 1, 0, 3, "#19152e")
    W.box(0, 1, 0, RY, 0, 3, "#19152e")

    # ---------- 后墙：窗户（雨夜城市） ----------
    wx0, wx1, wz0, wz1 = 22, 78, 28, 58
    W.clear(wx0, wx1, -6, 0, wz0, wz1)
    win = night_window(wx1 - wx0, wz1 - wz0, F)
    for i in range(wx1 - wx0):
        for k in range(wz1 - wz0):
            W.box(wx0 + i, wx0 + i + 1, -3, -2, wz1 - 1 - k, wz1 - k, "#101018", emi=win[k, i])
    W.box(wx0 - 2, wx1 + 2, -1, 1, wz0 - 2, wz0, "#8878ae")          # 窗台
    W.box(wx0 - 2, wx0, -2, 0, wz0, wz1, "#2a2249")
    W.box(wx1, wx1 + 2, -2, 0, wz0, wz1, "#2a2249")
    W.box(wx0, wx1, -2, 0, wz1, wz1 + 2, "#2a2249")
    W.box(wx0 + (wx1 - wx0) // 2, wx0 + (wx1 - wx0) // 2 + 1, -2, -1, wz0, wz1, "#211b3b")
    # 空调挂机
    W.box(28, 72, 0, 7, 61, 69, "#bcbccc")
    W.box(30, 70, 7, 8, 61, 63, "#6e6e84")
    W.box(64, 67, 7, 8, 66, 67, "#7ec86a", emi="#7ec86a")

    # 海报
    poster(W, 86, 106, 30, 54, "a")
    poster(W, 110, 126, 34, 52, "b")

    # 室内霓虹：电竞区箭头（后墙右段）
    neon_bmp = text_bitmap("电竞区", 12)
    W.paint_emi_face_y(88, 57, 0, neon_bmp, "#62d4bc")

    # ---------- 后墙：价目 LED 屏 + 泡面货架 + 冰箱 ----------
    W.box(124, 188, 0, 2, 50, 66, "#0c0a17")
    W.box(124, 188, 0, 2, 66, 67, "#3c3c4e")
    W.box(124, 188, 0, 2, 49, 50, "#3c3c4e")
    led = text_bitmap("包夜18元", 12)
    W.paint_emi_face_y(129, 52, 2, led, "#d8444e")
    emitters["led"] = (124, 188, 50, 66)

    for i in range(3):                                   # 货架板
        W.box(120, 150, 0, 7, 30 + i * 9, 31 + i * 9, "#525266")
        for j in range(5):                               # 泡面桶
            cx = 122 + j * 6
            cols = ["#d8444e", "#f2a94a", "#cc3784", "#d8444e", "#46944a"]
            W.box(cx, cx + 4, 1, 5, 31 + i * 9, 36 + i * 9, cols[(i + j) % 5])
            W.box(cx, cx + 4, 1, 5, 35 + i * 9, 36 + i * 9, "#e6e6f0")

    # 冰箱
    W.box(152, 186, 0, 10, 0, 48, "#3c3c4e")
    W.box(153, 185, 10, 11, 2, 46, "#101018")

    def fridge_emi(X, Y, Z):
        e = np.broadcast_to(hexc("#62d4bc") * 0.38, X.shape + (3,)).copy()
        shelf = (Z - 2) % 11 == 0
        e[shelf] = hexc("#bcbccc") * 0.6
        canz = ((Z - 2) % 11 >= 2) & ((Z - 2) % 11 <= 6)
        cans = ["#d8444e", "#3460b4", "#46944a", "#f2a94a", "#ee5294"]
        for k, cc in enumerate(cans):
            m = canz & (((X - 154) // 3) % 5 == k) & ((X - 154) % 3 != 2)
            e[m] = hexc(cc) * 0.75
        e[(X - 153) % 16 == 15] = hexc("#2a2a38") * 0.3
        return e

    W.box(154, 184, 10, 11, 3, 45, "#101018", emi=fridge_emi)
    W.box(152, 186, 0, 10, 48, 50, "#e6e6f0")

    # ---------- 左墙：包间门 + 灯箱 + 售货机 + 饮水机 ----------
    for di, (ya, yb) in enumerate([(16, 40), (50, 74)]):
        W.box(0, 2, ya, yb, 0, 42, "#211b3b")            # 门框
        W.box(1, 3, ya + 2, yb - 2, 0, 40, "#352b58")    # 门板
        W.box(3, 4, ya + 4, yb - 4, 24, 32, "#101018", emi="#f2a94a" if di == 0 else "#d4843a")
        W.box(3, 4, ya + 3, ya + 5, 14, 18, "#d8ac3a")   # 把手
        W.box(3, 4, ya + 8, yb - 8, 34, 37, "#9292a8")   # 门牌
        W.paint_emi_face_x(yb - 10, 34, 4, text_bitmap(str(di + 1), 8)[:, :], "#ffd27e")
    W.box(0, 3, 14, 76, 46, 60, "#120f22")
    W.paint_emi_face_x(60, 47, 3, text_bitmap("包间", 12), "#ffd27e", scale=1)
    W.box(0, 3, 14, 76, 60, 61, "#433668")

    # 售货机
    W.box(0, 14, 88, 108, 0, 46, "#881d32")
    W.box(14, 15, 90, 106, 18, 44, "#101018")

    def vend_emi(X, Y, Z):
        e = np.broadcast_to(hexc("#4a84d8") * 0.35, X.shape + (3,)).copy()
        rows = ((Z - 18) % 7) < 4
        cols = ["#d8444e", "#f2a94a", "#46944a", "#ee5294", "#3460b4"]
        for k, cc in enumerate(cols):
            e[rows & (((Y - 90) // 3) % 5 == k)] = hexc(cc) * 0.7
        e[(Z - 18) % 7 == 6] = hexc("#e6e6f0") * 0.6
        return e

    W.box(14, 15, 91, 105, 19, 43, "#101018", emi=vend_emi)
    W.box(14, 15, 92, 96, 6, 10, "#101018")
    # 饮水机
    W.box(0, 8, 114, 122, 0, 26, "#e6e6f0")
    W.box(1, 7, 115, 121, 26, 36, "#72a8f0", emi=lambda X, Y, Z: np.broadcast_to(hexc("#4a84d8") * 0.35, X.shape + (3,)))
    W.box(8, 9, 116, 118, 18, 20, "#d8444e")
    # 灭火器 + 禁烟标识
    W.box(0, 3, 128, 131, 0, 9, "#d8444e")
    W.box(0, 1, 126, 136, 26, 34, "#e6e6f0")
    W.box(1, 2, 128, 134, 28, 32, "#d8444e")
    # 左墙海报
    poster(W, 0, 0, 0, 0, "c", face="x", ya=150, yb=134, za=28, zb=50)

    # ---------- 吧台（L 形） ----------
    def counter_col(X, Y, Z):
        c = np.broadcast_to(hexc("#352b58"), X.shape + (3,)).copy()
        c[(X % 6 == 0) & (Z < 20)] = hexc("#2a2249")
        c[Z >= 20] = hexc("#54447a")
        return c

    W.box(136, 188, 44, 54, 0, 22, counter_col)
    W.box(136, 146, 14, 54, 0, 22, counter_col)
    W.box(134, 190, 42, 56, 22, 24, "#8878ae")           # 台面
    W.box(134, 148, 12, 56, 22, 24, "#8878ae")
    W.box(136, 188, 54, 55, 4, 6, "#ee5294", emi="#ee5294")   # 吧台灯带
    # 收银电脑 + 小票机 + 泡面
    W.box(150, 162, 44, 46, 24, 33, "#120f22")
    W.box(151, 161, 46, 47, 25, 32, "#101018", emi=lambda X, Y, Z: np.broadcast_to(hexc("#7ec86a") * 0.8, X.shape + (3,)))
    W.box(168, 174, 46, 52, 24, 28, "#bcbccc")
    W.box(178, 182, 46, 50, 24, 29, "#d8444e")
    W.box(178, 182, 46, 50, 28, 29, "#e6e6f0")
    # 吊灯
    for lx in (152, 176):
        W.box(lx, lx + 1, 48, 49, 54, WALL_H + 30, "#1c1c26")
        W.box(lx - 3, lx + 4, 45, 52, 52, 55, "#1c1c26")
        W.box(lx - 2, lx + 3, 46, 51, 51, 52, "#101018", emi="#ffd27e")

    # 网管
    character(W, 162, 32, "staff", F, standing=True)

    # ---------- 机位 ----------
    for (r, c), info in SEATS.items():
        station(W, r, c, info, F, emitters)

    # 前区：塑料凳 + 垃圾桶 + 绿植
    W.box(150, 160, 120, 130, 0, 12, "#1f7276")
    W.box(150, 160, 120, 130, 11, 12, "#2a9290")
    W.box(164, 172, 136, 144, 0, 12, "#1f7276")
    W.box(164, 172, 136, 144, 11, 12, "#2a9290")
    W.box(124, 132, 140, 148, 0, 12, "#3c3c4e")
    W.box(125, 131, 141, 147, 11, 13, "#7ec86a")       # 塑料袋
    W.box(180, 188, 92, 100, 0, 8, "#663524")
    for k in range(9):
        a = k * 0.7
        lx = int(184 + math.cos(a) * (2 + k % 3))
        ly = int(96 + math.sin(a) * (2 + k % 3))
        W.box(lx, lx + 2, ly, ly + 2, 8 + k * 2, 11 + k * 2, "#2a6636" if k % 2 else "#46944a")

    # ---------- 楼顶霓虹招牌 ----------
    W.box(40, 41, -4, -2, WALL_H + 2, WALL_H + 8, "#3c3c4e")
    W.box(146, 147, -4, -2, WALL_H + 2, WALL_H + 8, "#3c3c4e")
    W.box(34, 152, -6, -2, WALL_H + 8, WALL_H + 38, "#0c0a17")
    W.box(34, 152, -6, -2, WALL_H + 8, WALL_H + 9, "#cc3784", emi="#cc3784")
    W.box(34, 152, -6, -2, WALL_H + 37, WALL_H + 38, "#cc3784", emi="#cc3784")
    W.box(34, 35, -6, -2, WALL_H + 8, WALL_H + 38, "#cc3784", emi="#cc3784")
    W.box(151, 152, -6, -2, WALL_H + 8, WALL_H + 38, "#cc3784", emi="#cc3784")
    sign = text_bitmap("极速网吧", 12)
    sign_on = np.ones(sign.shape[1], bool)
    if F == 3:                                           # 第 4 帧："吧"字闪灭
        sign_on[sign.shape[1] * 3 // 4:] = False
    bmp = sign.copy()
    bmp[:, ~sign_on] = False
    W.paint_emi_face_y(42, WALL_H + 12, -2, bmp, "#ff86b4", scale=2)
    dim = sign.copy()
    dim[:, sign_on] = False
    W.paint_emi_face_y(42, WALL_H + 12, -2, dim, "#42123f", scale=2)
    h24 = text_bitmap("24H", 8)
    W.box(156, 176, -6, -2, WALL_H + 8, WALL_H + 22, "#0c0a17")
    W.paint_emi_face_y(159, WALL_H + 10, -2, h24, "#62d4bc", scale=1)
    emitters["sign"] = (34, 152, WALL_H + 8, WALL_H + 38)

    # ---------- 路灯 + 电动车 + 垃圾袋 ----------
    W.box(204, 206, 4, 6, -8, 62, "#2a2a38")
    W.box(204, 206, 6, 22, 60, 62, "#2a2a38")
    W.box(202, 208, 20, 28, 57, 60, "#2a2a38")
    W.box(203, 207, 21, 27, 56, 57, "#101018", emi="#ffd27e")
    # 电动车（停在人行道）
    W.box(196, 199, 120, 138, -8, -4, "#120f22")
    W.box(196, 199, 121, 124, -7, -2, "#1c1c26")
    W.box(196, 199, 134, 137, -7, -2, "#1c1c26")
    W.box(195, 200, 124, 134, -4, 0, "#3460b4")
    W.box(195, 200, 126, 132, 0, 2, "#120f22")
    W.box(196, 199, 120, 122, 0, 6, "#2a2a38")
    W.box(194, 201, 120, 121, 6, 7, "#2a2a38")
    W.box(196, 199, 135, 141, 1, 7, "#f2a94a")          # 外卖箱
    W.box(196, 199, 135, 141, 6, 7, "#ffd27e")
    W.box(-2, 6, 164, 172, -8, -2, "#120f22", noise=0.4)
    W.box(5, 12, 166, 173, -8, -3, "#19152e", noise=0.4)

    return W, emitters


def poster(W, x0, x1, z0, z1, kind, face="y", ya=0, yb=0, za=0, zb=0):
    if face == "y":
        w, h = x1 - x0, z1 - z0
    else:
        w, h = ya - yb, zb - za
    img = np.zeros((h, w, 3), np.float32)
    if kind == "a":    # 游戏海报：勇者
        img[:] = hexc("#2a0c2c")
        img[: h // 2] = hexc("#42123f")
        img[4:h - 6, w // 2 - 3:w // 2 + 3] = hexc("#c6581e")
        img[2:6, w // 2 - 2:w // 2 + 2] = hexc("#ca8e6a")
        img[3:h - 4, w // 2 + 4] = hexc("#e6e6f0")
        img[h - 4:, :] = hexc("#f2a94a")
    elif kind == "b":  # 战队海报
        img[:] = hexc("#101a33")
        img[3:h - 5, 3:w - 3] = hexc("#3460b4")
        img[5:9, w // 2 - 2:w // 2 + 2] = hexc("#eab68c")
        img[9:h - 5, w // 2 - 4:w // 2 + 4] = hexc("#1c1c26")
        img[h - 4:h - 2, 2:w - 2] = hexc("#ffffff")
    else:              # 招聘/转让启事
        img[:] = hexc("#e6e6f0")
        img[1:4, 1:w - 1] = hexc("#d8444e")
        for k in range(6, h - 2, 3):
            img[k, 2:w - 2 - (k % 5)] = hexc("#525266")
    for i in range(w):
        for k in range(h):
            if face == "y":
                W.box(x0 + i, x0 + i + 1, 0, 1, z1 - 1 - k, z1 - k, img[k, i])
            else:
                W.box(0, 1, ya - 1 - i, ya - i, zb - 1 - k, zb - k, img[k, i])


def night_window(w, h, F):
    img = np.zeros((h, w, 3), np.float32)
    for k in range(h):
        t = k / h
        img[k] = hexc("#101a33") * (1 - t) + hexc("#2a0c2c") * t
    r = np.random.default_rng(11)
    x = 0
    while x < w:
        bw = int(r.integers(5, 11))
        bh = int(r.integers(8, h - 4))
        img[h - bh:, x:x + bw] = hexc("#0c0a17")
        for yy in range(h - bh + 2, h - 1, 3):
            for xx in range(x + 1, min(w, x + bw - 1), 2):
                if r.random() < 0.35:
                    img[yy, xx] = hexc("#ffd27e") if r.random() < 0.7 else hexc("#72a8f0")
        x += bw + int(r.integers(0, 3))
    # 雨痕
    for i in range(14):
        xx = int(r.integers(0, w))
        y0 = int((r.integers(0, h) + F * 5 + i * 3) % h)
        for d in range(3):
            yy = (y0 + d) % h
            img[yy, xx] = img[yy, xx] * 0.5 + hexc("#8eaab4") * 0.5
    return img * 0.9


def station(W, r, c, info, F, emitters, esports=None, ry=None, sx0=None):
    ry = ROWS[r] if ry is None else ry
    sx0 = ST_X[c] if sx0 is None else sx0
    cx = sx0 + ST_W // 2
    esports = (r == 1) if esports is None else esports
    seed = r * 5 + c
    # 桌子
    desk_top = "#3e3e50" if not esports else "#211b3b"
    W.box(sx0, sx0 + ST_W, ry, ry + 12, 12, 14, desk_top)
    W.box(sx0, sx0 + ST_W, ry + 11, ry + 12, 12, 13, "#525266" if not esports else "#2a2249")
    W.box(sx0, sx0 + 1, ry, ry + 12, 0, 12, "#2a2a38")
    if esports:   # RGB 灯带
        hue = ["#ee5294", "#3eb4a6", "#4a84d8", "#ee5294", "#f2a94a"][c]
        W.box(sx0, sx0 + ST_W, ry + 12, ry + 13, 11, 12, hue, emi=hue)
    # 隔板
    W.box(sx0, sx0 + 1, ry, ry + 10, 14, 22, "#24384f" if not esports else "#2a2249")
    # 主机箱（桌下）
    W.box(sx0 + ST_W - 7, sx0 + ST_W - 2, ry + 2, ry + 10, 0, 11, "#1c1c26")
    if esports:
        W.box(sx0 + ST_W - 7, sx0 + ST_W - 2, ry + 10, ry + 11, 2, 10, "#62d4bc", emi="#3eb4a6")
    else:
        W.box(sx0 + ST_W - 6, sx0 + ST_W - 5, ry + 10, ry + 11, 8, 9, "#7ec86a", emi="#7ec86a")
    # 显示器
    W.box(cx - 3, cx + 3, ry + 2, ry + 5, 14, 15, "#1c1c26")
    W.box(cx - 1, cx + 1, ry + 2, ry + 3, 15, 19, "#1c1c26")
    mw, mh = (16, 11) if not esports else (18, 11)
    W.box(cx - mw // 2, cx + mw // 2, ry + 1, ry + 3, 18, 18 + mh, "#0c0a17")
    kind = info["screen"] if info else "login"
    sw, sh = mw - 2, mh - 2
    img = screen_image(kind, sw, sh, F, seed)
    for i in range(sw):
        for k in range(sh):
            xx = cx - mw // 2 + 1 + i
            zz = 18 + mh - 2 - k
            W.box(xx, xx + 1, ry + 2, ry + 3, zz, zz + 1, "#101018", emi=img[k, i])
    # 键鼠
    def kb(X, Y, Z):
        cc = np.broadcast_to(hexc("#2a2a38"), X.shape + (3,)).copy()
        cc[(X + Y) % 2 == 0] = hexc("#3c3c4e")
        return cc
    W.box(cx - 6, cx + 6, ry + 6, ry + 9, 14, 15, kb)
    if esports:
        W.box(cx - 6, cx + 6, ry + 9, ry + 10, 14, 15, "#cc3784", emi="#7e1f66")
    W.box(cx + 8, cx + 10, ry + 7, ry + 9, 14, 15, "#525266")
    # 椅子
    chair_col = "#2a2a38" if not esports else "#881d32"
    W.box(cx - 1, cx + 1, ry + 17, ry + 19, 2, 8, "#1c1c26")
    W.box(cx - 5, cx + 5, ry + 17, ry + 19, 0, 1, "#1c1c26")
    W.box(cx - 1, cx + 1, ry + 13, ry + 23, 0, 1, "#1c1c26")
    W.box(cx - 6, cx + 6, ry + 13, ry + 23, 8, 11, chair_col)
    back_top = 23 if not esports else 27
    W.box(cx - 6, cx + 6, ry + 22, ry + 24, 11, back_top, chair_col)
    if esports:
        W.box(cx - 1, cx + 1, ry + 24, ry + 25, 12, back_top - 2, "#e6e6f0")
        W.box(cx - 4, cx + 4, ry + 22, ry + 24, back_top, back_top + 2, chair_col)
    # 人
    if info:
        who = info["who"]
        character(W, cx, ry, who, F, standing=False)
        st = CHAR_STYLE[who]
        if who == "player":
            # 泡面 + 红牛
            W.box(sx0 + 2, sx0 + 6, ry + 6, ry + 10, 14, 19, "#e6e6f0")
            W.box(sx0 + 2, sx0 + 6, ry + 6, ry + 10, 16, 17, "#d8444e")
            W.box(sx0 + 2, sx0 + 6, ry + 6, ry + 10, 19, 20, "#d8ac3a")
            W.box(cx + 7, cx + 9, ry + 3, ry + 5, 14, 19, "#3460b4")
            W.box(cx + 7, cx + 9, ry + 3, ry + 5, 18, 19, "#bcbccc")
            emitters["steam"].append((sx0 + 4, ry + 8, 20 + W.zoff))
            emitters["player"] = (cx, ry + 18, 36 + W.zoff)
        if st.get("smoke"):
            W.box(cx + 7, cx + 10, ry + 8, ry + 11, 14, 15, "#525266")      # 烟灰缸
            W.box(cx + 8, cx + 9, ry + 9, ry + 10, 15, 16, "#ff86b4", emi="#f27c2c")
            emitters["smoke"].append((cx + 8, ry + 9, 16 + W.zoff))
    else:
        pass


def character(W, cx, ry, who, F, standing=False):
    st = CHAR_STYLE.get(who, dict(top="#1c1c26", top2="#0c0a17", hair="#120f22", skin="#ca8e6a"))
    O = OBJ_CHAR
    top, top2, hair, skin = st["top"], st["top2"], st["hair"], st["skin"]
    if standing:  # 网管：站在吧台后，面朝 +y，低头看手机
        y0 = ry
        W.box(cx - 4, cx + 4, y0, y0 + 4, 0, 14, "#1c1c26", obj=O)                # 腿
        W.box(cx - 5, cx + 5, y0 - 1, y0 + 4, 14, 27, "#120f22", obj=O)           # 黑 T
        W.box(cx - 5, cx + 5, y0 + 3, y0 + 4, 24, 26, "#3eb4a6", obj=O)           # 工牌绳
        W.box(cx - 1, cx + 1, y0 + 4, y0 + 5, 18, 21, "#e6e6f0", obj=O)           # 工牌
        W.box(cx - 7, cx - 5, y0, y0 + 3, 16, 26, "#120f22", obj=O)
        W.box(cx + 5, cx + 7, y0, y0 + 3, 16, 26, "#120f22", obj=O)
        W.box(cx - 6, cx + 6, y0 + 3, y0 + 7, 17, 19, skin, obj=O)               # 前臂
        W.box(cx - 2, cx + 2, y0 + 6, y0 + 8, 18, 21, "#1c1c26", obj=O)           # 手机
        W.box(cx - 2, cx + 2, y0 + 7, y0 + 8, 19, 21, "#ffffff", obj=O, emi="#a8ccff")
        W.box(cx - 3, cx + 3, y0 - 1, y0 + 5, 27, 33, skin, obj=O)                # 头
        W.box(cx - 3, cx + 3, y0 - 1, y0 + 2, 31, 35, hair, obj=O)
        W.box(cx - 3, cx + 3, y0 - 1, y0 + 5, 33, 35, hair, obj=O)
        W.box(cx - 2, cx - 1, y0 + 5, y0 + 6, 30, 31, "#0c0a17", obj=O)           # 眼（低头）
        W.box(cx + 1, cx + 2, y0 + 5, y0 + 6, 30, 31, "#0c0a17", obj=O)
        W.box(cx - 2, cx + 2, y0 + 5, y0 + 6, 27, 28, "#a26a52", obj=O)
        return
    pose = st.get("pose", "type")
    ty = ry
    sleep = pose == "sleep"
    # 大腿 + 小腿（坐姿）
    W.box(cx - 4, cx + 4, ty + 10, ty + 19, 10, 13, "#1c1c26", obj=O)
    W.box(cx - 4, cx + 4, ty + 9, ty + 11, 0, 10, "#1c1c26", obj=O)
    W.box(cx - 4, cx + 4, ty + 7, ty + 11, 0, 2, "#e6e6f0" if who != "player" else "#ffffff", obj=O)   # 鞋
    lean = 3 if sleep else 0
    # 躯干
    tz1 = 24 - (4 if sleep else 0)
    W.box(cx - 5, cx + 5, ty + 15 - lean, ty + 20 - lean, 11, tz1, top, obj=O)
    W.box(cx - 5, cx + 5, ty + 19 - lean, ty + 20 - lean, 11, 14, top2, obj=O)
    if st.get("hood"):
        W.box(cx - 4, cx + 4, ty + 20 - lean, ty + 22 - lean, tz1 - 4, tz1 + 1, top2, obj=O)
    # 手臂
    sleeve = skin if st.get("arms_skin") else top
    bob = 1 if (F % 2 == 1 and not sleep) else 0
    if sleep:
        W.box(cx - 7, cx + 7, ty + 8, ty + 13, 14, 17, sleeve, obj=O)            # 抱臂趴桌
        W.box(cx - 3, cx + 3, ty + 8, ty + 14, 17, 22, skin, obj=O)
        W.box(cx - 3, cx + 3, ty + 9, ty + 15, 20, 23, st["hair"], obj=O)
    else:
        W.box(cx - 7, cx - 5, ty + 15, ty + 19, 16, 23, sleeve, obj=O)
        W.box(cx + 5, cx + 7, ty + 15, ty + 19, 16, 23, sleeve, obj=O)
        W.box(cx - 7, cx - 4, ty + 8, ty + 16, 14, 17, sleeve, obj=O)
        W.box(cx + 4, cx + 7, ty + 8, ty + 16, 14, 17, sleeve, obj=O)
        W.box(cx - 6, cx - 3, ty + 6, ty + 9, 15 + bob, 16 + bob, skin, obj=O)       # 左手（键盘）
        W.box(cx + 7, cx + 10, ty + 6, ty + 9, 15 + (1 - bob), 16 + (1 - bob), skin, obj=O)   # 右手（鼠标）
    # 头
    if not sleep:
        hz = 24 + (1 if (F == 2 and who in ("headset", "yellow")) else 0)
        hy = ty + 14
        W.box(cx - 2, cx + 2, hy + 1, hy + 4, 23, 25, skin, obj=O)               # 脖子
        W.box(cx - 3, cx + 3, hy, hy + 6, hz, hz + 7, skin, obj=O)
        W.box(cx - 3, cx + 3, hy + 2, hy + 6, hz + 2, hz + 7, hair, obj=O)       # 后脑勺头发
        W.box(cx - 3, cx + 3, hy, hy + 6, hz + 6, hz + 8, hair, obj=O)
        W.box(cx - 4, cx - 3, hy + 2, hy + 4, hz + 2, hz + 4, skin, obj=O)       # 耳朵
        W.box(cx + 3, cx + 4, hy + 2, hy + 4, hz + 2, hz + 4, skin, obj=O)
        if st.get("spiky"):
            W.box(cx - 2, cx + 2, hy - 1, hy + 3, hz + 8, hz + 10, hair, obj=O)
            W.box(cx - 1, cx + 1, hy - 2, hy + 1, hz + 9, hz + 11, hair, obj=O)
        if st.get("hoodup"):
            W.box(cx - 4, cx + 4, hy + 1, hy + 7, hz - 1, hz + 9, top, obj=O)
        if st.get("headset"):
            W.box(cx - 4, cx + 4, hy + 2, hy + 4, hz + 8, hz + 9, "#1c1c26", obj=O)
            W.box(cx - 5, cx - 3, hy + 1, hy + 5, hz + 1, hz + 5, "#1c1c26", obj=O)
            W.box(cx + 3, cx + 5, hy + 1, hy + 5, hz + 1, hz + 5, "#1c1c26", obj=O)
            W.box(cx - 5, cx - 4, hy + 2, hy + 4, hz + 2, hz + 4, "#62d4bc", obj=O, emi="#3eb4a6")
            W.box(cx + 4, cx + 5, hy + 2, hy + 4, hz + 2, hz + 4, "#62d4bc", obj=O, emi="#3eb4a6")


# =====================================================================
# 灯光
# =====================================================================
def make_lights():
    L = []

    def add(p, col, I, r, d=None, cone=0, shadow=False):
        L.append(dict(p=np.array(p, np.float32), c=hexc(col), I=I, r=r,
                      d=None if d is None else np.array(d, np.float32) / np.linalg.norm(d), cone=cone, shadow=shadow))

    for (r, c), info in SEATS.items():
        ry, cx = ROWS[r], ST_X[c] + ST_W // 2
        kind = info["screen"] if info else "login"
        add((cx, ry + 5, 24), SCREEN_COL[kind], 1.3 if info else 0.7, 15, d=(0, 1, -0.25), cone=1.6)
        if r == 1:
            add((cx, ry + 14, 10), ["#ee5294", "#3eb4a6", "#4a84d8", "#ee5294", "#f2a94a"][c], 0.6, 9)
    # 天花板灯管（偏冷、偏暗）
    for p in [(40, 40, 70), (100, 80, 70), (60, 130, 70), (130, 130, 70)]:
        add(p, "#a8ccff", 0.42, 70)
    add((152, 48, 50), "#ffd27e", 1.4, 22, shadow=True)
    add((176, 48, 50), "#ffd27e", 1.4, 22, shadow=True)
    add((168, 16, 24), "#98ecd4", 0.9, 18)
    add((18, 98, 30), "#a8ccff", 0.6, 14)
    add((4, 45, 52), "#ffd27e", 0.5, 18)
    add((150, 62, 5), "#ee5294", 0.6, 12)
    add((140, 2, 46), "#3eb4a6", 0.5, 16)
    add((50, 4, 42), "#4a84d8", 0.35, 22)
    add((156, 4, 58), "#d8444e", 0.5, 14)
    # 室外
    add((205, 24, 52), "#ffd27e", 2.2, 34, shadow=True)
    add((93, 6, WALL_H + 22), "#ff86b4", 2.0, 40)
    add((166, 4, WALL_H + 15), "#62d4bc", 0.7, 16)
    return L


AMBIENT = hexc("#2a2a58") * 0.62
INSIDE_ZMAX = 10 ** 6
SKY = hexc("#3e5a90") * 0.35


# =====================================================================
# 渲染
# =====================================================================
def render(W, lights, bounds=None, hide=False):
    occ = W.occ
    vis = (occ & ~W.hid) if hide else occ
    pad = np.pad(vis, 1)
    ex_z = ~pad[1:-1, 1:-1, 2:]
    ex_y = ~pad[1:-1, 2:, 1:-1]
    ex_x = ~pad[2:, 1:-1, 1:-1]
    ex_d = ~pad[2:, 2:, 2:] | ~pad[2:, 2:, 1:-1] | ~pad[1:-1, 2:, 2:] | ~pad[2:, 1:-1, 2:]
    surf = vis & (ex_z | ex_y | ex_x | ex_d)
    ix, iy, iz = np.nonzero(surf)
    x = ix + X0
    y = iy + Y0
    z = iz + Z0
    sx = x - y
    sy = np.floor_divide(x + y, 2) - z
    depth = x + y + z
    if bounds is None:
        bounds = (sx.min() - 2, sy.min() - 2, sx.max() + 3, sy.max() + 3)
    bx0, by0, bx1, by1 = bounds
    keep = (sx >= bx0) & (sx < bx1) & (sy >= by0) & (sy < by1)
    if not keep.all():
        ix, iy, iz, x, y, z, sx, sy = ix[keep], iy[keep], iz[keep], x[keep], y[keep], z[keep], sx[keep], sy[keep]
    depth = x + y + z
    Wd, Ht = bx1 - bx0, by1 - by0
    pix = (sy - by0) * Wd + (sx - bx0)
    order = np.lexsort((depth, pix))
    pix_s = pix[order]
    last = np.r_[pix_s[1:] != pix_s[:-1], True]
    win = order[last]
    P = pix[win]
    vx, vy, vz = ix[win], iy[win], iz[win]
    # 面朝向：顶 > +y > +x
    fz = ex_z[vx, vy, vz]
    fy = ex_y[vx, vy, vz] & ~fz
    fx0 = ex_x[vx, vy, vz] & ~fz & ~fy
    fz = fz | ~(fz | fy | fx0)          # 只有对角可见的凹角：按顶面处理（AO 会压暗）
    n = np.zeros((len(win), 3), np.float32)
    n[:, 2] = fz
    n[:, 1] = fy
    n[:, 0] = ~(fz | fy)
    face = np.where(fz, 1.0, np.where(fy, 0.80, 0.62)).astype(np.float32)
    wx = (vx + X0).astype(np.float32)
    wy = (vy + Y0).astype(np.float32)
    wz = (vz + Z0).astype(np.float32)
    p = np.stack([wx + 0.5, wy + 0.5, wz + 0.5], -1) + n * 0.5

    # AO
    ao = np.zeros(len(win), np.float32)
    cnt = 0
    for a in (1, 2, 3):
        for b in (-2, 0, 2):
            for c in (-2, 0, 2):
                off = np.zeros((len(win), 3), np.int64)
                # 切向两个轴
                t1 = np.where(n[:, 0:1] > 0, [[0, 1, 0]], [[1, 0, 0]]).astype(np.int64)
                t2 = np.where(n[:, 2:3] > 0, [[0, 1, 0]], [[0, 0, 1]]).astype(np.int64)
                t2 = np.where((n[:, 2:3] > 0), [[0, 1, 0]], t2)
                t1 = np.where((n[:, 2:3] > 0), [[1, 0, 0]], t1)
                off = n.astype(np.int64) * a + t1 * b + t2 * c
                qx = np.clip(vx + off[:, 0], 0, SX - 1)
                qy = np.clip(vy + off[:, 1], 0, SY - 1)
                qz = np.clip(vz + off[:, 2], 0, SZ - 1)
                w = 1.0 / a
                ao += occ[qx, qy, qz] * w
                cnt += w
    ao = 1.0 - 0.75 * np.clip(ao / cnt * 1.6, 0, 1)

    alb = W.alb[vx, vy, vz].astype(np.float32)
    emi = W.emi[vx, vy, vz].astype(np.float32)
    inside = (wx >= -1) & (wx <= RX) & (wy >= -1) & (wy <= RY) & (wz >= -1) & (wz <= INSIDE_ZMAX)
    light = AMBIENT[None, :] * (face * ao)[:, None]
    light += SKY[None, :] * ((~inside) & (n[:, 2] > 0))[:, None] * ao[:, None]
    for Lt in lights:
        d = Lt["p"][None, :] - p
        dist = np.sqrt((d ** 2).sum(-1)) + 1e-4
        dn = d / dist[:, None]
        ndl = np.clip(((dn * n).sum(-1) + 0.2) / 1.2, 0, 1)
        att = Lt["I"] / (1.0 + (dist / Lt["r"]) ** 2) * np.clip(1.0 - dist / (Lt["r"] * 4.5), 0, 1)
        if Lt["d"] is not None:
            cs = np.clip((-dn * Lt["d"][None, :]).sum(-1), 0, 1)
            att = att * cs ** Lt["cone"]
        m = att > 0.01
        if Lt["shadow"] and m.any():
            idx = np.nonzero(m)[0]
            vis = np.ones(len(idx), bool)
            steps = int(min(90, dist[idx].max()))
            for s in range(3, steps, 2):
                q = p[idx] + dn[idx] * s
                qx = np.clip((q[:, 0] - X0).astype(np.int64), 0, SX - 1)
                qy = np.clip((q[:, 1] - Y0).astype(np.int64), 0, SY - 1)
                qz = np.clip((q[:, 2] - Z0).astype(np.int64), 0, SZ - 1)
                hit = occ[qx, qy, qz] & (s < dist[idx] - 2)
                vis &= ~hit
            att[idx] *= np.where(vis, 1.0, 0.18)
        light += (att * ndl * ao * 0.6 + att * ndl * 0.4)[:, None] * Lt["c"][None, :]
    is_char = W.obj[vx, vy, vz] == OBJ_CHAR
    light += (hexc("#8878ae") * 0.45)[None, :] * (is_char * face)[:, None]
    col = alb * light * 1.15 + emi
    # 轻微色调映射：亮部收拢，避免大面积纯白
    col = col / (1 + 0.35 * np.maximum(col - 0.75, 0))
    is_emi = W.flat[vx, vy, vz]
    psx = (P % Wd + bx0).astype(np.int64)
    psy = (P // Wd + by0).astype(np.int64)
    idx = to_palette(col, psx, psy, dither=~is_emi)
    img = np.zeros((Ht * Wd, 4), np.uint8)
    img[P, :3] = (PAL[idx] * 255 + 0.5).astype(np.uint8)
    img[P, 3] = 255
    img = img.reshape(Ht, Wd, 4)
    meta = dict(depth=np.full(Ht * Wd, -10 ** 6, np.int64), obj=np.zeros(Ht * Wd, np.uint8),
                emi=np.zeros((Ht * Wd, 3), np.float32), wet=np.zeros(Ht * Wd, np.uint8), top=np.zeros(Ht * Wd, bool))
    meta["depth"][P] = depth[win]
    meta["obj"][P] = W.obj[vx, vy, vz]
    meta["emi"][P] = emi
    meta["wet"][P] = W.wet[vx, vy, vz] * (n[:, 2] > 0)
    meta["top"][P] = n[:, 2] > 0
    for k in meta:
        meta[k] = meta[k].reshape((Ht, Wd) + meta[k].shape[1:])
    return img, meta, bounds


def outline_chars(img, meta):
    """角色外轮廓：角色像素旁边、且属于更远物体的像素描暗边，保证人物从背景里跳出来。"""
    obj, dep = meta["obj"], meta["depth"]
    out = img.copy()
    H, W_ = obj.shape
    ch = obj == OBJ_CHAR
    dark = (PAL[1] * 255).astype(np.uint8)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        nb = np.zeros_like(ch)
        nd = np.full_like(dep, -10 ** 6)
        ys = slice(max(0, dy), H + min(0, dy))
        yd = slice(max(0, -dy), H + min(0, -dy))
        xs = slice(max(0, dx), W_ + min(0, dx))
        xd = slice(max(0, -dx), W_ + min(0, -dx))
        nb[yd, xd] = ch[ys, xs]
        nd[yd, xd] = dep[ys, xs]
        m = nb & ~ch & (nd > dep + 3)
        out[m, :3] = dark
        out[m, 3] = 255
    return out


def wet_reflections(img, meta):
    """湿地面：把上方自发光像素的颜色拉成竖向倒影条纹。"""
    H, W_ = meta["obj"].shape
    emi = meta["emi"]
    out = img.astype(np.float32)
    wet = meta["wet"] > 0
    # 每列自上而下累积"最近的亮光颜色"
    glowcol = np.zeros((H, W_, 3), np.float32)
    acc = np.zeros((W_, 3), np.float32)
    for yy in range(H):
        e = emi[yy]
        bright = e.max(-1) > 0.3
        acc = np.where(bright[:, None], e, acc * 0.985)
        glowcol[yy] = acc
    xs_ = np.arange(W_)[None, :]
    ys_ = np.arange(H)[:, None]
    streak = hash3(xs_ // 2, np.zeros((H, 1), int), 5) > 0.3
    u = (xs_ + 2 * ys_) // 26
    v = (2 * ys_ - xs_) // 26
    puddle = hash3(u, v, 8) > 0.62
    amt = np.where(puddle, 0.32 * streak + 0.1, 0.0)
    add = glowcol * amt[..., None] * 255
    m = wet & (add.max(-1) > 8)
    # 重新量化到调色板
    ys, xs = np.nonzero(m)
    c = np.clip((out[ys, xs, :3] + add[ys, xs]) / 255.0, 0, 1)
    idx = to_palette(c, xs, ys)
    out[ys, xs, :3] = PAL[idx] * 255
    return out.astype(np.uint8)


def glow_layer(meta, mask=None, radius=10, strength=0.55):
    """自发光像素的辉光：模糊后量化成 4 级透明度并有序抖动，保持像素感。"""
    emi = meta["emi"].copy()
    if mask is not None:
        emi[~mask] = 0
    H, W_ = emi.shape[:2]
    acc = emi
    for _ in range(3):
        acc = box_blur(acc, radius)
    lum = acc.max(-1)
    a = np.clip(lum * strength * 3.0, 0, 1)
    levels = np.array([0, 0.12, 0.22, 0.34])
    qi = np.clip(np.floor(a * 3.2), 0, 3).astype(int)
    alpha = levels[qi]
    col = acc / (lum[..., None] + 1e-6)
    out = np.zeros((H, W_, 4), np.uint8)
    out[..., :3] = np.clip(col * 255, 0, 255)
    out[..., 3] = (alpha * 255).astype(np.uint8)
    out[alpha <= 0] = 0
    return out


def box_blur(a, r):
    k = 2 * r + 1
    pad = np.pad(a, ((r, r), (0, 0), (0, 0)), mode="constant")
    c = np.cumsum(pad, 0)
    c = np.concatenate([np.zeros_like(c[:1]), c], 0)
    a = (c[k:] - c[:-k]) / k
    pad = np.pad(a, ((0, 0), (r, r), (0, 0)), mode="constant")
    c = np.cumsum(pad, 1)
    c = np.concatenate([np.zeros_like(c[:, :1]), c], 1)
    return (c[:, k:] - c[:, :-k]) / k


# =====================================================================
# 远景天空（雨夜城市剪影），屏幕空间、可视差
# =====================================================================
def backdrop(w, h):
    img = np.zeros((h, w, 3), np.float32)
    top, mid, bot = hexc("#07060d"), hexc("#2a2249"), hexc("#120f22")
    for yy in range(h):
        t = yy / h
        c = top * (1 - (t / 0.55) ** 1.6) + mid * (t / 0.55) ** 1.6 if t < 0.55 else mid * (1 - min(1, (t - 0.55) / 0.12)) + bot * min(1, (t - 0.55) / 0.12)
        img[yy] = c
    r = np.random.default_rng(3)
    base = int(h * 0.55)
    for layer, (col, hmin, hmax, lit) in enumerate([("#19152e", 60, 160, 0.10), ("#120f22", 30, 110, 0.18)]):
        x = -int(r.integers(0, 20))
        while x < w:
            bw = int(r.integers(18, 46))
            bh = int(r.integers(hmin, hmax))
            y0 = base - bh + layer * 40
            img[max(0, y0):base + 60 + layer * 40, max(0, x):x + bw] = hexc(col)
            if r.random() < 0.3:
                img[max(0, y0 - 8):y0, x + bw // 2:x + bw // 2 + 1] = hexc(col)
                img[max(0, y0 - 9), x + bw // 2] = hexc("#d8444e")
            for yy in range(y0 + 4, base + 56 + layer * 40, 5):
                for xx in range(x + 3, x + bw - 3, 4):
                    if 0 <= xx < w and 0 <= yy < h and r.random() < lit:
                        img[yy, xx:xx + 2] = hexc("#f2a94a") if r.random() < 0.6 else hexc("#4a84d8")
            x += bw + int(r.integers(2, 8))
    fog0 = base + 70
    for yy in range(fog0, h):
        t = min(1, (yy - fog0) / 120)
        img[yy] = img[yy] * (1 - t) + hexc("#0c0a17") * t
    yy, xx = np.mgrid[0:h, 0:w]
    flat = img.reshape(-1, 3)
    idx = to_palette(flat, xx.reshape(-1), yy.reshape(-1))
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = (PAL[idx].reshape(h, w, 3) * 255).astype(np.uint8)
    out[..., 3] = 255
    return out


# =====================================================================
# 道具图标（吧台菜单）：单独的小体素模型 + 摄影棚光
# =====================================================================
def render_icon(build_fn, size=32):
    global X0, X1, Y0, Y1, Z0, Z1, SX, SY, SZ
    saved = (X0, X1, Y0, Y1, Z0, Z1, SX, SY, SZ)
    X0, X1, Y0, Y1, Z0, Z1 = -2, 30, -2, 30, -2, 34
    SX, SY, SZ = X1 - X0, Y1 - Y0, Z1 - Z0
    W = World()
    build_fn(W)
    lights = [dict(p=np.array([-10, 30, 40], np.float32), c=hexc("#fff2c8"), I=1.6, r=60, d=None, cone=0, shadow=False),
              dict(p=np.array([40, -5, 20], np.float32), c=hexc("#62d4bc"), I=0.7, r=50, d=None, cone=0, shadow=False)]
    global AMBIENT, SKY
    a0, s0 = AMBIENT, SKY
    AMBIENT, SKY = hexc("#54447a") * 0.9, hexc("#000000")
    img, meta, _ = render(W, lights)
    AMBIENT, SKY = a0, s0
    meta["obj"][:] = np.where(img[..., 3] > 0, OBJ_CHAR, 0)
    meta["depth"][img[..., 3] == 0] = -10 ** 6
    img = outline_chars(img, meta)
    X0, X1, Y0, Y1, Z0, Z1, SX, SY, SZ = saved
    # 居中放进 size×size
    ys, xs = np.nonzero(img[..., 3])
    crop = img[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    out = np.zeros((size, size, 4), np.uint8)
    h, w = crop.shape[:2]
    oy, ox = (size - h) // 2, (size - w) // 2
    out[max(0, oy):max(0, oy) + min(h, size), max(0, ox):max(0, ox) + min(w, size)] = crop[:size, :size]
    return out


def cyl(W, cx, cy, r, z0, z1, col, emi=None):
    for x in range(cx - r, cx + r + 1):
        for y in range(cy - r, cy + r + 1):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r * 0.6:
                c = col(z0) if callable(col) else col
                W.box(x, x + 1, y, y + 1, z0, z1, c, emi=emi)


def icon_noodle(W):
    def band(z):
        return "#e6e6f0"
    cyl(W, 10, 10, 6, 0, 12, "#e6e6f0")
    cyl(W, 10, 10, 6, 4, 8, "#d8444e")
    cyl(W, 10, 10, 6, 12, 13, "#d8ac3a")
    W.box(8, 12, 15, 17, 5, 7, "#ffd27e")


def icon_noodle_egg(W):
    cyl(W, 10, 10, 7, 0, 9, "#f27c2c")
    cyl(W, 10, 10, 7, 9, 10, "#ffd27e")
    cyl(W, 10, 10, 6, 10, 11, "#d4843a")
    cyl(W, 8, 9, 2, 11, 12, "#ffffff")
    W.box(8, 9, 9, 10, 12, 13, "#f8de7c")
    W.box(11, 17, 11, 13, 11, 13, "#d8444e")
    W.box(4, 6, 4, 6, 11, 22, "#ca8e6a")
    W.box(6, 8, 4, 6, 11, 22, "#ca8e6a")


def icon_rice(W):
    W.box(2, 20, 4, 16, 0, 6, "#e6e6f0")
    W.box(3, 19, 5, 15, 6, 7, "#d8ac3a")
    for k in range(14):
        x = 4 + (k * 5) % 14
        y = 6 + (k * 3) % 8
        W.box(x, x + 1, y, y + 1, 7, 8, ["#46944a", "#d8444e", "#f8de7c"][k % 3])


def icon_redbull(W):
    cyl(W, 10, 10, 4, 0, 18, "#3460b4")
    cyl(W, 10, 10, 4, 6, 11, "#bcbccc")
    cyl(W, 10, 10, 4, 18, 19, "#9292a8")
    W.box(9, 12, 14, 15, 7, 10, "#d8444e")


def icon_cola(W):
    cyl(W, 10, 10, 4, 0, 18, "#b22a3e")
    cyl(W, 10, 10, 4, 7, 9, "#ffffff")
    cyl(W, 10, 10, 4, 18, 19, "#9292a8")


def icon_cig(W):
    W.box(4, 16, 6, 12, 0, 18, "#e6e6f0")
    W.box(4, 16, 6, 12, 10, 18, "#d8444e")
    W.box(4, 16, 6, 12, 18, 19, "#bcbccc")
    for i in range(3):
        W.box(6 + i * 3, 8 + i * 3, 8, 10, 19, 22, "#f2a94a")


ICONS = [("noodle", icon_noodle), ("noodle_egg", icon_noodle_egg), ("rice", icon_rice),
         ("redbull", icon_redbull), ("cola", icon_cola), ("cig", icon_cig)]

# =====================================================================
# UI 小图标（手绘像素，字符 → 调色板）
# =====================================================================
UI_PAL = {".": None, "k": "#07060d", "w": "#ffffff", "y": "#ffd27e", "o": "#f2a94a", "b": "#d4843a",
          "r": "#d8444e", "p": "#ee5294", "c": "#62d4bc", "t": "#2a9290", "g": "#7ec86a", "s": "#bcbccc",
          "m": "#6e6e84", "u": "#72a8f0", "n": "#3460b4", "e": "#e6e6f0", "a": "#ca8e6a", "d": "#884a2c"}
UI_ICONS = {
    "coin": """
..kkkkk..
.kyyyyyk.
kyywwyobk
kyyyyyobk
kyyyyyobk
kyyyyyobk
kyobbbobk
.kbbbbbk.
..kkkkk..""",
    "energy": """
....kkk..
...kyyk..
..kyyk...
.kyyykkk.
.kyyyyyk.
.kkkyyk..
..kyyk...
..kyk....
..kk.....""",
    "food": """
.k.k.k...
.k.k.k...
..kkk....
kkkkkkkkk
keeeeeeek
krrrrrrrk
.keeeeek.
..keeek..
...kkk...""",
    "mood": """
..kkkkk..
.kyyyyyk.
kyykyky.k
kyyyyyyyk
kyyyyyyyk
kykyyykyk
kyykkkyyk
.kyyyyyk.
..kkkkk..""",
    "health": """
.kk...kk.
kppk.kppk
kpwppppppk
kpppppppk
kpppppppk
.kpppppk.
..kpppk..
...kpk...
....k....""",
    "clean": """
....k....
...kck...
...kck...
..kcwck..
..kcwcck.
.kccccck.
.kcccctk.
..kcctk..
...kkk...""",
    "clock": """
..kkkkk..
.kseeeek.
kseekeesk
keeekeeek
keeekkkek
keeeeeeek
kseeeeesk
.kseeesk.
..kkkkk..""",
}
BTN_ICONS = {
    "work": """
................
................
..kkkkkkkkkkkk..
.kmmmmmmmmmmmmk.
.kmsmsmsmsmsmmk.
.kmmmmmmmmmmmmk.
.kmsmsmsmsmsmmk.
.kmmmmmmmmmmmmk.
.kmsmmmmmmmsmmk.
.kmmssssssmmmmk.
.kmmmmmmmmmmmmk.
..kkkkkkkkkkkk..
................
.....kccccck....
................
................""",
    "bar": """
................
.....k..k.......
....k..k..k.....
.....k..k..k....
....k..k..k.....
..kkkkkkkkkkkk..
..kyyyyyyyyyyk..
..keeeeeeeeeek..
..krrrrrrrrrrk..
..krrrrrrrrrrk..
...keeeeeeeek...
...keeeeeeeek...
....keeeeeek....
....keeeeeek....
.....kkkkkk.....
................""",
    "cash": """
................
.......kk.......
......kyyk......
.....kyyyyk.....
....kkkyykkk....
.......yy.......
..kkkkkkkkkkkk..
.kyyyyyyyyyyyyk.
.kyykkkkkkkyyyk.
.kyyyyyyyyyyyyk.
.kbbbbbbbbbbbbk.
.kyyyyyyyyyyyyk.
.kyykkkkkkkyyyk.
.kbbbbbbbbbbbbk.
..kkkkkkkkkkkk..
................""",
    "seat": """
................
....kkkkkkk.....
...kppppppppk...
...kppppppppk...
...kppppppppk...
...kppppppppk...
...kppppppppk...
...kkkkkkkkkk...
..kpppppppppppk.
..kkkkkkkkkkkkk.
.......kk.......
.......kk.......
....kkkkkkkk....
...kk..kk..kk...
...kk......kk...
................""",
    "out": """
................
...kkkkkkkkkk...
...knnnnnnnnk...
...knuuuuuunk...
...knuuuuuunk...
...knuuuuuunk...
...knuuuuuunk...
...knnnnnnnnk...
...knnnnnnyyk...
...knnnnnnnnk...
...knnnnnnnnk...
...knnnnnnnnk...
...knnnnnnnnk...
..kkkkkkkkkkkk..
................
................""",
    "sleep": """
................
.........kkk....
.......kkyyk....
......kyyyk.....
.....kyyyk..k...
.....kyyk..kwk..
.....kyyk...k...
.....kyyyk......
......kyyyyk....
.......kkkkkk...
................
..kkkkkkkkkkkk..
..keeesssssssk..
..kkkkkkkkkkkk..
..k..........k..
................""",
}


def draw_ui_icon(s):
    rows = [r for r in s.strip("\n").split("\n")]
    h, w = len(rows), max(len(r) for r in rows)
    out = np.zeros((h, w, 4), np.uint8)
    for yy, row in enumerate(rows):
        for xx, ch in enumerate(row):
            c = UI_PAL.get(ch)
            if c:
                out[yy, xx, :3] = (hexc(c) * 255).astype(np.uint8)
                out[yy, xx, 3] = 255
    return out


# =====================================================================
# 主流程
# =====================================================================
def save_png(arr, name):
    path = os.path.join(OUT_TEX, name)
    Image.fromarray(arr, "RGBA").save(path, optimize=True)
    return TEX_PREFIX + name


def components(mask, dil=3):
    """简单连通域（先膨胀合并相邻差异）。返回 [(x0,y0,x1,y1)]。"""
    H, W_ = mask.shape
    m = mask.copy()
    for _ in range(dil):
        m2 = m.copy()
        m2[1:] |= m[:-1]; m2[:-1] |= m[1:]; m2[:, 1:] |= m[:, :-1]; m2[:, :-1] |= m[:, 1:]
        m = m2
    lab = np.zeros((H, W_), np.int32)
    boxes = []
    cur = 0
    for sy0, sx0 in zip(*np.nonzero(m)):
        if lab[sy0, sx0]:
            continue
        cur += 1
        stack = [(sy0, sx0)]
        lab[sy0, sx0] = cur
        x0 = x1 = sx0; y0 = y1 = sy0
        while stack:
            yy, xx = stack.pop()
            x0, x1, y0, y1 = min(x0, xx), max(x1, xx), min(y0, yy), max(y1, yy)
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = yy + dy, xx + dx
                if 0 <= ny < H and 0 <= nx < W_ and m[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = cur
                    stack.append((ny, nx))
        boxes.append((x0, y0, x1 + 1, y1 + 1))
    return boxes


def proj(x, y, z, bounds):
    return (x - y) - bounds[0], (x + y) // 2 - z - bounds[1]


def main():
    os.makedirs(OUT_TEX, exist_ok=True)
    for fn in os.listdir(OUT_TEX):
        if fn.endswith(".png"):
            os.remove(os.path.join(OUT_TEX, fn))
    os.makedirs(os.path.dirname(OUT_LUA), exist_ok=True)
    os.makedirs(OUT_DOC, exist_ok=True)
    lights = make_lights()
    NF = 4
    frames, metas = [], []
    bounds = None
    emit = None
    for f in range(NF):
        print(f"[art] build+render frame {f}")
        W, em = build(f)
        img, meta, bounds = render(W, lights, bounds)
        img = outline_chars(img, meta)
        img = wet_reflections(img, meta)
        frames.append(img)
        metas.append(meta)
        if f == 0:
            emit = em
        del W
    bg = frames[0]
    H, Wd = bg.shape[:2]
    print("[art] scene size", Wd, H)
    man = dict(scene=dict(w=Wd, h=H, ox=-bounds[0], oy=-bounds[1]))
    man["scene"]["file"] = save_png(bg, "scene_bg.png")

    # 动画切片
    diff = np.zeros((H, Wd), bool)
    for f in range(1, NF):
        diff |= (frames[f] != frames[0]).any(-1)
    boxes = components(diff, dil=2)
    sign_rect = None
    if emit["sign"]:
        x0, x1, z0, z1 = emit["sign"]
        a = proj(x0, -2, z1, bounds); b = proj(x1, -2, z0, bounds)
        sign_rect = (min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1]))
    anims = []
    for i, (x0, y0, x1, y1) in enumerate(boxes):
        if (x1 - x0) * (y1 - y0) < 2:
            continue
        strip = np.concatenate([fr[y0:y1, x0:x1] for fr in frames], 1)
        cxm, cym = (x0 + x1) / 2, (y0 + y1) / 2
        mode = "cycle"
        reg = [fr[y0:y1, x0:x1] for fr in frames]
        if (reg[0] == reg[1]).all() and (reg[0] == reg[2]).all() and not (reg[0] == reg[3]).all():
            mode = "flicker"
        name = f"anim_{i:02d}.png"
        anims.append(dict(file=save_png(strip, name), x=int(x0), y=int(y0), w=int(x1 - x0), h=int(y1 - y0), frames=NF,
                          mode=mode, fps=float(5 + (i * 7) % 4), phase=int(i % NF)))
    man["anims"] = anims
    print("[art] anim slices", len(anims))

    # 辉光层：招牌单独一层（可闪烁），其余一层
    meta = metas[0]
    H_, W_ = meta["obj"].shape
    sign_mask = np.zeros((H_, W_), bool)
    if sign_rect:
        sign_mask[max(0, sign_rect[1] - 2):sign_rect[3] + 3, max(0, sign_rect[0] - 2):sign_rect[2] + 3] = True
    g_all = glow_layer(meta, mask=~sign_mask, radius=6, strength=0.6)
    g_sign = glow_layer(meta, mask=sign_mask, radius=10, strength=0.9)
    man["glow"] = dict(file=save_png(g_all, "glow.png"), x=0, y=0)
    man["glowSign"] = dict(file=save_png(g_sign, "glow_sign.png"), x=0, y=0)

    # 发射点
    def P3(t):
        sx, sy = proj(t[0], t[1], t[2], bounds)
        return dict(x=int(sx), y=int(sy))
    man["emit"] = dict(smoke=[P3(t) for t in emit["smoke"]], steam=[P3(t) for t in emit["steam"]],
                       player=P3(emit["player"]) if emit["player"] else None)
    # 雨的遮罩：楼体剪影（场景里不透明且属于房间/墙体的区域不下雨）
    occl = bg[..., 3] > 0
    # 每列：建筑上沿和下沿（地面最前沿以上都算"楼体内部"）
    col_top, col_bot = [], []
    room_rows = np.zeros((H, Wd), bool)
    # 用房间轮廓近似：墙顶线 + 楼板前沿
    corners = [proj(-6, -6, WALL_H + 38, bounds), proj(RX, -6, WALL_H + 2, bounds), proj(RX, RY, 0, bounds),
               proj(-6, RY, 0, bounds), proj(-6, -6, WALL_H + 2, bounds)]
    man["roomPoly"] = [dict(x=int(a), y=int(b)) for a, b in
                       [proj(-6, RY, -12, bounds), proj(-6, RY, WALL_H + 2, bounds), proj(-6, -6, WALL_H + 2, bounds),
                        proj(RX, -6, WALL_H + 2, bounds), proj(RX, -6, -12, bounds), proj(RX, RY, -12, bounds)]]
    man["ground"] = [dict(x=int(a), y=int(b)) for a, b in
                     [proj(-6, RY, -12, bounds), proj(RX, RY, -12, bounds), proj(RX, -6, -12, bounds)]]

    # 远景
    bd = backdrop(480, 960)
    man["backdrop"] = dict(file=save_png(bd, "backdrop.png"), w=480, h=960, horizon=int(960 * 0.55) + 60)
    man["scene"]["horizonY"] = int(proj(0, 0, WALL_H + 2, bounds)[1] + 40)

    # 道具图标
    icons = [render_icon(fn) for _, fn in ICONS]
    sheet = np.concatenate(icons, 1)
    man["items"] = dict(file=save_png(sheet, "items.png"), size=32, names=[n for n, _ in ICONS])

    # UI 图标
    ui = []
    x = 0
    ui_sheet_parts = []
    rects = {}
    for name, s in list(UI_ICONS.items()) + list(BTN_ICONS.items()):
        a = draw_ui_icon(s)
        h, w = a.shape[:2]
        pad = np.zeros((16, w + 1, 4), np.uint8)
        pad[:h, :w] = a
        rects[name] = dict(x=x, y=0, w=w, h=h)
        ui_sheet_parts.append(pad)
        x += w + 1
    ui_sheet = np.concatenate(ui_sheet_parts, 1)
    man["ui"] = dict(file=save_png(ui_sheet, "ui_icons.png"), w=int(ui_sheet.shape[1]), h=16, rects=rects)

    man["palette"] = PAL_HEX
    write_lua(man)
    preview(man, bg, g_all, g_sign, bd)
    print("[art] done")


def render_rider():
    global X0, X1, Y0, Y1, Z0, Z1, SX, SY, SZ
    saved = (X0, X1, Y0, Y1, Z0, Z1, SX, SY, SZ)
    X0, X1, Y0, Y1, Z0, Z1 = -2, 30, -2, 14, -2, 34
    SX, SY, SZ = X1 - X0, Y1 - Y0, Z1 - Z0
    outs = []
    for f in range(2):
        W = World()
        O = OBJ_CHAR
        W.box(2, 26, 4, 8, 3, 6, "#120f22", obj=O)
        for wxp in (3, 21):
            W.box(wxp, wxp + 5, 4, 8, 0, 5, "#1c1c26", obj=O)
            W.box(wxp + 1 + f, wxp + 2 + f, 8, 9, 1, 4, "#6e6e84", obj=O)
        W.box(8, 20, 3, 9, 5, 9, "#f2a94a", obj=O)
        W.box(2, 4, 4, 8, 6, 16, "#2a2a38", obj=O)
        W.box(1, 3, 2, 10, 15, 16, "#2a2a38", obj=O)
        W.box(0, 1, 5, 7, 12, 14, "#ffffff", obj=O, emi="#ffd27e")
        W.box(10, 16, 4, 8, 9, 20, "#f8de7c", obj=O)          # 黄色外卖服
        W.box(11, 15, 4, 8, 20, 25, "#ca8e6a", obj=O)
        W.box(10, 16, 3, 9, 23, 27, "#f8de7c", obj=O)          # 头盔
        W.box(4, 12, 5, 7, 15, 17, "#f8de7c", obj=O)
        W.box(17, 25, 2, 10, 9, 19, "#f2a94a", obj=O)          # 外卖箱
        W.box(17, 25, 9, 10, 12, 15, "#d8ac3a", obj=O)
        lights = [dict(p=np.array([10, 20, 40], np.float32), c=hexc("#ffd27e"), I=1.3, r=40, d=None, cone=0, shadow=False),
                  dict(p=np.array([10, 30, 10], np.float32), c=hexc("#ff86b4"), I=0.6, r=30, d=None, cone=0, shadow=False)]
        img, meta, _ = render(W, lights)
        meta["obj"][:] = np.where(img[..., 3] > 0, OBJ_CHAR, 0)
        meta["depth"][img[..., 3] == 0] = -10 ** 6
        img = outline_chars(img, meta)
        outs.append(img)
    X0, X1, Y0, Y1, Z0, Z1, SX, SY, SZ = saved
    h = max(o.shape[0] for o in outs); w = max(o.shape[1] for o in outs)
    res = []
    for o in outs:
        p = np.zeros((h, w, 4), np.uint8)
        p[:o.shape[0], :o.shape[1]] = o
        res.append(p)
    return np.concatenate(res, 1)


def lua_val(v, ind=0):
    sp = "  " * ind
    if isinstance(v, dict):
        items = []
        for k, x in v.items():
            key = k if isinstance(k, str) and k.isidentifier() else f'["{k}"]'
            items.append(f"{sp}  {key} = {lua_val(x, ind + 1)},")
        return "{\n" + "\n".join(items) + f"\n{sp}}}"
    if isinstance(v, (list, tuple)):
        if all(not isinstance(x, (dict, list, tuple)) for x in v):
            return "{ " + ", ".join(lua_val(x) for x in v) + " }"
        return "{\n" + "\n".join(f"{sp}  {lua_val(x, ind + 1)}," for x in v) + f"\n{sp}}}"
    if isinstance(v, bool):
        return "true" if v else "false"
    if v is None:
        return "nil"
    if isinstance(v, (int, np.integer)):
        return str(int(v))
    if isinstance(v, (float, np.floating)):
        return repr(round(float(v), 3))
    return '"' + str(v).replace('"', '\\"') + '"'


def write_lua(man):
    with open(OUT_LUA, "w", encoding="utf-8") as fh:
        fh.write("-- 由 art/build_art.py 自动生成，请勿手改。坐标单位：美术像素。\n")
        fh.write("return " + lua_val(man) + "\n")


oy_scene_preview = 190


def preview(man, bg, g_all, g_sign, bd):
    """合成一张竖屏预览（360x720 美术像素，放大 2 倍保存），只用来检查美术方向。"""
    VW, VH = 360, 720
    can = Image.new("RGBA", (VW, VH), (12, 10, 23, 255))
    bdi = Image.fromarray(bd)
    by = man["backdrop"]["horizon"] - (oy_scene_preview + man["scene"]["horizonY"])
    can.paste(bdi.crop((60, by, 60 + VW, by + VH)), (0, 0))
    sc = man["scene"]
    ox = -(sc["w"] - VW) // 2 - 6
    oy = oy_scene_preview
    can.alpha_composite(Image.fromarray(bg), (ox, oy))
    for g in (g_all, g_sign):
        gi = Image.fromarray(g).convert("RGBA")
        arr = np.array(can).astype(np.int32)
        ga = np.array(gi).astype(np.int32)
        sub = arr[max(0, oy):oy + ga.shape[0], max(0, ox):ox + ga.shape[1]]
        gg = ga[max(0, -oy):max(0, -oy) + sub.shape[0], max(0, -ox):max(0, -ox) + sub.shape[1]]
        sub[..., :3] = np.clip(sub[..., :3] + gg[..., :3] * gg[..., 3:4] // 255, 0, 255)
        arr[max(0, oy):oy + ga.shape[0], max(0, ox):ox + ga.shape[1]] = sub
        can = Image.fromarray(arr.astype(np.uint8))
    can = can.resize((VW * 2, VH * 2), Image.NEAREST)
    can.save(os.path.join(OUT_DOC, "preview.png"))
    Image.fromarray(bg).resize((bg.shape[1] * 3, bg.shape[0] * 3), Image.NEAREST).save(os.path.join(OUT_DOC, "scene_x3.png"))


if __name__ == "__main__":
    main()
