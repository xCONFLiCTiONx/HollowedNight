"""
HollowedNight — 4x-Supersampled Hand-Painted 2D Ship Sprite Generator
Generates bespoke, visually distinct gothic sci-fi mining & exploration vessels
matching the exact ink-outlined, moonlit-shaded 2D style of ship_nocturne_hero.png,
plus matching additive bloom glow maps and a 6-ship QA comparison sheet.
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Sequence

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SHIPS_DIR = ROOT / "assets" / "sprites" / "ships"
TOOLS_DIR = ROOT / "tools"

# 3x supersampling scale for crisp anti-aliased ink lines & smooth shading
S = 3


def bezier_cubic(
    p0: tuple[float, float],
    p1: tuple[float, float],
    p2: tuple[float, float],
    p3: tuple[float, float],
    steps: int = 24,
) -> list[tuple[float, float]]:
    pts: list[tuple[float, float]] = []
    for i in range(steps + 1):
        t = i / float(steps)
        u = 1.0 - t
        x = (u**3) * p0[0] + 3 * (u**2) * t * p1[0] + 3 * u * (t**2) * p2[0] + (t**3) * p3[0]
        y = (u**3) * p0[1] + 3 * (u**2) * t * p1[1] + 3 * u * (t**2) * p2[1] + (t**3) * p3[1]
        pts.append((x, y))
    return pts


def bezier_chain(segments: Sequence[tuple[tuple[float, float], ...]], steps: int = 20) -> list[tuple[float, float]]:
    """Build a polyline from a sequence of (p0, p1, p2, p3) cubic segments or (p0, p1) lines."""
    pts: list[tuple[float, float]] = []
    for seg in segments:
        if len(seg) == 2:
            if not pts or pts[-1] != seg[0]:
                pts.append(seg[0])
            pts.append(seg[1])
        elif len(seg) == 4:
            sub = bezier_cubic(seg[0], seg[1], seg[2], seg[3], steps=steps)
            if pts and pts[-1] == sub[0]:
                pts.extend(sub[1:])
            else:
                pts.extend(sub)
    return pts


def mirror_poly(upper_pts: Sequence[tuple[float, float]], cy: float) -> list[tuple[float, float]]:
    """Mirror an upper-half open contour (left-to-right) across y=cy into a closed symmetric polygon."""
    lower = [(x, 2.0 * cy - y) for (x, y) in reversed(upper_pts)]
    return list(upper_pts) + lower


def mirror_pts(pts: Sequence[tuple[float, float]], cy: float) -> list[tuple[float, float]]:
    return [(x, 2.0 * cy - y) for (x, y) in pts]


def scale_pts(pts: Sequence[tuple[float, float]], s: float = S) -> list[tuple[float, float]]:
    return [(x * s, y * s) for (x, y) in pts]


def trim_and_pad(im: Image.Image, pad: int = 24, alpha_thresh: int = 6) -> Image.Image:
    arr = np.asarray(im)
    mask = arr[:, :, 3] > alpha_thresh
    if not np.any(mask):
        return im
    ys, xs = np.where(mask)
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = im.crop((x0, y0, x1, y1))
    out = Image.new("RGBA", (cropped.width + pad * 2, cropped.height + pad * 2), (0, 0, 0, 0))
    out.paste(cropped, (pad, pad))
    return out


def save_rgba(im: Image.Image, path: Path, max_side: int = 768) -> tuple[int, int]:
    if max(im.size) > max_side:
        sc = max_side / float(max(im.size))
        im = im.resize((max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))), Image.Resampling.LANCZOS)
    im.save(path, "PNG", optimize=True)
    return im.size


class ShipPainter:
    """High-res supersampled painter with moonlit directional shading, ink outlines, and grain."""

    def __init__(self, w: int, h: int, seed: int = 1) -> None:
        self.w = w
        self.h = h
        self.W = w * S
        self.H = h * S
        self.cy = h * 0.5
        self.canvas = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))
        self.rng = np.random.default_rng(seed)

    def draw_plate(
        self,
        pts: Sequence[tuple[float, float]],
        col_top: tuple[int, int, int],
        col_mid: tuple[int, int, int],
        col_bot: tuple[int, int, int],
        rim_col: tuple[int, int, int] | None = None,
        outline_col: tuple[int, int, int] = (9, 10, 16),
        outline_w: float = 3.2,
        grain: float = 5.0,
        rim_width: float = 2.0,
    ) -> None:
        spts = scale_pts(pts)
        xs = [p[0] for p in spts]
        ys = [p[1] for p in spts]
        pad = int(math.ceil(outline_w * S)) + 6
        x0 = max(0, int(math.floor(min(xs))) - pad)
        y0 = max(0, int(math.floor(min(ys))) - pad)
        x1 = min(self.W, int(math.ceil(max(xs))) + pad)
        y1 = min(self.H, int(math.ceil(max(ys))) + pad)
        bw, bh = x1 - x0, y1 - y0
        if bw <= 2 or bh <= 2:
            return

        local_pts = [(p[0] - x0, p[1] - y0) for p in spts]

        mask_img = Image.new("L", (bw, bh), 0)
        ImageDraw.Draw(mask_img).polygon(local_pts, fill=255)
        mask = np.asarray(mask_img, dtype=np.float32) / 255.0

        # Directional moonlight shading (brighter top & slightly toward right/front)
        yy = np.linspace(0.0, 1.0, bh, dtype=np.float32)[:, None]
        xx = np.linspace(0.0, 1.0, bw, dtype=np.float32)[None, :]
        t = np.clip(yy * 0.88 + (1.0 - xx) * 0.14 - 0.04, 0.0, 1.0)

        c0 = np.array(col_top, dtype=np.float32)
        c1 = np.array(col_mid, dtype=np.float32)
        c2 = np.array(col_bot, dtype=np.float32)

        top_mix = np.clip(t * 2.0, 0.0, 1.0)[:, :, None]
        bot_mix = np.clip((t - 0.5) * 2.0, 0.0, 1.0)[:, :, None]
        rgb = np.where(
            t[:, :, None] < 0.5,
            c0 * (1.0 - top_mix) + c1 * top_mix,
            c1 * (1.0 - bot_mix) + c2 * bot_mix,
        )

        # Subtle painterly horizontal brush grain
        if grain > 0.0:
            noise = self.rng.normal(0.0, grain, size=(bh, bw, 1)).astype(np.float32)
            # Soften horizontally for painterly stroke feel
            noise = (noise + np.roll(noise, 1, axis=1) + np.roll(noise, -1, axis=1)) / 3.0
            rgb = rgb + noise

        # Inner top-edge moonlight rim highlight
        if rim_col is not None and rim_width > 0.0:
            shift_y = max(1, int(round(rim_width * S)))
            shifted = np.zeros_like(mask)
            if shift_y < bh:
                shifted[shift_y:, :] = mask[:-shift_y, :]
            rim_mask = np.clip(mask - shifted, 0.0, 1.0) * np.clip(1.2 - yy * 1.1, 0.0, 1.0)
            rc = np.array(rim_col, dtype=np.float32)
            rgb = rgb * (1.0 - rim_mask[:, :, None] * 0.72) + rc * (rim_mask[:, :, None] * 0.72)

        rgba = np.zeros((bh, bw, 4), dtype=np.uint8)
        rgba[:, :, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
        rgba[:, :, 3] = np.clip(mask * 255.0, 0, 255).astype(np.uint8)
        plate_im = Image.fromarray(rgba, "RGBA")

        # Draw crisp dark ink outline
        if outline_w > 0.0:
            od = ImageDraw.Draw(plate_im, "RGBA")
            ow = max(2, int(round(outline_w * S)))
            closed = local_pts + [local_pts[0]]
            od.line(closed, fill=(*outline_col, 255), width=ow, joint="curve")

        self.canvas.alpha_composite(plate_im, dest=(x0, y0))

    def draw_plate_sym(
        self,
        upper_pts: Sequence[tuple[float, float]],
        col_top: tuple[int, int, int],
        col_mid: tuple[int, int, int],
        col_bot: tuple[int, int, int],
        rim_col: tuple[int, int, int] | None = None,
        outline_col: tuple[int, int, int] = (9, 10, 16),
        outline_w: float = 3.2,
        grain: float = 5.0,
    ) -> None:
        self.draw_plate(
            mirror_poly(upper_pts, self.cy),
            col_top, col_mid, col_bot, rim_col, outline_col, outline_w, grain,
        )

    def draw_paired_plates(
        self,
        upper_pts: Sequence[tuple[float, float]],
        col_top: tuple[int, int, int],
        col_mid: tuple[int, int, int],
        col_bot: tuple[int, int, int],
        rim_col: tuple[int, int, int] | None = None,
        outline_col: tuple[int, int, int] = (9, 10, 16),
        outline_w: float = 3.0,
    ) -> None:
        """Draw a separate upper plate and its mirrored lower counterpart (slightly darker)."""
        self.draw_plate(upper_pts, col_top, col_mid, col_bot, rim_col, outline_col, outline_w)
        dark_top = tuple(max(0, int(c * 0.84)) for c in col_top)
        dark_mid = tuple(max(0, int(c * 0.86)) for c in col_mid)
        dark_bot = tuple(max(0, int(c * 0.82)) for c in col_bot)
        self.draw_plate(mirror_pts(upper_pts, self.cy), dark_top, dark_mid, dark_bot, None, outline_col, outline_w)

    def draw_line(
        self,
        pts: Sequence[tuple[float, float]],
        col: tuple[int, int, int, int],
        width: float = 1.8,
        mirror: bool = False,
    ) -> None:
        d = ImageDraw.Draw(self.canvas, "RGBA")
        w = max(1, int(round(width * S)))
        d.line(scale_pts(pts), fill=col, width=w, joint="curve")
        if mirror:
            d.line(scale_pts(mirror_pts(pts, self.cy)), fill=col, width=w, joint="curve")

    def draw_core(
        self,
        cx: float,
        cy: float,
        r: float,
        glow_rgb: tuple[int, int, int],
        core_rgb: tuple[int, int, int] = (242, 250, 255),
        bezel_rgb: tuple[int, int, int] = (46, 52, 74),
        mirror: bool = False,
    ) -> None:
        centers = [(cx, cy)]
        if mirror and abs(cy - self.cy) > 1.0:
            centers.append((cx, 2.0 * self.cy - cy))
        for px, py in centers:
            d = ImageDraw.Draw(self.canvas, "RGBA")
            # Outer ink ring
            ro = (r + 5.0) * S
            d.ellipse([px * S - ro, py * S - ro, px * S + ro, py * S + ro], fill=(10, 11, 18, 255))
            # Metallic bezel
            rb = (r + 3.0) * S
            d.ellipse([px * S - rb, py * S - rb, px * S + rb, py * S + rb], fill=(*bezel_rgb, 255))
            # Inner dark socket
            rs = (r + 1.0) * S
            d.ellipse([px * S - rs, py * S - rs, px * S + rs, py * S + rs], fill=(14, 18, 28, 255))
            # Soft radial emissive glow
            rad_glow = int(math.ceil(r * 2.1 * S))
            gx0 = max(0, int(px * S) - rad_glow)
            gy0 = max(0, int(py * S) - rad_glow)
            gx1 = min(self.W, int(px * S) + rad_glow)
            gy1 = min(self.H, int(py * S) + rad_glow)
            gw, gh = gx1 - gx0, gy1 - gy0
            if gw > 2 and gh > 2:
                yy, xx = np.mgrid[gy0:gy1, gx0:gx1].astype(np.float32)
                dist = np.sqrt((xx - px * S) ** 2 + (yy - py * S) ** 2) / (r * S)
                core_f = np.clip(1.0 - np.clip((dist - 0.55) / 0.50, 0.0, 1.0), 0.0, 1.0)
                halo_f = np.clip(1.0 - dist / 2.0, 0.0, 1.0) ** 2.2 * 0.55
                a = np.clip(np.maximum(core_f, halo_f), 0.0, 1.0)
                c_core = np.array(core_rgb, dtype=np.float32)
                c_glow = np.array(glow_rgb, dtype=np.float32)
                mix = np.clip((dist - 0.35) / 0.65, 0.0, 1.0)[:, :, None]
                col = c_core * (1.0 - mix) + c_glow * mix
                arr = np.zeros((gh, gw, 4), dtype=np.uint8)
                arr[:, :, :3] = np.clip(col, 0, 255).astype(np.uint8)
                arr[:, :, 3] = np.clip(a * 255.0, 0, 255).astype(np.uint8)
                self.canvas.alpha_composite(Image.fromarray(arr, "RGBA"), dest=(gx0, gy0))

    def draw_slit_light(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        col: tuple[int, int, int],
        width: float = 3.0,
        mirror: bool = False,
    ) -> None:
        self.draw_line([(x0, y0), (x1, y1)], (10, 11, 18, 255), width=width + 2.4, mirror=mirror)
        self.draw_line([(x0, y0), (x1, y1)], (*col, 255), width=width, mirror=mirror)
        self.draw_line([(x0, y0), (x1, y1)], (255, 252, 245, 220), width=max(1.0, width * 0.45), mirror=mirror)

    def draw_filigree_scroll(
        self,
        pts: Sequence[tuple[float, float]],
        col: tuple[int, int, int, int] = (14, 15, 24, 190),
        hi_col: tuple[int, int, int, int] | None = (158, 174, 214, 75),
        width: float = 1.6,
        mirror: bool = True,
    ) -> None:
        self.draw_line(pts, col, width=width, mirror=mirror)
        if hi_col is not None:
            shifted = [(x, y - 1.2) for (x, y) in pts]
            self.draw_line(shifted, hi_col, width=max(0.8, width * 0.65), mirror=mirror)

    def draw_nozzle(self, x_back: float, x_front: float, y_center: float, half_h: float, mirror: bool = False) -> None:
        ys = [y_center]
        if mirror and abs(y_center - self.cy) > 1.0:
            ys.append(2.0 * self.cy - y_center)
        for yc in ys:
            pts = [
                (x_back, yc - half_h * 0.82),
                (x_front, yc - half_h),
                (x_front, yc + half_h),
                (x_back, yc + half_h * 0.82),
            ]
            self.draw_plate(pts, (62, 68, 92), (34, 38, 54), (18, 20, 30), (112, 122, 158), outline_w=2.8)
            # Exhaust rim stripe
            self.draw_line([(x_back + 5, yc - half_h * 0.72), (x_back + 5, yc + half_h * 0.72)], (14, 16, 24, 230), width=2.2)

    def finish(self, max_side: int = 768) -> Image.Image:
        trimmed = trim_and_pad(self.canvas, pad=24 * S)
        # Downsample smoothly from supersampled canvas
        target_w = max(1, int(round(trimmed.width / S)))
        target_h = max(1, int(round(trimmed.height / S)))
        out = trimmed.resize((target_w, target_h), Image.Resampling.LANCZOS)
        if max(out.size) > max_side:
            sc = max_side / float(max(out.size))
            out = out.resize((max(1, int(round(out.width * sc))), max(1, int(round(out.height * sc)))), Image.Resampling.LANCZOS)
        return out


def generate_glow_overlay(
    sprite: Image.Image,
    condition_fn,
    tint_rgb: tuple[int, int, int],
    radii: tuple[float, float] = (4.5, 15.0),
    weights: tuple[float, float] = (0.85, 0.60),
) -> Image.Image:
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


# =============================================================================
# 1. VESPER PROSPECTOR — Twin-Prong Industrial Mining Frigate
# =============================================================================
def build_prospector_frigate() -> tuple[Image.Image, Image.Image]:
    p = ShipPainter(780, 420, seed=101)
    cy = p.cy

    # Twin sturdy rear engine nacelles
    p.draw_nozzle(58, 128, cy - 64, 24, mirror=True)
    p.draw_nozzle(82, 140, cy, 20, mirror=False)

    # Rear angled stabilizer fins
    fin_u = bezier_chain([
        ((105, cy - 78), (88, cy - 134), (138, cy - 166), (218, cy - 164)),
        ((218, cy - 164), (206, cy - 122), (242, cy - 94), (290, cy - 82)),
        ((290, cy - 82), (105, cy - 78)),
    ])
    p.draw_paired_plates(fin_u, (90, 108, 146), (48, 58, 86), (24, 28, 44), (154, 178, 220), outline_w=3.2)

    # Heavy twin forward mining prongs (U-shaped industrial extraction fork)
    prong_u = bezier_chain([
        ((295, cy - 92), (410, cy - 102), (555, cy - 90), (708, cy - 58)),
        ((708, cy - 58), (724, cy - 50), (724, cy - 36), (696, cy - 32)),
        ((696, cy - 32), (585, cy - 26), (475, cy - 24), (410, cy - 36)),
        ((410, cy - 36), (345, cy - 42), (295, cy - 52), (295, cy - 92)),
    ])
    p.draw_paired_plates(prong_u, (86, 104, 142), (46, 56, 84), (24, 28, 44), (156, 182, 224), outline_w=3.4)

    # Inner mining coil rails along prongs
    coil_u = [(445, cy - 42), (665, cy - 38), (675, cy - 49), (455, cy - 55)]
    p.draw_paired_plates(coil_u, (66, 82, 114), (36, 46, 70), (20, 24, 38), (126, 152, 194), outline_w=2.2)

    # Main central armored hull body (broad frigate torso)
    hull_u = bezier_chain([
        ((106, cy - 46), (138, cy - 98), (235, cy - 114), (355, cy - 104)),
        ((355, cy - 104), (425, cy - 96), (472, cy - 68), (508, cy - 24)),
        ((508, cy - 24), (528, cy - 10), (528, cy - 2), (524, cy)),
    ])
    p.draw_plate_sym(hull_u, (78, 92, 128), (40, 48, 72), (20, 24, 38), (144, 168, 212), outline_w=3.5)

    # Armored shoulder cowlings over nacelle mounts
    cowl_u = bezier_chain([
        ((118, cy - 54), (162, cy - 106), (268, cy - 116), (354, cy - 92)),
        ((354, cy - 92), (336, cy - 56), (254, cy - 46), (164, cy - 48)),
        ((164, cy - 48), (118, cy - 54)),
    ])
    p.draw_paired_plates(cowl_u, (96, 114, 154), (52, 62, 92), (26, 32, 48), (168, 192, 232), outline_w=2.8)

    # Central raised gothic dorsal spine & bridge plate
    spine_u = bezier_chain([
        ((155, cy - 26), (220, cy - 54), (345, cy - 56), (452, cy - 28)),
        ((452, cy - 28), (488, cy - 14), (492, cy - 4), (492, cy)),
    ])
    p.draw_plate_sym(spine_u, (104, 120, 160), (54, 64, 94), (28, 34, 52), (176, 198, 236), outline_w=2.8)

    # Engraved gothic chevron panel lines & filigree scrollwork
    p.draw_filigree_scroll([(185, cy - 88), (265, cy - 94), (345, cy - 78), (432, cy - 42)], (12, 14, 22, 215), (156, 182, 224, 90), width=1.9)
    p.draw_filigree_scroll([(295, cy - 44), (368, cy - 32), (438, cy - 16)], (12, 14, 22, 200), (166, 192, 232, 85), width=1.6)
    p.draw_filigree_scroll([(472, cy - 76), (568, cy - 68), (664, cy - 52)], (12, 14, 22, 210), (154, 180, 222, 95), width=1.7)
    # Subtle barbed dorsal accent plates
    barb_u = [(220, cy - 52), (288, cy - 64), (336, cy - 46), (274, cy - 42)]
    p.draw_paired_plates(barb_u, (112, 128, 168), (58, 68, 100), (28, 34, 52), (184, 206, 242), outline_w=2.0)

    # Glowing mining emitter tips & vents
    p.draw_slit_light(645, cy - 44, 696, cy - 44, (148, 224, 255), width=3.8, mirror=True)
    p.draw_slit_light(215, cy - 78, 290, cy - 82, (132, 212, 255), width=2.8, mirror=True)
    p.draw_core(258, cy, 24.0, (124, 210, 255), (242, 252, 255), (60, 74, 108))
    p.draw_core(408, cy, 11.5, (142, 220, 255), (245, 252, 255), (56, 68, 98))

    spr = p.finish(max_side=768)
    glow = generate_glow_overlay(
        spr,
        lambda r, g, b, a: (b > 205) & (g > 185) & (a > 120),
        tint_rgb=(150, 222, 255),
    )
    return spr, glow


# =============================================================================
# 2. ASTROLABE SEEKER — Swept-Wing Covert Gothic Surveyor
# =============================================================================
def build_astrolabe_seeker() -> tuple[Image.Image, Image.Image]:
    p = ShipPainter(800, 520, seed=202)
    cy = p.cy

    # Sleek central ion nozzle
    p.draw_nozzle(76, 148, cy, 22, mirror=False)

    # Wide dramatic crescent swept wings (distinctive surveyor silhouette!)
    wing_u = bezier_chain([
        ((232, cy - 36), (176, cy - 110), (112, cy - 188), (56, cy - 232)),
        ((56, cy - 232), (146, cy - 224), (262, cy - 168), (376, cy - 78)),
        ((376, cy - 78), (402, cy - 46), (344, cy - 32), (232, cy - 36)),
    ])
    p.draw_paired_plates(wing_u, (74, 90, 146), (36, 44, 80), (18, 22, 42), (156, 186, 238), outline_w=3.2)

    # Secondary inner wing feather blade
    feather_u = bezier_chain([
        ((146, cy - 154), (218, cy - 144), (288, cy - 112), (350, cy - 64)),
        ((350, cy - 64), (298, cy - 52), (226, cy - 88), (146, cy - 154)),
    ])
    p.draw_paired_plates(feather_u, (96, 114, 174), (48, 58, 102), (24, 28, 52), (178, 206, 248), outline_w=2.4)

    # Ornate circular Astrolabe compass ring around mid-fuselage
    ring_cx, ring_cy = 278.0, cy
    r_out, r_in = 104.0, 86.0
    d = ImageDraw.Draw(p.canvas, "RGBA")
    # Outer dark ink ring
    d.ellipse(
        [(ring_cx - r_out - 3) * S, (ring_cy - r_out - 3) * S, (ring_cx + r_out + 3) * S, (ring_cy + r_out + 3) * S],
        outline=(9, 10, 16, 255), width=int(24 * S),
    )
    # Moonlit silver-brass astrolabe ring
    d.ellipse(
        [(ring_cx - r_out) * S, (ring_cy - r_out) * S, (ring_cx + r_out) * S, (ring_cy + r_out) * S],
        outline=(126, 142, 184, 255), width=int(15 * S),
    )
    d.ellipse(
        [(ring_cx - r_out + 2) * S, (ring_cy - r_out + 2) * S, (ring_cx + r_out - 2) * S, (ring_cy + r_out - 2) * S],
        outline=(192, 212, 244, 200), width=int(3.2 * S),
    )
    d.ellipse(
        [(ring_cx - r_in) * S, (ring_cy - r_in) * S, (ring_cx + r_in) * S, (ring_cy + r_in) * S],
        outline=(10, 12, 20, 255), width=int(3.0 * S),
    )

    # Fine twin forward scanner antennae flanking the needle prow
    ant_u = bezier_chain([
        ((430, cy - 36), (528, cy - 48), (618, cy - 42), (682, cy - 34)),
        ((682, cy - 34), (620, cy - 32), (525, cy - 34), (430, cy - 22)),
    ])
    p.draw_paired_plates(ant_u, (108, 128, 182), (52, 64, 106), (26, 30, 52), (186, 214, 252), outline_w=2.2)

    # Razor-sleek central needle fuselage
    body_u = bezier_chain([
        ((130, cy - 24), (195, cy - 62), (312, cy - 68), (435, cy - 42)),
        ((435, cy - 42), (558, cy - 24), (670, cy - 10), (754, cy)),
    ])
    p.draw_plate_sym(body_u, (86, 102, 158), (40, 48, 86), (18, 22, 42), (170, 198, 244), outline_w=3.2)

    # Inner dorsal crest lance
    crest_u = bezier_chain([
        ((178, cy - 16), (255, cy - 42), (382, cy - 40), (568, cy - 12)),
        ((568, cy - 12), (668, cy - 4), (728, cy - 1), (748, cy)),
    ])
    p.draw_plate_sym(crest_u, (112, 130, 190), (54, 64, 112), (24, 30, 56), (196, 220, 255), outline_w=2.4)

    # Delicate gothic filigree arcs along hull
    p.draw_line(
        bezier_cubic((220, cy - 34), (315, cy - 48), (420, cy - 32), (525, cy - 14)),
        (182, 208, 248, 150), width=1.4, mirror=True,
    )

    # Luminous cyan-white astrolabe core & cardinal ring beacons & wingtip scanners
    p.draw_core(278, cy, 25.0, (132, 228, 255), (246, 254, 255), (66, 82, 128))
    p.draw_core(278, cy - 95, 7.5, (158, 232, 255), (248, 254, 255), (72, 86, 130), mirror=True)
    p.draw_core(92, cy - 210, 6.5, (148, 226, 255), (245, 252, 255), (64, 78, 120), mirror=True)
    p.draw_slit_light(618, cy - 37, 674, cy - 35, (162, 236, 255), width=2.4, mirror=True)

    spr = p.finish(max_side=768)
    glow = generate_glow_overlay(
        spr,
        lambda r, g, b, a: (b > 210) & (g > 195) & (a > 120),
        tint_rgb=(156, 232, 255),
    )
    return spr, glow


# =============================================================================
# 3. SANCTUARY BARGE — Heavy Cathedral-Hull Mining Barge
# =============================================================================
def build_sanctuary_barge() -> tuple[Image.Image, Image.Image]:
    p = ShipPainter(780, 480, seed=303)
    cy = p.cy

    # Heavy triple rear industrial thruster block
    p.draw_nozzle(54, 128, cy - 86, 26, mirror=True)
    p.draw_nozzle(46, 134, cy, 34, mirror=False)

    # Massive bolted upper & lower armored ore-container saddle pods
    pod_u = bezier_chain([
        ((132, cy - 110), (156, cy - 176), (218, cy - 196), (345, cy - 194)),
        ((345, cy - 194), (455, cy - 192), (518, cy - 166), (546, cy - 118)),
        ((546, cy - 118), (512, cy - 96), (168, cy - 94), (132, cy - 110)),
    ])
    p.draw_paired_plates(pod_u, (86, 78, 92), (48, 44, 56), (24, 22, 30), (166, 142, 114), outline_w=3.5)

    # Ribbed antique-bronze structural straps across ore pods
    for rx in (210, 288, 366, 444):
        strap = [(rx - 10, cy - 192), (rx + 10, cy - 192), (rx + 14, cy - 102), (rx - 14, cy - 102)]
        p.draw_paired_plates(strap, (156, 124, 82), (104, 80, 52), (56, 44, 30), (212, 178, 126), outline_w=2.0)

    # Heavy blunt twin forward strip-mining emitter clamps
    jaw_u = bezier_chain([
        ((495, cy - 112), (578, cy - 114), (656, cy - 96), (712, cy - 68)),
        ((712, cy - 68), (722, cy - 52), (712, cy - 36), (682, cy - 34)),
        ((682, cy - 34), (602, cy - 34), (548, cy - 42), (495, cy - 58)),
        ((495, cy - 58), (495, cy - 112)),
    ])
    p.draw_paired_plates(jaw_u, (94, 86, 102), (52, 48, 60), (26, 24, 34), (178, 152, 120), outline_w=3.4)

    # Broad main cathedral-hull industrial core
    hull_u = bezier_chain([
        ((106, cy - 72), (138, cy - 120), (248, cy - 124), (446, cy - 118)),
        ((446, cy - 118), (535, cy - 110), (596, cy - 66), (626, cy - 18)),
        ((626, cy - 18), (638, cy - 8), (638, cy - 2), (636, cy)),
    ])
    p.draw_plate_sym(hull_u, (74, 70, 86), (40, 38, 50), (20, 19, 28), (154, 134, 112), outline_w=3.6)

    # Raised bronze-trimmed cathedral nave deck along the center
    nave_u = bezier_chain([
        ((150, cy - 44), (210, cy - 68), (412, cy - 68), (520, cy - 44)),
        ((520, cy - 44), (574, cy - 26), (590, cy - 8), (590, cy)),
    ])
    p.draw_plate_sym(nave_u, (108, 92, 76), (62, 54, 52), (32, 28, 34), (198, 166, 120), outline_w=2.8)

    # Bronze gothic ribs & bevels
    for bx in (205, 315, 425):
        p.draw_line([(bx, cy - 66), (bx + 24, cy - 116)], (188, 152, 102, 185), width=2.4, mirror=True)
        p.draw_line([(bx + 3, cy - 66), (bx + 27, cy - 116)], (14, 12, 18, 220), width=1.6, mirror=True)

    # Warm amber-gold furnace core, gothic lantern slits, and forward strip-miner emitters
    p.draw_core(298, cy, 30.0, (255, 182, 76), (255, 246, 218), (94, 74, 52))
    p.draw_core(465, cy, 14.0, (255, 192, 92), (255, 246, 224), (88, 70, 50))
    for wx in (232, 310, 388):
        p.draw_slit_light(wx, cy - 150, wx + 28, cy - 150, (255, 194, 96), width=3.4, mirror=True)
    p.draw_slit_light(644, cy - 54, 700, cy - 52, (255, 200, 104), width=4.4, mirror=True)

    spr = p.finish(max_side=768)
    glow = generate_glow_overlay(
        spr,
        lambda r, g, b, a: (r > 215) & (g > 155) & (a > 120),
        tint_rgb=(255, 196, 104),
    )
    return spr, glow


# =============================================================================
# 4. COVETOR CATHEDRAL — Swept Flying-Buttress Triple-Lance Heavy Barge
# =============================================================================
def build_covetor_cathedral() -> tuple[Image.Image, Image.Image]:
    p = ShipPainter(860, 560, seed=404)
    cy = p.cy

    # Quad heavy stern engine bank
    p.draw_nozzle(64, 148, cy - 118, 22, mirror=True)
    p.draw_nozzle(48, 152, cy - 44, 26, mirror=True)

    # Swept gothic cathedral flying-buttress wings with pointed rear spire barbs!
    wing_u = bezier_chain([
        ((82, cy - 246), (176, cy - 258), (336, cy - 238), (476, cy - 188)),
        ((476, cy - 188), (558, cy - 158), (612, cy - 122), (636, cy - 96)),
        ((636, cy - 96), (528, cy - 92), (242, cy - 100), (146, cy - 116)),
        ((146, cy - 116), (178, cy - 158), (154, cy - 208), (82, cy - 246)),
    ])
    p.draw_paired_plates(wing_u, (84, 74, 134), (42, 36, 74), (20, 17, 38), (180, 172, 228), outline_w=3.5)

    # Recessed dark vaulted ore-bay cloister windows along wing
    bay_u = bezier_chain([
        ((194, cy - 134), (244, cy - 196), (362, cy - 198), (484, cy - 158)),
        ((484, cy - 158), (514, cy - 132), (434, cy - 114), (194, cy - 134)),
    ])
    p.draw_paired_plates(bay_u, (46, 40, 82), (26, 22, 48), (14, 12, 26), (126, 118, 178), outline_w=2.4)

    # Slanted gothic cathedral buttress ribs (angled forward like gothic arches)
    for bx in (244, 326, 408):
        arch = [
            (bx - 22, cy - 216), (bx - 2, cy - 212),
            (bx + 22, cy - 108), (bx - 2, cy - 108),
        ]
        p.draw_paired_plates(arch, (124, 118, 170), (66, 60, 104), (32, 28, 54), (208, 202, 244), outline_w=2.2)

    # TWO long sharp flanking extraction mining lances (upper & lower)
    flank_spire_u = bezier_chain([
        ((486, cy - 142), (602, cy - 132), (712, cy - 102), (792, cy - 78)),
        ((792, cy - 78), (746, cy - 60), (624, cy - 62), (512, cy - 84)),
        ((512, cy - 84), (486, cy - 142)),
    ])
    p.draw_paired_plates(flank_spire_u, (98, 90, 150), (50, 44, 86), (24, 20, 44), (192, 184, 238), outline_w=3.2)

    # Broad gothic nave hull tapering to a razor-long central spire lance (3 beams total!)
    nave_u = bezier_chain([
        ((112, cy - 86), (176, cy - 126), (316, cy - 124), (488, cy - 98)),
        ((488, cy - 98), (618, cy - 74), (736, cy - 28), (826, cy)),
    ])
    p.draw_plate_sym(nave_u, (78, 70, 128), (38, 34, 70), (18, 16, 36), (174, 166, 224), outline_w=3.6)

    # Overlapping gothic chevron dorsal armor plates
    spine_u = bezier_chain([
        ((164, cy - 48), (246, cy - 80), (412, cy - 76), (574, cy - 42)),
        ((574, cy - 42), (698, cy - 18), (776, cy - 5), (812, cy)),
    ])
    p.draw_plate_sym(spine_u, (112, 104, 166), (56, 50, 96), (26, 22, 50), (212, 204, 248), outline_w=2.8)

    chevron_u = [(392, cy - 68), (478, cy - 46), (546, cy - 14), (488, cy - 10), (424, cy - 44)]
    p.draw_paired_plates(chevron_u, (124, 116, 178), (64, 58, 106), (30, 26, 54), (218, 212, 252), outline_w=2.0)

    # Gothic filigree scrollwork
    p.draw_filigree_scroll(
        bezier_cubic((206, cy - 64), (335, cy - 92), (496, cy - 60), (654, cy - 20)),
        (14, 12, 24, 210), (206, 198, 248, 140), width=1.8,
    )

    # Rose-window central reactor core + dual secondary cores + 3 emitter slits
    p.draw_core(304, cy, 34.0, (194, 156, 255), (250, 246, 255), (76, 68, 118))
    p.draw_core(492, cy, 17.5, (156, 212, 255), (248, 252, 255), (70, 66, 112))
    p.draw_core(338, cy - 158, 10.5, (186, 150, 255), (248, 244, 255), (72, 66, 114), mirror=True)
    p.draw_slit_light(694, cy - 84, 774, cy - 78, (192, 168, 255), width=4.0, mirror=True)
    p.draw_slit_light(706, cy, 804, cy, (176, 224, 255), width=4.2, mirror=False)

    spr = p.finish(max_side=768)
    glow = generate_glow_overlay(
        spr,
        lambda r, g, b, a: (b > 210) & ((r > 175) | (g > 195)) & (a > 120),
        tint_rgb=(198, 174, 255),
    )
    return spr, glow


# =============================================================================
# 5. SOVEREIGN EXHUMER — Pinnacle Gilded Capital Exhumer Flagship
# =============================================================================
def build_sovereign_exhumer() -> tuple[Image.Image, Image.Image]:
    p = ShipPainter(900, 620, seed=505)
    cy = p.cy

    # Grand 5-nozzle capital thruster array
    p.draw_nozzle(64, 156, cy - 148, 22, mirror=True)
    p.draw_nozzle(50, 158, cy - 74, 26, mirror=True)
    p.draw_nozzle(38, 162, cy, 30, mirror=False)

    # Commanding FORWARD-SWEPT gilded sovereign wing-blades (unmistakable flagship silhouette!)
    outer_wing_u = bezier_chain([
        ((126, cy - 154), (176, cy - 236), (336, cy - 278), (578, cy - 266)),
        ((578, cy - 266), (668, cy - 254), (736, cy - 216), (784, cy - 178)),
        ((784, cy - 178), (696, cy - 166), (596, cy - 176), (518, cy - 154)),
        ((518, cy - 154), (378, cy - 134), (218, cy - 134), (126, cy - 154)),
    ])
    p.draw_paired_plates(outer_wing_u, (58, 56, 74), (28, 27, 38), (14, 14, 22), (232, 192, 112), outline_w=3.6)

    # Burnished antique-gold outer blade trim along the forward-swept sovereign wings
    gold_trim_u = bezier_chain([
        ((186, cy - 216), (344, cy - 270), (568, cy - 258), (766, cy - 182)),
        ((766, cy - 182), (712, cy - 180), (548, cy - 232), (346, cy - 242)),
        ((346, cy - 242), (222, cy - 208), (186, cy - 216), (186, cy - 216)),
    ])
    p.draw_paired_plates(gold_trim_u, (242, 204, 120), (178, 136, 62), (104, 76, 32), (255, 236, 174), outline_w=2.4)

    # Armored cathedral ore-vault bays nestled inside the forward-swept wings
    vault_u = bezier_chain([
        ((196, cy - 144), (256, cy - 214), (424, cy - 218), (558, cy - 184)),
        ((558, cy - 184), (582, cy - 142), (434, cy - 122), (196, cy - 144)),
    ])
    p.draw_paired_plates(vault_u, (74, 70, 92), (38, 36, 50), (18, 18, 28), (202, 168, 108), outline_w=2.8)

    # Gilded structural rib bands across the ore vaults
    for gx in (282, 376, 470):
        rib = [(gx - 10, cy - 212), (gx + 10, cy - 210), (gx + 14, cy - 128), (gx - 14, cy - 130)]
        p.draw_paired_plates(rib, (228, 186, 100), (162, 122, 54), (92, 66, 28), (252, 224, 152), outline_w=1.8)

    # Twin heavy gilded flanking excavation lances
    lance_u = bezier_chain([
        ((562, cy - 144), (674, cy - 134), (762, cy - 104), (824, cy - 78)),
        ((824, cy - 78), (784, cy - 56), (668, cy - 58), (576, cy - 82)),
        ((576, cy - 82), (562, cy - 144)),
    ])
    p.draw_paired_plates(lance_u, (224, 182, 98), (148, 112, 50), (78, 56, 26), (254, 228, 158), outline_w=3.2)

    # Main Sovereign obsidian capital hull + commanding central excavation prow
    hull_u = bezier_chain([
        ((114, cy - 102), (178, cy - 146), (346, cy - 148), (538, cy - 122)),
        ((538, cy - 122), (656, cy - 98), (766, cy - 34), (866, cy)),
    ])
    p.draw_plate_sym(hull_u, (64, 62, 82), (32, 30, 44), (16, 15, 24), (222, 184, 110), outline_w=3.8)

    # Crowned gilded dorsal sanctuary superstructure with gothic shoulder notches
    crown_u = bezier_chain([
        ((158, cy - 62), (242, cy - 104), (442, cy - 102), (614, cy - 60)),
        ((614, cy - 60), (736, cy - 24), (812, cy - 7), (846, cy)),
    ])
    p.draw_plate_sym(crown_u, (230, 190, 104), (154, 118, 54), (84, 62, 28), (255, 234, 170), outline_w=2.8)

    # Inner jet-obsidian sanctuary inlay plate inside the gilded crown
    inlay_u = bezier_chain([
        ((198, cy - 44), (274, cy - 76), (442, cy - 74), (588, cy - 40)),
        ((588, cy - 40), (698, cy - 16), (764, cy - 4), (792, cy)),
    ])
    p.draw_plate_sym(inlay_u, (58, 56, 74), (28, 27, 38), (14, 14, 22), (196, 166, 106), outline_w=2.6)

    # Regal gold filigree scrollwork along the central sanctuary & wings
    p.draw_filigree_scroll(
        bezier_cubic((222, cy - 52), (354, cy - 82), (508, cy - 58), (668, cy - 20)),
        (16, 14, 22, 210), (248, 212, 132, 185), width=2.0,
    )

    # Radiant Sovereign golden-amber & ivory cores + triple gilded excavation emitters + wingtip beacons
    p.draw_core(334, cy, 38.0, (255, 198, 86), (255, 250, 232), (156, 120, 56))
    p.draw_core(526, cy, 20.0, (255, 212, 114), (255, 252, 238), (148, 112, 52))
    p.draw_core(376, cy - 170, 13.0, (255, 196, 92), (255, 250, 232), (144, 110, 52), mirror=True)
    p.draw_core(730, cy - 188, 7.5, (255, 218, 128), (255, 252, 240), (150, 116, 54), mirror=True)
    p.draw_slit_light(718, cy - 84, 808, cy - 78, (255, 214, 116), width=4.4, mirror=True)
    p.draw_slit_light(732, cy, 842, cy, (255, 226, 142), width=4.8, mirror=False)

    spr = p.finish(max_side=768)
    glow = generate_glow_overlay(
        spr,
        lambda r, g, b, a: (r > 225) & (g > 175) & (a > 120),
        tint_rgb=(255, 208, 110),
    )
    return spr, glow


def build_qa_sheet(entries: list[tuple[str, Image.Image]]) -> None:
    cols = 2
    cell_w, cell_h = 460, 260
    rows = math.ceil(len(entries) / cols)
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (10, 14, 28))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 15)
    except Exception:
        font = ImageFont.load_default()

    for idx, (label, spr) in enumerate(entries):
        r, c = idx // cols, idx % cols
        x0, y0 = c * cell_w, r * cell_h
        draw.rectangle([x0 + 6, y0 + 6, x0 + cell_w - 7, y0 + cell_h - 7], outline=(70, 84, 124), fill=(13, 18, 36))
        max_w, max_h = cell_w - 36, cell_h - 56
        sc = min(max_w / float(spr.width), max_h / float(spr.height))
        tw, th = max(1, int(spr.width * sc)), max(1, int(spr.height * sc))
        thumb = spr.resize((tw, th), Image.Resampling.LANCZOS)
        px = x0 + (cell_w - tw) // 2
        py = y0 + 38 + (cell_h - 46 - th) // 2
        sheet.paste(thumb, (px, py), thumb)
        draw.text((x0 + 16, y0 + 12), f"{label} ({spr.width}x{spr.height})", fill=(242, 236, 224), font=font)

    out_path = TOOLS_DIR / "qa_ships_sheet.png"
    sheet.save(out_path, "PNG")
    print(f"Saved 6-ship QA sheet: {out_path}")


def main() -> None:
    SHIPS_DIR.mkdir(parents=True, exist_ok=True)
    qa_entries: list[tuple[str, Image.Image]] = []

    nocturne_path = SHIPS_DIR / "ship_nocturne_hero.png"
    if nocturne_path.exists():
        qa_entries.append(("T1 · Nocturne Skiff (Existing)", Image.open(nocturne_path).convert("RGBA")))

    builders = [
        ("ship_prospector_frigate", "T2 · Vesper Prospector", build_prospector_frigate),
        ("ship_astrolabe_seeker", "T3 · Astrolabe Seeker", build_astrolabe_seeker),
        ("ship_sanctuary_barge", "T4 · Sanctuary Barge", build_sanctuary_barge),
        ("ship_covetor_cathedral", "T5 · Covetor Cathedral", build_covetor_cathedral),
        ("ship_sovereign_exhumer", "T6 · Sovereign Exhumer", build_sovereign_exhumer),
    ]

    for stem, label, fn in builders:
        spr, glow = fn()
        spr_path = SHIPS_DIR / f"{stem}.png"
        glow_path = SHIPS_DIR / f"{stem}_glow.png"
        sz = save_rgba(spr, spr_path, max_side=768)
        save_rgba(glow, glow_path, max_side=768)
        print(f"Generated {stem}.png {sz} + {stem}_glow.png")
        qa_entries.append((label, spr))

    build_qa_sheet(qa_entries)


if __name__ == "__main__":
    main()
