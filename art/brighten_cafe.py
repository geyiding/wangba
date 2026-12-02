#!/usr/bin/env python3
"""
Lift the pixel-art isometric internet cafe (bg.png, glow.png, sprites/*.png)
from near-black shadows (lum ~31.9) to vibrant twilight-cobalt blue (lum ~66-73)
matching concept_ui_redesign_v2.png, with distinct color-temperature separation
across the 3 gameplay zones: 包厢区 (top), 大厅区 (mid), 电竞区 (lower-mid).

Pure PIL implementation (no numpy dependency). Always reads clean originals
from `git show HEAD:...` so repeated runs are 100% deterministic & idempotent.
"""
import io
import os
import subprocess
from PIL import Image, ImageStat

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WANGBA_DIR = os.path.join(ROOT, "assets", "Textures", "wangba")


def read_git_png(rel_path):
    raw = subprocess.check_output(["git", "-C", ROOT, "show", f"HEAD:{rel_path}"])
    return Image.open(io.BytesIO(raw))


def grade_twilight_blue(img, is_bg=False):
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    # Precompute 256-entry power lift LUTs per channel for rich twilight-blue atmosphere (target lum ~66-70)
    lut_r = [min(255, int(round(16 + ((i / 255.0) ** 0.78) * 206))) for i in range(256)]
    lut_g = [min(255, int(round(24 + ((i / 255.0) ** 0.78) * 208))) for i in range(256)]
    lut_b = [min(255, int(round(58 + ((i / 255.0) ** 0.78) * 218))) for i in range(256)]

    for y in range(h):
        # Compute smooth zone color-temperature offset for bg.png
        zr = zg = zb = 0.0
        if is_bg:
            w_booth = max(0.0, min(1.0, (225.0 - y) / 60.0))
            w_hall = max(0.0, min(1.0, (y - 185.0) / 50.0)) * max(0.0, min(1.0, (385.0 - y) / 50.0))
            w_esp = max(0.0, min(1.0, (y - 350.0) / 50.0)) * max(0.0, min(1.0, (550.0 - y) / 60.0))
            zr = w_booth * 10.0 + w_esp * 12.0
            zg = w_booth * 2.0 + w_hall * 10.0 + w_esp * 2.0
            zb = w_booth * 12.0 + w_hall * 14.0 + w_esp * 16.0

        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lr, lg, lb = lut_r[r], lut_g[g], lut_b[b]
            # +18% saturation boost around perceived luma
            lum = 0.299 * lr + 0.587 * lg + 0.114 * lb
            sr = lum + (lr - lum) * 1.18 + zr
            sg = lum + (lg - lum) * 1.18 + zg
            sb = lum + (lb - lum) * 1.18 + zb
            px[x, y] = (
                max(0, min(255, int(round(sr)))),
                max(0, min(255, int(round(sg)))),
                max(0, min(255, int(round(sb)))),
                a,
            )
    return rgba


def grade_glow(img):
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0 and r == 0 and g == 0 and b == 0:
                continue
            px[x, y] = (
                min(255, int(round(r * 1.28))),
                min(255, int(round(g * 1.28))),
                min(255, int(round(b * 1.38))),
                a,
            )
    return rgba


def stats_str(im):
    st = ImageStat.Stat(im.convert("RGB"))
    r, g, b = st.mean
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    return f"meanRGB=({r:.1f}, {g:.1f}, {b:.1f}) lum={lum:.1f}"


def main():
    bg_orig = read_git_png("assets/Textures/wangba/bg.png")
    bg_new = grade_twilight_blue(bg_orig, is_bg=True)
    bg_new.save(os.path.join(WANGBA_DIR, "bg.png"), "PNG")
    print("bg.png before:", stats_str(bg_orig))
    print("bg.png after :", stats_str(bg_new))

    glow_orig = read_git_png("assets/Textures/wangba/glow.png")
    glow_new = grade_glow(glow_orig)
    glow_new.save(os.path.join(WANGBA_DIR, "glow.png"), "PNG")

    sp_dir = os.path.join(WANGBA_DIR, "sprites")
    count = 0
    for fn in sorted(os.listdir(sp_dir)):
        if fn.endswith(".png"):
            rel = f"assets/Textures/wangba/sprites/{fn}"
            orig = read_git_png(rel)
            graded = grade_twilight_blue(orig, is_bg=False)
            graded.save(os.path.join(sp_dir, fn), "PNG")
            count += 1
    print(f"Graded {count} sprites + bg.png + glow.png cleanly.")


if __name__ == "__main__":
    main()
