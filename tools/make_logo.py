"""Genera assets/logo.svg, logo.png e logo.ico dalla stessa geometria (richiede Pillow).

Logo: quadrato arrotondato ardesia, disco bianco da "icona app",
pennellata a S che sfuma nei quattro colori Google. Niente viola.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ASSETS = Path(__file__).resolve().parent.parent / "assets"
SIZE = 512
SLATE = "#222a3a"
WHITE = "#ffffff"
# Curva di Bezier cubica a due tratti (coordinate su 512).
CURVE = [((136, 338), (196, 424), (262, 330), (256, 258)),
         ((256, 258), (250, 186), (318, 92), (378, 176))]
STOPS = [(0.00, "#1a73e8"), (0.34, "#1e8e3e"), (0.66, "#f9ab00"), (1.00, "#ea4335")]
STEPS = 220


def rgb(color):
    return tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))


def color_at(t):
    for (a, ca), (b, cb) in zip(STOPS, STOPS[1:]):
        if t <= b:
            k = (t - a) / (b - a)
            return "#%02x%02x%02x" % tuple(round(x + (y - x) * k) for x, y in zip(rgb(ca), rgb(cb)))
    return STOPS[-1][1]


def stroke_points():
    """Cerchi (x, y, raggio, colore) che compongono la pennellata."""
    dots = []
    for segment, (p0, p1, p2, p3) in enumerate(CURVE):
        for i in range(STEPS + 1):
            u = i / STEPS
            x, y = (
                (1 - u) ** 3 * p0[k] + 3 * (1 - u) ** 2 * u * p1[k]
                + 3 * (1 - u) * u ** 2 * p2[k] + u ** 3 * p3[k]
                for k in (0, 1)
            )
            t = (segment + u) / len(CURVE)
            dots.append((x, y, 24 + 10 * t, color_at(t)))
    return dots


def write_svg(dots):
    circles = "\n".join(
        f'  <circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{c}"/>' for x, y, r, c in dots[::3]
    )
    (ASSETS / "logo.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {SIZE} {SIZE}">\n'
        f'  <rect x="16" y="16" width="480" height="480" rx="124" fill="{SLATE}"/>\n'
        f'  <circle cx="256" cy="256" r="188" fill="{WHITE}"/>\n'
        f"{circles}\n</svg>\n",
        encoding="utf-8",
    )


def render(dots, scale=4):
    image = Image.new("RGBA", (SIZE * scale, SIZE * scale), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)

    def box(x, y, r):
        return [(x - r) * scale, (y - r) * scale, (x + r) * scale, (y + r) * scale]

    draw.rounded_rectangle([16 * scale, 16 * scale, 496 * scale, 496 * scale],
                           radius=124 * scale, fill=SLATE)
    draw.ellipse(box(256, 256, 188), fill=WHITE)
    for x, y, r, color in dots:
        draw.ellipse(box(x, y, r), fill=color)
    return image.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    ASSETS.mkdir(exist_ok=True)
    dots = stroke_points()
    write_svg(dots)
    logo = render(dots)
    logo.save(ASSETS / "logo.png")
    logo.save(ASSETS / "logo.ico",
              sizes=[(s, s) for s in (16, 20, 24, 32, 40, 48, 64, 128, 256)])


if __name__ == "__main__":
    main()
