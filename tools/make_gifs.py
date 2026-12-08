"""Gera assets/demo.gif, assets/print.png e assets/phase.svg (ilustrações).

O GIF anima a curva logística crescendo quadro a quadro e depois a
órbita do Lotka-Volterra se formando no retrato de fase. O PNG é o
retrato de fase estático. O SVG é a prévia ilustrativa do retrato
de fase (mesma órbita, com legenda). As trajetórias são integradas
aqui em Python com RK4, com os mesmos parâmetros do projeto.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[1] / "assets"

try:
    FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"

    def font(n):
        return ImageFont.truetype(FONT, n)

    def font_bold(n):
        return ImageFont.truetype(FONT.replace("DejaVuSans.ttf", "DejaVuSans-Bold.ttf"), n)
except OSError:
    def font(n):
        return ImageFont.load_default()

    font_bold = font

BG = "#1b1829"
PANEL = "#2b2542"
GRID = "#2b2542"
AXIS = "#6b5f80"
PURPLE = "#7c4dff"
GREEN = "#00c853"
CYAN = "#00e5ff"
TEXT = "#c9a9e9"
WHITE = "#ffffff"


def rk4(f, y0, h, n):
    """Integra f(t, y) = dy/dt com RK4; devolve [(t, y), ...]."""
    pts = [(0.0, list(y0))]
    y = list(y0)
    t = 0.0
    for _ in range(n):
        k1 = f(t, y)
        k2 = f(t + h / 2, [a + h / 2 * b for a, b in zip(y, k1)])
        k3 = f(t + h / 2, [a + h / 2 * b for a, b in zip(y, k2)])
        k4 = f(t + h, [a + h * b for a, b in zip(y, k3)])
        y = [a + h / 6 * (k1i + 2 * k2i + 2 * k3i + k4i)
             for a, k1i, k2i, k3i, k4i in zip(y, k1, k2, k3, k4)]
        t += h
        pts.append((t, list(y)))
    return pts


def logistica_traj():
    return rk4(lambda t, y: [y[0] * (1 - y[0])], [0.1], 0.01, 500)


def lotka_traj():
    return rk4(
        lambda t, y: [1.1 * y[0] - 0.4 * y[0] * y[1],
                      0.1 * y[0] * y[1] - 0.4 * y[1]],
        [10.0, 5.0], 0.01, 2000)


def draw_grid(draw, w, h, ml, mr, mt, mb):
    for i in range(5):
        x = ml + (w - ml - mr) * i / 4
        draw.line([(x, mt), (x, h - mb)], fill=GRID, width=1)
        y = mt + (h - mt - mb) * i / 4
        draw.line([(ml, y), (w - mr, y)], fill=GRID, width=1)
    draw.line([(ml, h - mb), (w - mr, h - mb)], fill=AXIS, width=2)
    draw.line([(ml, mt), (ml, h - mb)], fill=AXIS, width=2)


def demo_gif():
    frames = []
    # Parte 1: curva logística crescendo (8 quadros).
    log = logistica_traj()
    W, H = 820, 560
    ml, mr, mt, mb = 70, 30, 50, 50
    for k in range(1, 9):
        img = Image.new("RGB", (W, H), BG)
        draw = ImageDraw.Draw(img)
        draw.text((24, 14), "Crescimento logistico — y' = y (1 - y), y(0) = 0.1",
                  fill=TEXT, font=font_bold(20))
        draw_grid(draw, W, H, ml, mr, mt, mb)
        upto = int(len(log) * k / 8)
        sub = log[:upto]
        xs = [t for t, _ in sub]
        ys = [y[0] for _, y in sub]
        px = [ml + (W - ml - mr) * t / 5.0 for t in xs]
        py = [H - mb - (H - mt - mb) * v / 1.05 for v in ys]
        draw.line(list(zip(px, py)), fill=GREEN, width=3)
        draw.ellipse([px[-1] - 6, py[-1] - 6, px[-1] + 6, py[-1] + 6],
                     fill=GREEN)
        draw.text((W // 2 - 40, H - 30), "tempo t", fill=TEXT, font=font(15))
        frames.append(img)
    # Parte 2: órbita do Lotka-Volterra se formando (8 quadros).
    lk = lotka_traj()
    xmax = max(y[0] for _, y in lk) * 1.1
    ymax = max(y[1] for _, y in lk) * 1.1
    for k in range(1, 9):
        img = Image.new("RGB", (W, H), BG)
        draw = ImageDraw.Draw(img)
        draw.text((24, 14), "Lotka-Volterra — retrato de fase (presas x predadores)",
                  fill=TEXT, font=font_bold(20))
        draw_grid(draw, W, H, ml, mr, mt, mb)
        upto = int(len(lk) * k / 8)
        sub = lk[:upto]
        px = [ml + (W - ml - mr) * y[0] / xmax for _, y in sub]
        py = [H - mb - (H - mt - mb) * y[1] / ymax for _, y in sub]
        draw.line(list(zip(px, py)), fill=PURPLE, width=3)
        # Ponto de equilíbrio.
        ex = ml + (W - ml - mr) * 4 / xmax
        ey = H - mb - (H - mt - mb) * 2.75 / ymax
        draw.ellipse([ex - 7, ey - 7, ex + 7, ey + 7], fill=CYAN,
                     outline=WHITE, width=1)
        draw.text((ex + 12, ey - 8), "equilibrio (4, 2.75)",
                  fill=TEXT, font=font(15))
        draw.text((W // 2 - 50, H - 30), "presas (x)", fill=TEXT, font=font(15))
        frames.append(img)
    frames[0].save(
        OUT / "demo.gif", save_all=True, append_images=frames[1:],
        duration=[500] * 15 + [1800], loop=0, optimize=True,
    )
    print(f"demo.gif: {len(frames)} quadros")


def print_png():
    W, H = 820, 560
    ml, mr, mt, mb = 70, 30, 50, 50
    lk = lotka_traj()
    xmax = max(y[0] for _, y in lk) * 1.1
    ymax = max(y[1] for _, y in lk) * 1.1
    img = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(img)
    draw.text((24, 14), "ARA 322 — Lotka-Volterra · retrato de fase",
              fill=TEXT, font=font_bold(20))
    draw_grid(draw, W, H, ml, mr, mt, mb)
    px = [ml + (W - ml - mr) * y[0] / xmax for _, y in lk]
    py = [H - mb - (H - mt - mb) * y[1] / ymax for _, y in lk]
    draw.line(list(zip(px, py)), fill=PURPLE, width=3)
    ex = ml + (W - ml - mr) * 4 / xmax
    ey = H - mb - (H - mt - mb) * 2.75 / ymax
    draw.ellipse([ex - 7, ey - 7, ex + 7, ey + 7], fill=CYAN,
                 outline=WHITE, width=1)
    draw.text((ex + 12, ey - 8), "equilibrio (4, 2.75)",
              fill=TEXT, font=font(15))
    draw.text((W // 2 - 50, H - 30), "presas (x)", fill=TEXT, font=font(15))
    img.save(OUT / "print.png")
    print("print.png gerado")


def f1(x):
    r = round(x * 10) / 10
    return str(int(r)) if r == int(r) else str(r)


def phase_svg():
    lk = lotka_traj()
    # Amostra ~400 pontos para o polyline não ficar gigante.
    step = max(1, len(lk) // 400)
    sub = lk[::step]
    if sub[-1] != lk[-1]:
        sub.append(lk[-1])
    w, h = 640, 470
    ml, mr, mt, mb = 56, 20, 20, 66
    xmax = max(y[0] for _, y in lk) * 1.1
    ymax = max(y[1] for _, y in lk) * 1.1

    def px(x):
        return ml + (w - ml - mr) * x / xmax

    def py(y):
        return (h - mb) - (h - mt - mb) * y / ymax

    parts = []
    parts.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><rect width="{w}" height="{h}" fill="{BG}"/>')
    for i in range(5):
        x = ml + (w - ml - mr) * i / 4
        parts.append(f'<line x1="{f1(x)}" y1="{mt}" x2="{f1(x)}" y2="{h - mb}" stroke="{GRID}" stroke-width="1"/>')
        y = mt + (h - mt - mb) * i / 4
        parts.append(f'<line x1="{ml}" y1="{f1(y)}" x2="{w - mr}" y2="{f1(y)}" stroke="{GRID}" stroke-width="1"/>')
    pts = " ".join(f"{f1(px(y[0]))},{f1(py(y[1]))}" for _, y in sub)
    parts.append(f'<polyline fill="none" stroke="{PURPLE}" stroke-width="2.5" points="{pts}"/>')
    ex, ey = px(4), py(2.75)
    parts.append(f'<circle cx="{f1(ex)}" cy="{f1(ey)}" r="6" fill="{CYAN}" stroke="#ffffff" stroke-width="1.5"/>')
    parts.append(f'<text x="{f1(ex + 12)}" y="{f1(ey + 4)}" fill="{TEXT}" font-family="Arial" font-size="13">equilibrio (4, 2.75)</text>')
    parts.append(f'<text x="{w // 2}" y="{h - mb + 18}" fill="{TEXT}" font-family="Arial" font-size="13" text-anchor="middle">presas (x)</text>')
    parts.append(f'<text x="14" y="{h // 2}" fill="{TEXT}" font-family="Arial" font-size="13" text-anchor="middle" transform="rotate(-90 14 {h // 2})">predadores (y)</text>')
    parts.append(f'<text x="{w // 2}" y="{h - 8}" fill="{AXIS}" font-family="Arial" font-size="12" text-anchor="middle">Prévia ilustrativa — retrato de fase do Lotka-Volterra (RK4, h = 0.01, 20 s).</text>')
    parts.append("</svg>")
    (OUT / "phase.svg").write_text("".join(parts), encoding="utf-8")
    print("phase.svg gerado")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    demo_gif()
    print_png()
    phase_svg()
    for name in ("demo.gif", "print.png", "phase.svg"):
        p = OUT / name
        print(f"{name}: {p.stat().st_size} bytes")
