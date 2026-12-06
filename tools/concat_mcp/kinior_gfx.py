"""Renderizador RGBA de alta resolución (supersampling 2x) para gráficos y subtítulos Kinior Labs.

Replica con fidelidad el estilo verificado en @KiniorLabs (GXYQ5dNts4I):
1. Top Hook:
   - Alineado a la izquierda en bloque L-shape centrado en el tercio superior.
   - Línea 1: Burbank Big Condensed Black en blanco, más compacta.
   - Línea 2: Edo SZ en color acento (#FF5A26), ~1.4x más grande y dominante, solapada hacia arriba.
   - Fondo: brocha negra irregular/deshilachada (dry-brush) detrás de ambas líneas, SIN contorno burbuja grueso.
2. Subtítulos Karaoke:
   - Montserrat Black, bloque compacto de 2 líneas alineado a la izquierda en el tercio inferior.
   - Tamaño variable por palabra (conectores pequeños ~0.68x, normales 1.0x, palabras clave/inicio ~1.18x).
   - SIN contorno negro grueso; solo sombra suave legible.
   - Palabra activa dentro de caja amarilla sólida (#FFD835) con texto oscuro (#1A1A1A).
   - Palabras destacadas no activas en amarillo (#FFD835); resto en blanco (#FFFFFF).
"""

from __future__ import annotations

import hashlib
import os
import random
import re
from pathlib import Path
from typing import Iterable

from PIL import Image, ImageDraw, ImageFilter, ImageFont

WINDOWS_USER_FONTS_DIR = Path(os.path.expandvars(r"%LOCALAPPDATA%\Microsoft\Windows\Fonts"))
ASSETS_FONTS_DIR = Path(__file__).resolve().parent / "assets" / "fonts"

FONT_BURBANK = WINDOWS_USER_FONTS_DIR / "Burbank Big Condensed Black.otf"
FONT_EDOSZ = WINDOWS_USER_FONTS_DIR / "edosz.ttf"
FONT_MONTSERRAT_BLACK = ASSETS_FONTS_DIR / "Montserrat-Black.ttf"
FONT_FALLBACK_BLACK = Path(r"C:\Windows\Fonts\seguibl.ttf")

SMALL_CONNECTORS = {
    "de", "del", "el", "la", "los", "las", "un", "una", "unos", "unas",
    "en", "a", "al", "se", "le", "lo", "les", "que", "con", "sin", "por",
    "para", "su", "sus", "ni", "o", "u", "y", "e", "te", "me", "mi", "tu",
    "es", "si", "no", "ya", "más", "tan",
}


def _clean_word(w: str) -> str:
    return re.sub(r"[^\wáéíóúüñÁÉÍÓÚÜÑ]", "", w).lower()


def _hex_to_rgba(hex_color: str, alpha: int = 255) -> tuple[int, int, int, int]:
    h = hex_color.strip().lstrip("#")
    if len(h) == 6:
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)
    if len(h) == 8:
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(h[6:8], 16))
    return (255, 90, 38, alpha)


def _load_font(path: Path, size_px: int, fallback: Path | None = None) -> ImageFont.FreeTypeFont:
    if path.is_file():
        return ImageFont.truetype(str(path), size_px)
    if fallback and fallback.is_file():
        return ImageFont.truetype(str(fallback), size_px)
    return ImageFont.truetype(r"C:\Windows\Fonts\ariblk.ttf", size_px)


def _paint_irregular_brush(
    layer: Image.Image,
    boxes: list[tuple[int, int, int, int]],
    seed_key: str,
    scale: int = 2,
) -> None:
    """Pinta una mancha de brocha negra irregular (dry-brush) detrás de los rectángulos dados."""
    draw = ImageDraw.Draw(layer)
    rng = random.Random(int(hashlib.md5(seed_key.encode("utf-8")).hexdigest()[:8], 16))

    # 1. Rellenar núcleo irregular por bandas horizontales (scanbands) para crear bordes laterales deshilachados
    for bx0, by0, bx1, by1 in boxes:
        pad_top = 12 * scale
        pad_bot = 14 * scale
        y_start = by0 - pad_top
        y_end = by1 + pad_bot
        band_h = 4 * scale
        y = y_start
        while y < y_end:
            # Más deshilachado en los extremos superior/inferior
            rel = (y - y_start) / max(1, (y_end - y_start))
            edge_factor = 1.35 if (rel < 0.15 or rel > 0.85) else 1.0
            left_ext = int(rng.randint(14, 34) * scale * edge_factor)
            right_ext = int(rng.randint(14, 38) * scale * edge_factor)
            x0 = bx0 - left_ext
            x1 = bx1 + right_ext
            draw.rectangle([x0, y, x1, min(y + band_h + rng.randint(0, 2 * scale), y_end)], fill=(6, 6, 8, 250))

            # Cerdas sueltas (dry-brush streaks) que salen hacia izquierda y derecha
            if rng.random() < 0.72:
                streak_len = rng.randint(10, 32) * scale
                streak_h = rng.randint(2, 4) * scale
                draw.rectangle([x0 - streak_len, y, x0 + 4 * scale, y + streak_h], fill=(6, 6, 8, rng.randint(185, 245)))
            if rng.random() < 0.72:
                streak_len = rng.randint(10, 34) * scale
                streak_h = rng.randint(2, 4) * scale
                draw.rectangle([x1 - 4 * scale, y, x1 + streak_len, y + streak_h], fill=(6, 6, 8, rng.randint(185, 245)))
            y += band_h

        # 2. Serraciones irregulares arriba y abajo para romper bordes rectos horizontales
        step_x = 6 * scale
        for x in range(bx0 - 18 * scale, bx1 + 18 * scale, step_x):
            top_bump = rng.randint(-5, 10) * scale
            if top_bump > 0:
                draw.rectangle([x, y_start - top_bump, x + rng.randint(4, 9) * scale, y_start + 6 * scale], fill=(6, 6, 8, rng.randint(190, 250)))
            bot_bump = rng.randint(-5, 11) * scale
            if bot_bump > 0:
                draw.rectangle([x, y_end - 6 * scale, x + rng.randint(4, 9) * scale, y_end + bot_bump], fill=(6, 6, 8, rng.randint(190, 250)))

        # 3. Salpicaduras secas sutiles alrededor
        for _ in range(32):
            sx = rng.randint(bx0 - 44 * scale, bx1 + 44 * scale)
            sy = rng.randint(y_start - 14 * scale, y_end + 14 * scale)
            sw = rng.randint(2, 8) * scale
            sh = rng.randint(1, 3) * scale
            draw.rectangle([sx, sy, sx + sw, sy + sh], fill=(6, 6, 8, rng.randint(150, 235)))


def render_top_hook_png(
    line1: str,
    line2: str,
    accent_hex: str,
    out_path: Path,
    width: int = 1080,
    height: int = 1920,
) -> Path:
    """Genera PNG RGBA 1080x1920 del Top Hook Kinior (L-shape izquierdo + brocha irregular)."""
    s = 2  # Supersampling 2x sobre región de trabajo
    t1 = line1.strip().upper()
    t2 = line2.strip().upper()

    # Región de trabajo arriba (suficiente para todo el hook)
    work_w = width * s
    work_h = int(height * 0.42) * s
    work = Image.new("RGBA", (work_w, work_h), (0, 0, 0, 0))
    dummy = ImageDraw.Draw(work)

    # Línea 2 (Edo SZ) es dominante y más grande (~155px a 1080w -> ~310px a 2x)
    size2 = 152 * s
    if t2:
        while size2 > 64 * s:
            f2 = _load_font(FONT_EDOSZ, size2, FONT_FALLBACK_BLACK)
            b2 = dummy.textbbox((0, 0), t2, font=f2)
            if (b2[2] - b2[0]) <= int(width * 0.80 * s):
                break
            size2 -= 6 * s
    else:
        f2 = _load_font(FONT_EDOSZ, size2, FONT_FALLBACK_BLACK)

    # Línea 1 (Burbank Big Condensed) es más compacta (~0.74x de Edo SZ)
    size1 = max(int(size2 * 0.74), 86 * s)
    while size1 > 54 * s:
        f1 = _load_font(FONT_BURBANK, size1, FONT_FALLBACK_BLACK)
        b1 = dummy.textbbox((0, 0), t1, font=f1)
        if (b1[2] - b1[0]) <= int(width * 0.68 * s):
            break
        size1 -= 4 * s

    b1 = dummy.textbbox((0, 0), t1, font=f1)
    w1, h1 = b1[2] - b1[0], b1[3] - b1[1]

    if t2:
        b2 = dummy.textbbox((0, 0), t2, font=f2)
        w2, h2 = b2[2] - b2[0], b2[3] - b2[1]
    else:
        w2, h2 = 0, 0

    max_w = max(w1, w2)
    # Bloque centrado en pantalla, pero líneas ALINEADAS A LA IZQUIERDA (L-shape como SALE UN / ESPECTRO)
    x_left = max(84 * s, (work_w - max_w) // 2)
    y1_top = int(height * 0.135 * s)

    # Posición visual real considerando bearings de cada fuente
    pos1 = (x_left - b1[0], y1_top - b1[1])
    box1 = (x_left, y1_top, x_left + w1, y1_top + h1)

    boxes = [box1]
    if t2:
        # Solape vertical apretado (-0.38 line_spacing en CapCut)
        y2_top = y1_top + int(h1 * 0.80)
        pos2 = (x_left - b2[0], y2_top - b2[1])
        box2 = (x_left, y2_top, x_left + w2, y2_top + h2)
        boxes.append(box2)

    # Pintar brocha irregular negra detrás
    brush_layer = Image.new("RGBA", (work_w, work_h), (0, 0, 0, 0))
    _paint_irregular_brush(brush_layer, boxes, f"{t1}|{t2}", scale=s)
    brush_layer = brush_layer.filter(ImageFilter.GaussianBlur(radius=0.8))
    work = Image.alpha_composite(work, brush_layer)

    # Sombra sutil y texto SIN contorno burbuja
    txt_layer = Image.new("RGBA", (work_w, work_h), (0, 0, 0, 0))
    td = ImageDraw.Draw(txt_layer)

    # Línea 1: Blanco puro
    td.text((pos1[0] + 2 * s, pos1[1] + 4 * s), t1, font=f1, fill=(0, 0, 0, 180))
    td.text(pos1, t1, font=f1, fill=(255, 255, 255, 255))

    # Línea 2: Color acento (#FF5A26), ligero borde oscuro de 2px solo para separar del solape con Línea 1
    if t2:
        td.text((pos2[0] + 3 * s, pos2[1] + 5 * s), t2, font=f2, fill=(0, 0, 0, 210))
        td.text(
            pos2,
            t2,
            font=f2,
            fill=_hex_to_rgba(accent_hex, 255),
            stroke_width=2 * s,
            stroke_fill=(10, 10, 12, 230),
        )

    work = Image.alpha_composite(work, txt_layer)
    work_1x = work.resize((width, int(height * 0.42)), Image.Resampling.LANCZOS)

    full = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    full.paste(work_1x, (0, 0))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    full.save(out_path)
    return out_path


def _split_words_two_lines(words: list[str]) -> list[list[int]]:
    n = len(words)
    if n <= 1:
        return [[0]] if n == 1 else []
    if n == 2:
        # Si ambas son cortas, 1 línea; si suman >= 10 chars, 2 líneas como "Y DE / CADA UNA"
        if sum(len(w) for w in words) <= 8:
            return [[0, 1]]
        return [[0], [1]]
    if n == 3:
        # Si la primera es conector corto (ej. "DE", "EL"), 2 arriba y 1 abajo; si la última es larga, 2 arriba y 1 abajo
        if len(words[0]) <= 3 and len(words[1]) <= 4:
            return [[0, 1], [2]]
        if len(words[0]) >= 6:
            return [[0], [1, 2]]
        return [[0, 1], [2]]
    # n >= 4 -> 2 y resto
    mid = n // 2
    return [list(range(0, mid)), list(range(mid, n))]


def render_subtitle_step_png(
    words: list[str],
    active_idx: int,
    highlight_words: Iterable[str],
    out_path: Path,
    highlight_hex: str = "#FFD835",
    width: int = 1080,
    height: int = 1920,
) -> Path:
    """Genera PNG RGBA 1080x1920 para un instante karaoke de subtítulo estilo Kinior."""
    s = 2
    clean_words = [w.strip().upper() for w in words if w.strip()]
    if not clean_words:
        full = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        out_path.parent.mkdir(parents=True, exist_ok=True)
        full.save(out_path)
        return out_path

    hl_set = {_clean_word(h) for h in highlight_words if h.strip()}

    # Región inferior donde viven los subtítulos (desde 60% hasta 92% del alto)
    band_y0 = int(height * 0.60)
    band_h = int(height * 0.32)
    work_w = width * s
    work_h = band_h * s
    work = Image.new("RGBA", (work_w, work_h), (0, 0, 0, 0))
    dummy = ImageDraw.Draw(work)

    lines_idx = _split_words_two_lines(clean_words)

    # Calcular escala relativa de cada palabra (tamaño variable estilo "Y DE / CADA UNA")
    word_scales: list[float] = []
    for idx, w in enumerate(clean_words):
        cw = _clean_word(w)
        is_conn = cw in SMALL_CONNECTORS
        if idx == 0 and len(clean_words) >= 2:
            # Palabra inicial suele tener peso visual (como la "Y" grande en "Y DE")
            word_scales.append(1.16 if not is_conn or len(cw) <= 2 else 0.95)
        elif is_conn:
            word_scales.append(0.68)
        elif cw in hl_set or idx == active_idx:
            word_scales.append(1.14)
        else:
            word_scales.append(1.00)

    # Ajustar base_px para que ninguna línea exceda el 76% del ancho
    base_px = 76 * s
    while base_px > 42 * s:
        fits = True
        for line in lines_idx:
            lw = 0
            for k, idx in enumerate(line):
                f = _load_font(FONT_MONTSERRAT_BLACK, int(base_px * word_scales[idx]), FONT_FALLBACK_BLACK)
                bb = dummy.textbbox((0, 0), clean_words[idx], font=f)
                lw += (bb[2] - bb[0])
                if k > 0:
                    lw += int(base_px * 0.28)
            if lw > int(width * 0.76 * s):
                fits = False
                break
        if fits:
            break
        base_px -= 4 * s

    # Medir métricas por línea (ascent/descent para alinear exactamente en la línea base)
    line_metrics: list[dict] = []
    max_line_w = 0
    for line in lines_idx:
        items = []
        cur_x = 0
        max_asc = 0
        max_desc = 0
        for k, idx in enumerate(line):
            px = int(base_px * word_scales[idx])
            f = _load_font(FONT_MONTSERRAT_BLACK, px, FONT_FALLBACK_BLACK)
            txt = clean_words[idx]
            bb = dummy.textbbox((0, 0), txt, font=f, anchor="ls")
            tw = bb[2] - bb[0]
            asc = -bb[1]
            desc = bb[3]
            max_asc = max(max_asc, asc)
            max_desc = max(max_desc, desc)
            gap = int(base_px * 0.28) if k > 0 else 0
            cur_x += gap
            items.append({
                "idx": idx,
                "text": txt,
                "font": f,
                "x_rel": cur_x,
                "w": tw,
                "bb": bb,
            })
            cur_x += tw
        max_line_w = max(max_line_w, cur_x)
        line_metrics.append({
            "items": items,
            "width": cur_x,
            "asc": max_asc,
            "desc": max_desc,
            "height": max_asc + max_desc,
        })

    # Bloque centrado horizontalmente en pantalla, líneas ALINEADAS A LA IZQUIERDA
    block_x0 = max(90 * s, (work_w - max_line_w) // 2)
    line_gap = int(base_px * 0.24)
    total_block_h = sum(lm["height"] for lm in line_metrics) + line_gap * max(0, len(line_metrics) - 1)

    # Anclar la parte inferior del bloque alrededor del 81% del frame total (dentro de band_y0..band_y0+band_h)
    target_bottom_in_work = int((0.815 - 0.60) * height * s)
    cur_y = max(24 * s, target_bottom_in_work - total_block_h)

    box_layer = Image.new("RGBA", (work_w, work_h), (0, 0, 0, 0))
    shadow_layer = Image.new("RGBA", (work_w, work_h), (0, 0, 0, 0))
    text_layer = Image.new("RGBA", (work_w, work_h), (0, 0, 0, 0))

    bd = ImageDraw.Draw(box_layer)
    sd = ImageDraw.Draw(shadow_layer)
    td = ImageDraw.Draw(text_layer)

    hl_rgba = _hex_to_rgba(highlight_hex, 255)
    dark_rgba = (26, 26, 30, 255)
    white_rgba = (255, 255, 255, 255)

    for lm in line_metrics:
        baseline_y = cur_y + lm["asc"]
        for it in lm["items"]:
            idx = it["idx"]
            txt = it["text"]
            f = it["font"]
            bb = it["bb"]
            wx = block_x0 + it["x_rel"]
            draw_x = wx - bb[0]
            draw_y = baseline_y

            is_active = idx == active_idx
            is_lead_or_hl = (idx == 0 and len(clean_words) >= 2) or (_clean_word(txt) in hl_set)

            if is_active:
                pad_x = 12 * s
                pad_y = 6 * s
                bx0 = wx - pad_x
                by0 = baseline_y + bb[1] - pad_y
                bx1 = wx + it["w"] + pad_x
                by1 = baseline_y + bb[3] + pad_y
                bd.rectangle([bx0, by0, bx1, by1], fill=hl_rgba)
                td.text((draw_x, draw_y), txt, font=f, fill=dark_rgba, anchor="ls")
            else:
                fill_col = hl_rgba if is_lead_or_hl else white_rgba
                sd.text((draw_x + 3 * s, draw_y + 5 * s), txt, font=f, fill=(0, 0, 0, 200), anchor="ls")
                td.text((draw_x, draw_y), txt, font=f, fill=fill_col, anchor="ls")

        cur_y += lm["height"] + line_gap

    shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(radius=3.5))
    work = Image.alpha_composite(work, shadow_layer)
    work = Image.alpha_composite(work, box_layer)
    work = Image.alpha_composite(work, text_layer)

    work_1x = work.resize((width, band_h), Image.Resampling.LANCZOS)
    full = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    full.paste(work_1x, (0, band_y0))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    full.save(out_path)
    return out_path
