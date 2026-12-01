#!/usr/bin/env python3
"""
双层剖面楼 · 竖屏构图效果图（只出预览图，确认后再接入引擎）

  1F：大厅三排机位 + 吧台 + 冰箱 + 售货机（第一阶段主场景）
  2F：三个包间 + 电竞区 + 娃娃机 + 楼梯口（第二阶段扩建 / 升级空间）
  楼顶：霓虹招牌；楼下：雨夜街道

输出 docs/art/mockup_2f.png（360x780 美术像素 ×2，含像素 HUD 与底部操作栏示意）
"""
import os, sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_art as A
from build_art import hexc, hash3, text_bitmap, World

# ---------------------------------------------------------------------------
# 尺寸：楼体宽度 (RX+RY+12) ≈ 330，放进 360 宽的屏幕
# ---------------------------------------------------------------------------
RX, RY = 172, 146
H1 = 176            # 2F 楼板高度（1F 层高，足够高才能不挡住 1F 内容）
H2 = 62             # 2F 墙高
A.RX, A.RY = RX, RY
A.X0, A.X1, A.Y0, A.Y1, A.Z0, A.Z1 = -10, 200, -12, 196, -16, H1 + H2 + 48
A.SX, A.SY, A.SZ = A.X1 - A.X0, A.Y1 - A.Y0, A.Z1 - A.Z0
A.INSIDE_ZMAX = H1 + H2

ST_W = 22
A.CHAR_STYLE["couple_a"] = dict(top="#ee5294", top2="#a42876", hair="#2c170f", skin="#eab68c", long=True)
A.CHAR_STYLE["couple_b"] = dict(top="#e6e6f0", top2="#9292a8", hair="#120f22", skin="#ca8e6a")


def floor_tiles(X, Y, Z):
    t = 16
    c = np.broadcast_to(hexc("#7a8ea0"), X.shape + (3,)).copy()
    chk = ((X // t + Y // t) % 2) == 0
    c[chk] = hexc("#64788c")
    c *= (0.82 + 0.18 * hash3(X // t, Y // t, 3))[..., None]
    c[((X % t) == 0) | ((Y % t) == 0)] = hexc("#3e5a70")
    c[hash3(X, Y, 9) > 0.985] *= 0.75
    return c


def carpet(X, Y, Z):
    c = np.broadcast_to(hexc("#352b58"), X.shape + (3,)).copy()
    pat = ((X + Y) % 12 < 2) | ((X - Y) % 12 < 2)
    c[pat] = hexc("#433668")
    c *= (0.9 + 0.2 * hash3(X // 2, Y // 2, 4))[..., None]
    return c


def wall_col(base, low, line):
    def f(X, Y, Z):
        c = np.broadcast_to(hexc(base), X.shape + (3,)).copy()
        zz = Z - Z.min()
        c[zz < 18] = hexc(low)
        c[zz == 18] = hexc(line)
        c *= (0.94 + 0.12 * hash3(X // 3, Y // 3, Z // 3))[..., None]
        return c
    return f


def slab_col(X, Y, Z):
    c = np.broadcast_to(hexc("#3c3c4e"), X.shape + (3,)).copy()
    c *= (0.92 + 0.16 * hash3(X, Y, Z))[..., None]
    return c


def road_col(X, Y, Z):
    c = np.broadcast_to(hexc("#1c1c26"), X.shape + (3,)).copy()
    c *= (0.85 + 0.3 * hash3(X // 2, Y // 2, Z))[..., None]
    lane = ((X // 10) % 2 == 0) & (np.abs(Y - (RY + 36)) < 1)
    c[lane] = hexc("#bcbccc")
    return c


def walk_col(X, Y, Z):
    c = np.broadcast_to(hexc("#3c3c4e"), X.shape + (3,)).copy()
    c[((X % 8) == 0) | ((Y % 8) == 0)] *= 0.7
    c *= (0.9 + 0.2 * hash3(X // 8, Y // 8, 1))[..., None]
    return c


def monitor(W, cx, ry, kind, F, seed, big=False):
    W.box(cx - 3, cx + 3, ry + 2, ry + 5, 14, 15, "#1c1c26")
    W.box(cx - 1, cx + 1, ry + 2, ry + 3, 15, 19, "#1c1c26")
    mw, mh = (18, 11) if big else (14, 10)
    W.box(cx - mw // 2, cx + mw // 2, ry + 1, ry + 3, 18, 18 + mh, "#0c0a17")
    sw, sh = mw - 2, mh - 2
    img = A.screen_image(kind, sw, sh, F, seed)
    for i in range(sw):
        for k in range(sh):
            xx = cx - mw // 2 + 1 + i
            zz = 18 + mh - 2 - k
            W.box(xx, xx + 1, ry + 2, ry + 3, zz, zz + 1, "#101018", emi=img[k, i])


def build(F):
    W = World()
    em = {"smoke": [], "steam": [], "player": None}

    # ================= 街道 =================
    W.box(-6, RX + 28, RY + 22, RY + 46, -16, -12, road_col, wet=1)
    W.box(RX + 14, RX + 28, -6, RY + 22, -16, -12, road_col, wet=1)
    W.box(-6, RX + 14, RY, RY + 22, -12, -8, walk_col, wet=1)
    W.box(RX, RX + 14, -6, RY, -12, -8, walk_col, wet=1)
    W.box(-6, RX + 14, RY + 20, RY + 22, -12, -7, "#525266")
    W.box(RX + 12, RX + 14, -6, RY + 22, -12, -7, "#525266")
    W.box(-6, RX, -6, RY, -12, 0, slab_col)

    # ================= 1F =================
    W.zoff = 0
    W.box(0, RX, 0, RY, -1, 0, floor_tiles)
    wc = wall_col("#433668", "#2a2249", "#6a5a92")
    W.box(-6, RX, -6, 0, -1, H1, wc)
    W.box(-6, 0, -6, RY, -1, H1, wc)
    W.box(0, RX, 0, 1, 0, 3, "#19152e")
    W.box(0, 1, 0, RY, 0, 3, "#19152e")

    # 后墙：窗 + 海报 + 价目 LED + 货架 + 冰箱
    wx0, wx1, wz0, wz1 = 22, 70, 30, 58
    W.clear(wx0, wx1, -6, 0, wz0, wz1)
    win = A.night_window(wx1 - wx0, wz1 - wz0, F)
    for i in range(wx1 - wx0):
        for k in range(wz1 - wz0):
            W.box(wx0 + i, wx0 + i + 1, -3, -2, wz1 - 1 - k, wz1 - k, "#101018", emi=win[k, i])
    W.box(wx0 - 2, wx1 + 2, -1, 1, wz0 - 2, wz0, "#8878ae")
    W.box(wx0 + (wx1 - wx0) // 2, wx0 + (wx1 - wx0) // 2 + 1, -2, -1, wz0, wz1, "#211b3b")
    A.poster(W, 78, 96, 32, 54, "a")
    A.poster(W, 100, 114, 34, 52, "b")
    W.box(118, 170, 0, 2, 52, 66, "#0c0a17")
    W.paint_emi_face_y(121, 54, 2, text_bitmap("包夜18元", 12), "#d8444e")
    for i in range(2):
        W.box(118, 134, 0, 7, 32 + i * 9, 33 + i * 9, "#525266")
        for j in range(3):
            cx = 119 + j * 5
            W.box(cx, cx + 4, 1, 5, 33 + i * 9, 38 + i * 9, ["#d8444e", "#f2a94a", "#cc3784"][(i + j) % 3])
            W.box(cx, cx + 4, 1, 5, 37 + i * 9, 38 + i * 9, "#e6e6f0")
    W.box(138, 168, 0, 10, 0, 46, "#3c3c4e")

    def fridge_emi(X, Y, Z):
        e = np.broadcast_to(hexc("#62d4bc") * 0.38, X.shape + (3,)).copy()
        e[(Z - 2) % 11 == 0] = hexc("#bcbccc") * 0.6
        canz = ((Z - 2) % 11 >= 2) & ((Z - 2) % 11 <= 6)
        for k, cc in enumerate(["#d8444e", "#3460b4", "#46944a", "#f2a94a", "#ee5294"]):
            e[canz & (((X - 140) // 3) % 5 == k) & ((X - 140) % 3 != 2)] = hexc(cc) * 0.75
        return e

    W.box(140, 166, 10, 11, 3, 43, "#101018", emi=fridge_emi)
    W.box(138, 168, 0, 10, 46, 48, "#e6e6f0")

    # 左墙：售货机 + 饮水机 + 灭火器 + 启事
    W.box(0, 14, 20, 40, 0, 46, "#881d32")

    def vend_emi(X, Y, Z):
        e = np.broadcast_to(hexc("#4a84d8") * 0.35, X.shape + (3,)).copy()
        rows = ((Z - 18) % 7) < 4
        for k, cc in enumerate(["#d8444e", "#f2a94a", "#46944a", "#ee5294", "#3460b4"]):
            e[rows & (((Y - 22) // 3) % 5 == k)] = hexc(cc) * 0.7
        return e

    W.box(14, 15, 23, 37, 19, 43, "#101018", emi=vend_emi)
    W.box(0, 8, 46, 54, 0, 26, "#e6e6f0")
    W.box(1, 7, 47, 53, 26, 36, "#72a8f0", emi=lambda X, Y, Z: np.broadcast_to(hexc("#4a84d8") * 0.35, X.shape + (3,)))
    W.box(0, 3, 60, 63, 0, 9, "#d8444e")
    W.box(0, 1, 58, 68, 26, 34, "#e6e6f0")
    W.box(1, 2, 60, 66, 28, 32, "#d8444e")
    A.poster(W, 0, 0, 0, 0, "c", face="x", ya=96, yb=80, za=28, zb=50)
    W.box(0, 3, 104, 140, 50, 62, "#120f22")
    W.paint_emi_face_x(130, 51, 3, text_bitmap("大厅", 12), "#62d4bc")

    # 吧台（右前）
    def counter_col(X, Y, Z):
        c = np.broadcast_to(hexc("#352b58"), X.shape + (3,)).copy()
        c[(X % 6 == 0) & (Z < 20)] = hexc("#2a2249")
        c[Z >= 20] = hexc("#54447a")
        return c

    W.box(124, 170, 40, 50, 0, 22, counter_col)
    W.box(124, 134, 14, 50, 0, 22, counter_col)
    W.box(122, 172, 38, 52, 22, 24, "#8878ae")
    W.box(122, 136, 12, 52, 22, 24, "#8878ae")
    W.box(124, 170, 50, 51, 4, 6, "#ee5294", emi="#ee5294")
    W.box(138, 150, 40, 42, 24, 33, "#120f22")
    W.box(139, 149, 42, 43, 25, 32, "#101018", emi=lambda X, Y, Z: np.broadcast_to(hexc("#7ec86a") * 0.8, X.shape + (3,)))
    W.box(156, 162, 42, 48, 24, 28, "#bcbccc")
    for lx in (140, 160):
        W.box(lx, lx + 1, 44, 45, 52, H1 - 6, "#1c1c26")
        W.box(lx - 3, lx + 4, 41, 48, 50, 53, "#1c1c26")
        W.box(lx - 2, lx + 3, 42, 47, 49, 50, "#101018", emi="#ffd27e")
    A.character(W, 150, 28, "staff", F, standing=True)

    # 1F 机位：三排 × 5
    seats1 = {
        (0, 0): dict(who="sleeper", screen="video"), (0, 1): None, (0, 2): dict(who="yellow", screen="fps"),
        (0, 3): dict(who="smoker", screen="dungeon"), (0, 4): None,
        (1, 0): dict(who="glasses", screen="moba"), (1, 1): dict(who="vest", screen="fps"), (1, 2): None,
        (1, 3): dict(who="hoodup", screen="chat"), (1, 4): None,
        (2, 0): None, (2, 1): dict(who="player", screen="dungeon"), (2, 2): dict(who="smoker2", screen="dungeon"),
        (2, 3): None, (2, 4): None,
    }
    rows1 = [24, 64, 104]
    for (r, c), info in seats1.items():
        A.station(W, r, c, info, F, em, esports=False, ry=rows1[r], sx0=6 + c * ST_W)
    # 前区：塑料凳 + 垃圾桶 + 绿植
    W.box(136, 146, 104, 114, 0, 12, "#1f7276")
    W.box(136, 146, 104, 114, 11, 12, "#2a9290")
    W.box(150, 158, 120, 128, 0, 12, "#1f7276")
    W.box(150, 158, 120, 128, 11, 12, "#2a9290")
    W.box(114, 122, 126, 134, 0, 12, "#3c3c4e")
    W.box(164, 172, 80, 88, 0, 8, "#663524")
    for k in range(9):
        a = k * 0.7
        lx = int(168 + math.cos(a) * (2 + k % 3))
        ly = int(84 + math.sin(a) * (2 + k % 3))
        W.box(lx, lx + 2, ly, ly + 2, 8 + k * 2, 11 + k * 2, "#2a6636" if k % 2 else "#46944a")

    # ================= 2F =================
    W.zoff = 0
    W.box(-6, RX, -6, RY, H1 - 6, H1, slab_col)                   # 楼板
    W.box(-6, RX, RY - 1, RY, H1 - 6, H1 - 5, "#6e6e84")           # 楼板边线
    W.box(RX - 1, RX, -6, RY, H1 - 6, H1 - 5, "#6e6e84")
    W.zoff = H1
    W.box(0, RX, 0, RY, -1, 0, carpet)
    wc2 = wall_col("#2a2249", "#211b3b", "#8878ae")
    W.box(-6, RX, -6, 0, -1, H2, wc2)
    W.box(-6, 0, -6, RY, -1, H2, wc2)
    W.box(-6, RX, -6, 0, H2, H2 + 2, "#6e6e84")
    W.box(-6, 0, -6, RY, H2, H2 + 2, "#6e6e84")
    # 玻璃护栏（前沿）+ 楼梯口
    for x in range(0, RX, 8):
        W.box(x, x + 1, RY - 2, RY - 1, 0, 12, "#9292a8")
    W.box(0, RX, RY - 2, RY - 1, 12, 13, "#bcbccc")
    for y in range(0, RY, 8):
        W.box(RX - 2, RX - 1, y, y + 1, 0, 12, "#9292a8")
    W.box(RX - 2, RX - 1, 0, RY, 12, 13, "#bcbccc")
    W.clear(136, 166, 96, 140, -6, 0)                              # 楼梯洞
    W.zoff = H1
    for y in range(96, 141, 6):
        W.box(135, 136, y, y + 1, 0, 12, "#9292a8")
    W.box(135, 136, 96, 141, 12, 13, "#bcbccc")
    W.box(135, 167, 95, 96, 12, 13, "#bcbccc")

    # 包间 ×3（后墙一排）
    booths = [(0, 44), (44, 88), (88, 132)]
    who_b = [("couple_a", "couple_b", "video"), ("headset", "headset2", "moba"), (None, None, "login")]
    for bi, (xa, xb) in enumerate(booths):
        W.box(xb - 2, xb, 0, 38, 0, 40, "#433668")                # 隔断
        W.box(xa, xb, 36, 38, 0, 14, "#433668")                    # 前矮墙
        W.box(xa, xb, 37, 38, 14, 15, "#8878ae")
        W.clear(xa + 14, xa + 26, 36, 38, 0, 14)                   # 门洞
        W.box(xa + 2, xb - 4, 0, 3, 46, 52, "#120f22")             # 门牌灯箱
        W.paint_emi_face_y(xa + 4, 47, 3, text_bitmap(f"包间{bi + 1}", 8), "#ffd27e")
        W.box(xa + 1, xb - 3, 2, 12, 12, 14, "#3e3e50")            # 桌
        a, b, kind = who_b[bi]
        for j, cxo in enumerate((xa + 11, xa + 29)):
            monitor(W, cxo, 2, kind, F, bi * 3 + j)
            W.box(cxo - 5, cxo + 5, 7, 10, 14, 15, "#2a2a38")
        W.box(xa + 2, xb - 4, 18, 30, 0, 9, "#5e1526")             # 双人沙发
        W.box(xa + 2, xb - 4, 28, 33, 9, 22, "#881d32")
        W.box(xa + 2, xb - 4, 18, 30, 9, 10, "#881d32")
        if a:
            A.character(W, xa + 11, 4, a, F)
            A.character(W, xa + 29, 4, b, F)
        W.box(xa + 18, xa + 22, 2, 4, 30, 34, "#ffd27e", emi="#f2a94a")   # 包间壁灯

    # 电竞区一排（RGB + 红色电竞椅）
    seats2 = [dict(who="headset", screen="moba"), dict(who="yellow", screen="fps"), None,
              dict(who="vest", screen="fps"), dict(who="headset2", screen="moba")]
    for c, info in enumerate(seats2):
        A.station(W, 1, c, info, F, em, esports=True, ry=60, sx0=6 + c * ST_W)
    W.box(0, 3, 60, 100, 34, 46, "#120f22")
    W.paint_emi_face_x(92, 35, 3, text_bitmap("电竞区", 12), "#ee5294")

    # 娃娃机 + 休息沙发
    W.box(142, 160, 4, 22, 0, 40, "#cc3784")
    W.box(144, 158, 22, 23, 16, 38, "#101018",
          emi=lambda X, Y, Z: np.where(((X + Z) % 5 == 0)[..., None], hexc("#ffd27e") * 0.9, hexc("#a8ccff") * 0.4))
    W.box(142, 160, 4, 22, 40, 44, "#ffd27e", emi="#f2a94a")
    W.box(140, 170, 50, 62, 0, 8, "#1f7276")
    W.box(140, 170, 60, 64, 8, 18, "#17575f")

    # 2F 后墙窗
    wx0, wx1 = 136, 170
    W.clear(wx0, wx1, -6, 0, 24, 48)
    win2 = A.night_window(wx1 - wx0, 24, F + 2)
    for i in range(wx1 - wx0):
        for k in range(24):
            W.box(wx0 + i, wx0 + i + 1, -3, -2, 47 - k, 48 - k, "#101018", emi=win2[k, i])

    # ================= 楼顶招牌 =================
    W.zoff = H1 + H2
    W.box(30, 31, -4, -2, 2, 8, "#3c3c4e")
    W.box(140, 141, -4, -2, 2, 8, "#3c3c4e")
    W.box(24, 146, -6, -2, 8, 38, "#0c0a17")
    for (a, b, c, d) in [(24, 146, 8, 9), (24, 146, 37, 38), (24, 25, 8, 38), (145, 146, 8, 38)]:
        W.box(a, b, -6, -2, c, d, "#cc3784", emi="#cc3784")
    sign = text_bitmap("极速网吧", 12)
    bmp = sign.copy()
    if F == 3:
        bmp[:, sign.shape[1] * 3 // 4:] = False
    W.paint_emi_face_y(32, 12, -2, bmp, "#ff86b4", scale=2)
    W.zoff = 0

    # 路灯（右侧人行道）
    W.box(RX + 8, RX + 10, 6, 8, -8, 60, "#2a2a38")
    W.box(RX + 8, RX + 10, 8, 22, 58, 60, "#2a2a38")
    W.box(RX + 6, RX + 12, 20, 28, 55, 58, "#2a2a38")
    W.box(RX + 7, RX + 11, 21, 27, 54, 55, "#101018", emi="#ffd27e")
    return W, em


def lights():
    L = []

    def add(p, col, I, r, d=None, cone=0, shadow=False):
        L.append(dict(p=np.array(p, np.float32), c=hexc(col), I=I, r=r,
                      d=None if d is None else np.array(d, np.float32) / np.linalg.norm(d), cone=cone, shadow=shadow))

    for r, ry in enumerate([24, 64, 104]):
        for c in range(5):
            add((6 + c * ST_W + 11, ry + 5, 24), "#72a8f0", 1.1, 15, d=(0, 1, -0.25), cone=1.6)
    for c in range(5):
        add((6 + c * ST_W + 11, 65, H1 + 24), ["#ee5294", "#3eb4a6", "#4a84d8", "#ee5294", "#f2a94a"][c], 1.2, 15,
            d=(0, 1, -0.25), cone=1.4)
        add((6 + c * ST_W + 11, 74, H1 + 10), ["#ee5294", "#3eb4a6", "#4a84d8", "#ee5294", "#f2a94a"][c], 0.6, 9)
    for xa in (0, 44, 88):
        add((xa + 20, 8, H1 + 30), "#ffd27e", 1.0, 18)
        add((xa + 20, 6, H1 + 24), "#72a8f0", 0.8, 14, d=(0, 1, -0.2), cone=1.2)
    for p in [(30, 40, 60), (100, 50, 60), (50, 110, 60), (110, 120, 60)]:
        add(p, "#a8ccff", 0.55, 70)
    for p in [(50, 90, H1 + 55), (120, 110, H1 + 55)]:
        add(p, "#a8ccff", 0.35, 60)
    add((140, 44, 47), "#ffd27e", 1.4, 22, shadow=True)
    add((160, 44, 47), "#ffd27e", 1.4, 22, shadow=True)
    add((152, 14, 24), "#98ecd4", 0.9, 18)
    add((18, 30, 30), "#a8ccff", 0.6, 14)
    add((150, 52, 5), "#ee5294", 0.6, 12)
    add((150, 26, H1 + 30), "#ff86b4", 1.0, 20)
    add((140, 4, 58), "#d8444e", 0.5, 14)
    add((RX + 9, 24, 50), "#ffd27e", 2.2, 34, shadow=True)
    add((85, 6, H1 + H2 + 22), "#ff86b4", 2.0, 40)
    return L


# ---------------------------------------------------------------------------
# 效果图合成：远景 + 楼 + 辉光 + 像素 HUD / 操作栏示意
# ---------------------------------------------------------------------------
UI_C = dict(ink=(7, 6, 13), night0=(12, 10, 23), night1=(18, 15, 34), night2=(25, 21, 46), night3=(33, 27, 59),
            plum=(53, 43, 88), plumHi=(84, 68, 122), text=(230, 230, 240), dim=(146, 146, 168),
            amber=(255, 210, 126), neon=(238, 82, 148), cyan=(98, 212, 188), green=(126, 200, 106),
            red=(216, 68, 78), blue=(114, 168, 240))
FONT = A.FONT


def ptext(d, xy, s, size, col, anchor="la"):
    f = ImageFont.truetype(FONT, size)
    d.fontmode = "1"
    x, y = xy
    d.text((x, y + 1), s, font=f, fill=UI_C["ink"], anchor=anchor)
    d.text((x, y), s, font=f, fill=col, anchor=anchor)


def panel(d, x, y, w, h, accent=None):
    C = UI_C
    d.rectangle([x + 1, y, x + w - 2, y + h - 1], fill=C["ink"])
    d.rectangle([x, y + 1, x + w - 1, y + h - 2], fill=C["ink"])
    d.rectangle([x + 1, y + 1, x + w - 2, y + h - 2], fill=C["night1"] + (236,))
    d.line([x + 2, y + 1, x + w - 3, y + 1], fill=C["plum"])
    d.line([x + 1, y + 2, x + 1, y + h - 3], fill=C["plum"])
    d.line([x + 2, y + h - 2, x + w - 3, y + h - 2], fill=C["night0"])
    if accent:
        d.line([x + 3, y + 1, x + w - 4, y + 1], fill=accent)


def button(d, x, y, w, h, primary=False):
    C = UI_C
    face, hi, lo = ((136, 74, 44), (242, 169, 74), (71, 36, 26)) if primary else (C["night3"], C["plumHi"], C["night0"])
    d.rectangle([x + 1, y + 2, x + w - 2, y + h - 1], fill=C["ink"])
    d.rectangle([x, y + 3, x + w - 1, y + h - 2], fill=C["ink"])
    d.rectangle([x + 1, y + h - 4, x + w - 2, y + h - 2], fill=lo)
    fh = h - 4
    d.rectangle([x + 1, y, x + w - 2, y + fh - 1], fill=C["ink"])
    d.rectangle([x, y + 1, x + w - 1, y + fh - 2], fill=C["ink"])
    d.rectangle([x + 1, y + 1, x + w - 2, y + fh - 2], fill=face)
    d.line([x + 2, y + 1, x + w - 3, y + 1], fill=hi)
    d.line([x + 1, y + 2, x + 1, y + fh - 3], fill=hi)
    d.line([x + 2, y + fh - 2, x + w - 3, y + fh - 2], fill=lo)


def segbar(d, x, y, w, h, v, col):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=UI_C["ink"])
    segs = (w - 1) // 3
    on = int(v * segs + 0.5)
    for i in range(segs):
        d.rectangle([x + 1 + i * 3, y + 1, x + 2 + i * 3, y + h - 2], fill=col if i < on else UI_C["night3"])


def mockup(bg, glow, bd):
    VW, VH = 360, 780
    HUD_H, BAR_H = 74, 118
    can = Image.new("RGBA", (VW, VH), UI_C["night0"] + (255,))
    sh, sw = bg.shape[:2]
    area_top, area_bot = HUD_H, VH - BAR_H
    ox = VW // 2 - BUILD_CX
    oy = area_top + (area_bot - area_top - sh) // 2 + 6
    horizon_scene = oy + 40
    by = 600 - horizon_scene
    can.alpha_composite(Image.fromarray(bd).crop((60, by, 60 + VW, by + VH)), (0, 0))
    can.alpha_composite(Image.fromarray(bg), (ox, oy))
    arr = np.array(can).astype(np.int32)
    g = glow.astype(np.int32)
    ys, xs = slice(max(0, oy), min(VH, oy + g.shape[0])), slice(max(0, ox), min(VW, ox + g.shape[1]))
    gg = g[ys.start - oy:ys.stop - oy, xs.start - ox:xs.stop - ox]
    arr[ys, xs, :3] = np.clip(arr[ys, xs, :3] + gg[..., :3] * gg[..., 3:4] // 255, 0, 255)
    can = Image.fromarray(arr.astype(np.uint8))
    # 雨
    d = ImageDraw.Draw(can, "RGBA")
    r = np.random.default_rng(5)
    for _ in range(170):
        x, y = int(r.integers(0, VW)), int(r.integers(HUD_H, VH - BAR_H))
        px, py = x - ox, y - oy
        if 0 <= px < sw and 0 <= py < sh and bg[py, px, 3] > 0 and py < sh - 40:
            continue
        d.line([x, y, x, y + 3], fill=(142, 170, 180, 90))
    icons = Image.open(os.path.join(A.OUT_TEX, "ui_icons.png")).convert("RGBA")
    import re
    man = open(A.OUT_LUA, encoding="utf-8").read()
    rects = {}
    for name in ["coin", "energy", "food", "mood", "health", "clean", "clock", "work", "bar", "cash", "seat", "out", "sleep"]:
        m = re.search(name + r" = \{\s*x = (\d+),\s*y = (\d+),\s*w = (\d+),\s*h = (\d+)", man)
        if m:
            x, y, w, h = map(int, m.groups())
            rects[name] = icons.crop((x, y, x + w, y + h))
    # HUD
    panel(d, 6, 6, VW - 12, HUD_H - 10, accent=UI_C["neon"])
    can.alpha_composite(rects["clock"], (14, 15))
    ptext(d, (27, 14), "第3天 周日 23:41", 12, UI_C["cyan"])
    can.alpha_composite(rects["coin"].resize((18, 18), Image.NEAREST), (VW - 104, 12))
    ptext(d, (VW - 14, 10), "¥68", 24, UI_C["amber"], anchor="ra")
    stats = [("energy", 0.46, UI_C["amber"]), ("food", 0.28, (242, 169, 74)), ("mood", 0.55, UI_C["green"]),
             ("health", 0.72, UI_C["neon"]), ("clean", 0.31, UI_C["cyan"])]
    gw = (VW - 28) // 5
    for i, (n, v, col) in enumerate(stats):
        x = 14 + i * gw
        can.alpha_composite(rects[n], (x, 38))
        segbar(d, x + 12, 40, gw - 18, 6, v, col if v > 0.3 else UI_C["red"])
    ptext(d, (14, 50), "盘店", 12, UI_C["dim"])
    d.rectangle([40, 55, VW - 60, 58], fill=UI_C["ink"])
    d.rectangle([41, 56, 44, 57], fill=UI_C["neon"])
    ptext(d, (VW - 14, 50), "0.1%", 12, UI_C["dim"], anchor="ra")
    # 场景内标注：玩家头顶箭头 + 飘字
    # 操作栏
    by0 = VH - BAR_H + 4
    panel(d, 6, by0, VW - 12, BAR_H - 10)
    labels = [("work", "开工", True), ("bar", "吧台", False), ("cash", "出金", False),
              ("seat", "座位", False), ("out", "出门", False), ("sleep", "过夜", False)]
    bw = (VW - 12 - 12 - 12) // 3
    for i, (ic, lab, prim) in enumerate(labels):
        col, row = i % 3, i // 3
        x = 12 + col * (bw + 6)
        y = by0 + 6 + row * 50
        button(d, x, y, bw, 46, prim)
        tw = 48 + 4 + 16
        can.alpha_composite(rects[ic], (x + (bw - tw) // 2, y + 13))
        ptext(d, (x + (bw - tw) // 2 + 20, y + 9), lab, 24, UI_C["amber"] if prim else UI_C["text"])
    return can


def main():
    A.make_lights = lights
    L = lights()
    frames = []
    bounds = None
    for f in (0,):
        W, em = build(f)
        img, meta, bounds = A.render(W, L, bounds)
        img = A.outline_chars(img, meta)
        img = A.wet_reflections(img, meta)
        frames.append((img, meta, em))
    img, meta, em = frames[0]
    print("[2F] scene size", img.shape[1], img.shape[0])
    global BUILD_CX
    BUILD_CX = ((-(RY + 6)) + (RX + 6)) // 2 - bounds[0]
    glow = A.glow_layer(meta, radius=6, strength=0.6)
    bd = A.backdrop(480, 960)
    can = mockup(img, glow, bd)
    # 玩家箭头
    d = ImageDraw.Draw(can)
    if em["player"]:
        px, py = A.proj(*em["player"], bounds)
        sw, sh = img.shape[1], img.shape[0]
        ox = 360 // 2 - BUILD_CX
        oy = 74 + (780 - 118 - 74 - sh) // 2 + 6
        x, y = ox + px, oy + py - 6
        for k, w in enumerate((7, 5, 3, 1)):
            d.rectangle([x - w // 2 - 1, y + k - 1, x + w // 2 + 1, y + k + 1], fill=UI_C["ink"])
        for k, w in enumerate((7, 5, 3, 1)):
            d.rectangle([x - w // 2, y + k, x + w // 2, y + k], fill=UI_C["amber"])
        ptext(d, (x, y - 16), "+2.4万金", 12, UI_C["amber"], anchor="ma")
    os.makedirs(A.OUT_DOC, exist_ok=True)
    can.resize((720, 1560), Image.NEAREST).save(os.path.join(A.OUT_DOC, "mockup_2f.png"))
    Image.fromarray(img).resize((img.shape[1] * 3, img.shape[0] * 3), Image.NEAREST).save(
        os.path.join(A.OUT_DOC, "scene2f_x3.png"))
    print("[2F] done")


if __name__ == "__main__":
    main()
