#!/usr/bin/env python3
"""
Demo 素材管线（主界面：单层网吧，等距，铺满竖屏）

结构：背景（地面、墙、墙饰，烘焙光照与接触阴影） + 精灵（家具/人物/包厢分件，按深度排序绘制）
  * 物体在背景渲染时是"隐藏体素"：不画出来，但参与 AO 和阴影，所以地上有桌椅的影子
  * 每种精灵单独渲染一次（多帧的渲染多次），带锚点；场景里的每个摆放只记录 类型/锚点/翻转/排序
  * 以后把 assets/Textures/wangba/sprites/*.png 换成手绘图即可，引擎按锚点摆放

输出：
  assets/Textures/wangba/bg.png, glow.png, sprites/*.png, ui_icons.png
  scripts/wangba/ArtManifest.lua
  docs/art/demo_preview.png（按清单合成的预览，用来核对引擎绘制结果）
"""
import os, sys, math, shutil
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_art as A
import build_main as M
from build_art import hexc, hash3, text_bitmap, World

np.seterr(over="ignore")

ROOT = A.ROOT
OUT = os.path.join(ROOT, "assets", "Textures", "wangba")
OUT_SPR = os.path.join(OUT, "sprites")
PREFIX = "Textures/wangba/"
L, WH, C, VW, VH = M.L, M.WH, M.C, M.VW, M.VH
ST_W = 22
# 背景渲染范围：比设计视口 360x780 四周多留一点，适配更宽/更长的屏幕
PAD_X, PAD_TOP, PAD_BOT = 24, 0, 80
BOUNDS = (-VW // 2 - PAD_X, -C - PAD_TOP, VW - VW // 2 + PAD_X, VH - C + PAD_BOT)
BG_W, BG_H = BOUNDS[2] - BOUNDS[0], BOUNDS[3] - BOUNDS[1]
VIEW_X, VIEW_Y = PAD_X, PAD_TOP          # 设计视口在背景图里的左上角


def proj_bg(x, y, z=0):
    return (x - y) - BOUNDS[0], (x + y) // 2 - z - BOUNDS[1]


# =====================================================================
# 精灵类型
# =====================================================================
TYPES = {}       # name -> dict(build, anchor, frames, outline, lights)


def sprite_type(name, anchor, frames=1, outline=False, size=(80, 80)):
    def deco(fn):
        TYPES[name] = dict(build=fn, anchor=anchor, frames=frames, outline=outline, size=size)
        return fn
    return deco


def counter_col(X, Y, Z):
    c = np.broadcast_to(hexc("#352b58"), X.shape + (3,)).copy()
    c[(X % 6 == 0) & (Z < 20)] = hexc("#2a2249")
    c[Z >= 20] = hexc("#54447a")
    return c


# ---------- 机位 ----------
def desk_unit(W, sx0, ry, esports):
    cx = sx0 + ST_W // 2
    top = "#211b3b" if esports else "#3e3e50"
    W.box(sx0, sx0 + ST_W, ry, ry + 12, 12, 14, top)
    W.box(sx0, sx0 + ST_W, ry + 11, ry + 12, 12, 13, "#2a2249" if esports else "#525266")
    W.box(sx0, sx0 + 1, ry, ry + 12, 0, 12, "#2a2a38")
    if esports:
        W.box(sx0, sx0 + ST_W, ry + 12, ry + 13, 11, 12, "#ee5294", emi="#ee5294")
    W.box(sx0, sx0 + 1, ry, ry + 10, 14, 22, "#2a2249" if esports else "#24384f")
    W.box(sx0 + ST_W - 7, sx0 + ST_W - 2, ry + 2, ry + 10, 0, 11, "#1c1c26")
    if esports:
        W.box(sx0 + ST_W - 7, sx0 + ST_W - 2, ry + 10, ry + 11, 2, 10, "#101018", emi="#3eb4a6")
    else:
        W.box(sx0 + ST_W - 6, sx0 + ST_W - 5, ry + 10, ry + 11, 8, 9, "#101018", emi="#7ec86a")
    W.box(cx - 3, cx + 3, ry + 2, ry + 5, 14, 15, "#1c1c26")
    W.box(cx - 1, cx + 1, ry + 2, ry + 3, 15, 19, "#1c1c26")
    mw, mh = (18, 11) if esports else (16, 11)
    W.box(cx - mw // 2, cx + mw // 2, ry + 1, ry + 3, 18, 18 + mh, "#0c0a17")

    def kb(X, Y, Z):
        cc = np.broadcast_to(hexc("#2a2a38"), X.shape + (3,)).copy()
        cc[(X + Y) % 2 == 0] = hexc("#3c3c4e")
        return cc
    W.box(cx - 6, cx + 6, ry + 6, ry + 9, 14, 15, kb)
    if esports:
        W.box(cx - 6, cx + 6, ry + 9, ry + 10, 14, 15, "#101018", emi="#7e1f66")
    W.box(cx + 8, cx + 10, ry + 7, ry + 9, 14, 15, "#525266")


def screen_unit(W, sx0, ry, esports, kind, f, seed=3):
    cx = sx0 + ST_W // 2
    mw, mh = (18, 11) if esports else (16, 11)
    sw, sh = mw - 2, mh - 2
    img = A.screen_image(kind, sw, sh, f, seed)
    for i in range(sw):
        for k in range(sh):
            xx = cx - mw // 2 + 1 + i
            zz = 18 + mh - 2 - k
            W.box(xx, xx + 1, ry + 2, ry + 3, zz, zz + 1, "#101018", emi=img[k, i])


def chair_unit(W, cx, ry, esports):
    col = "#881d32" if esports else "#2a2a38"
    W.box(cx - 1, cx + 1, ry + 17, ry + 19, 2, 8, "#1c1c26")
    W.box(cx - 5, cx + 5, ry + 17, ry + 19, 0, 1, "#1c1c26")
    W.box(cx - 1, cx + 1, ry + 13, ry + 23, 0, 1, "#1c1c26")
    W.box(cx - 6, cx + 6, ry + 13, ry + 23, 8, 11, col)
    top = 27 if esports else 23
    W.box(cx - 6, cx + 6, ry + 22, ry + 24, 11, top, col)
    if esports:
        W.box(cx - 1, cx + 1, ry + 24, ry + 25, 12, top - 2, "#e6e6f0")
        W.box(cx - 4, cx + 4, ry + 22, ry + 24, top, top + 2, col)


SCREEN_KINDS = ["dungeon", "fps", "moba", "video", "chat", "login"]

for esp in (False, True):
    nm = "esports" if esp else "normal"
    TYPES[f"desk_{nm}"] = dict(build=(lambda e: lambda W, bx, by, f: desk_unit(W, bx, by, e))(esp),
                               anchor=(11, 6), frames=1, outline=False)
    TYPES[f"chair_{nm}"] = dict(build=(lambda e: lambda W, bx, by, f: chair_unit(W, bx + 11, by, e))(esp),
                                anchor=(11, 21), frames=1, outline=False)
    for kind in SCREEN_KINDS:
        TYPES[f"scr_{nm}_{kind}"] = dict(
            build=(lambda e, k: lambda W, bx, by, f: screen_unit(W, bx, by, e, k, f))(esp, kind),
            anchor=(11, 6), frames=4, outline=False, emissive_only=True)

# ---------- 人物 ----------
SEATED = ["sleeper", "yellow", "smoker", "headset", "vest", "headset2", "hoodup", "glasses", "smoker2",
          "c1", "c2", "c3", "c4", "c5", "couple_a", "couple_b"]
for who in SEATED:
    TYPES[f"char_{who}"] = dict(build=(lambda w: lambda W, bx, by, f: A.character(W, bx, by, w, f))(who),
                                anchor=(0, 17), frames=1 if who == "sleeper" else 2, outline=True)
TYPES["char_staff"] = dict(build=lambda W, bx, by, f: A.character(W, bx, by, "staff", 0, standing=True),
                           anchor=(0, 2), frames=1, outline=True)
for wk in ("walker1", "walker2"):
    TYPES[f"char_{wk}"] = dict(build=(lambda w: lambda W, bx, by, f: M.walker(W, bx, by, w))(wk),
                               anchor=(0, 2), frames=1, outline=True)
A.CHAR_STYLE["walker1"] = dict(top="#f27c2c", top2="#c6581e", hair="#120f22", skin="#ca8e6a")
A.CHAR_STYLE["walker2"] = dict(top="#72a8f0", top2="#3460b4", hair="#d8ac3a", skin="#eab68c")

# ---------- 包厢（分件：后 / 沙发 / 前） ----------
BW, BD = 52, 44
BOOTH_MON = [BW // 4 + 2, 3 * BW // 4 - 2]


def booth_back(W, x0, y0, occupied):
    part = "#433668"
    W.box(x0, x0 + 2, y0, y0 + BD - 2, 0, 30, part)
    W.box(x0, x0 + BW, y0, y0 + 2, 0, 30, part)
    W.box(x0, x0 + BW, y0, y0 + 2, 30, 31, "#8878ae")
    W.box(x0, x0 + 2, y0, y0 + BD - 2, 30, 31, "#8878ae")
    W.box(x0 + 2, x0 + BW - 2, y0 + 2, y0 + 12, 12, 14, "#3e3e50")
    for cxo in BOOTH_MON:
        cx = x0 + cxo
        W.box(cx - 3, cx + 3, y0 + 4, y0 + 7, 14, 15, "#1c1c26")
        W.box(cx - 1, cx + 1, y0 + 4, y0 + 5, 15, 19, "#1c1c26")
        W.box(cx - 7, cx + 7, y0 + 3, y0 + 5, 18, 28, "#0c0a17")
        W.box(cx - 5, cx + 5, y0 + 9, y0 + 12, 14, 15, "#2a2a38")
    if occupied:
        W.box(x0 + BW // 2 - 2, x0 + BW // 2 + 2, y0 + 2, y0 + 4, 24, 27, "#101018", emi="#f2a94a")


def booth_screen(W, cx, y0, kind, f, seed=5):
    img = A.screen_image(kind, 12, 8, f, seed)
    for i in range(12):
        for k in range(8):
            xx = cx - 6 + i
            zz = 18 + 8 - k
            W.box(xx, xx + 1, y0 + 4, y0 + 5, zz, zz + 1, "#101018", emi=img[k, i])


def booth_sofa(W, x0, y0):
    W.box(x0 + 3, x0 + BW - 3, y0 + 18, y0 + 28, 0, 9, "#5e1526")
    W.box(x0 + 3, x0 + BW - 3, y0 + 26, y0 + 31, 9, 20, "#881d32")
    W.box(x0 + 3, x0 + BW - 3, y0 + 18, y0 + 28, 9, 10, "#881d32")


def booth_front(W, x0, y0):
    part = "#433668"
    W.box(x0 + BW - 2, x0 + BW, y0, y0 + BD, 0, 30, part)
    W.box(x0 + BW - 2, x0 + BW, y0, y0 + BD, 30, 31, "#8878ae")
    W.box(x0, x0 + BW - 18, y0 + BD - 2, y0 + BD, 0, 10, part)
    W.box(x0 + BW - 6, x0 + BW, y0 + BD - 2, y0 + BD, 0, 10, part)
    W.box(x0, x0 + BW - 18, y0 + BD - 2, y0 + BD, 10, 11, "#8878ae")
    W.box(x0 + BW - 6, x0 + BW, y0 + BD - 2, y0 + BD, 10, 11, "#8878ae")
    W.box(x0 + 2, x0 + 2, y0 + BD - 2, y0 + BD - 2, 0, 0, part)
    W.box(x0 + 4, x0 + 16, y0 + BD - 1, y0 + BD, 4, 8, "#120f22")       # 门牌底板（数字由引擎叠加）


TYPES["booth_back_on"] = dict(build=lambda W, bx, by, f: booth_back(W, bx, by, True), anchor=(26, 4), frames=1)
TYPES["booth_back_off"] = dict(build=lambda W, bx, by, f: booth_back(W, bx, by, False), anchor=(26, 4), frames=1)
TYPES["booth_sofa"] = dict(build=lambda W, bx, by, f: booth_sofa(W, bx, by), anchor=(26, 24), frames=1)
TYPES["booth_front"] = dict(build=lambda W, bx, by, f: booth_front(W, bx, by), anchor=(26, 44), frames=1)
for kind in SCREEN_KINDS:
    TYPES[f"scr_booth_{kind}"] = dict(build=(lambda k: lambda W, bx, by, f: booth_screen(W, bx, by, k, f))(kind),
                                      anchor=(0, 6), frames=4, emissive_only=True)


# ---------- 前台 / 水吧 / 休闲区 ----------
def fd_back(W, fx, fy):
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


def fd_counter(W, fx, fy):
    W.box(fx, fx + 70, fy, fy + 10, 0, 22, counter_col)
    W.box(fx - 2, fx + 72, fy - 2, fy + 12, 22, 24, "#8878ae")
    W.box(fx, fx + 70, fy + 10, fy + 11, 4, 6, "#101018", emi="#3eb4a6")
    W.box(fx + 8, fx + 20, fy - 2, fy, 24, 33, "#120f22")
    W.box(fx + 9, fx + 19, fy, fy + 1, 25, 32, "#101018",
          emi=lambda X, Y, Z: np.broadcast_to(hexc("#7ec86a") * 0.8, X.shape + (3,)))
    W.box(fx + 34, fx + 40, fy + 2, fy + 8, 24, 30, "#e6e6f0")
    W.box(fx + 34, fx + 40, fy + 2, fy + 8, 27, 28, "#d8444e")
    for lx in (fx + 16, fx + 50):
        W.box(lx - 3, lx + 4, fy + 1, fy + 8, 50, 53, "#1c1c26")
        W.box(lx - 2, lx + 3, fy + 2, fy + 7, 49, 50, "#101018", emi="#ffd27e")
        W.box(lx, lx + 1, fy + 4, fy + 5, 53, WH, "#1c1c26")


def wb_back(W, bx0, by0):
    W.box(bx0, bx0 + 50, by0 - 26, by0 - 20, 0, 40, "#211b3b")
    for i in range(3):
        W.box(bx0 + 2, bx0 + 48, by0 - 20, by0 - 16, 12 + i * 9, 13 + i * 9, "#525266")
        for j in range(6):
            cx_ = bx0 + 4 + j * 7
            W.box(cx_, cx_ + 4, by0 - 20, by0 - 17, 13 + i * 9, 18 + i * 9,
                  ["#d8444e", "#f2a94a", "#cc3784", "#46944a", "#3460b4"][(i + j) % 5])
    W.box(bx0 + 8, bx0 + 42, by0 - 21, by0 - 20, 40, 50, "#0c0a17")
    W.paint_emi_face_y(bx0 + 15, 42, by0 - 20, text_bitmap("水吧", 8), "#62d4bc")


def wb_counter(W, bx0, by0):
    W.box(bx0, bx0 + 50, by0, by0 + 10, 0, 22, counter_col)
    W.box(bx0 - 2, bx0 + 52, by0 - 2, by0 + 12, 22, 24, "#8878ae")
    W.box(bx0, bx0 + 50, by0 + 10, by0 + 11, 4, 6, "#101018", emi="#ee5294")
    for lx in (bx0 + 12, bx0 + 38):
        W.box(lx - 3, lx + 4, by0 + 1, by0 + 8, 50, 53, "#1c1c26")
        W.box(lx - 2, lx + 3, by0 + 2, by0 + 7, 49, 50, "#101018", emi="#ffd27e")
        W.box(lx, lx + 1, by0 + 4, by0 + 5, 53, WH, "#1c1c26")


def wb_stools(W, bx0, by0):
    for k in range(4):
        sx_ = bx0 + 4 + k * 12
        W.box(sx_ + 2, sx_ + 4, by0 + 18, by0 + 20, 0, 12, "#2a2a38")
        W.box(sx_, sx_ + 6, by0 + 16, by0 + 22, 12, 14, "#b22a3e")


def claw(W, x, y):
    W.box(x, x + 18, y, y + 18, 0, 40, "#cc3784")
    W.box(x + 2, x + 16, y + 18, y + 19, 16, 38, "#101018",
          emi=lambda X, Y, Z: np.where(((X + Z) % 5 == 0)[..., None], hexc("#ffd27e") * 0.9, hexc("#a8ccff") * 0.4))
    W.box(x, x + 18, y, y + 18, 40, 44, "#101018", emi="#f2a94a")


def vending(W, x, y):
    W.box(x, x + 18, y, y + 18, 0, 44, "#3460b4")

    def vend_emi(X, Y, Z):
        e = np.broadcast_to(hexc("#4a84d8") * 0.35, X.shape + (3,)).copy()
        rows_ = ((Z - 18) % 7) < 4
        for k, cc in enumerate(["#d8444e", "#f2a94a", "#46944a", "#ee5294", "#3460b4"]):
            e[rows_ & (((X - x - 2) // 3) % 5 == k)] = hexc(cc) * 0.7
        return e
    W.box(x + 2, x + 16, y + 18, y + 19, 18, 42, "#101018", emi=vend_emi)


def sofa(W, x, y):
    W.box(x, x + 64, y, y + 12, 0, 8, "#1f7276")
    W.box(x, x + 64, y + 10, y + 14, 8, 18, "#17575f")


def plant(W, x, y):
    W.box(x, x + 8, y, y + 8, 0, 8, "#663524")
    for k in range(9):
        a = k * 0.7
        lx = int(x + 4 + math.cos(a) * (2 + k % 3))
        ly = int(y + 4 + math.sin(a) * (2 + k % 3))
        W.box(lx, lx + 2, ly, ly + 2, 8 + k * 2, 11 + k * 2, "#2a6636" if k % 2 else "#46944a")


def bin_(W, x, y):
    W.box(x, x + 8, y, y + 8, 0, 12, "#3c3c4e")


def stand_sign(W, x, y):
    W.box(x + 14, x + 16, y, y + 2, 0, 30, "#2a2a38")
    W.box(x, x + 30, y, y + 2, 30, 42, "#0c0a17")
    W.paint_emi_face_y(x + 3, 32, y + 2, text_bitmap("电竞区", 8), "#ee5294")


TYPES["fd_back"] = dict(build=lambda W, bx, by, f: fd_back(W, bx, by), anchor=(35, -30), frames=1)
TYPES["fd_counter"] = dict(build=lambda W, bx, by, f: fd_counter(W, bx, by), anchor=(35, 5), frames=1)
TYPES["wb_back"] = dict(build=lambda W, bx, by, f: wb_back(W, bx, by), anchor=(25, -23), frames=1)
TYPES["wb_counter"] = dict(build=lambda W, bx, by, f: wb_counter(W, bx, by), anchor=(25, 5), frames=1)
TYPES["wb_stools"] = dict(build=lambda W, bx, by, f: wb_stools(W, bx, by), anchor=(25, 19), frames=1)
TYPES["claw"] = dict(build=lambda W, bx, by, f: claw(W, bx, by), anchor=(9, 9), frames=1)
TYPES["vending"] = dict(build=lambda W, bx, by, f: vending(W, bx, by), anchor=(9, 9), frames=1)
TYPES["sofa"] = dict(build=lambda W, bx, by, f: sofa(W, bx, by), anchor=(32, 7), frames=1)
TYPES["plant"] = dict(build=lambda W, bx, by, f: plant(W, bx, by), anchor=(4, 4), frames=1)
TYPES["bin"] = dict(build=lambda W, bx, by, f: bin_(W, bx, by), anchor=(4, 4), frames=1)
TYPES["sign_stand"] = dict(build=lambda W, bx, by, f: stand_sign(W, bx, by), anchor=(15, 1), frames=1)

# =====================================================================
# 摆放
# =====================================================================
INST = []          # dict(t, wx, wy, flip, gk, sub, extra...)
LABELS = []        # 引擎叠加的文字：dict(text, wx, wy, wz, face, color)
SEATS = []         # 有人的座位（气泡锚点）
SMOKE = []


def place(W, t, bx, by, flip=False, gk=None, sub=0, **extra):
    """在主世界里搭隐藏体素（供 AO/阴影/辉光），并记录一个精灵实例。"""
    T = TYPES[t]
    if flip:
        M.stamp_swapped(W, lambda Tw: T["build"](Tw, 0, 0, 0), bx, by, 64, 64)
        ax, ay = T["anchor"]
        wx, wy = bx + ay, by + ax
    else:
        T["build"](W, bx, by, 0)
        ax, ay = T["anchor"]
        wx, wy = bx + ax, by + ay
    if gk is None:
        gk = wx + wy
    INST.append(dict(t=t, wx=wx, wy=wy, flip=flip, gk=gk, sub=sub, **extra))
    return wx, wy


def layout(W):
    LIGHTS = M.LIGHTS
    LIGHTS.clear()
    addL = M.addL
    W.hidden = False
    # ---------- 环境（画进背景） ----------
    W.box(-8, L + 24, L, L + 40, -12, -8, M.walk_col, wet=1)
    W.box(L, L + 24, -8, L, -12, -8, M.walk_col, wet=1)
    W.box(-8, L + 24, L + 34, L + 36, -12, -6, "#525266")
    W.box(-6, L, -6, L, -12, -1, "#3c3c4e")
    W.box(0, L, 0, L, -1, 0, M.floor_tiles)
    W.box(-6, L, -6, 0, -1, WH, M.wall_col)
    W.box(-6, 0, -6, L, -1, WH, M.wall_col)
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
    # 墙角杂物
    W.box(4, 12, 4, 12, 0, 26, "#e6e6f0")
    W.box(5, 11, 5, 11, 26, 36, "#72a8f0", emi=lambda X, Y, Z: np.broadcast_to(hexc("#4a84d8") * 0.35, X.shape + (3,)))
    W.box(20, 23, 2, 5, 0, 9, "#d8444e")
    # 包厢地毯 + 电竞区地胶（背景）
    for (bx, by, fl) in BOOTHS:
        if fl:
            W.box(bx, bx + BD, by, by + BW, -1, 0, M.carpet)
        else:
            W.box(bx, bx + BW, by, by + BD, -1, 0, M.carpet)
    W.box(290, 446, 312, 394, -1, 0, M.esport_floor)
    for r, ry in enumerate([132, 178, 224, 270]):
        pass
    # 入口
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

    # ---------- 物体（隐藏体素 + 精灵实例） ----------
    W.hidden = True
    occ_set = {1, 2, 4, 5, 6, 8, 9, 11, 12}
    pairs = [("couple_a", "couple_b"), ("headset", "c3"), ("c1", "c2"), ("yellow", "c4")]
    for n, (bx, by, fl) in enumerate(BOOTHS, start=1):
        occ = n in occ_set
        lx, ly = (bx, by)
        # 本地坐标（朝 +y），翻转的包厢在世界里是交换 x/y
        def W_(ax, ay):
            return (lx + ay, ly + ax) if fl else (lx + ax, ly + ay)
        cxw, cyw = W_(26, 22)
        gk = cxw + cyw
        place(W, "booth_back_on" if occ else "booth_back_off", bx, by, flip=fl, gk=gk, sub=0)
        kinds = [SCREEN_KINDS[(n * 3) % 5], SCREEN_KINDS[(n * 5 + 1) % 5]] if occ else ["login", "login"]
        for j, cxo in enumerate(BOOTH_MON):
            if fl:
                M.stamp_swapped(W, (lambda c, k: lambda Tw: booth_screen(Tw, c, 0, k, 0))(cxo, kinds[j]), bx, by, 64, 64)
                wx, wy = W_(cxo, 6)
                INST.append(dict(t=f"scr_booth_{kinds[j]}", wx=wx, wy=wy, flip=True, gk=gk, sub=1, phase=(n + j) % 4))
            else:
                place(W, f"scr_booth_{kinds[j]}", bx + cxo, by, gk=gk, sub=1, phase=(n + j) % 4)
            mx, my = W_(cxo, 8)
            addL((mx, my, 24), A.SCREEN_COL[kinds[j]], 1.0 if occ else 0.5, 14,
                 d=(1, 0, -0.25) if fl else (0, 1, -0.25), cone=1.4)
        if occ:
            whos = pairs[n % 4] if n % 3 != 2 else pairs[n % 4][:1]
            for j, who in enumerate(whos):
                cxo = BOOTH_MON[j]
                if fl:
                    M.stamp_swapped(W, (lambda c, w: lambda Tw: A.character(Tw, c, 2, w, 0))(cxo, who), bx, by, 64, 64)
                    wx, wy = W_(cxo, 19)
                    INST.append(dict(t=f"char_{who}", wx=wx, wy=wy, flip=True, gk=gk, sub=2, phase=(n + j) % 2))
                else:
                    wx, wy = place(W, f"char_{who}", bx + cxo, by + 2, gk=gk, sub=2, phase=(n + j) % 2)
                SEATS.append((wx, wy))
            lmx, lmy = W_(26, 10)
            addL((lmx, lmy, 28), "#ffd27e", 0.9, 16)
        place(W, "booth_sofa", bx, by, flip=fl, gk=gk, sub=3)
        place(W, "booth_front", bx, by, flip=fl, gk=gk, sub=4)
        # 门牌号：引擎在画完前墙后叠加
        tx, ty = W_(10, BD)
        lx_, ly_ = proj_bg(tx, ty, 6)
        INST[-1].update(lbl=str(n), lx=int(lx_), ly=int(ly_), lon=occ)

    # 普通区 4 排 × 8 台；电竞区 2 排 × 7 台
    sid = 0
    for zone, (rows, xa, ncol, esp) in enumerate([([132, 178, 224, 270], 126, 8, False), ([318, 364], 292, 7, True)]):
        for ry in rows:
            for k in range(ncol):
                sid += 1
                sx0 = xa + k * ST_W
                cx = sx0 + 11
                gk = cx + ry + 12
                nm = "esports" if esp else "normal"
                place(W, f"desk_{nm}", sx0, ry, gk=gk, sub=0)
                occ = hash3(sid, 3, 5) < 0.72
                kind = SCREEN_KINDS[sid % 5] if occ else "login"
                place(W, f"scr_{nm}_{kind}", sx0, ry, gk=gk, sub=1, phase=sid % 4)
                addL((cx, ry + 5, 24), A.SCREEN_COL[kind], 1.1 if occ else 0.55, 14, d=(0, 1, -0.25), cone=1.6)
                if esp:
                    addL((cx, ry + 14, 10), ["#ee5294", "#3eb4a6", "#4a84d8"][sid % 3], 0.5, 8)
                if occ:
                    who = SEATED[int(hash3(sid, 2, 9) * 14) % 14]
                    wx, wy = place(W, f"char_{who}", cx, ry, gk=gk, sub=2, phase=sid % 2)
                    SEATS.append((wx, wy))
                    if who in ("smoker", "smoker2", "c5"):
                        SMOKE.append((cx + 4, ry + 16, 30))
                place(W, f"chair_{nm}", sx0, ry, gk=gk, sub=3)
    place(W, "sign_stand", 268, 330)
    addL((283, 334, 36), "#ee5294", 0.8, 16)

    # 水吧
    bx0, by0 = 316, 236
    gk = bx0 + 25 + by0
    place(W, "wb_back", bx0, by0, gk=gk - 30, sub=0)
    wx, wy = place(W, "char_staff", bx0 + 25, by0 - 10, gk=gk - 20, sub=0)
    place(W, "wb_counter", bx0, by0, gk=gk, sub=0)
    place(W, "wb_stools", bx0, by0, gk=gk + 16, sub=0)
    for lx in (bx0 + 12, bx0 + 38):
        addL((lx, by0 + 5, 46), "#ffd27e", 1.3, 22, shadow=True)

    # 前台
    fx, fy = 430, 540
    gk = fx + 35 + fy
    place(W, "fd_back", fx, fy, gk=gk - 40, sub=0)
    place(W, "char_staff", fx + 46, fy - 14, gk=gk - 20, sub=0)
    place(W, "fd_counter", fx, fy, gk=gk, sub=0)
    for lx in (fx + 16, fx + 50):
        addL((lx, fy + 5, 46), "#ffd27e", 1.3, 22, shadow=True)
    addL((fx + 15, fy - 22, 34), "#98ecd4", 0.8, 16)
    SEATS.append((fx + 46, fy - 12))

    # 休闲区 + 零散物件 + 人
    place(W, "claw", 540, 420)
    addL((549, 444, 34), "#ffd27e", 1.1, 20)
    place(W, "vending", 562, 420)
    addL((571, 446, 30), "#72a8f0", 0.8, 16)
    place(W, "sofa", 520, 470)
    place(W, "plant", 586, 420)
    place(W, "plant", 28, 28)
    place(W, "bin", 410, 400)
    place(W, "bin", 524, 452)
    place(W, "char_staff", 318, 302)
    place(W, "char_walker1", 470, 566)
    place(W, "char_walker2", 516, 452)

    for p in [(150, 150, 80), (260, 200, 80), (200, 300, 80), (330, 330, 80), (420, 420, 80), (300, 420, 80),
              (80, 80, 80), (140, 60, 80), (60, 140, 80), (480, 360, 80), (360, 500, 80), (500, 500, 80), (420, 300, 80),
              (300, 480, 80), (380, 240, 80)]:
        addL(p, "#a8ccff", 0.55, 70)
    W.hidden = False


# 包厢位置：(x0, y0, 是否翻转=朝 +x)
BOOTHS = [(50 + i * BW, 0, False) for i in range(3)] + [(0, 50 + j * BW, True) for j in range(3)] + \
         [(66 + i * BW, 66, False) for i in range(4)] + [(66, 116 + j * BW, True) for j in range(2)]


# =====================================================================
# 精灵渲染
# =====================================================================
def render_type(name):
    T = TYPES[name]
    saved = (A.X0, A.X1, A.Y0, A.Y1, A.Z0, A.Z1, A.SX, A.SY, A.SZ)
    frames = []
    anchor_img = None
    for f in range(T["frames"]):
        A.X0, A.X1, A.Y0, A.Y1, A.Z0, A.Z1 = -4, 104, -4, 104, -2, WH + 4
        A.SX, A.SY, A.SZ = A.X1 - A.X0, A.Y1 - A.Y0, A.Z1 - A.Z0
        W = World()
        M.LIGHTS.clear()
        bx, by = 20, 50
        T["build"](W, bx, by, f)
        ax, ay = T["anchor"]
        wx, wy = bx + ax, by + ay
        lights = list(M.LIGHTS)
        # 通用光：顶灯（冷）+ 前方屏幕光 + 左后方补光
        lights.append(dict(p=np.array([wx - 30, wy + 40, 70], np.float32), c=hexc("#a8ccff"), I=0.7, r=70, d=None, cone=0, shadow=False))
        lights.append(dict(p=np.array([wx, wy - 14, 24], np.float32), c=hexc("#72a8f0"), I=1.0, r=16, d=None, cone=0, shadow=False))
        lights.append(dict(p=np.array([wx + 30, wy + 30, 40], np.float32), c=hexc("#ffd27e"), I=0.35, r=50, d=None, cone=0, shadow=False))
        b = (-90 + (wx - wy), -130 + (wx + wy) // 2, 90 + (wx - wy), 50 + (wx + wy) // 2)
        img, meta, bounds = A.render(W, lights, b)
        if T.get("outline"):
            meta["obj"][:] = np.where(img[..., 3] > 0, A.OBJ_CHAR, 0)
            meta["depth"][img[..., 3] == 0] = -10 ** 6
            img = A.outline_chars(img, meta)
        frames.append(img)
        anchor_img = ((wx - wy) - b[0], (wx + wy) // 2 - b[1])
    A.X0, A.X1, A.Y0, A.Y1, A.Z0, A.Z1, A.SX, A.SY, A.SZ = saved
    # 所有帧共用一个裁剪框
    alpha = np.zeros(frames[0].shape[:2], bool)
    for fr in frames:
        alpha |= fr[..., 3] > 0
    ys, xs = np.nonzero(alpha)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    crops = [fr[y0:y1, x0:x1] for fr in frames]
    strip = np.concatenate(crops, 1)
    return strip, (x1 - x0, y1 - y0), (anchor_img[0] - x0, anchor_img[1] - y0)


# =====================================================================
# 主流程
# =====================================================================
def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT_SPR, exist_ok=True)
    os.makedirs(os.path.dirname(A.OUT_LUA), exist_ok=True)

    print("[demo] build world")
    W = World()
    layout(W)
    lights = list(M.LIGHTS)
    print("[demo] lights", len(lights), "instances", len(INST))
    print("[demo] render background")
    bg, meta_bg, _ = A.render(W, lights, BOUNDS, hide=True)
    bg = A.wet_reflections(bg, meta_bg)
    bg[bg[..., 3] == 0, :3] = (12, 10, 23)
    bg[..., 3] = 255
    print("[demo] render full (glow)")
    full, meta_full, _ = A.render(W, lights, BOUNDS, hide=False)
    glow = A.glow_layer(meta_full, radius=6, strength=0.6)
    Image.fromarray(bg).save(os.path.join(OUT, "bg.png"), optimize=True)
    Image.fromarray(glow).save(os.path.join(OUT, "glow.png"), optimize=True)

    print("[demo] render sprite types")
    used = sorted({i["t"] for i in INST})
    spr = {}
    for name in used:
        strip, (w, h), (ax, ay) = render_type(name)
        fn = f"sprites/{name}.png"
        Image.fromarray(strip).save(os.path.join(OUT, fn), optimize=True)
        spr[name] = dict(file=PREFIX + fn, w=int(w), h=int(h), ax=int(ax), ay=int(ay), frames=TYPES[name]["frames"])

    INST.sort(key=lambda i: (i["gk"], i["sub"]))
    inst_out = []
    for i in INST:
        x, y = proj_bg(i["wx"], i["wy"])
        e = dict(t=i["t"], x=int(x), y=int(y))
        if i["flip"]:
            e["flip"] = True
        if "phase" in i:
            e["ph"] = int(i["phase"])
        if "lbl" in i:
            e.update(lbl=i["lbl"], lx=i["lx"], ly=i["ly"], lon=bool(i["lon"]))
        inst_out.append(e)

    def P(t):
        x, y = proj_bg(*t)
        return dict(x=int(x), y=int(y))

    man = dict(
        bg=dict(file=PREFIX + "bg.png", w=BG_W, h=BG_H, viewX=VIEW_X, viewY=VIEW_Y, viewW=VW, viewH=VH),
        glow=dict(file=PREFIX + "glow.png"),
        sprites=spr,
        inst=inst_out,
        seats=[P((x, y, 34)) for (x, y) in SEATS],
        smoke=[P(t) for t in SMOKE],
        street=dict(L=L, ox=-BOUNDS[0], oy=-BOUNDS[1]),
    )
    man["ui"] = build_ui_atlas()
    A.write_lua(man)
    preview(man, bg, glow)
    print("[demo] done:", len(spr), "sprite types,", len(inst_out), "instances")


def build_ui_atlas():
    names = list(M.ICONS16.keys())
    parts, rects, x = [], {}, 0
    for nm in names:
        im = np.array(M.icon(nm))
        h, w = im.shape[:2]
        pad = np.zeros((16, w + 1, 4), np.uint8)
        pad[:h, :w] = im
        parts.append(pad)
        rects[nm] = dict(x=x, y=0, w=w, h=h)
        x += w + 1
    sheet = np.concatenate(parts, 1)
    Image.fromarray(sheet).save(os.path.join(OUT, "ui_icons.png"), optimize=True)
    return dict(file=PREFIX + "ui_icons.png", w=int(sheet.shape[1]), h=16, rects=rects)


def preview(man, bg, glow):
    """按清单（与引擎同样的规则）合成，用来核对精灵锚点和排序是否正确。"""
    can = Image.fromarray(bg).convert("RGBA")
    cache = {}
    for e in man["inst"]:
        s = man["sprites"][e["t"]]
        if e["t"] not in cache:
            cache[e["t"]] = Image.open(os.path.join(ROOT, "assets", s["file"]))
        im = cache[e["t"]].crop((0, 0, s["w"], s["h"]))
        if e.get("flip"):
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
            x = e["x"] - (s["w"] - s["ax"])
        else:
            x = e["x"] - s["ax"]
        can.alpha_composite(im, (x, e["y"] - s["ay"])) if x >= 0 and e["y"] - s["ay"] >= 0 else can.paste(im, (x, e["y"] - s["ay"]), im)
    arr = np.array(can).astype(np.int32)
    g = glow.astype(np.int32)
    arr[..., :3] = np.clip(arr[..., :3] + g[..., :3] * g[..., 3:4] // 255, 0, 255)
    out = Image.fromarray(arr.astype(np.uint8)).crop((VIEW_X, VIEW_Y, VIEW_X + VW, VIEW_Y + VH))
    out.resize((VW * 2, VH * 2), Image.NEAREST).save(os.path.join(A.OUT_DOC, "demo_preview.png"))


if __name__ == "__main__":
    main()
