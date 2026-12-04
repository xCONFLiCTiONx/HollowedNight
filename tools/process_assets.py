"""
HollowedNight — Studio-Grade 2D Asset Extraction, Authoring & QA Pipeline
Processes raw generated masters in art_source/ into clean, zero-halo,
mobile-optimized transparent PNGs in assets/, generates additive bloom maps,
renders 4x-supersampled botanical spore flora & distant ruin silhouettes,
and builds tools/qa_contact_sheet.png for mandatory visual inspection.
"""

from __future__ import annotations

import math
import os
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art_source"
ASSETS = ROOT / "assets"
TOOLS = ROOT / "tools"


def ensure_dirs() -> None:
    for sub in [
        ASSETS / "backgrounds",
        ASSETS / "sprites" / "celestial",
        ASSETS / "sprites" / "structures",
        ASSETS / "sprites" / "ships",
        ASSETS / "sprites" / "debris",
        ASSETS / "sprites" / "foreground",
        ASSETS / "vfx",
        ASSETS / "ui",
        ASSETS / "icons",
    ]:
        sub.mkdir(parents=True, exist_ok=True)


def save_rgba(im: Image.Image, path: Path, max_side: int | None = None) -> tuple[int, int]:
    if max_side is not None and max(im.size) > max_side:
        scale = max_side / float(max(im.size))
        new_size = (max(1, int(round(im.width * scale))), max(1, int(round(im.height * scale))))
        im = im.resize(new_size, Image.Resampling.LANCZOS)
    im.save(path, "PNG", optimize=True)
    return im.size


def trim_and_pad(im: Image.Image, pad: int = 12, alpha_thresh: int = 6) -> Image.Image:
    arr = np.asarray(im)
    mask = arr[:, :, 3] > alpha_thresh
    if not np.any(mask):
        return im
    ys, xs = np.where(mask)
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = im.crop((x0, y0, x1, y1))
    if pad <= 0:
        return cropped
    out = Image.new("RGBA", (cropped.width + pad * 2, cropped.height + pad * 2), (0, 0, 0, 0))
    out.paste(cropped, (pad, pad))
    return out


def extract_chroma_green(
    src_path: Path,
    low_excess: float = 14.0,
    high_excess: float = 64.0,
    edge_darken: bool = True,
) -> Image.Image:
    """
    Remove uniform #00FF00 chroma green (exterior and enclosed arch holes)
    with smooth 2px edge feathering and strict green-spill decontamination.
    """
    rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]

    max_rb = np.maximum(r, b)
    g_excess = g - max_rb

    # Alpha falls off smoothly as green excess rises above low_excess
    alpha = 1.0 - np.clip((g_excess - low_excess) / (high_excess - low_excess), 0.0, 1.0)
    # Smoothstep for silky anti-aliasing
    alpha = alpha * alpha * (3.0 - 2.0 * alpha)

    # Also catch desaturated bright-green compression fringes near borders
    is_bright_green = (g > 110.0) & (g_excess > 8.0) & (r < 120.0) & (b < 120.0)
    alpha = np.where(is_bright_green, np.minimum(alpha, 1.0 - np.clip((g_excess - 8.0) / 36.0, 0.0, 1.0)), alpha)

    # Clean tiny stray 1-2px islands via slight alpha threshold at extremes
    alpha = np.where(alpha < 0.02, 0.0, alpha)

    # Green despill: clamp G to max(R, B) whenever G exceeds max(R, B)
    g_despill = np.minimum(g, max_rb * 0.96)
    r_out, g_out, b_out = r.copy(), g_despill, b.copy()

    if edge_darken:
        # On semi-transparent boundary pixels that have any residual green contamination,
        # pull subtly toward deep obsidian ink (#080B14) so dark silhouettes never glow lime.
        edge_mask = (alpha > 0.01) & (alpha < 0.96) & (g_excess > 2.0)
        blend = np.where(edge_mask, 1.0 - alpha, 0.0) * 0.72
        r_out = r_out * (1.0 - blend) + 8.0 * blend
        g_out = g_out * (1.0 - blend) + 11.0 * blend
        b_out = b_out * (1.0 - blend) + 20.0 * blend

    rgba = np.stack(
        [
            np.clip(r_out, 0, 255),
            np.clip(g_out, 0, 255),
            np.clip(b_out, 0, 255),
            np.clip(alpha * 255.0, 0, 255),
        ],
        axis=-1,
    ).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def split_components(im: Image.Image, dilate_px: int = 10, min_area: int = 800, pad: int = 14) -> list[Image.Image]:
    """Split a multi-sprite transparent sheet into individual trimmed RGBA images."""
    arr = np.asarray(im)
    mask_img = Image.fromarray((arr[:, :, 3] > 24).astype(np.uint8) * 255, mode="L")
    dilated = mask_img.filter(ImageFilter.MaxFilter(dilate_px * 2 + 1))
    binary = np.asarray(dilated) > 128

    h, w = binary.shape
    visited = np.zeros((h, w), dtype=bool)
    boxes: list[tuple[int, int, int, int, int]] = []

    for y in range(h):
        xs_row = np.where(binary[y] & ~visited[y])[0]
        for x in xs_row:
            if visited[y, x]:
                continue
            q = deque([(y, x)])
            visited[y, x] = True
            min_y = max_y = y
            min_x = max_x = x
            area = 0
            while q:
                cy, cx = q.popleft()
                area += 1
                if cy < min_y:
                    min_y = cy
                if cy > max_y:
                    max_y = cy
                if cx < min_x:
                    min_x = cx
                if cx > max_x:
                    max_x = cx
                for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                    if 0 <= ny < h and 0 <= nx < w and binary[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        q.append((ny, nx))
            if area >= min_area:
                boxes.append((min_x, min_y, max_x + 1, max_y + 1, area))

    # Sort deterministically: top row left-to-right, then bottom row left-to-right
    boxes.sort(key=lambda b: (b[1] // 220, b[0]))

    results: list[Image.Image] = []
    for x0, y0, x1, y1, _ in boxes:
        sub = im.crop((max(0, x0), max(0, y0), min(w, x1), min(h, y1)))
        results.append(trim_and_pad(sub, pad=pad))
    return results


def extract_luma_alpha(
    src_path: Path,
    black_floor: float = 8.0,
    white_ceil: float = 82.0,
    gamma: float = 0.9,
    edge_feather_frac: float = 0.0,
    elliptical_feather: bool = False,
) -> Image.Image:
    """Convert pure-black-background nebula/ring/line-art into unpremultiplied RGBA."""
    rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32)
    luma = np.max(rgb, axis=2)

    alpha = np.clip((luma - black_floor) / (white_ceil - black_floor), 0.0, 1.0) ** gamma

    h, w = alpha.shape
    if edge_feather_frac > 0.0:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        if elliptical_feather:
            nx = (xx / (w - 1) - 0.5) * 2.0
            ny = (yy / (h - 1) - 0.5) * 2.0
            dist = np.sqrt(nx * nx + ny * ny)
            feather = 1.0 - np.clip((dist - (1.0 - edge_feather_frac)) / edge_feather_frac, 0.0, 1.0)
            feather = feather * feather * (3.0 - 2.0 * feather)
            alpha *= feather
        else:
            fx = np.minimum(xx / (w * edge_feather_frac), (w - 1 - xx) / (w * edge_feather_frac))
            fy = np.minimum(yy / (h * edge_feather_frac), (h - 1 - yy) / (h * edge_feather_frac))
            feather = np.clip(np.minimum(fx, fy), 0.0, 1.0)
            feather = feather * feather * (3.0 - 2.0 * feather)
            alpha *= feather

    denom = np.maximum(alpha, 0.06)[:, :, None]
    unpremult = np.clip(rgb / denom, 0.0, 255.0)
    rgba = np.dstack([unpremult, np.clip(alpha * 255.0, 0.0, 255.0)]).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def extract_moon_disc(src_path: Path, pad: int = 20, feather_px: float = 2.5) -> Image.Image:
    """Fit exact bounding circle around a moon on black sky so shadow side stays opaque."""
    rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32)
    luma = np.max(rgb, axis=2)
    ys, xs = np.where(luma > 10.0)
    x0, x1 = float(xs.min()), float(xs.max())
    y0, y1 = float(ys.min()), float(ys.max())
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    radius = ((x1 - x0) + (y1 - y0)) * 0.25 - 1.2

    h, w = luma.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    alpha = 1.0 - np.clip((dist - (radius - feather_px)) / feather_px, 0.0, 1.0)
    alpha = alpha * alpha * (3.0 - 2.0 * alpha)

    rgba = np.dstack([rgb, np.clip(alpha * 255.0, 0.0, 255.0)]).astype(np.uint8)
    im = Image.fromarray(rgba, mode="RGBA")
    return trim_and_pad(im, pad=pad)


def generate_glow_overlay(
    sprite: Image.Image,
    condition_fn,
    tint_rgb: tuple[int, int, int],
    radii: tuple[float, float] = (5.0, 18.0),
    weights: tuple[float, float] = (0.75, 0.55),
) -> Image.Image:
    """Create a matching-size additive bloom layer from bright emissive pixels."""
    arr = np.asarray(sprite, dtype=np.float32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    mask = condition_fn(r, g, b, a).astype(np.float32)

    base = np.zeros_like(arr)
    base[:, :, 0] = tint_rgb[0]
    base[:, :, 1] = tint_rgb[1]
    base[:, :, 2] = tint_rgb[2]
    base[:, :, 3] = np.clip(mask * (a / 255.0) * 255.0, 0.0, 255.0)
    base_img = Image.fromarray(base.astype(np.uint8), mode="RGBA")

    accum = np.zeros_like(arr)
    for rad, wt in zip(radii, weights):
        blurred = np.asarray(base_img.filter(ImageFilter.GaussianBlur(radius=rad)), dtype=np.float32)
        accum += blurred * wt

    accum[:, :, 0] = tint_rgb[0]
    accum[:, :, 1] = tint_rgb[1]
    accum[:, :, 2] = tint_rgb[2]
    accum[:, :, 3] = np.clip(accum[:, :, 3], 0.0, 255.0)
    return Image.fromarray(accum.astype(np.uint8), mode="RGBA")


def eval_cubic_bezier(p0, p1, p2, p3, steps: int = 64) -> list[tuple[float, float]]:
    pts = []
    for i in range(steps + 1):
        t = i / float(steps)
        mt = 1.0 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def draw_tapered_curve(
    draw: ImageDraw.ImageDraw,
    pts: list[tuple[float, float]],
    w_start: float,
    w_end: float,
    color: tuple[int, int, int, int],
) -> None:
    n = len(pts) - 1
    for i in range(n):
        t = i / float(max(1, n))
        rad = (w_start * (1.0 - t) + w_end * t) * 0.5
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        steps = max(2, int(math.hypot(x1 - x0, y1 - y0) * 0.6))
        for s in range(steps + 1):
            f = s / float(steps)
            cx = x0 + (x1 - x0) * f
            cy = y0 + (y1 - y0) * f
            draw.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=color)


def draw_spore_bulb(
    canvas: Image.Image,
    cx: float,
    cy: float,
    radius: float,
    warm_tint: tuple[int, int, int] = (252, 249, 238),
) -> None:
    """Draw a painterly moon-ivory bioluminescent spore orb with soft outer aura."""
    draw = ImageDraw.Draw(canvas, "RGBA")
    # Soft outer ivory luminance ring so orb blooms naturally in dark void
    draw.ellipse(
        [cx - radius * 1.45, cy - radius * 1.45, cx + radius * 1.45, cy + radius * 1.45],
        fill=(242, 238, 222, 42),
    )
    draw.ellipse(
        [cx - radius * 1.18, cy - radius * 1.18, cx + radius * 1.18, cy + radius * 1.18],
        fill=(246, 243, 230, 105),
    )
    # Softly shaded luminous ivory core
    layers = [
        (1.00, (226, 223, 210, 255)),
        (0.84, (244, 241, 230, 255)),
        (0.62, (*warm_tint, 255)),
        (0.36, (255, 255, 252, 255)),
    ]
    for scale, col in layers:
        r = radius * scale
        ox = -radius * (1.0 - scale) * 0.12
        oy = -radius * (1.0 - scale) * 0.15
        draw.ellipse([cx + ox - r, cy + oy - r, cx + ox + r, cy + oy + r], fill=col)


def build_flora_cluster(
    stems: list[tuple[tuple, tuple, tuple, tuple, float, float, float]],
    size: tuple[int, int] = (340, 340),
) -> tuple[Image.Image, Image.Image]:
    """Render a 4x supersampled ink-black sinuous botanical tendril + spore cluster."""
    S = 4
    W, H = size[0] * S, size[1] * S
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rim_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas, "RGBA")
    rim_draw = ImageDraw.Draw(rim_layer, "RGBA")

    for p0, p1, p2, p3, w0, w1, bulb_r in stems:
        pts = eval_cubic_bezier(
            (p0[0] * S, p0[1] * S),
            (p1[0] * S, p1[1] * S),
            (p2[0] * S, p2[1] * S),
            (p3[0] * S, p3[1] * S),
            steps=84,
        )
        # Subtle indigo moonlight catchlight on stem curve
        rim_pts = [(x + 1.8 * S * 0.4, y - 1.2 * S * 0.4) for (x, y) in pts]
        draw_tapered_curve(rim_draw, rim_pts, w0 * S * 0.72, w1 * S * 0.72, (56, 72, 114, 155))
        # Crisp ink-black organic stem
        draw_tapered_curve(draw, pts, w0 * S, w1 * S, (5, 7, 14, 255))

        # Tiny cup calyx just under each spore bulb
        if bulb_r > 4.0:
            bx, by = pts[-1]
            px, py = pts[-5]
            ang = math.atan2(by - py, bx - px)
            cx_cup = bx - math.cos(ang) * bulb_r * S * 0.85
            cy_cup = by - math.sin(ang) * bulb_r * S * 0.85
            cup_r = w1 * S * 1.45
            draw.ellipse([cx_cup - cup_r, cy_cup - cup_r, cx_cup + cup_r, cy_cup + cup_r], fill=(5, 7, 14, 255))

    canvas = Image.alpha_composite(rim_layer, canvas)

    for _, _, _, p3, _, _, bulb_r in stems:
        if bulb_r > 0.0:
            draw_spore_bulb(canvas, p3[0] * S, p3[1] * S, bulb_r * S)

    final_sprite = canvas.resize(size, Image.Resampling.LANCZOS)
    glow = generate_glow_overlay(
        final_sprite,
        lambda r, g, b, a: (r > 205) & (g > 200) & (b > 180) & (a > 120),
        tint_rgb=(250, 245, 226),
        radii=(5.0, 18.0),
        weights=(0.85, 0.70),
    )
    return final_sprite, glow


def build_distant_ruin_01() -> Image.Image:
    """4x supersampled distant atmospheric gothic spire-citadel ruin silhouette."""
    S = 4
    W, H = 300 * S, 420 * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im, "RGBA")

    ink = (18, 25, 48, 255)
    mid = (30, 40, 72, 255)
    hi = (52, 66, 108, 255)
    rim = (128, 146, 192, 210)

    # Craggy hanging island base with layered cliff facets & hanging roots
    rock = [
        (68, 268), (94, 246), (146, 238), (204, 248), (236, 274),
        (222, 314), (192, 344), (168, 398), (154, 362), (138, 408),
        (124, 354), (92, 326), (70, 296),
    ]
    d.polygon([(x * S, y * S) for x, y in rock], fill=ink)
    d.polygon([(x * S, y * S) for x, y in [(146, 238), (204, 248), (236, 274), (222, 314), (178, 304), (162, 266)]], fill=mid)
    d.polygon([(x * S, y * S) for x, y in [(182, 246), (228, 274), (218, 302), (188, 280)]], fill=hi)

    # Multi-tier central cathedral spire + lancet pinnacles
    d.polygon([(x * S, y * S) for x, y in [(126, 246), (130, 160), (144, 134), (152, 32), (162, 134), (174, 162), (178, 246)]], fill=ink)
    d.polygon([(x * S, y * S) for x, y in [(152, 32), (162, 134), (174, 162), (178, 246), (156, 246), (154, 128)]], fill=mid)

    # Flanking needle pinnacles & flying buttresses
    for tx0, tx1, top_x, top_y, base_y in [(92, 114, 102, 102, 254), (188, 214, 202, 118, 256), (118, 132, 125, 86, 246), (170, 186, 178, 92, 246)]:
        d.polygon([(tx0 * S, base_y * S), ((tx0 + 3) * S, (top_y + 42) * S), (top_x * S, top_y * S), ((tx1 - 2) * S, (top_y + 42) * S), (tx1 * S, base_y * S)], fill=ink if top_x < 152 else mid)

    # Delicate flying buttress arcs
    d.polygon([(x * S, y * S) for x, y in [(106, 188), (132, 152), (132, 164), (106, 202)]], fill=ink)
    d.polygon([(x * S, y * S) for x, y in [(172, 156), (198, 192), (198, 204), (172, 170)]], fill=mid)

    # Crisp moonlit right-edge rim catchlights
    d.line([(152 * S, 32 * S), (162 * S, 134 * S), (178 * S, 246 * S)], fill=rim, width=2 * S)
    d.line([(202 * S, 118 * S), (214 * S, 256 * S), (236 * S, 274 * S)], fill=rim, width=2 * S)

    # Faint warm-ivory lancet windows
    for wx, wy, wh in [(149, 152, 32), (138, 194, 20), (162, 194, 20)]:
        d.rounded_rectangle([wx * S, wy * S, (wx + 5) * S, (wy + wh) * S], radius=2 * S, fill=(238, 228, 202, 195))

    im = im.resize((300, 420), Image.Resampling.LANCZOS)
    # Atmospheric vertical mist fade at bottom rock tips
    arr = np.asarray(im, dtype=np.float32)
    yy = np.linspace(0.0, 1.0, 420)[:, None]
    fade = np.clip(1.0 - np.clip((yy - 0.78) / 0.22, 0.0, 1.0) * 0.55, 0.0, 1.0)
    arr[:, :, 3] *= fade
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def build_distant_ruin_02() -> Image.Image:
    """4x supersampled distant floating broken viaduct arch & monolith fragment."""
    S = 4
    W, H = 320 * S, 300 * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im, "RGBA")

    ink = (20, 27, 52, 255)
    mid = (33, 44, 76, 255)
    hi = (54, 68, 110, 255)
    rim = (128, 146, 192, 205)

    # Craggy fractured island slab
    base = [
        (42, 178), (82, 158), (226, 154), (278, 176),
        (254, 222), (212, 248), (186, 282), (168, 244), (144, 274),
        (124, 232), (76, 222), (52, 198),
    ]
    d.polygon([(x * S, y * S) for x, y in base], fill=ink)
    d.polygon([(x * S, y * S) for x, y in [(156, 156), (226, 154), (278, 176), (254, 222), (194, 204)]], fill=mid)
    d.polygon([(x * S, y * S) for x, y in [(216, 155), (272, 176), (254, 208), (214, 188)]], fill=hi)

    # Broken twin gothic aqueduct towers + arched bridge span + shattered parapet
    d.polygon([(x * S, y * S) for x, y in [(86, 164), (90, 74), (104, 52), (118, 74), (124, 162)]], fill=ink)
    d.polygon([(x * S, y * S) for x, y in [(194, 160), (198, 48), (214, 26), (230, 52), (234, 162)]], fill=mid)
    # Viaduct beam & broken gothic arch
    d.rectangle([118 * S, 90 * S, 196 * S, 102 * S], fill=mid)
    d.arc([114 * S, 96 * S, 200 * S, 172 * S], start=180, end=360, fill=mid, width=14 * S)
    # Tiny broken pinnacle on left
    d.polygon([(x * S, y * S) for x, y in [(58, 170), (62, 128), (72, 114), (78, 164)]], fill=ink)

    # Moonlight rim edges
    d.line([(214 * S, 26 * S), (230 * S, 52 * S), (234 * S, 162 * S)], fill=rim, width=2 * S)
    d.line([(104 * S, 52 * S), (118 * S, 74 * S), (196 * S, 90 * S)], fill=rim, width=2 * S)
    d.rounded_rectangle([209 * S, 64 * S, 215 * S, 90 * S], radius=2 * S, fill=(238, 228, 202, 180))

    im = im.resize((320, 300), Image.Resampling.LANCZOS)
    arr = np.asarray(im, dtype=np.float32)
    yy = np.linspace(0.0, 1.0, 300)[:, None]
    fade = np.clip(1.0 - np.clip((yy - 0.76) / 0.24, 0.0, 1.0) * 0.55, 0.0, 1.0)
    arr[:, :, 3] *= fade
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def build_vfx_and_ui_textures() -> dict[str, tuple[int, int]]:
    out_sizes: dict[str, tuple[int, int]] = {}

    # 1. vfx_soft_glow.png (256x256 smooth dithered radial falloff)
    N = 256
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    dist = np.sqrt(((xx + 0.5) / N - 0.5) ** 2 + ((yy + 0.5) / N - 0.5) ** 2) * 2.0
    falloff = np.clip(1.0 - dist, 0.0, 1.0)
    alpha = (falloff ** 2.4) * 255.0
    rng = np.random.default_rng(42)
    alpha = np.clip(alpha + rng.uniform(-0.7, 0.7, size=alpha.shape), 0.0, 255.0)
    glow_arr = np.zeros((N, N, 4), dtype=np.uint8)
    glow_arr[:, :, :3] = 255
    glow_arr[:, :, 3] = alpha.astype(np.uint8)
    out_sizes["assets/vfx/vfx_soft_glow.png"] = save_rgba(Image.fromarray(glow_arr, "RGBA"), ASSETS / "vfx" / "vfx_soft_glow.png")

    # 2. vfx_mote_spark.png (64x64 crisp dust/spore mote)
    M = 64
    yy, xx = np.mgrid[0:M, 0:M].astype(np.float32)
    dist = np.sqrt(((xx + 0.5) / M - 0.5) ** 2 + ((yy + 0.5) / M - 0.5) ** 2) * 2.0
    core = np.clip(1.0 - dist * 2.8, 0.0, 1.0) ** 1.4
    halo = np.clip(1.0 - dist, 0.0, 1.0) ** 3.0 * 0.65
    m_alpha = np.clip((core + halo) * 255.0, 0.0, 255.0).astype(np.uint8)
    mote = np.zeros((M, M, 4), dtype=np.uint8)
    mote[:, :, :3] = 255
    mote[:, :, 3] = m_alpha
    out_sizes["assets/vfx/vfx_mote_spark.png"] = save_rgba(Image.fromarray(mote, "RGBA"), ASSETS / "vfx" / "vfx_mote_spark.png")

    # 3. vfx_mist_ribbon.png (1024x256 seamless horizontal atmospheric veil)
    W_m, H_m = 1024, 256
    yy, xx = np.mgrid[0:H_m, 0:W_m].astype(np.float32)
    u = xx / W_m * 2.0 * math.pi
    v = yy / H_m
    band = np.sin(v * math.pi) ** 1.8
    waves = (
        0.52
        + 0.22 * np.sin(u * 2.0 + 0.4 + np.sin(v * 5.0) * 0.8)
        + 0.16 * np.cos(u * 5.0 - v * 4.2)
        + 0.10 * np.sin(u * 9.0 + v * 7.5)
    )
    mist_a = np.clip(band * np.clip(waves, 0.0, 1.0) * 195.0, 0.0, 255.0).astype(np.uint8)
    mist = np.zeros((H_m, W_m, 4), dtype=np.uint8)
    mist[:, :, 0] = 216
    mist[:, :, 1] = 224
    mist[:, :, 2] = 244
    mist[:, :, 3] = mist_a
    out_sizes["assets/vfx/vfx_mist_ribbon.png"] = save_rgba(Image.fromarray(mist, "RGBA"), ASSETS / "vfx" / "vfx_mist_ribbon.png")

    # 4. vfx_vignette.png (1024x512 subtle framing vignette)
    W_v, H_v = 1024, 512
    yy, xx = np.mgrid[0:H_v, 0:W_v].astype(np.float32)
    nx = (xx / (W_v - 1) - 0.5) * 2.0
    ny = (yy / (H_v - 1) - 0.5) * 2.0
    r_ell = np.sqrt((nx * 0.92) ** 2 + (ny * 1.05) ** 2)
    vig = np.clip((r_ell - 0.58) / 0.62, 0.0, 1.0) ** 1.75 * 190.0
    vig_arr = np.zeros((H_v, W_v, 4), dtype=np.uint8)
    vig_arr[:, :, 0] = 5
    vig_arr[:, :, 1] = 7
    vig_arr[:, :, 2] = 14
    vig_arr[:, :, 3] = vig.astype(np.uint8)
    out_sizes["assets/vfx/vfx_vignette.png"] = save_rgba(Image.fromarray(vig_arr, "RGBA"), ASSETS / "vfx" / "vfx_vignette.png")

    # 5. hud_frame_divider.png (640x32 tapered hairline with central diamond)
    S = 2
    im_div = Image.new("RGBA", (640 * S, 32 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im_div, "RGBA")
    cx, cy = 320 * S, 16 * S
    for x in range(16 * S, 624 * S):
        dist_norm = abs(x - cx) / float(304 * S)
        a_val = int(215 * (1.0 - dist_norm ** 1.4))
        if abs(x - cx) > 12 * S:
            d.line([(x, cy), (x + 1, cy)], fill=(232, 227, 214, a_val), width=2)
    diamond = [(cx, cy - 8 * S), (cx + 8 * S, cy), (cx, cy + 8 * S), (cx - 8 * S, cy)]
    d.polygon(diamond, outline=(245, 242, 232, 235), fill=(18, 25, 48, 220))
    inner_d = [(cx, cy - 3 * S), (cx + 3 * S, cy), (cx, cy + 3 * S), (cx - 3 * S, cy)]
    d.polygon(inner_d, fill=(142, 200, 255, 240))
    im_div = im_div.resize((640, 32), Image.Resampling.LANCZOS)
    out_sizes["assets/ui/hud_frame_divider.png"] = save_rgba(im_div, ASSETS / "ui" / "hud_frame_divider.png")

    # 6. hud_target_bracket.png (256x256 delicate gothic corner brackets)
    T = 256 * 2
    im_brk = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    db = ImageDraw.Draw(im_brk, "RGBA")
    pad, arm = 24, 72
    ivory = (238, 233, 220, 215)
    cyan = (142, 200, 255, 195)
    corners = [
        ((pad, pad), (1, 1)),
        ((T - pad, pad), (-1, 1)),
        ((pad, T - pad), (1, -1)),
        ((T - pad, T - pad), (-1, -1)),
    ]
    for (px, py), (sx, sy) in corners:
        db.line([(px, py + sy * arm), (px, py), (px + sx * arm, py)], fill=ivory, width=3)
        db.line([(px + sx * 12, py + sy * 34), (px + sx * 12, py + sy * 12), (px + sx * 34, py + sy * 12)], fill=cyan, width=2)
        db.polygon([(px, py - 5), (px + 5, py), (px, py + 5), (px - 5, py)], fill=ivory)
    im_brk = im_brk.resize((256, 256), Image.Resampling.LANCZOS)
    out_sizes["assets/ui/hud_target_bracket.png"] = save_rgba(im_brk, ASSETS / "ui" / "hud_target_bracket.png")

    # 7. hud_command_crest.png (160x160 chamfered dark gothic command crest button)
    C = 160 * 2
    im_cmd = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    dc = ImageDraw.Draw(im_cmd, "RGBA")
    m, ch = 18, 42
    poly = [
        (m + ch, m), (C - m - ch, m),
        (C - m, m + ch), (C - m, C - m - ch),
        (C - m - ch, C - m), (m + ch, C - m),
        (m, C - m - ch), (m, m + ch),
    ]
    dc.polygon(poly, fill=(11, 16, 33, 210), outline=(145, 158, 190, 175))
    m2, ch2 = 28, 36
    poly2 = [
        (m2 + ch2, m2), (C - m2 - ch2, m2),
        (C - m2, m2 + ch2), (C - m2, C - m2 - ch2),
        (C - m2 - ch2, C - m2), (m2 + ch2, C - m2),
        (m2, C - m2 - ch2), (m2, m2 + ch2),
    ]
    dc.polygon(poly2, outline=(235, 229, 214, 105))
    # Cardinal micro-ticks
    dc.polygon([(C // 2, m - 5), (C // 2 + 5, m), (C // 2, m + 5), (C // 2 - 5, m)], fill=(245, 242, 232, 220))
    dc.polygon([(C // 2, C - m - 5), (C // 2 + 5, C - m), (C // 2, C - m + 5), (C // 2 - 5, C - m)], fill=(245, 242, 232, 160))
    im_cmd = im_cmd.resize((160, 160), Image.Resampling.LANCZOS)
    out_sizes["assets/ui/hud_command_crest.png"] = save_rgba(im_cmd, ASSETS / "ui" / "hud_command_crest.png")

    return out_sizes


def build_qa_contact_sheet(inventory: list[tuple[str, Image.Image]]) -> None:
    """Composite every transparent sprite on checkerboard + midnight sky for visual inspection."""
    cols = 4
    cell_w, cell_h = 340, 250
    rows = math.ceil(len(inventory) / cols)
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (10, 14, 28))
    draw = ImageDraw.Draw(sheet)

    try:
        font = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 14)
    except Exception:
        font = ImageFont.load_default()

    # Prebuild tiny checkerboard tile
    ck = Image.new("RGB", (cell_w // 2 - 12, cell_h - 44), (36, 40, 52))
    ck_d = ImageDraw.Draw(ck)
    sq = 14
    for y in range(0, ck.height, sq):
        for x in range(0, ck.width, sq):
            if ((x // sq) + (y // sq)) % 2 == 0:
                ck_d.rectangle([x, y, x + sq - 1, y + sq - 1], fill=(54, 60, 76))

    for idx, (label, spr) in enumerate(inventory):
        r = idx // cols
        c = idx % cols
        x0, y0 = c * cell_w, r * cell_h
        draw.rectangle([x0 + 4, y0 + 4, x0 + cell_w - 5, y0 + cell_h - 5], outline=(62, 74, 108), fill=(11, 17, 36))

        # Left half checkerboard, right half midnight sky
        sheet.paste(ck, (x0 + 8, y0 + 32))
        mid_bg = Image.new("RGB", (ck.width, ck.height), (11, 17, 36))
        sheet.paste(mid_bg, (x0 + cell_w // 2 + 4, y0 + 32))

        # Fit sprite inside each half
        max_w, max_h = ck.width - 10, ck.height - 10
        scale = min(max_w / float(spr.width), max_h / float(spr.height))
        tw, th = max(1, int(spr.width * scale)), max(1, int(spr.height * scale))
        thumb = spr.resize((tw, th), Image.Resampling.LANCZOS)

        px1 = x0 + 8 + (ck.width - tw) // 2
        py1 = y0 + 32 + (ck.height - th) // 2
        sheet.paste(thumb, (px1, py1), thumb)

        px2 = x0 + cell_w // 2 + 4 + (ck.width - tw) // 2
        sheet.paste(thumb, (px2, py1), thumb)

        draw.text((x0 + 10, y0 + 9), f"{label} ({spr.width}x{spr.height})", fill=(238, 234, 224), font=font)

    sheet.save(TOOLS / "qa_contact_sheet.png", "PNG")
    print(f"Saved QA contact sheet: {TOOLS / 'qa_contact_sheet.png'} ({sheet.size[0]}x{sheet.size[1]})")


def main() -> None:
    ensure_dirs()
    qa_items: list[tuple[str, Image.Image]] = []

    # 1. Backgrounds
    void_sky = Image.open(SRC / "bg_void_sky_raw.png").convert("RGBA")
    sz = save_rgba(void_sky, ASSETS / "backgrounds" / "bg_void_sky.png", max_side=1664)
    print("bg_void_sky:", sz)

    neb_far = extract_luma_alpha(
        SRC / "bg_nebula_far_raw.png",
        black_floor=7.0,
        white_ceil=76.0,
        gamma=0.88,
        edge_feather_frac=0.06,
        elliptical_feather=False,
    )
    sz = save_rgba(neb_far, ASSETS / "backgrounds" / "bg_nebula_far.png", max_side=1536)
    qa_items.append(("bg_nebula_far", neb_far))
    print("bg_nebula_far:", sz)

    neb_mid = extract_luma_alpha(
        SRC / "bg_nebula_mid_raw.png",
        black_floor=10.0,
        white_ceil=88.0,
        gamma=0.92,
        edge_feather_frac=0.26,
        elliptical_feather=True,
    )
    sz = save_rgba(neb_mid, ASSETS / "backgrounds" / "bg_nebula_mid.png", max_side=1280)
    qa_items.append(("bg_nebula_mid", neb_mid))
    print("bg_nebula_mid:", sz)

    # 2. Celestial bodies
    moon_great = extract_moon_disc(SRC / "moon_great_pale_raw.png", pad=20)
    sz = save_rgba(moon_great, ASSETS / "sprites" / "celestial" / "moon_great_pale.png", max_side=1024)
    qa_items.append(("moon_great_pale", moon_great))
    print("moon_great_pale:", sz)

    moon_sec = extract_moon_disc(SRC / "moon_secondary_raw.png", pad=16)
    sz = save_rgba(moon_sec, ASSETS / "sprites" / "celestial" / "moon_secondary.png", max_side=512)
    qa_items.append(("moon_secondary", moon_sec))
    print("moon_secondary:", sz)

    # Distant tiny moonlet derived cleanly at low scale with atmospheric indigo tint
    moon_tiny = moon_sec.resize((144, 144), Image.Resampling.LANCZOS)
    arr_t = np.asarray(moon_tiny, dtype=np.float32)
    arr_t[:, :, :3] = arr_t[:, :, :3] * 0.78 + np.array([12.0, 16.0, 34.0]) * 0.22
    moon_tiny = Image.fromarray(np.clip(arr_t, 0, 255).astype(np.uint8), "RGBA")
    sz = save_rgba(moon_tiny, ASSETS / "sprites" / "celestial" / "moon_distant_tiny.png")
    qa_items.append(("moon_distant_tiny", moon_tiny))
    print("moon_distant_tiny:", sz)

    ring = extract_luma_alpha(
        SRC / "orbital_ring_arc_raw.png",
        black_floor=12.0,
        white_ceil=94.0,
        gamma=0.95,
        edge_feather_frac=0.08,
        elliptical_feather=False,
    )
    ring = trim_and_pad(ring, pad=16, alpha_thresh=8)
    sz = save_rgba(ring, ASSETS / "sprites" / "celestial" / "orbital_ring_arc.png", max_side=1408)
    qa_items.append(("orbital_ring_arc", ring))
    print("orbital_ring_arc:", sz)

    # 3. Hero Sanctuary Station + Glow
    station = trim_and_pad(extract_chroma_green(SRC / "station_sanctuary_spire_raw.png"), pad=24)
    sz = save_rgba(station, ASSETS / "sprites" / "structures" / "station_sanctuary_spire.png", max_side=1024)
    station_loaded = Image.open(ASSETS / "sprites" / "structures" / "station_sanctuary_spire.png").convert("RGBA")
    station_glow = generate_glow_overlay(
        station_loaded,
        lambda r, g, b, a: (r > 195) & (g > 180) & (b > 145) & (a > 128),
        tint_rgb=(255, 242, 212),
        radii=(5.0, 18.0),
        weights=(0.75, 0.55),
    )
    save_rgba(station_glow, ASSETS / "sprites" / "structures" / "station_sanctuary_glow.png")
    qa_items.append(("station_sanctuary", station_loaded))
    qa_items.append(("station_glow", station_glow))
    print("station_sanctuary_spire:", sz)

    # 4. Hero Ship + Glow
    ship = trim_and_pad(extract_chroma_green(SRC / "ship_nocturne_hero_raw.png"), pad=24)
    sz = save_rgba(ship, ASSETS / "sprites" / "ships" / "ship_nocturne_hero.png", max_side=768)
    ship_loaded = Image.open(ASSETS / "sprites" / "ships" / "ship_nocturne_hero.png").convert("RGBA")
    ship_glow = generate_glow_overlay(
        ship_loaded,
        lambda r, g, b, a: (b > 205) & (g > 195) & (r > 165) & (a > 128),
        tint_rgb=(176, 224, 255),
        radii=(4.0, 14.0),
        weights=(0.85, 0.60),
    )
    save_rgba(ship_glow, ASSETS / "sprites" / "ships" / "ship_nocturne_glow.png")
    qa_items.append(("ship_nocturne_hero", ship_loaded))
    qa_items.append(("ship_nocturne_glow", ship_glow))
    print("ship_nocturne_hero:", sz)

    # 5. Distant Vessels
    vessels_sheet = extract_chroma_green(SRC / "distant_vessels_sheet_raw.png")
    vessels = split_components(vessels_sheet, dilate_px=12, min_area=1200, pad=12)
    for idx, v in enumerate(vessels[:2], start=1):
        if idx == 2:
            # Orient pilgrim barge facing left toward the sanctuary/moon
            v = v.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        sz = save_rgba(v, ASSETS / "sprites" / "ships" / f"ship_distant_0{idx}.png", max_side=280)
        v_loaded = Image.open(ASSETS / "sprites" / "ships" / f"ship_distant_0{idx}.png").convert("RGBA")
        qa_items.append((f"ship_distant_0{idx}", v_loaded))
        print(f"ship_distant_0{idx}:", sz)

    # 6. Debris Shards (5 distinct chunks)
    debris_sheet = extract_chroma_green(SRC / "debris_shards_sheet_raw.png")
    shards = split_components(debris_sheet, dilate_px=18, min_area=2000, pad=12)
    print(f"Detected {len(shards)} debris shards")
    for idx, sh in enumerate(shards, start=1):
        sz = save_rgba(sh, ASSETS / "sprites" / "debris" / f"debris_shard_0{idx}.png", max_side=420)
        sh_loaded = Image.open(ASSETS / "sprites" / "debris" / f"debris_shard_0{idx}.png").convert("RGBA")
        qa_items.append((f"debris_shard_0{idx}", sh_loaded))
        print(f"debris_shard_0{idx}:", sz)

    # 7. Distant Ruin Monoliths (4x supersampled gothic silhouettes)
    r1 = build_distant_ruin_01()
    sz = save_rgba(r1, ASSETS / "sprites" / "structures" / "ruin_far_monolith_01.png")
    qa_items.append(("ruin_far_01", r1))
    print("ruin_far_monolith_01:", sz)

    r2 = build_distant_ruin_02()
    sz = save_rgba(r2, ASSETS / "sprites" / "structures" / "ruin_far_monolith_02.png")
    qa_items.append(("ruin_far_02", r2))
    print("ruin_far_monolith_02:", sz)

    # 8. Foreground Framing Cliffs
    fg_left = extract_chroma_green(SRC / "fg_left_viaduct_cliff_raw.png", low_excess=12.0, high_excess=58.0)
    sz = save_rgba(fg_left, ASSETS / "sprites" / "foreground" / "fg_left_viaduct_cliff.png", max_side=1024)
    fg_left_loaded = Image.open(ASSETS / "sprites" / "foreground" / "fg_left_viaduct_cliff.png").convert("RGBA")
    qa_items.append(("fg_left_viaduct", fg_left_loaded))
    print("fg_left_viaduct_cliff:", sz)

    fg_right = extract_chroma_green(SRC / "fg_right_outcrop_raw.png", low_excess=12.0, high_excess=58.0)
    sz = save_rgba(fg_right, ASSETS / "sprites" / "foreground" / "fg_right_outcrop.png", max_side=1024)
    fg_right_loaded = Image.open(ASSETS / "sprites" / "foreground" / "fg_right_outcrop.png").convert("RGBA")
    qa_items.append(("fg_right_outcrop", fg_right_loaded))
    print("fg_right_outcrop:", sz)

    # 9. Bioluminescent Spore Flora (3 organic sinuous clusters, 4x supersampled + glow maps)
    flora_configs = [
        # Cluster 1: Hero multi-stalk sinuous cluster (5 varied orbs + side shoots)
        [
            ((168, 336), (142, 250), (194, 158), (172, 66), 10.5, 3.6, 19.0),
            ((166, 318), (138, 240), (104, 186), (88, 126), 7.8, 2.8, 13.5),
            ((172, 312), (204, 240), (238, 178), (254, 114), 7.8, 2.8, 14.5),
            ((162, 326), (116, 294), (72, 260), (48, 212), 5.6, 2.2, 8.8),
            ((175, 324), (226, 286), (272, 248), (298, 198), 5.4, 2.2, 8.2),
            ((146, 240), (126, 218), (120, 198), (124, 182), 3.6, 1.8, 5.2),
        ],
        # Cluster 2: Tall weeping asymmetrical tendrils
        [
            ((166, 336), (148, 232), (172, 138), (134, 64), 9.5, 3.2, 17.0),
            ((172, 326), (204, 232), (244, 172), (266, 108), 7.6, 2.8, 13.0),
            ((164, 266), (126, 224), (92, 206), (68, 184), 4.8, 2.0, 8.0),
            ((174, 252), (196, 214), (214, 194), (224, 174), 4.4, 1.8, 7.2),
            ((162, 324), (134, 300), (112, 282), (98, 268), 3.8, 1.6, 4.8),
        ],
        # Cluster 3: Low spreading spore spray for rocky ledges
        [
            ((168, 336), (148, 272), (134, 212), (114, 152), 7.6, 2.6, 12.8),
            ((174, 336), (206, 268), (232, 214), (264, 158), 7.2, 2.6, 11.8),
            ((164, 332), (118, 308), (78, 278), (48, 244), 5.2, 2.0, 8.2),
            ((176, 332), (230, 310), (272, 280), (304, 248), 5.0, 2.0, 7.8),
            ((170, 328), (176, 266), (186, 232), (182, 202), 4.8, 1.8, 7.0),
        ],
    ]
    for idx, stems in enumerate(flora_configs, start=1):
        fl_spr, fl_glow = build_flora_cluster(stems, size=(340, 340))
        save_rgba(fl_spr, ASSETS / "sprites" / "foreground" / f"flora_spore_0{idx}.png")
        save_rgba(fl_glow, ASSETS / "sprites" / "foreground" / f"flora_spore_0{idx}_glow.png")
        qa_items.append((f"flora_spore_0{idx}", fl_spr))
        print(f"flora_spore_0{idx}: (340, 340)")

    # 10. HUD Crest & App Icon
    crest = extract_luma_alpha(SRC / "hud_vessel_crest_raw.png", black_floor=10.0, white_ceil=105.0, gamma=0.85)
    crest = trim_and_pad(crest, pad=12)
    sz = save_rgba(crest, ASSETS / "ui" / "hud_vessel_crest.png", max_side=512)
    crest_loaded = Image.open(ASSETS / "ui" / "hud_vessel_crest.png").convert("RGBA")
    qa_items.append(("hud_vessel_crest", crest_loaded))
    print("hud_vessel_crest:", sz)

    icon = Image.open(SRC / "hollowednight_icon_raw.png").convert("RGBA")
    sz = save_rgba(icon, ASSETS / "icons" / "hollowednight_icon.png", max_side=512)
    print("hollowednight_icon:", sz)

    # 11. VFX & UI Hairlines
    vfx_sizes = build_vfx_and_ui_textures()
    for rel, sz in vfx_sizes.items():
        print(rel, sz)
        if "ui/" in rel or "mote" in rel:
            qa_items.append((Path(rel).stem, Image.open(ROOT / rel).convert("RGBA")))

    # 12. QA Contact Sheet
    build_qa_contact_sheet(qa_items)


if __name__ == "__main__":
    main()
