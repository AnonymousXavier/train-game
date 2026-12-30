"""
Prepares all character portraits for 3 Days to Die:
1. Tightly crops transparent margins from all 29 existing Dan*.png portraits
   in Assets/Profile Sprites/ and normalizes height to 520px.
2. Extracts David Amos, Racheal Solomon, Gideon, and Godswill from the full
   cast sheet using edge flood-fill background removal (so interior whites like
   David's shirt/eye and Gideon's collar stay 100% intact!).
"""
import collections
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, "Assets", "Profile Sprites")
OUT_DIR = os.path.join(SRC_DIR, "Processed")
os.makedirs(OUT_DIR, exist_ok=True)

CAST_SHEET = r"C:\Users\New\.gemini\antigravity\brain\6bbc8b32-eff2-4c08-97bb-5397f6974296\.user_uploaded\media_1798656865444_62ce95d0.jpg"
TARGET_H = 520


def trim_and_save(img: Image.Image, out_path: str, target_h: int = TARGET_H) -> None:
    rgba = img.convert("RGBA")
    arr = np.array(rgba)
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > 15)
    if len(xs) == 0:
        return
    pad = 6
    x0 = max(0, int(xs.min()) - pad)
    x1 = min(rgba.width, int(xs.max()) + pad + 1)
    y0 = max(0, int(ys.min()) - pad)
    y1 = min(rgba.height, int(ys.max()) + pad + 1)
    cropped = rgba.crop((x0, y0, x1, y1))
    scale = target_h / float(cropped.height)
    new_w = max(1, int(round(cropped.width * scale)))
    resized = cropped.resize((new_w, target_h), Image.Resampling.LANCZOS)
    resized.save(out_path, "PNG")


def flood_remove_white_bg(rgb_img: Image.Image, thresh: int = 232) -> Image.Image:
    """Removes white background connected to the outer border without touching interior whites."""
    rgba = rgb_img.convert("RGBA")
    arr = np.array(rgba)
    h, w, _ = arr.shape
    is_light = (arr[:, :, 0] >= thresh) & (arr[:, :, 1] >= thresh) & (arr[:, :, 2] >= thresh)
    visited = np.zeros((h, w), dtype=bool)
    q = collections.deque()

    for x in range(w):
        if is_light[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if is_light[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_light[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if is_light[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_light[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Soften 1-pixel white fringe adjacent to removed background
    bg = visited.copy()
    arr[bg, 3] = 0
    # Anti-alias halo pass: pixels adjacent to bg that are very bright neutral grey/white
    near_bg = np.zeros((h, w), dtype=bool)
    near_bg[1:, :] |= bg[:-1, :]
    near_bg[:-1, :] |= bg[1:, :]
    near_bg[:, 1:] |= bg[:, :-1]
    near_bg[:, :-1] |= bg[:, 1:]
    fringe = near_bg & (~bg) & (arr[:, :, 0] > 205) & (arr[:, :, 1] > 205) & (arr[:, :, 2] > 205)
    arr[fringe, 3] = 90
    return Image.fromarray(arr, "RGBA")


def process_existing_sprites():
    count = 0
    for fname in sorted(os.listdir(SRC_DIR)):
        if not fname.lower().endswith(".png"):
            continue
        in_path = os.path.join(SRC_DIR, fname)
        out_path = os.path.join(OUT_DIR, fname)
        img = Image.open(in_path).convert("RGBA")
        # Check if it already has transparency or has white background
        arr = np.array(img)
        if arr[:, :, 3].min() > 240:
            img = flood_remove_white_bg(img, thresh=238)
        trim_and_save(img, out_path)
        count += 1
    print(f"Processed {count} existing Profile Sprites.")


def keep_largest_component(rgba_img: Image.Image) -> Image.Image:
    """Removes stray sliver pixels from neighboring characters on the cast sheet."""
    arr = np.array(rgba_img)
    mask = arr[:, :, 3] > 20
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    cur = 0
    best_label = 0
    best_size = 0
    # Downsampled BFS? 300x380 is tiny (<115k px), fast in Python with 4-connected BFS
    ys, xs = np.where(mask)
    for sy, sx in zip(ys.tolist(), xs.tolist()):
        if labels[sy, sx] != 0:
            continue
        cur += 1
        q = collections.deque([(sy, sx)])
        labels[sy, sx] = cur
        size = 0
        while q:
            cy, cx = q.popleft()
            size += 1
            if cy > 0 and mask[cy - 1, cx] and labels[cy - 1, cx] == 0:
                labels[cy - 1, cx] = cur; q.append((cy - 1, cx))
            if cy + 1 < h and mask[cy + 1, cx] and labels[cy + 1, cx] == 0:
                labels[cy + 1, cx] = cur; q.append((cy + 1, cx))
            if cx > 0 and mask[cy, cx - 1] and labels[cy, cx - 1] == 0:
                labels[cy, cx - 1] = cur; q.append((cy, cx - 1))
            if cx + 1 < w and mask[cy, cx + 1] and labels[cy, cx + 1] == 0:
                labels[cy, cx + 1] = cur; q.append((cy, cx + 1))
        if size > best_size:
            best_size = size
            best_label = cur
    # Keep components that are at least 8% of the largest component (handles disconnected earrings/cig smoke)
    keep = np.zeros((h, w), dtype=bool)
    if best_label > 0:
        counts = np.bincount(labels.ravel())
        for lbl in range(1, len(counts)):
            if counts[lbl] >= max(600, int(best_size * 0.08)):
                keep |= (labels == lbl)
    arr[~keep, 3] = 0
    return Image.fromarray(arr, "RGBA")


def extract_missing_from_sheet():
    if not os.path.exists(CAST_SHEET):
        print("Cast sheet not found:", CAST_SHEET)
        return
    sheet = Image.open(CAST_SHEET).convert("RGB")
    W, H = sheet.size
    print(f"Cast sheet size: {W}x{H}")

    crops = {
        "DavidNeutral.png": (int(W * 0.25), int(H * 0.48), int(W * 0.50), H),
        "RachaelNeutral.png": (int(W * 0.51), int(H * 0.54), int(W * 0.77), H),
        "GideonNeutral.png": (int(W * 0.775), int(H * 0.45), W, H),
        "GodswillAlive.png": (int(W * 0.48), 0, int(W * 0.75), int(H * 0.48)),
    }
    for name, box in crops.items():
        sub = sheet.crop(box)
        clean = keep_largest_component(flood_remove_white_bg(sub, thresh=230))
        trim_and_save(clean, os.path.join(OUT_DIR, name))
        print(f"Extracted {name}")


if __name__ == "__main__":
    process_existing_sprites()
    extract_missing_from_sheet()
