"""Draw the MathMentor launcher icon in the Graphite + Electric Cyan theme.

+ - x / operators (cyan and white) on a graphite background with faint
graph-paper lines and a soft cyan glow, like the app's GradientBackground.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

GRAPHITE_TOP = (11, 13, 16)  # GlassPalette dark background start #0B0D10
GRAPHITE_BOTTOM = (28, 31, 36)  # GlassPalette dark background end #1C1F24
CYAN = (34, 211, 238, 255)  # accent #22D3EE
WHITE = (240, 244, 248, 255)
GRID = (255, 255, 255, 18)
S = 1024


def background(size: int) -> Image.Image:
    """Graphite gradient + cyan glow + graph-paper grid (full square)."""
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = tuple(
                round(a + (b - a) * t) for a, b in zip(GRAPHITE_TOP, GRAPHITE_BOTTOM, strict=True)
            ) + (255,)

    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    r = size * 0.42
    cx, cy = size * 0.30, size * 0.26
    gd.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(34, 211, 238, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.14))
    img.alpha_composite(glow)

    grid = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gl = ImageDraw.Draw(grid)
    step = size / 12
    w = max(1, round(size / 512))
    for i in range(1, 12):
        p = round(i * step)
        gl.line((p, 0, p, size), fill=GRID, width=w)
        gl.line((0, p, size, p), fill=GRID, width=w)
    img.alpha_composite(grid)
    return img


def operators(img: Image.Image, cx: float, cy: float, size: float) -> None:
    """2x2 grid of operators centred on (cx, cy); `size` = whole grid width."""
    cell = size / 2
    t = size * 0.075  # stroke thickness
    arm = cell * 0.30  # half-length of a stroke
    r = t / 2

    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)

    def bar(x0, y0, x1, y1, fill):
        draw.rounded_rectangle((x0, y0, x1, y1), radius=r, fill=fill)

    centres = [
        (cx - cell / 2, cy - cell / 2),
        (cx + cell / 2, cy - cell / 2),
        (cx - cell / 2, cy + cell / 2),
        (cx + cell / 2, cy + cell / 2),
    ]
    # plus (cyan)
    x, y = centres[0]
    bar(x - arm, y - t / 2, x + arm, y + t / 2, CYAN)
    bar(x - t / 2, y - arm, x + t / 2, y + arm, CYAN)
    # minus (white)
    x, y = centres[1]
    bar(x - arm, y - t / 2, x + arm, y + t / 2, WHITE)
    # times (white): two rotated bars on their own layer
    x, y = centres[2]
    times = Image.new("RGBA", img.size, (0, 0, 0, 0))
    td = ImageDraw.Draw(times)
    td.rounded_rectangle((x - arm, y - t / 2, x + arm, y + t / 2), radius=r, fill=WHITE)
    td.rounded_rectangle((x - t / 2, y - arm, x + t / 2, y + arm), radius=r, fill=WHITE)
    layer.alpha_composite(times.rotate(45, center=(x, y), resample=Image.BICUBIC))
    # divide (cyan)
    x, y = centres[3]
    bar(x - arm, y - t / 2, x + arm, y + t / 2, CYAN)
    d = t * 1.1
    for dy in (-arm * 0.62, arm * 0.62):
        draw.ellipse((x - d / 2, y + dy - d / 2, x + d / 2, y + dy + d / 2), fill=CYAN)

    # soft cyan glow behind the strokes
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    glow.putalpha(layer.getchannel("A").point(lambda a: a * 0.45))
    tint = Image.new("RGBA", img.size, CYAN)
    tint.putalpha(glow.getchannel("A").filter(ImageFilter.GaussianBlur(size * 0.035)))
    img.alpha_composite(tint)
    img.alpha_composite(layer)


def main(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)

    # Legacy icon: rounded graphite square with the operators.
    bg = background(S)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), radius=S * 0.22, fill=255)
    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    icon.paste(bg, (0, 0), mask)
    border = ImageDraw.Draw(icon)
    border.rounded_rectangle(
        (14, 14, S - 15, S - 15), radius=S * 0.205, outline=(34, 211, 238, 60), width=6
    )
    operators(icon, S / 2, S / 2, S * 0.70)
    icon.save(out_dir / "app_icon.png")

    # Adaptive icon: full-bleed background + transparent foreground (66% safe zone).
    background(S).save(out_dir / "app_icon_background.png")
    fg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    operators(fg, S / 2, S / 2, S * 0.50)
    fg.save(out_dir / "app_icon_foreground.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
