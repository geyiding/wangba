#!/usr/bin/env python3
"""
Slice frames_sheet_v2.png (3x2) and nav_sel_raw.png (1x1) into clean transparent
@2x 9-slice UI assets in assets/Textures/ui_hd/frames/*.png using 4-edge BFS
background removal, 1px anti-white-halo cleanup, and luminous frosted-blue
interior translucency for glass panels/cells/pills.
"""
import os
import sys
from collections import deque
from PIL import Image, ImageDraw

RAW_DIR = r"C:\Users\Administrator\.gemini\antigravity\brain\8f7589a5-7c86-43bd-aaf4-d071648b1846\scratch\ui_raw_v2"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAMES_OUT = os.path.join(ROOT, "assets", "Textures", "ui_hd", "frames")
CONTACT_OUT = r"C:\Users\Administrator\.gemini\antigravity\brain\8f7589a5-7c86-43bd-aaf4-d071648b1846\scratch\frames_v2_contact.png"


def is_bg_rgb(r, g, b, tol=242, chroma=14):
    return min(r, g, b) >= tol and (max(r, g, b) - min(r, g, b)) <= chroma


def find_splits(img, count, axis):
    rgb = img.convert("RGB")
    w, h = rgb.size
    px = rgb.load()
    length = w if axis == 0 else h
    other = h if axis == 0 else w
    density = []
    for i in range(length):
        cnt = 0
        for j in range(other):
            r, g, b = px[i, j] if axis == 0 else px[j, i]
            if not is_bg_rgb(r, g, b, tol=240, chroma=14):
                cnt += 1
        density.append(cnt)
    step = length / count
    cuts = [0]
    for k in range(1, count):
        center = int(round(k * step))
        lo = max(cuts[-1] + 20, int(center - step * 0.25))
        hi = min(length - 20, int(center + step * 0.25))
        best_pos = center
        best_val = 10**9
        for pos in range(lo, hi + 1):
            score = density[pos] * 1000 + abs(pos - center)
            if score < best_val:
                best_val = score
                best_pos = pos
        cuts.append(best_pos)
    cuts.append(length)
    return [(cuts[i], cuts[i + 1]) for i in range(count)]


def edge_bfs_cutout(cell_img, tol=242, chroma=14):
    rgba = cell_img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    visited = bytearray(w * h)
    bg = bytearray(w * h)
    q = deque()

    def seed(x, y):
        idx = y * w + x
        if visited[idx]:
            return
        visited[idx] = 1
        r, g, b, a = px[x, y]
        if a < 10 or is_bg_rgb(r, g, b, tol=tol, chroma=chroma):
            bg[idx] = 1
            q.append((x, y))

    for x in range(w):
        seed(x, 0)
        seed(x, h - 1)
    for y in range(h):
        seed(0, y)
        seed(w - 1, y)

    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx]:
                    visited[idx] = 1
                    r, g, b, a = px[nx, ny]
                    if a < 10 or is_bg_rgb(r, g, b, tol=tol, chroma=chroma):
                        bg[idx] = 1
                        q.append((nx, ny))

    for y in range(h):
        for x in range(w):
            if bg[y * w + x]:
                px[x, y] = (0, 0, 0, 0)

    updates = []
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if bg[idx]:
                continue
            adj_bg = False
            sr = sg = sb = sc = 0
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    nidx = ny * w + nx
                    if bg[nidx]:
                        adj_bg = True
                    else:
                        nr, ng, nb, _ = px[nx, ny]
                        if not is_bg_rgb(nr, ng, nb, tol=225, chroma=20):
                            sr += nr; sg += ng; sb += nb; sc += 1
            if adj_bg:
                r, g, b, a = px[x, y]
                mn = min(r, g, b)
                mx = max(r, g, b)
                if mn >= 195 and (mx - mn) <= 24:
                    factor = max(0.0, min(1.0, (244 - mn) / 48.0))
                    new_a = int(round(a * factor))
                    if sc > 0 and new_a > 0:
                        updates.append((x, y, (sr // sc, sg // sc, sb // sc, new_a)))
                    else:
                        updates.append((x, y, (r, g, b, new_a)))
    for x, y, val in updates:
        px[x, y] = val
    return rgba


def trim_alpha(img, alpha_thresh=24):
    w, h = img.size
    px = img.load()
    minx, miny, maxx, maxy = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= alpha_thresh:
                if x < minx: minx = x
                if x > maxx: maxx = x
                if y < miny: miny = y
                if y > maxy: maxy = y
    if maxx < minx or maxy < miny:
        return img
    return img.crop((minx, miny, maxx + 1, maxy + 1))


def process_frame(raw_crop, target_w, target_h, interior_alpha=None, border_margin=16):
    cut = edge_bfs_cutout(raw_crop)
    trimmed = trim_alpha(cut, alpha_thresh=28)
    resized = trimmed.resize((target_w, target_h), Image.Resampling.LANCZOS)
    px = resized.load()
    if interior_alpha is not None:
        # Smoothly feather from solid rim (255) into frosted interior_alpha so no step seam appears
        ramp = 14
        for y in range(border_margin, target_h - border_margin):
            for x in range(border_margin, target_w - border_margin):
                r, g, b, a = px[x, y]
                if a > interior_alpha:
                    dist = min(x - border_margin, target_w - 1 - border_margin - x,
                               y - border_margin, target_h - 1 - border_margin - y)
                    t = min(1.0, dist / ramp)
                    target_a = int(round(a * (1.0 - t) + interior_alpha * t))
                    px[x, y] = (r, g, b, min(a, target_a))
    return resized


def main():
    os.makedirs(FRAMES_OUT, exist_ok=True)
    sheet_path = os.path.join(RAW_DIR, "frames_sheet_v2.png")
    nav_path = os.path.join(RAW_DIR, "nav_sel_raw.png")
    if not os.path.exists(sheet_path) or not os.path.exists(nav_path):
        print("Missing raw sheets in", RAW_DIR)
        sys.exit(1)

    sheet = Image.open(sheet_path)
    x_spans = find_splits(sheet, 3, 0)
    y_spans = find_splits(sheet, 2, 1)

    specs = [
        ("panel",     0, 0, 256, 192, 212, 16),
        ("cell",      1, 0, 256, 192, 224, 16),
        ("cell_sel",  2, 0, 256, 192, 228, 18),
        ("pill",      0, 1, 256, 72,  222, 10),
        ("btn_gold",  1, 1, 256, 72,  None, 0),
        ("btn_slate", 2, 1, 256, 72,  None, 0),
    ]

    results = {}
    for name, c, r, tw, th, ia, bm in specs:
        x0, x1 = x_spans[c]
        y0, y1 = y_spans[r]
        crop = sheet.crop((x0, y0, x1, y1))
        out_img = process_frame(crop, tw, th, interior_alpha=ia, border_margin=bm)
        out_path = os.path.join(FRAMES_OUT, f"{name}.png")
        out_img.save(out_path, "PNG")
        results[name] = out_img

    nav_raw = Image.open(nav_path)
    nav_img = process_frame(nav_raw, 256, 192, interior_alpha=None, border_margin=0)
    nav_img.save(os.path.join(FRAMES_OUT, "nav_sel.png"), "PNG")
    results["nav_sel"] = nav_img

    for name, im in results.items():
        w, h = im.size
        cx, cy = w // 2, h // 2
        cr, cg, cb, ca = im.getpixel((cx, cy))
        c0 = im.getpixel((0, 0))[3]
        print(f"{name:10s} size={w}x{h} centerRGBA=({cr},{cg},{cb},{ca}) cornerAlpha={c0}")

    # Build twilight-blue contact sheet for visual verification
    contact = Image.new("RGBA", (900, 480), (28, 42, 86, 255))
    draw = ImageDraw.Draw(contact)
    order = ["panel", "cell", "cell_sel", "nav_sel", "pill", "btn_gold", "btn_slate"]
    positions = [
        (30, 30), (316, 30), (602, 30),
        (30, 250), (316, 290), (602, 290), (316, 385),
    ]
    for name, (px0, py0) in zip(order, positions):
        im = results[name]
        contact.paste(im, (px0, py0), im)
        draw.text((px0, py0 + im.height + 4), name, fill=(230, 240, 255, 255))
    contact.save(CONTACT_OUT, "PNG")
    print("Wrote contact sheet:", CONTACT_OUT)


if __name__ == "__main__":
    main()
