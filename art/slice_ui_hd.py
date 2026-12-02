#!/usr/bin/env python3
"""
Slice HD UI sheets generated via ddmai-image-gen (gpt-image-2.6) into
assets/Textures/ui_hd/{frames,icons,portraits}/*.png using projection-gutter
segmentation, 4-edge BFS background flood-fill, and 1px white-fringe cleanup.
"""
import os
from collections import deque
from PIL import Image

RAW_DIR = r"C:\Users\Administrator\.gemini\antigravity\brain\8f7589a5-7c86-43bd-aaf4-d071648b1846\scratch\ui_raw"
OUT_ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "Textures", "ui_hd")
CONTACT_OUT = r"C:\Users\Administrator\.gemini\antigravity\brain\8f7589a5-7c86-43bd-aaf4-d071648b1846\scratch\ui_sliced_contact.png"


def is_bg_rgb(r, g, b, tol=242, chroma=14):
    mx = max(r, g, b)
    mn = min(r, g, b)
    return mn >= tol and (mx - mn) <= chroma


def find_splits(img, count, axis):
    """Find `count` contiguous content intervals along axis (0=cols/x, 1=rows/y) via projection."""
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

    # Smooth / merge small gaps inside an object (e.g. gap between helmet & case or steam)
    active = [d > 2 for d in density]
    # Find largest `count - 1` empty gaps near expected split boundaries
    step = length / count
    cuts = [0]
    for k in range(1, count):
        center = int(round(k * step))
        lo = max(cuts[-1] + 20, int(center - step * 0.25))
        hi = min(length - 20, int(center + step * 0.25))
        best_pos = center
        best_val = 10**9
        for pos in range(lo, hi + 1):
            # Prefer minimum density closest to ideal grid center
            score = density[pos] * 1000 + abs(pos - center)
            if score < best_val:
                best_val = score
                best_pos = pos
        cuts.append(best_pos)
    cuts.append(length)
    return [(cuts[i], cuts[i + 1]) for i in range(count)]


def edge_bfs_cutout(cell_img, tol=242, chroma=14):
    """Remove outer white background via BFS from all 4 borders + 1px de-fringe."""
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

    # Clear background pixels
    for y in range(h):
        for x in range(w):
            if bg[y * w + x]:
                px[x, y] = (0, 0, 0, 0)

    # 1px de-fringe / soft edge anti-white halo on border pixels adjacent to bg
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
                # Bright near-neutral fringe pixel next to cleared background
                if mn >= 200 and (mx - mn) <= 22:
                    factor = max(0.0, min(1.0, (245 - mn) / 45.0))
                    new_a = int(round(a * factor))
                    if sc > 0 and new_a > 0:
                        updates.append((x, y, (sr // sc, sg // sc, sb // sc, new_a)))
                    else:
                        updates.append((x, y, (r, g, b, new_a)))

    for x, y, val in updates:
        px[x, y] = val

    return rgba


def trim_alpha(img, alpha_thresh=16):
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


def fit_centered(img, size, pad=6):
    trimmed = trim_alpha(img, alpha_thresh=16)
    tw, th = trimmed.size
    inner = size - pad * 2
    scale = min(inner / tw, inner / th)
    nw = max(1, int(round(tw * scale)))
    nh = max(1, int(round(th * scale)))
    resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(resized, ((size - nw) // 2, (size - nh) // 2), resized)
    return canvas


def fit_portrait(img, size=128):
    trimmed = trim_alpha(img, alpha_thresh=16)
    tw, th = trimmed.size
    scale = min((size - 4) / tw, (size - 4) / th)
    nw = max(1, int(round(tw * scale)))
    nh = max(1, int(round(th * scale)))
    resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    # Align bust portrait to bottom center
    canvas.paste(resized, ((size - nw) // 2, size - nh), resized)
    return canvas


def fit_frame(img, target_w, target_h, interior_alpha=None):
    trimmed = trim_alpha(img, alpha_thresh=24)
    resized = trimmed.resize((target_w, target_h), Image.Resampling.LANCZOS)
    if interior_alpha is not None:
        # Gently soften interior glass alpha while keeping outer rim solid
        px = resized.load()
        m = 22
        for y in range(m, target_h - m):
            for x in range(m, target_w - m):
                r, g, b, a = px[x, y]
                if a > interior_alpha:
                    px[x, y] = (r, g, b, interior_alpha)
    return resized


def slice_sheet(filename, cols, rows, names, mode):
    path = os.path.join(RAW_DIR, filename)
    img = Image.open(path)
    xs = find_splits(img, cols, 0)
    ys = find_splits(img, rows, 1)
    saved = []
    idx = 0
    for r_i, (y0, y1) in enumerate(ys):
        for c_i, (x0, x1) in enumerate(xs):
            name = names[idx]
            idx += 1
            cell = img.crop((x0, y0, x1, y1))
            cut = edge_bfs_cutout(cell, tol=240 if mode == "frame" else 242, chroma=14)
            if mode == "frame":
                tw, th, alpha_in = name[1], name[2], name[3]
                out_img = fit_frame(cut, tw, th, alpha_in)
                out_path = os.path.join(OUT_ROOT, "frames", name[0] + ".png")
            elif mode == "portrait":
                out_img = fit_portrait(cut, 128)
                out_path = os.path.join(OUT_ROOT, "portraits", name + ".png")
            else:
                out_img = fit_centered(cut, 96, pad=5)
                out_path = os.path.join(OUT_ROOT, "icons", name + ".png")
            os.makedirs(os.path.dirname(out_path), exist_ok=True)
            # Verify corners are transparent (except flush-edge frames where rounded corner pixels should be alpha=0)
            p0 = out_img.getpixel((0, 0))[3]
            p1 = out_img.getpixel((out_img.width - 1, 0))[3]
            if mode != "portrait":
                assert p0 < 40 and p1 < 40, f"{out_path} top corners not transparent: {p0}, {p1}"
            out_img.save(out_path, "PNG")
            saved.append(out_path)
    return saved


def build_contact_sheet(paths):
    thumb_sz = 96
    cols = 8
    rows = (len(paths) + cols - 1) // cols
    bg = Image.new("RGBA", (cols * (thumb_sz + 8) + 8, rows * (thumb_sz + 8) + 8), (18, 22, 40, 255))
    for i, p in enumerate(paths):
        im = Image.open(p).convert("RGBA")
        im.thumbnail((thumb_sz, thumb_sz), Image.Resampling.LANCZOS)
        c, r = i % cols, i // cols
        x = 8 + c * (thumb_sz + 8) + (thumb_sz - im.width) // 2
        y = 8 + r * (thumb_sz + 8) + (thumb_sz - im.height) // 2
        bg.paste(im, (x, y), im)
    bg.save(CONTACT_OUT, "PNG")
    print(f"Contact sheet saved: {CONTACT_OUT} ({len(paths)} assets)")


def main():
    all_paths = []
    all_paths += slice_sheet("frames_sheet.png", 3, 2, [
        ("panel", 256, 192, 232),
        ("cell", 256, 192, 244),
        ("cell_sel", 256, 192, 246),
        ("pill", 256, 72, 234),
        ("btn_gold", 256, 72, None),
        ("btn_slate", 256, 72, None),
    ], "frame")

    all_paths += slice_sheet("icons_hud.png", 3, 3, [
        "cash", "gold", "star",
        "seat_cnt", "checkin", "achieve",
        "settings", "notice", "complaint",
    ], "icon")

    all_paths += slice_sheet("icons_nav.png", 3, 3, [
        "nav_work", "nav_bar", "nav_sell",
        "nav_seat", "nav_sleep", "nav_upgrade",
        "nav_staff", "nav_shop", "nav_out",
    ], "icon")

    all_paths += slice_sheet("icons_items.png", 3, 3, [
        "item_noodle", "item_noodle_egg", "item_rice",
        "item_pork_rice", "item_baozi", "item_redbull",
        "item_cola", "item_water", "item_smoke",
    ], "icon")

    all_paths += slice_sheet("icons_activities.png", 3, 3, [
        "game_dungeon", "game_raid", "game_moba",
        "game_companion", "game_private", "game_account",
        "phone", "market", "studio",
    ], "icon")

    all_paths += slice_sheet("portraits_npc.png", 3, 2, [
        "avatar_p1", "avatar_p2", "npc_xiaoliu",
        "npc_laowang", "npc_abiao", "npc_mom",
    ], "portrait")

    build_contact_sheet(all_paths)
    print(f"Total sliced assets: {len(all_paths)}")


if __name__ == "__main__":
    main()
