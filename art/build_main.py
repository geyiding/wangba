#!/usr/bin/env python3
"""
主界面效果图（单层 · 等距 · 场景铺满全屏）

布局（竖屏 360x780 美术像素）：
  顶部：V 形后墙（招牌、海报），上面叠 HUD 顶栏 / 今日任务 / 右侧功能按钮
  上半：包厢区（两排包厢，前面敞开可以看到里面）
  下半：大厅（普通区 + 电竞区，中间过道），左下角入口旁是前台，右下角休闲区
  底部：门口人行道，上面叠底部导航栏和营业额卡片

输出 docs/art/main_ui.png（×2 放大）
"""
import os, sys, math, re
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_art as A
from build_art import hexc, hash3, text_bitmap, World

VW, VH = 360, 780
L = 600                # 房间边长（体素），比屏幕大，四周裁切
WH = 96                # 墙高
C = 92                 # 后墙角在屏幕上的 y
A.RX, A.RY = L, L
A.X0, A.X1, A.Y0, A.Y1, A.Z0, A.Z1 = -8, L + 24, -8, L + 40, -16, WH + 6
A.SX, A.SY, A.SZ = A.X1 - A.X0, A.Y1 - A.Y0, A.Z1 - A.Z0
A.INSIDE_ZMAX = 10 ** 6
ST_W = 22
rng = np.random.default_rng(21)

A.CHAR_STYLE.update({
    "couple_a": dict(top="#ee5294", top2="#a42876", hair="#2c170f", skin="#eab68c"),
    "couple_b": dict(top="#e6e6f0", top2="#9292a8", hair="#120f22", skin="#ca8e6a"),
    "c1": dict(top="#3460b4", top2="#243f8c", hair="#120f22", skin="#ca8e6a"),
    "c2": dict(top="#46944a", top2="#2a6636", hair="#2c170f", skin="#a26a52", spiky=True),
    "c3": dict(top="#bcbccc", top2="#6e6e84", hair="#d8ac3a", skin="#eab68c", headset=True),
    "c4": dict(top="#c6581e", top2="#8c3c16", hair="#120f22", skin="#ca8e6a", hood=True),
    "c5": dict(top="#525266", top2="#3c3c4e", hair="#19152e", skin="#a26a52", smoke=True),
})
CUSTOMERS = ["sleeper", "yellow", "smoker", "headset", "vest", "headset2", "hoodup", "glasses", "smoker2",
             "c1", "c2", "c3", "c4", "c5"]
SCREENS = ["dungeon", "fps", "moba", "video", "chat", "fps", "moba", "dungeon"]


def scr(x, y, z=0):
    """世界坐标 → 屏幕坐标（美术像素）"""
    return VW // 2 + (x - y), C + (x + y) // 2 - z


# ---------------------------------------------------------------------------
# 材质
# ---------------------------------------------------------------------------
def floor_tiles(X, Y, Z):
    t = 16
    c = np.broadcast_to(hexc("#7a8ea0"), X.shape + (3,)).copy()
    c[((X // t + Y // t) % 2) == 0] = hexc("#64788c")
    c *= (0.82 + 0.18 * hash3(X // t, Y // t, 3))[..., None]
    c[((X % t) == 0) | ((Y % t) == 0)] = hexc("#3e5a70")
    c[hash3(X, Y, 9) > 0.985] *= 0.75
    return c


def carpet(X, Y, Z):
    c = np.broadcast_to(hexc("#433668"), X.shape + (3,)).copy()
    c[((X + Y) % 12 < 2) | ((X - Y) % 12 < 2)] = hexc("#54447a")
    c *= (0.9 + 0.2 * hash3(X // 2, Y // 2, 4))[..., None]
    return c


def esport_floor(X, Y, Z):
    c = np.broadcast_to(hexc("#2a2249"), X.shape + (3,)).copy()
    c[((X % 22) == 0)] = hexc("#352b58")
    c *= (0.9 + 0.2 * hash3(X // 4, Y // 4, 6))[..., None]
    return c


def wall_col(X, Y, Z):
    c = np.broadcast_to(hexc("#433668"), X.shape + (3,)).copy()
    c[Z < 20] = hexc("#2a2249")
    c[Z == 20] = hexc("#6a5a92")
    c *= (0.94 + 0.12 * hash3(X // 3, Y // 3, Z // 3))[..., None]
    return c


def walk_col(X, Y, Z):
    c = np.broadcast_to(hexc("#3c3c4e"), X.shape + (3,)).copy()
    c[((X % 8) == 0) | ((Y % 8) == 0)] *= 0.7
    c *= (0.9 + 0.2 * hash3(X // 8, Y // 8, 1))[..., None]
    return c


def monitor(W, cx, ry, kind, F, seed):
    W.box(cx - 3, cx + 3, ry + 2, ry + 5, 14, 15, "#1c1c26")
    W.box(cx - 1, cx + 1, ry + 2, ry + 3, 15, 19, "#1c1c26")
    mw, mh = 14, 10
    W.box(cx - mw // 2, cx + mw // 2, ry + 1, ry + 3, 18, 18 + mh, "#0c0a17")
    img = A.screen_image(kind, mw - 2, mh - 2, F, seed)
    for i in range(mw - 2):
        for k in range(mh - 2):
            xx = cx - mw // 2 + 1 + i
            zz = 18 + mh - 2 - k
            W.box(xx, xx + 1, ry + 2, ry + 3, zz, zz + 1, "#101018", emi=img[k, i])


LIGHTS = []
FLOATS = []         # 场景飘字锚点（世界坐标）


def addL(p, col, I, r, d=None, cone=0, shadow=False):
    LIGHTS.append(dict(p=np.array(p, np.float32), c=hexc(col), I=I, r=r,
                       d=None if d is None else np.array(d, np.float32) / np.linalg.norm(d), cone=cone, shadow=shadow))


# ---------------------------------------------------------------------------
# 场景
# ---------------------------------------------------------------------------
def booth(W, x0, y0, w, d, idx, F, occupied, label=True):
    """包厢：三面隔断，前面矮墙 + 门洞，内部桌子两台电脑 + 沙发。face="y" 面朝 +y。"""
    part = "#433668"
    W.box(x0, x0 + w, y0, y0 + d, -1, 0, carpet)
    W.box(x0, x0 + 2, y0, y0 + d, 0, 30, part)                       # 左隔断
    W.box(x0 + w - 2, x0 + w, y0, y0 + d, 0, 30, part)               # 右隔断
    W.box(x0, x0 + w, y0, y0 + 2, 0, 30, part)                       # 后墙
    W.box(x0, x0 + w, y0, y0 + d, 30, 31, "#8878ae")                  # 隔断压顶（只在墙上）
    W.clear(x0 + 2, x0 + w - 2, y0 + 2, y0 + d, 30, 31)
    W.box(x0, x0 + w, y0 + d - 2, y0 + d, 0, 10, part)               # 前矮墙
    W.box(x0, x0 + w, y0 + d - 2, y0 + d, 10, 11, "#8878ae")
    W.clear(x0 + w - 18, x0 + w - 6, y0 + d - 2, y0 + d, 0, 11)      # 门洞
    # 门牌灯
    if label:
        W.box(x0 + 4, x0 + 16, y0 + d - 1, y0 + d, 4, 8, "#120f22")
        W.paint_emi_face_y(x0 + 5, 4, y0 + d, text_bitmap(str(idx), 8), "#ffd27e" if occupied else "#6e6e84")
    # 桌 + 两台电脑
    W.box(x0 + 2, x0 + w - 2, y0 + 2, y0 + 12, 12, 14, "#3e3e50")
    kinds = [SCREENS[(idx * 3) % 8], SCREENS[(idx * 5 + 1) % 8]]
    for j, cxo in enumerate((x0 + w // 4 + 2, x0 + 3 * w // 4 - 2)):
        monitor(W, cxo, y0 + 2, kinds[j] if occupied else "login", F, idx * 3 + j)
        W.box(cxo - 5, cxo + 5, y0 + 7, y0 + 10, 14, 15, "#2a2a38")
        addL((cxo, y0 + 7, 24), A.SCREEN_COL[kinds[j] if occupied else "login"], 1.0 if occupied else 0.5, 14,
             d=(0, 1, -0.25), cone=1.4)
    # 沙发
    W.box(x0 + 3, x0 + w - 3, y0 + 18, y0 + 28, 0, 9, "#5e1526")
    W.box(x0 + 3, x0 + w - 3, y0 + 26, y0 + 31, 9, 20, "#881d32")
    W.box(x0 + 3, x0 + w - 3, y0 + 18, y0 + 28, 9, 10, "#881d32")
    if occupied:
        pair = [("couple_a", "couple_b"), ("headset", "c3"), ("c1", "c2"), ("yellow", "c4")][idx % 4]
        A.character(W, x0 + w // 4 + 2, y0 + 2, pair[0], F)
        if idx % 3 != 2:
            A.character(W, x0 + 3 * w // 4 - 2, y0 + 2, pair[1], F)
        W.box(x0 + w // 2 - 2, x0 + w // 2 + 2, y0 + 3, y0 + 5, 24, 27, "#ffd27e", emi="#f2a94a")
        addL((x0 + w // 2, y0 + 10, 28), "#ffd27e", 0.9, 16)
        if idx in (2, 8):
            FLOATS.append(("coin", (x0 + w // 2, y0 + 16, 44)))


def stamp_swapped(W, fn, ox, oy, tw, th):
    """在临时小世界里按"朝 +y"搭好，再交换 x/y 贴进主世界，得到"朝 +x"的版本（左墙一侧的包厢用）。"""
    saved = (A.X0, A.X1, A.Y0, A.Y1, A.SX, A.SY)
    A.X0, A.X1, A.Y0, A.Y1 = 0, tw, 0, th
    A.SX, A.SY = tw, th
    nL, nF = len(LIGHTS), len(FLOATS)
    T = World()
    T.hidden = W.hidden
    fn(T)
    A.X0, A.X1, A.Y0, A.Y1, A.SX, A.SY = saved
    for Lt in LIGHTS[nL:]:
        p = Lt["p"]
        Lt["p"] = np.array([ox + p[1], oy + p[0], p[2]], np.float32)
        if Lt["d"] is not None:
            d = Lt["d"]
            Lt["d"] = np.array([d[1], d[0], d[2]], np.float32)
    for i in range(nF, len(FLOATS)):
        k, (x, y, z) = FLOATS[i]
        FLOATS[i] = (k, (ox + y, oy + x, z))
    s = W.sl(ox, ox + th, oy, oy + tw, A.Z0, A.Z1)
    m = T.occ.transpose(1, 0, 2)
    for name in ("occ", "obj", "wet", "flat", "hid"):
        arr = getattr(W, name)
        arr[s] = np.where(m, getattr(T, name).transpose(1, 0, 2), arr[s])
    for name in ("alb", "emi"):
        arr = getattr(W, name)
        arr[s] = np.where(m[..., None], getattr(T, name).transpose(1, 0, 2, 3), arr[s])


def station_row(W, em, ry, xa, n, esports, seed0, coin_budget):
    """一排机位：从 xa 开始连续 n 台，朝 -y。"""
    for k in range(n):
        x = xa + k * ST_W
        sid = seed0 + k
        occ = hash3(sid, 3, 5) < 0.72
        info = None
        if occ:
            who = CUSTOMERS[int(hash3(sid, 2, 9) * len(CUSTOMERS)) % len(CUSTOMERS)]
            info = dict(who=who, screen=SCREENS[sid % 8])
            if coin_budget[0] > 0 and hash3(sid, 7, 1) < 0.18:
                coin_budget[0] -= 1
                FLOATS.append(("coin", (x + 11, ry + 18, 42)))
        if esports:
            W.box(x, x + ST_W, ry - 2, ry + 26, -1, 0, esport_floor)
        A.station(W, 0, 0, info, F_CUR[0], em, esports=esports, ry=ry, sx0=x)
        kind = info["screen"] if info else "login"
        addL((x + 11, ry + 5, 24), A.SCREEN_COL[kind], 1.1 if info else 0.55, 14, d=(0, 1, -0.25), cone=1.6)
        if esports:
            addL((x + 11, ry + 14, 10), ["#ee5294", "#3eb4a6", "#4a84d8"][sid % 3], 0.5, 8)


F_CUR = [0]


def walker(W, cx, y0, who):
    """站立的客人（面朝 +y）"""
    st = A.CHAR_STYLE[who]
    O = A.OBJ_CHAR
    W.box(cx - 4, cx - 1, y0, y0 + 3, 0, 13, "#1c1c26", obj=O)
    W.box(cx + 1, cx + 4, y0 + 1, y0 + 4, 0, 13, "#1c1c26", obj=O)
    W.box(cx - 5, cx + 5, y0 - 1, y0 + 4, 13, 26, st["top"], obj=O)
    W.box(cx - 7, cx - 5, y0, y0 + 3, 15, 25, st["top"], obj=O)
    W.box(cx + 5, cx + 7, y0, y0 + 3, 15, 25, st["top"], obj=O)
    W.box(cx + 5, cx + 7, y0 + 1, y0 + 4, 13, 15, st["skin"], obj=O)
    W.box(cx - 3, cx + 3, y0 - 1, y0 + 5, 26, 32, st["skin"], obj=O)
    W.box(cx - 3, cx + 3, y0 - 1, y0 + 2, 30, 34, st["hair"], obj=O)
    W.box(cx - 3, cx + 3, y0 - 1, y0 + 5, 32, 34, st["hair"], obj=O)
    W.box(cx - 2, cx - 1, y0 + 5, y0 + 6, 28, 29, "#0c0a17", obj=O)
    W.box(cx + 1, cx + 2, y0 + 5, y0 + 6, 28, 29, "#0c0a17", obj=O)


def build(F):
    LIGHTS.clear()
    FLOATS.clear()
    F_CUR[0] = F
    W = World()
    em = {"smoke": [], "steam": [], "player": None}

    # ---------- 门外人行道 ----------
    W.box(-8, L + 24, L, L + 40, -12, -8, walk_col, wet=1)
    W.box(L, L + 24, -8, L, -12, -8, walk_col, wet=1)
    W.box(-8, L + 24, L + 34, L + 36, -12, -6, "#525266")
    W.box(-6, L, -6, L, -12, -1, "#3c3c4e")
    W.box(0, L, 0, L, -1, 0, floor_tiles)

    # ---------- 后墙 + 墙面装饰 ----------
    W.box(-6, L, -6, 0, -1, WH, wall_col)
    W.box(-6, 0, -6, L, -1, WH, wall_col)
    W.box(-6, L, -6, 0, WH, WH + 2, "#6e6e84")
    W.box(-6, 0, -6, L, WH, WH + 2, "#6e6e84")
    W.box(56, 172, 0, 3, 50, 80, "#0c0a17")
    for (a, b, c, d) in [(56, 172, 50, 51), (56, 172, 79, 80), (56, 57, 50, 80), (171, 172, 50, 80)]:
        W.box(a, b, 3, 4, c, d, "#cc3784", emi="#cc3784")
    W.paint_emi_face_y(64, 53, 4, text_bitmap("极速网吧", 12), "#ff86b4", scale=2)
    addL((114, 14, 66), "#ff86b4", 2.0, 34)
    W.box(184, 220, 0, 6, 74, 82, "#bcbccc")
    W.box(186, 218, 6, 7, 74, 76, "#6e6e84")
    W.box(0, 3, 64, 140, 54, 68, "#120f22")
    W.paint_emi_face_x(126, 55, 3, text_bitmap("包厢区", 12), "#ffd27e")
    addL((8, 100, 60), "#ffd27e", 1.0, 26)
    A.poster(W, 0, 0, 0, 0, "c", face="x", ya=196, yb=178, za=50, zb=72)

    bw, bd = 52, 44
    n = [0]
    occ_set = {1, 2, 4, 5, 6, 8, 9, 11, 12}

    def put_y(x0, y0):          # 朝 +y 的包厢
        n[0] += 1
        booth(W, x0, y0, bw, bd, n[0], F, occupied=(n[0] in occ_set))

    def put_x(x0, y0):          # 朝 +x 的包厢（镜像拼装）
        n[0] += 1
        idx = n[0]
        stamp_swapped(W, lambda T: booth(T, 0, 0, bw, bd, idx, F, occupied=(idx in occ_set), label=False),
                      x0, y0, bw, bd)
        W.box(x0 + bd - 1, x0 + bd, y0 + bw - 16, y0 + bw - 4, 4, 8, "#120f22")
        W.paint_emi_face_x(y0 + bw - 6, 4, x0 + bd, text_bitmap(str(idx), 8), "#ffd27e" if idx in occ_set else "#6e6e84")

    # 第一圈：贴墙（墙角留一个饮水/杂物角）
    for i in range(3):
        put_y(50 + i * bw, 0)
    for j in range(3):
        put_x(0, 50 + j * bw)
    W.box(4, 12, 4, 12, 0, 26, "#e6e6f0")
    W.box(5, 11, 5, 11, 26, 36, "#72a8f0", emi=lambda X, Y, Z: np.broadcast_to(hexc("#4a84d8") * 0.35, X.shape + (3,)))
    W.box(20, 23, 2, 5, 0, 9, "#d8444e")
    W.box(28, 36, 28, 36, 0, 8, "#663524")
    for k in range(9):
        a = k * 0.7
        W.box(int(32 + math.cos(a) * (2 + k % 3)), int(34 + math.cos(a) * (2 + k % 3)),
              int(32 + math.sin(a) * (2 + k % 3)), int(34 + math.sin(a) * (2 + k % 3)),
              8 + k * 2, 11 + k * 2, "#2a6636" if k % 2 else "#46944a")
    # 第二圈：L 形岛
    for i in range(4):
        put_y(66 + i * bw, 66)
    for j in range(2):
        put_x(66, 116 + j * bw)
    # 包厢区玻璃隔断
    for x in range(110, 276, 6):
        W.box(x, x + 1, 114, 115, 0, 16, "#8eaab4")
    W.box(110, 276, 114, 115, 16, 17, "#bcbccc")
    for y in range(114, 222, 6):
        W.box(114, 115, y, y + 1, 0, 16, "#8eaab4")
    W.box(114, 115, 114, 222, 16, 17, "#bcbccc")

    coins = [4]
    # ---------- 普通区：4 排 × 8 台，整齐对齐 ----------
    for r, ry in enumerate([132, 178, 224, 270]):
        station_row(W, em, ry, 126, 8, False, 100 + r * 10, coins)
    W.box(126, 302, 128, 130, -1, 0, "#3e5a70")

    # ---------- 水吧（右侧） ----------
    def counter_col(X, Y, Z):
        c = np.broadcast_to(hexc("#352b58"), X.shape + (3,)).copy()
        c[(X % 6 == 0) & (Z < 20)] = hexc("#2a2249")
        c[Z >= 20] = hexc("#54447a")
        return c

    bx0, by0 = 316, 236            # 水吧：吧台在 by0，后柜在 by0-22
    W.box(bx0, bx0 + 50, by0, by0 + 10, 0, 22, counter_col)
    W.box(bx0 - 2, bx0 + 52, by0 - 2, by0 + 12, 22, 24, "#8878ae")
    W.box(bx0, bx0 + 50, by0 + 10, by0 + 11, 4, 6, "#ee5294", emi="#ee5294")
    for k in range(4):
        sx_ = bx0 + 4 + k * 12
        W.box(sx_ + 2, sx_ + 4, by0 + 18, by0 + 20, 0, 12, "#2a2a38")
        W.box(sx_, sx_ + 6, by0 + 16, by0 + 22, 12, 14, "#b22a3e")
    W.box(bx0, bx0 + 50, by0 - 26, by0 - 20, 0, 40, "#211b3b")
    for i in range(3):
        W.box(bx0 + 2, bx0 + 48, by0 - 20, by0 - 16, 12 + i * 9, 13 + i * 9, "#525266")
        for j in range(6):
            cx_ = bx0 + 4 + j * 7
            W.box(cx_, cx_ + 4, by0 - 20, by0 - 17, 13 + i * 9, 18 + i * 9, ["#d8444e", "#f2a94a", "#cc3784", "#46944a", "#3460b4"][(i + j) % 5])
    W.box(bx0 + 8, bx0 + 42, by0 - 21, by0 - 20, 40, 50, "#0c0a17")
    W.paint_emi_face_y(bx0 + 15, 42, by0 - 20, text_bitmap("水吧", 8), "#62d4bc")
    A.character(W, bx0 + 25, by0 - 10, "staff", F, standing=True)
    for lx in (bx0 + 12, bx0 + 38):
        W.box(lx - 3, lx + 4, by0 + 1, by0 + 8, 50, 53, "#1c1c26")
        W.box(lx - 2, lx + 3, by0 + 2, by0 + 7, 49, 50, "#101018", emi="#ffd27e")
        W.box(lx, lx + 1, by0 + 4, by0 + 5, 53, WH, "#1c1c26")
        addL((lx, by0 + 5, 46), "#ffd27e", 1.3, 22, shadow=True)

    # ---------- 电竞区：2 排 × 7 台 ----------
    W.box(290, 446, 312, 394, -1, 0, esport_floor)
    for r, ry in enumerate([318, 364]):
        station_row(W, em, ry, 292, 7, True, 300 + r * 10, coins)
    W.box(282, 284, 330, 332, 0, 30, "#2a2a38")
    W.box(268, 298, 330, 332, 30, 42, "#0c0a17")
    W.paint_emi_face_y(271, 32, 332, text_bitmap("电竞区", 8), "#ee5294")
    addL((283, 334, 36), "#ee5294", 0.8, 16)
    FLOATS.append(("alert", (292 + 3 * ST_W + 11, 318 + 18, 44)))

    # ---------- 前台（左下，入口旁） ----------
    fx, fy = 430, 540
    W.box(fx, fx + 70, fy, fy + 10, 0, 22, counter_col)
    W.box(fx - 2, fx + 72, fy - 2, fy + 12, 22, 24, "#8878ae")
    W.box(fx, fx + 70, fy + 10, fy + 11, 4, 6, "#62d4bc", emi="#3eb4a6")
    W.box(fx + 8, fx + 20, fy - 2, fy, 24, 33, "#120f22")
    W.box(fx + 9, fx + 19, fy, fy + 1, 25, 32, "#101018",
          emi=lambda X, Y, Z: np.broadcast_to(hexc("#7ec86a") * 0.8, X.shape + (3,)))
    W.box(fx + 34, fx + 40, fy + 2, fy + 8, 24, 30, "#e6e6f0")
    W.box(fx + 34, fx + 40, fy + 2, fy + 8, 27, 28, "#d8444e")
    A.character(W, fx + 46, fy - 14, "staff", F, standing=True)
    # 后柜（矮柜 + 冰柜），不再用整面黑板
    W.box(fx - 2, fx + 72, fy - 34, fy - 26, 0, 20, "#352b58")
    W.box(fx - 2, fx + 72, fy - 34, fy - 26, 20, 22, "#8878ae")
    W.box(fx + 4, fx + 26, fy - 34, fy - 28, 22, 46, "#3c3c4e")

    def fridge_emi(X, Y, Z):
        e = np.broadcast_to(hexc("#62d4bc") * 0.38, X.shape + (3,)).copy()
        e[(Z - 24) % 8 == 0] = hexc("#bcbccc") * 0.6
        for k, cc in enumerate(["#d8444e", "#3460b4", "#46944a", "#f2a94a", "#ee5294"]):
            e[(((X - fx) // 3) % 5 == k) & ((X - fx) % 3 != 2) & ((Z - 24) % 8 >= 2)] = hexc(cc) * 0.75
        return e

    W.box(fx + 5, fx + 25, fy - 28, fy - 27, 24, 44, "#101018", emi=fridge_emi)
    W.box(fx + 34, fx + 68, fy - 33, fy - 27, 22, 36, "#0c0a17")
    W.paint_emi_face_y(fx + 37, 24, fy - 27, text_bitmap("前台", 8), "#62d4bc")
    W.paint_emi_face_y(fx + 37, 13 + 18, fy - 27, text_bitmap("包夜18", 8), "#d8444e") if False else None
    for lx in (fx + 16, fx + 50):
        W.box(lx - 3, lx + 4, fy + 1, fy + 8, 50, 53, "#1c1c26")
        W.box(lx - 2, lx + 3, fy + 2, fy + 7, 49, 50, "#101018", emi="#ffd27e")
        W.box(lx, lx + 1, fy + 4, fy + 5, 53, WH, "#1c1c26")
        addL((lx, fy + 5, 46), "#ffd27e", 1.3, 22, shadow=True)
    addL((fx + 15, fy - 22, 34), "#98ecd4", 0.8, 16)
    FLOATS.append(("coin", (fx + 46, fy - 14, 50)))

    # 入口：门口矮墙 + 玻璃门
    W.box(0, L, L - 3, L, 0, 6, "#2a2249")
    W.box(0, L, L - 3, L, 6, 7, "#8878ae")
    W.box(L - 3, L, 0, L, 0, 6, "#2a2249")
    W.box(L - 3, L, 0, L, 6, 7, "#8878ae")
    W.clear(440, 486, L - 3, L, 0, 7)
    W.box(444, 482, L - 16, L - 3, 0, 1, "#5e1526")
    W.box(438, 440, L - 3, L, 0, 40, "#9292a8")
    W.box(486, 488, L - 3, L, 0, 40, "#9292a8")
    W.box(438, 488, L - 3, L, 38, 40, "#9292a8")
    W.box(446, 480, L - 2, L - 1, 30, 36, "#0c0a17")
    W.paint_emi_face_y(450, 31, L - 1, text_bitmap("欢迎光临", 8), "#ee5294")
    addL((463, L - 4, 30), "#ee5294", 0.8, 18)
    # 排队的客人 + 巡场网管
    A.character(W, 318, 302, "staff", F, standing=True)
    A.CHAR_STYLE["walker1"] = dict(top="#f27c2c", top2="#c6581e", hair="#120f22", skin="#ca8e6a")
    A.CHAR_STYLE["walker2"] = dict(top="#72a8f0", top2="#3460b4", hair="#d8ac3a", skin="#eab68c")
    walker(W, 470, 566, "walker1")
    walker(W, 516, 452, "walker2")

    # ---------- 休闲区（右下）：沿一条线摆 ----------
    W.box(540, 558, 420, 438, 0, 40, "#cc3784")
    W.box(542, 556, 438, 439, 16, 38, "#101018",
          emi=lambda X, Y, Z: np.where(((X + Z) % 5 == 0)[..., None], hexc("#ffd27e") * 0.9, hexc("#a8ccff") * 0.4))
    W.box(540, 558, 420, 438, 40, 44, "#ffd27e", emi="#f2a94a")
    addL((549, 444, 34), "#ffd27e", 1.1, 20)
    W.box(562, 580, 420, 438, 0, 44, "#3460b4")

    def vend_emi(X, Y, Z):
        e = np.broadcast_to(hexc("#4a84d8") * 0.35, X.shape + (3,)).copy()
        rows_ = ((Z - 18) % 7) < 4
        for k, cc in enumerate(["#d8444e", "#f2a94a", "#46944a", "#ee5294", "#3460b4"]):
            e[rows_ & (((X - 564) // 3) % 5 == k)] = hexc(cc) * 0.7
        return e

    W.box(564, 578, 438, 439, 18, 42, "#101018", emi=vend_emi)
    addL((571, 446, 30), "#72a8f0", 0.8, 16)
    W.box(520, 584, 470, 482, 0, 8, "#1f7276")
    W.box(520, 584, 480, 484, 8, 18, "#17575f")
    W.box(524, 532, 452, 460, 0, 10, "#3e3e50")
    W.box(586, 594, 420, 428, 0, 8, "#663524")
    for k in range(9):
        a = k * 0.7
        lx = int(590 + math.cos(a) * (2 + k % 3))
        ly = int(424 + math.sin(a) * (2 + k % 3))
        W.box(lx, lx + 2, ly, ly + 2, 8 + k * 2, 11 + k * 2, "#2a6636" if k % 2 else "#46944a")
    W.box(410, 418, 400, 408, 0, 12, "#3c3c4e")

    for p in [(150, 150, 80), (260, 200, 80), (200, 300, 80), (330, 330, 80), (420, 420, 80), (300, 420, 80),
              (80, 80, 80), (140, 60, 80), (60, 140, 80), (480, 360, 80), (360, 500, 80), (500, 500, 80), (420, 300, 80),
              (300, 480, 80), (380, 240, 80)]:
        addL(p, "#a8ccff", 0.55, 70)
    return W, em


# ---------------------------------------------------------------------------
# UI（像素风，配色与引擎 PixelKit 一致）
# ---------------------------------------------------------------------------
UI = dict(ink=(7, 6, 13), night0=(12, 10, 23), night1=(18, 15, 34), night2=(25, 21, 46), night3=(33, 27, 59),
          plum=(53, 43, 88), plumHi=(84, 68, 122), lilac=(136, 120, 174), text=(230, 230, 240), dim=(146, 146, 168),
          amber=(255, 210, 126), amberDk=(212, 132, 58), neon=(238, 82, 148), cyan=(98, 212, 188),
          green=(126, 200, 106), red=(216, 68, 78), blue=(114, 168, 240), white=(255, 255, 255))
P = {".": None, "k": "#07060d", "w": "#ffffff", "y": "#ffd27e", "o": "#f2a94a", "b": "#d4843a", "r": "#d8444e",
     "p": "#ee5294", "c": "#62d4bc", "t": "#2a9290", "g": "#7ec86a", "s": "#bcbccc", "m": "#6e6e84", "u": "#72a8f0",
     "n": "#3460b4", "e": "#e6e6f0", "a": "#ca8e6a", "d": "#884a2c", "h": "#120f22", "v": "#8878ae", "l": "#433668",
     "q": "#a26a52", "j": "#5e1526", "f": "#2a6636"}
ICONS16 = {
    "gift": """
................
....kk....kk....
...kppk..kppk...
....kppkkppk....
.kkkkkkyykkkkkk.
.kppppppyppppppk
.kppppppyppppppk
.kkkkkkkykkkkkkk
..krrrrryrrrrrk.
..krrrrryrrrrrk.
..krrrrryrrrrrk.
..krrrrryrrrrrk.
..krrrrryrrrrrk.
..kkkkkkkkkkkkk.
................
................""",
    "trophy": """
................
...kkkkkkkkkk...
.kkkyyyyyyyyokkk
kyykyyyyyyyyokyk
kykkyyyyyyyyokky
kyk.kyyyyyyok.ky
.kyykyyyyyyokyk.
..kkkkyyyyokkk..
.....kkyyokk....
......kyok......
......kyok......
....kkkyookk....
...kbbbbbbbbk...
...kkkkkkkkkk...
................
................""",
    "wheel": """
................
.....kkkkkk.....
...kkrewrewkk...
..kweerwerweek..
..krrwkkkkwrrk..
.kerewk..kwerek.
.kwrrk.kk.krrwk.
.kreek.kk.keerk.
.kerwk....kwrek.
..krrwkkkkwrrk..
..kweerwerweek..
...kkrewrewkk...
.....kkkkkk.....
......kyyk......
.....kyyyyk.....
.....kkkkkk.....""",
    "gear": """
................
.......kk.......
...kk.kssk.kk...
..kssksssskssk..
..ksssssssssk...
...kssmmmmssk...
.kksssm..msssk..
kssssm....mssssk
kssssm....mssssk
.kksssm..msssk..
...kssmmmmssk...
..ksssssssssk...
..kssksssskssk..
...kk.kssk.kk...
.......kk.......
................""",
    "horn": """
................
...........kk...
.........kkpk...
.......kkppppk..
..kkkkkpppppppk.
.kssssppppppppk.
.ksssspppppppwk.
.ksssspppppppwk.
.kssssppppppppk.
..kkkkkpppppppk.
....kak.kkppppk.
....kak...kkpk..
....kkk.....kk..
................
................
................""",
    "headset": """
................
.....kkkkkk.....
...kkhhhhhhkk...
..khhkkkkkkhhk..
..khk.....kkhk..
.kkk.kaaaa.kkkk.
.kck.kaaaak.kck.
.kck.kakkak.kck.
.kck.kaaaak.kck.
.kkk.kaaaak.kkk.
..k...kaak...k..
..kk..kaak..kk..
...kkkeeeekkk...
....keeeeeek....
....kkkkkkkk....
................""",
    "monitor": """
................
.kkkkkkkkkkkkkk.
.knnnnnnnnnnnnk.
.knuuuuuuuuuunk.
.knuwwuuuuuuunk.
.knuwuuuuuuuunk.
.knuuuuuuuuuunk.
.knuuuuuuuuuunk.
.knnnnnnnnnnnnk.
.kkkkkkkkkkkkkk.
.......km.......
......kmmk......
....kkkkkkkk....
....kssssssk....
....kkkkkkkk....
................""",
    "wrench": """
................
..kk........kk..
.kssk......kssk.
kssmk......kmssk
ksk.k......k.ksk
.kskk......kksk.
..ksskk..kkssk..
...kkssksskk....
.....kssssk.....
....kkssssmk....
...kmmkkkkmmk...
..kmmk....kmmk..
.kmmk......kmmk.
.kkk........kkk.
................
................""",
    "staff": """
................
.....kkkkkk.....
....knnnnnnk....
...knnnnnnnnk...
...kkkkkkkkkk...
....kaaaaaak....
....kakaakak....
....kaaaaaak....
.....kaaaak.....
...kkkkkkkkkk...
..khhhhhhhhhhk..
..khhhhcchhhhk..
..khhhhcchhhhk..
..khhhhhhhhhhk..
..kkkkkkkkkkkk..
................""",
    "shop": """
................
..kkkkkkkkkkkk..
.krwrwrwrwrwrwk.
.krwrwrwrwrwrwk.
.kkkkkkkkkkkkkk.
..keeeeeeeeeek..
..keuuekkkeeek..
..keuuekyk.eek..
..keeeekyk.eek..
..keeeekkkkeek..
..keeeekyykeek..
..keeeekyykeek..
..kkkkkkkkkkkk..
................
................
................""",
    "cash": """
................
................
..kkkkkkkkkkkk..
.kggggggggggggk.
.kgfffggggfffgk.
.kgfggkkkkggfgk.
.kgggkgyygkgggk.
.kgggkgyygkgggk.
.kgfggkkkkggfgk.
.kgfffggggfffgk.
.kggggggggggggk.
..kkkkkkkkkkkk..
................
................
................
................""",
    "star": """
................
.......kk.......
......kyyk......
......kyyk......
.....kyyyyk.....
kkkkkkyyyyykkkkk
kyyyyyyyyyyyyyyk
.kyyyyyyyyyyyyk.
..kyyyyyyyyyyk..
...kyyyyyyyyk...
...kyyyykyyyk...
..kyyyk.kkyyyk..
..kyyk....kkyk..
..kkk.......kk..
................
................""",
    "seat": """
................
....kkkkkkkk....
...kuuuuuuuuk...
...kunnnnnnuk...
...kunnnnnnuk...
...kuuuuuuuuk...
...kkkkkkkkkk...
......kmmk......
....kkkkkkkk....
....ksssssssk...
....kkkkkkkk....
......kmmk......
...kkkkkkkkkk...
...k.k....k.k...
................
................""",
    "chat": """
................
..kkkkkkkkkkkk..
.keeeeeeeeeeeek.
.keekkkkkkkkeek.
.keeeeeeeeeeeek.
.keekkkkkkeeeek.
.keeeeeeeeeeeek.
.keekkkkkkkkeek.
.keeeeeeeeeeeek.
..kkkkeekkkkkk..
.....keek.......
.....kek........
.....kk.........
................
................
................""",
    "face": """
....kkkkkkk.....
...khhhhhhhk....
..khhhhhhhhhk...
..khhhhhhhhhhk..
..khaaaaaaahhk..
..kaaaaaaaaahk..
..kahhkakkhhak..
..kahhkakhhhak..
..kaaaaaaaaaak..
...kaaaqqaaak...
....kaaaaaak....
...koookkooook..
..kooooooooook..
..koooooooooook.
..koooooooooook.
................""",
}


def icon(name, scale=1):
    rows = ICONS16[name].strip("\n").split("\n")
    h, w = len(rows), max(len(r) for r in rows)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            c = P.get(ch)
            if c:
                px[x, y] = tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
    return im.resize((w * scale, h * scale), Image.NEAREST) if scale != 1 else im


_fonts = {}


def font(size):
    if size not in _fonts:
        _fonts[size] = ImageFont.truetype(A.FONT, size)
    return _fonts[size]


def T(d, xy, s, size, col, anchor="la", shadow=True):
    d.fontmode = "1"
    x, y = xy
    if shadow:
        d.text((x, y + 1), s, font=font(size), fill=UI["ink"], anchor=anchor)
    d.text((x, y), s, font=font(size), fill=col, anchor=anchor)


def tw(s, size):
    return int(font(size).getlength(s))


def panel(d, x, y, w, h, fill=None, alpha=228, accent=None, hi=None):
    C_ = UI
    d.rectangle([x + 1, y, x + w - 2, y + h - 1], fill=C_["ink"])
    d.rectangle([x, y + 1, x + w - 1, y + h - 2], fill=C_["ink"])
    d.rectangle([x + 1, y + 1, x + w - 2, y + h - 2], fill=(fill or C_["night1"]) + (alpha,))
    d.line([x + 2, y + 1, x + w - 3, y + 1], fill=hi or C_["plum"])
    d.line([x + 1, y + 2, x + 1, y + h - 3], fill=hi or C_["plum"])
    d.line([x + 2, y + h - 2, x + w - 3, y + h - 2], fill=C_["night0"])
    d.line([x + w - 2, y + 2, x + w - 2, y + h - 3], fill=C_["night0"])
    if accent:
        d.line([x + 3, y + 1, x + w - 4, y + 1], fill=accent)


def button(d, x, y, w, h, kind="normal"):
    C_ = UI
    face, hi, lo = {"primary": ((136, 74, 44), (242, 169, 74), (71, 36, 26)),
                    "active": ((136, 74, 44), (255, 210, 126), (71, 36, 26)),
                    "normal": (C_["night3"], C_["plumHi"], C_["night0"])}[kind]
    d.rectangle([x + 1, y + 2, x + w - 2, y + h - 1], fill=C_["ink"])
    d.rectangle([x, y + 3, x + w - 1, y + h - 2], fill=C_["ink"])
    d.rectangle([x + 1, y + h - 4, x + w - 2, y + h - 2], fill=lo)
    fh = h - 3
    d.rectangle([x + 1, y, x + w - 2, y + fh - 1], fill=C_["ink"])
    d.rectangle([x, y + 1, x + w - 1, y + fh - 2], fill=C_["ink"])
    d.rectangle([x + 1, y + 1, x + w - 2, y + fh - 2], fill=face)
    d.line([x + 2, y + 1, x + w - 3, y + 1], fill=hi)
    d.line([x + 1, y + 2, x + 1, y + fh - 3], fill=hi)
    d.line([x + 2, y + fh - 2, x + w - 3, y + fh - 2], fill=lo)


def segbar(d, x, y, w, h, v, col):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=UI["ink"])
    segs = (w - 1) // 3
    on = int(v * segs + 0.5)
    for i in range(segs):
        d.rectangle([x + 1 + i * 3, y + 1, x + 2 + i * 3, y + h - 2], fill=col if i < on else UI["night3"])


def dot(d, x, y):
    d.rectangle([x - 2, y - 3, x + 2, y + 3], fill=UI["ink"])
    d.rectangle([x - 3, y - 2, x + 3, y + 2], fill=UI["ink"])
    d.rectangle([x - 2, y - 2, x + 2, y + 2], fill=UI["red"])
    d.point((x - 1, y - 1), fill=(255, 160, 160))


def bubble(can, d, x, y, kind, text=""):
    """场景里的气泡：金币收入 / 投诉感叹号"""
    if kind == "coin":
        w = 14 + tw(text, 12) + 4
        x0 = x - w // 2
        panel(d, x0, y - 16, w, 15, fill=UI["night0"], alpha=230, hi=UI["amberDk"])
        cn = icon("star") if False else None
        d.ellipse([x0 + 3, y - 13, x0 + 11, y - 5], fill=UI["amber"], outline=UI["ink"])
        d.point((x0 + 6, y - 11), fill=UI["white"])
        T(d, (x0 + 13, y - 15), text, 12, UI["amber"])
        d.polygon([(x - 2, y - 2), (x + 2, y - 2), (x, y + 1)], fill=UI["ink"])
    else:
        panel(d, x - 8, y - 20, 16, 18, fill=(136, 74, 44), alpha=255, hi=UI["amber"])
        T(d, (x, y - 19), "!", 12, UI["white"], anchor="ma")
        d.polygon([(x - 2, y - 3), (x + 2, y - 3), (x, y + 1)], fill=UI["ink"])


def compose(scene, glow, floats):
    can = Image.fromarray(scene).convert("RGBA")
    arr = np.array(can).astype(np.int32)
    g = glow.astype(np.int32)
    arr[..., :3] = np.clip(arr[..., :3] + g[..., :3] * g[..., 3:4] // 255, 0, 255)
    can = Image.fromarray(arr.astype(np.uint8))
    d = ImageDraw.Draw(can, "RGBA")
    # 雨（只在门外）
    r = np.random.default_rng(5)
    for _ in range(60):
        x, y = int(r.integers(0, VW)), int(r.integers(600, VH))
        wx = (x - VW // 2)
        # 门外：x+y > 2*(y_s-C) 超过房间前沿
        if (y - C) * 2 < L + abs(wx) + 0:
            continue
        d.line([x, y, x, y + 3], fill=(142, 170, 180, 110))
    # 场景气泡
    vals = ["+12", "+8", "+15", "+6", "+10", "+18", "+9"]
    k = 0
    for kind, p in floats:
        sx, sy = scr(*p)
        if 0 <= sx < VW and 60 <= sy < VH - 90:
            bubble(can, d, sx, sy, kind, vals[k % len(vals)])
            k += 1

    # ===== 顶栏 =====
    panel(d, 4, 4, 112, 40, accent=UI["neon"])
    d.rectangle([8, 8, 39, 39], fill=UI["ink"])
    d.rectangle([9, 9, 38, 38], fill=UI["night3"])
    can.alpha_composite(icon("face", 2).crop((2, 0, 32, 30)), (9, 9))
    T(d, (44, 8), "极速网吧", 12, UI["text"])
    T(d, (44, 22), "Lv.3", 12, UI["amber"])
    segbar(d, 72, 26, 40, 6, 0.35, UI["cyan"])
    T(d, (44, 33), "老板 精神小伙", 8 if False else 12, UI["dim"]) if False else None
    # 资源胶囊
    def pill(x, w, ic, text, col, plus=True):
        panel(d, x, 10, w, 20, fill=UI["night0"], alpha=230)
        can.alpha_composite(icon(ic), (x + 2, 12))
        T(d, (x + 20, 13), text, 12, col)
        if plus:
            button(d, x + w - 17, 11, 16, 17, "primary")
            d.rectangle([x + w - 12, 18, x + w - 6, 19], fill=UI["white"])
            d.rectangle([x + w - 10, 16, x + w - 9, 21], fill=UI["white"])
    pill(120, 86, "cash", "8,250", UI["amber"])
    pill(210, 72, "star", "4.6", UI["amber"], plus=False)
    pill(286, 70, "seat", "38/52", UI["text"], plus=False)

    # ===== 左侧：今日任务 =====
    panel(d, 4, 50, 128, 70)
    T(d, (10, 54), "今日任务", 12, UI["amber"])
    T(d, (126, 54), "›", 12, UI["dim"], anchor="ra")
    tasks = [("营业额达到1万", "0/1", 0.0), ("升级3台电脑", "1/3", 0.33), ("接待客人50人", "23/50", 0.46)]
    for i, (t, n, v) in enumerate(tasks):
        y = 70 + i * 16
        d.rectangle([10, y + 5, 11, y + 6], fill=UI["cyan"])
        T(d, (15, y), t, 12, UI["text"])
        T(d, (126, y), n, 12, UI["dim"], anchor="ra")

    # 左侧圆形按钮
    def sidebtn(x, y, ic, label, red=False):
        panel(d, x, y, 34, 34, fill=UI["night1"], alpha=235, hi=UI["plumHi"])
        can.alpha_composite(icon(ic), (x + 9, y + 6))
        T(d, (x + 17, y + 22), label, 12, UI["text"], anchor="ma") if False else None
        T(d, (x + 17, y + 35), label, 12, UI["text"], anchor="ma")
        if red:
            dot(d, x + 31, y + 3)
    sidebtn(6, 126, "horn", "公告", red=True)
    sidebtn(6, 178, "chat", "投诉", red=True)

    # ===== 右侧功能按钮 =====
    right = [("gift", "签到", True), ("trophy", "成就", False), ("wheel", "活动", True), ("gear", "设置", False)]
    for i, (ic, lab, red) in enumerate(right):
        x = 324
        y = 50 + i * 52
        panel(d, x, y, 32, 32, fill=UI["night1"], alpha=235, hi=UI["plumHi"])
        can.alpha_composite(icon(ic), (x + 8, y + 7))
        T(d, (x + 16, y + 33), lab, 12, UI["text"], anchor="ma")
        if red:
            dot(d, x + 29, y + 3)

    # ===== 营业额卡片（右下） =====
    panel(d, 236, 628, 120, 42, accent=UI["green"])
    T(d, (242, 632), "今日营业额", 12, UI["dim"])
    T(d, (242, 646), "¥8,375", 24, UI["amber"]) if False else T(d, (242, 646), "¥8,375", 12, UI["amber"])
    can.alpha_composite(icon("cash").resize((16, 16), Image.NEAREST), (330, 644)) if False else None
    T(d, (350, 646), "+12%", 12, UI["green"], anchor="ra")
    # 小柱状图
    for i, h in enumerate([4, 6, 5, 8, 7, 10]):
        d.rectangle([292 + i * 4, 666 - h, 294 + i * 4, 665], fill=UI["green"] if i == 5 else UI["cyanDk"] if False else (31, 114, 118))

    # 时间小条（左下）
    panel(d, 4, 640, 96, 22, fill=UI["night0"], alpha=230)
    T(d, (10, 645), "第12天", 12, UI["cyan"])
    T(d, (96, 645), "23:41", 12, UI["text"], anchor="ra")

    # ===== 底部导航 =====
    nav = [("monitor", "经营", "active", True), ("wrench", "升级", "normal", True), ("staff", "员工", "normal", False),
           ("horn", "营销", "normal", False), ("shop", "商店", "normal", False)]
    panel(d, 0, VH - 72, VW, 72, fill=UI["night1"], alpha=245, accent=UI["neon"])
    bw = (VW - 8 - 4 * 4) // 5
    for i, (ic, lab, kind, red) in enumerate(nav):
        x = 4 + i * (bw + 4)
        y = VH - 66
        button(d, x, y, bw, 58, kind)
        can.alpha_composite(icon(ic, 2), (x + (bw - 32) // 2, y + 4))
        T(d, (x + bw // 2, y + 39), lab, 12, UI["amber"] if kind == "active" else UI["text"], anchor="ma")
        if red:
            dot(d, x + bw - 6, y + 5)
    return can


def main():
    print("[main] build")
    W, em = build(0)
    bounds = (-VW // 2, -C, VW - VW // 2, VH - C)
    print("[main] render, lights:", len(LIGHTS))
    img, meta, _ = A.render(W, LIGHTS, bounds)
    img = A.outline_chars(img, meta)
    img = A.wet_reflections(img, meta)
    # 空白处填暗色
    empty = img[..., 3] == 0
    img[empty, :3] = (12, 10, 23)
    img[..., 3] = 255
    glow = A.glow_layer(meta, radius=6, strength=0.6)
    can = compose(img, glow, list(FLOATS))
    os.makedirs(A.OUT_DOC, exist_ok=True)
    can.resize((VW * 2, VH * 2), Image.NEAREST).save(os.path.join(A.OUT_DOC, "main_ui.png"))
    Image.fromarray(img).resize((VW * 2, VH * 2), Image.NEAREST).save(os.path.join(A.OUT_DOC, "main_scene.png"))
    print("[main] done")


if __name__ == "__main__":
    main()
