"""Generates README assets: assets/hero.png, assets/quickadd_demo.gif, assets/sync_badge.svg.

Run from anywhere:  python tools/gen_assets.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
os.makedirs(ASSETS, exist_ok=True)

FDIR = "C:/Windows/Fonts"


def font(name, size):
    p = os.path.join(FDIR, name)
    if os.path.exists(p):
        return ImageFont.truetype(p, size)
    return ImageFont.load_default()


REG, BLD = "segoeui.ttf", "segoeuib.ttf"

# palette (TickTick-clone design tokens, dark theme)
BG0, BG1 = (16, 18, 24), (26, 29, 39)
PANEL, PANEL2 = (32, 36, 47), (40, 45, 59)
LINE = (51, 58, 77)
TXT, SUB = (232, 234, 242), (138, 146, 168)
ACCENT = (47, 91, 234)
OK = (47, 191, 113)
DANGER = (255, 84, 73)
WARN = (245, 165, 36)


def blend(a, b, t):
    return tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3))


def chip(d, x, y, label, color, f, scale=1.0):
    h = int(20 * scale)
    pad = int(9 * scale)
    w = int(d.textlength(label, font=f) + pad * 2)
    d.rounded_rectangle([x, y, x + w, y + h], radius=h // 2, fill=blend(PANEL, color, 0.22))
    d.text((x + pad, y + h / 2), label, font=f, fill=color, anchor="lm")
    return w


def ring(d, cx, cy, r, progress, width, color, bg=LINE):
    d.arc([cx - r, cy - r, cx + r, cy + r], start=-90, end=-90 + 360 * (1 - progress),
          fill=bg, width=width)
    if progress > 0:
        d.arc([cx - r, cy - r, cx + r, cy + r], start=-90, end=-90 + 360 * progress,
              fill=color, width=width)


def checkmark(d, cx, cy, s, fill):
    d.line([(cx + s * 0.22, cy + s * 0.5), (cx + s * 0.42, cy + s * 0.72)], fill=fill, width=2)
    d.line([(cx + s * 0.42, cy + s * 0.72), (cx + s * 0.8, cy + s * 0.28)], fill=fill, width=2)


# ---------------------------------------------------------------- hero image
def hero():
    W, H = 1280, 720
    img = Image.new("RGB", (W, H), BG0)
    d = ImageDraw.Draw(img)
    for i in range(H):
        d.line([(0, i), (W, i)], fill=blend(BG0, BG1, i / H))

    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([W - 620, -180, W + 120, 560], fill=ACCENT + (70,))
    gd.ellipse([-260, H - 420, 380, H + 120], fill=(47, 91, 234, 45))
    gd.ellipse([500, H - 300, 1000, H + 200], fill=OK + (28,))
    glow = glow.filter(ImageFilter.GaussianBlur(100))
    img = img.convert("RGBA")
    img = Image.alpha_composite(img, glow)

    # window
    x0, y0, x1, y1 = 100, 70, 1180, 650
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([x0 - 6, y0 + 14, x1 + 6, y1 + 22], radius=22, fill=(0, 0, 0, 160))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    img = Image.alpha_composite(img, shadow)
    d = ImageDraw.Draw(img)

    d.rounded_rectangle([x0, y0, x1, y1], radius=18, fill=PANEL + (255,), outline=LINE, width=2)
    for i, c in enumerate([DANGER, WARN, OK]):
        d.ellipse([x0 + 18 + i * 20, y0 + 16, x0 + 30 + i * 20, y0 + 28], fill=c)
    d.text((x0 + 96, y0 + 23), "Time-Boss  ·  Planner — Sun, Dec 27", font=font(REG, 15), fill=SUB, anchor="lm")
    d.line([(x0 + 2, y0 + 44), (x1 - 2, y0 + 44)], fill=LINE, width=1)
    for i, c in enumerate([DANGER, WARN, OK]):
        d.ellipse([x0 + 18 + i * 20, y0 + 16, x0 + 30 + i * 20, y0 + 28], fill=c)
    d.text((x0 + 96, y0 + 23), "Time-Boss  ·  Planner — Sun, Dec 27", font=font(REG, 15), fill=SUB, anchor="lm")
    d.line([(x0 + 2, y0 + 44), (x1 - 2, y0 + 44)], fill=LINE, width=1)

    # sidebar
    d.text((x0 + 24, y0 + 74), "Time-Boss", font=font(BLD, 20), fill=TXT)
    d.rounded_rectangle([x0 + 18, y0 + 64, x0 + 38, y0 + 84], radius=6, fill=ACCENT)
    d.text((x0 + 28, y0 + 74), "T", font=font(BLD, 14), fill=(255, 255, 255), anchor="mm")

    nav = ["My Day", "Inbox", "Calendar", "Timeline", "Goals", "Stats"]
    y = y0 + 118
    for name in nav:
        if name == "Calendar":
            d.rounded_rectangle([x0 + 12, y - 14, x1 - 800, y + 14], radius=8, fill=blend(PANEL, ACCENT, 0.25))
        col = ACCENT if name == "Calendar" else SUB
        d.ellipse([x0 + 24, y - 5, x0 + 34, y + 5], fill=col)
        d.text((x0 + 44, y), name, font=font(REG, 14), fill=col, anchor="lm")
        y += 34

    d.text((x0 + 24, y + 12), "LISTS", font=font(BLD, 11), fill=SUB)
    for name, c in [("Work", ACCENT), ("Home", OK), ("Ideas", WARN)]:
        d.ellipse([x0 + 24, y + 34, x0 + 33, y + 43], fill=c)
        d.text((x0 + 44, y + 38), name, font=font(REG, 14), fill=TXT, anchor="lm")
        y += 30

    # main: quick-add bar
    bx, by, bw = x0 + 220, y0 + 58, 560
    d.rounded_rectangle([bx, by, bx + bw, by + 38], radius=10, fill=PANEL2, outline=ACCENT, width=2)
    d.text((bx + 14, by + 19), "tomorrow 5pm meet team", font=font(REG, 15), fill=TXT, anchor="lm")
    d.rounded_rectangle([bx + bw - 62, by + 8, bx + bw - 8, by + 30], radius=6, fill=blend(PANEL, ACCENT, 0.35))
    d.text((bx + bw - 35, by + 19), "NLP", font=font(BLD, 11), fill=ACCENT, anchor="mm")

    d.text((bx, y0 + 116), "TODAY", font=font(BLD, 12), fill=SUB)

    def task_card(y, done=False, title="Meet team", sub="Tomorrow · 5 PM",
                  chips=("#work", "!high"), bar=ACCENT, show_ring=False, ring_p=0.4):
        x, w = bx, bw
        d.rounded_rectangle([x, y, x + w, y + 50], radius=10, fill=PANEL2)
        d.line([(x + 2, y + 8), (x + 2, y + 42)], fill=bar, width=4)
        cx, cy = x + 24, y + 16
        if done:
            d.rounded_rectangle([cx, cy, cx + 18, cy + 18], radius=5, fill=OK)
            checkmark(d, cx, cy, 18, BG0)
        else:
            d.rounded_rectangle([cx, cy, cx + 18, cy + 18], radius=5, outline=LINE, width=2)
        tc = SUB if done else TXT
        d.text((x + 56, y + 14), title, font=font(BLD, 15), fill=tc, anchor="lm")
        if done:
            tw = d.textlength(title, font=font(BLD, 15))
            d.line([(x + 56, y + 14), (x + 56 + tw, y + 14)], fill=SUB, width=1)
        d.text((x + 56, y + 34), sub, font=font(REG, 12), fill=SUB, anchor="lm")
        cxp = x + w - 12
        for label, c in [("#work", SUB), ("!high", WARN)]:
            cxp -= chip(d, cxp, y + 12, label, c, font(REG, 12)) + 8
        if show_ring:
            ring(d, x + w - 40, y + 25, 16, ring_p, 4, ACCENT)
            d.text((x + w - 40, y + 25), "40%", font=font(BLD, 9), fill=TXT, anchor="mm")
        return y + 62

    y = y0 + 138
    y = task_card(y, done=True, title="Ship blueprint", sub="Completed today · 10 min", bar=OK)
    y = task_card(y, title="Meet team", sub="Tomorrow · 5 PM", show_ring=False)
    y = task_card(y, title="Design review", sub="Fri · 10 AM", bar=WARN)
    task_card(y, title="Focus block", sub="Pomodoro · 25 min", show_ring=True, bar=ACCENT)

    # week strip
    wy = y0 + 462
    d.text((bx, wy), "THIS WEEK", font=font(BLD, 12), fill=SUB)
    colw, gap = 78, 6
    days = ["M", "T", "W", "T", "F", "S", "S"]
    blocks = [
        [(ACCENT, 30), (OK, 18)], [(WARN, 44)], [], [(OK, 22), (ACCENT, 30)],
        [(DANGER, 26)], [(OK, 16)], [(ACCENT, 40), (OK, 20)],
    ]
    for i, day in enumerate(days):
        cx = bx + i * (colw + gap)
        d.rounded_rectangle([cx, wy + 18, cx + colw, wy + 150], radius=8,
                            fill=PANEL2, outline=ACCENT if day == "W" else None,
                            width=2 if day == "W" else 0)
        d.text((cx + 10, wy + 30), day, font=font(BLD, 12), fill=ACCENT if day == "W" else SUB, anchor="lm")
        byy = wy + 48
        for c, hh in blocks[i]:
            d.rounded_rectangle([cx + 8, byy, cx + colw - 8, byy + hh], radius=5, fill=blend(PANEL2, c, 0.65))
            byy += hh + 6

    # right rail
    rx, rw = x0 + 860, x1 - x0 - 880

    def card(y, h, title):
        d.rounded_rectangle([rx, y, rx + rw, y + h], radius=12, fill=PANEL2)
        d.text((rx + 16, y + 20), title, font=font(BLD, 13), fill=SUB, anchor="lm")
        return y

    cy = card(y0 + 58, 132, "PRODUCTIVITY SCORE")
    d.text((rx + 16, cy + 40), "86", font=font(BLD, 40), fill=OK, anchor="lm")
    d.text((rx + 66, cy + 66), "planned vs done", font=font(REG, 11), fill=SUB, anchor="lm")
    bars = [40, 62, 55, 74, 68, 90, 86]
    for i, bh in enumerate(bars):
        bx2 = rx + 150 + i * 26
        d.rounded_rectangle([bx2, cy + 100 - bh * 0.6, bx2 + 16, cy + 100],
                            radius=4, fill=blend(PANEL, OK if bh >= 70 else ACCENT, 0.8))

    cy = card(y0 + 202, 150, "POMODORO")
    ring(d, rx + 52, cy + 92, 40, 0.4, 7, ACCENT)
    d.text((rx + 52, cy + 88), "12:30", font=font(BLD, 18), fill=TXT, anchor="mm")
    d.text((rx + 52, cy + 110), "focus left", font=font(REG, 10), fill=SUB, anchor="mm")
    d.text((rx + 112, cy + 74), "Focus block", font=font(BLD, 14), fill=TXT, anchor="lm")
    d.text((rx + 112, cy + 98), "Session 3 of 4", font=font(REG, 11), fill=SUB, anchor="lm")

    cy = card(y0 + 364, 120, "LAST 28 DAYS")
    for r in range(4):
        for c in range(7):
            i = r * 7 + c
            lvl = [0.1, 0.35, 0.7, 1.0][i % 4] if i % 3 else 0.15
            d.rounded_rectangle([rx + 16 + c * 26, cy + 40 + r * 22,
                                 rx + 34 + c * 26, cy + 56 + r * 22],
                                radius=4, fill=blend(PANEL, OK, lvl))
    d.text((rx + 220, cy + 80), "6-day streak", font=font(REG, 11), fill=SUB, anchor="lm")
    d.ellipse([rx + 200, cy + 72, rx + 210, cy + 82], fill=OK)

    img.convert("RGB").save(os.path.join(ASSETS, "hero.png"))
    print("hero.png written")


# ---------------------------------------------------------------- animated gif
FULL = "tomorrow 5pm meet team"
CHIP_DEFS = [("Tomorrow", ACCENT, 26), ("5 PM", OK, 34), ("@Inbox", SUB, 42), ("!high", WARN, 50)]


def gif():
    # Extend total frames to allow for a long pause at the end (180 total)
    frame_count = 180
    frames = [render_frame(f) for f in range(frame_count)]
    out = os.path.join(ASSETS, "quickadd_demo.gif")
    frames[0].save(out, save_all=True, append_images=frames[1:],
                   duration=42, loop=0, optimize=True)
    print("quickadd_demo.gif written (%.1f MB)" % (os.path.getsize(out) / 1e6))


def render_frame(f):
    W, H = 640, 360
    img = Image.new("RGB", (W, H), BG1)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, W - 1, H - 1], radius=0, outline=LINE, width=2)

    # Pause at the end for 30 frames, then fade out for 20
    fade = 0.0
    if f > 150:
        fade = min(1.0, (f - 150) / 20)

    # Cap logic at frame 120 so the state stays frozen during the pause
    logic_f = min(f, 120)

    fg = lambda base: blend(BG1, base, 1 - fade)

    # quick-add bar
    d.rounded_rectangle([40, 28, 600, 72], radius=12, fill=PANEL, outline=fg(ACCENT), width=2)
    typed = FULL[:max(0, min(len(FULL), logic_f - 4))]
    if typed:
        d.text((58, 50), typed, font=font(REG, 16), fill=fg(TXT), anchor="lm")
    if logic_f < 58 and (logic_f % 12) < 6: # Slower cursor blink
        cw = d.textlength(typed, font=font(REG, 16))
        d.rectangle([58 + cw + 4, 40, 62 + cw + 4, 60], fill=fg(ACCENT))

    # parsed chips
    cx = 42
    for label, color, start in CHIP_DEFS:
        if logic_f >= start:
            w0 = chip(d, cx, 84, label, fg(color), font(REG, 13))
            cx += w0 + 10
    if logic_f >= 50:
        d.text((cx + 6, 95), "→ adds to tomorrow", font=font(REG, 12), fill=fg(SUB), anchor="lm")

    # task card slides in
    if logic_f >= 62:
        t = min(1.0, (logic_f - 62) / 8)
        ease = 1 - (1 - t) ** 3
        dx = int((1 - ease) * 120)
        x0, x1 = 40 + dx, 600 + dx
        if x0 < W:
            d.rounded_rectangle([x0, 140, x1, 198], radius=12, fill=PANEL, outline=fg(LINE), width=1)
            d.line([(x0 + 3, 150), (x0 + 3, 188)], fill=fg(ACCENT), width=5)
            done_t = min(1.0, max(0.0, (logic_f - 84) / 10)) # Slower checkmark
            cx0, cy0 = x0 + 22, 152
            if done_t > 0:
                d.rounded_rectangle([cx0, cy0, cx0 + 22, cy0 + 22], radius=6, fill=fg(OK))
                checkmark(d, cx0, cy0, 22, fg(BG0))
            else:
                d.rounded_rectangle([cx0, cy0, cx0 + 22, cy0 + 22], radius=6,
                                    outline=fg(LINE), width=2)
            tc = fg(blend(TXT, SUB, done_t))
            d.text((x0 + 58, 158), "Meet team", font=font(BLD, 16), fill=tc, anchor="lm")
            strike = min(1.0, max(0.0, (logic_f - 94) / 8))
            if strike > 0:
                tw = d.textlength("Meet team", font=font(BLD, 16))
                d.line([(x0 + 58, 158), (x0 + 58 + tw * strike, 158)], fill=fg(SUB), width=2)
            d.text((x0 + 58, 182), "Tomorrow · 5 PM · #work · !high", font=font(REG, 12),
                   fill=fg(SUB), anchor="lm")

    # stats tiles
    ty, th = 232, 96
    tiles = [(40, 216), (231, 407), (422, 598)]
    for a, b in tiles:
        d.rounded_rectangle([a, ty, b, ty + th], radius=12, fill=PANEL)

    # productivity: 78 -> 86
    p = min(1.0, max(0.0, (logic_f - 100) / 20))
    pe = 1 - (1 - p) ** 3
    score = int(round(78 + (86 - 78) * pe))
    d.text((60, ty + 24), "Productivity", font=font(BLD, 12), fill=fg(SUB), anchor="lm")
    d.text((60, ty + 62), str(score), font=font(BLD, 30), fill=fg(OK), anchor="lm")

    # focus
    d.text((251, ty + 24), "Focus time", font=font(BLD, 12), fill=fg(SUB), anchor="lm")
    if logic_f >= 102:
        d.text((251, ty + 62), "2h 05m", font=font(BLD, 22), fill=fg(ACCENT), anchor="lm")

    # streak
    d.text((442, ty + 24), "Streak", font=font(BLD, 12), fill=fg(SUB), anchor="lm")
    for i in range(7):
        lvl = 0.15 + 0.85 * (i / 6) * (1 if logic_f >= 110 else 0.6)
        d.rounded_rectangle([442 + i * 20, ty + 52, 458 + i * 20, ty + 68],
                            radius=4, fill=fg(blend(PANEL, OK, lvl)))
    if logic_f >= 114:
        d.text((442 + 7 * 20 + 8, ty + 60), "+1", font=font(BLD, 14), fill=fg(OK), anchor="lm")
    return img


def badge():
    svg = '''<svg xmlns="http://www.w3.org/2000/svg" width="270" height="56" viewBox="0 0 270 56">
  <rect x="1" y="1" width="268" height="54" rx="27" fill="#1a1d27" stroke="#333a4d"/>
  <circle cx="30" cy="28" r="5" fill="#2fbf71">
    <animate attributeName="r" values="4;7;4" dur="1.6s" repeatCount="indefinite"/>
    <animate attributeName="opacity" values="1;0.45;1" dur="1.6s" repeatCount="indefinite"/>
  </circle>
  <circle cx="30" cy="28" r="10" fill="none" stroke="#2fbf71" stroke-opacity="0.4">
    <animate attributeName="r" values="8;16" dur="1.6s" repeatCount="indefinite"/>
    <animate attributeName="stroke-opacity" values="0.45;0" dur="1.6s" repeatCount="indefinite"/>
  </circle>
  <text x="54" y="34" font-family="Segoe UI, Arial, sans-serif" font-size="15" font-weight="600" fill="#e8eaf2">Live sync · Supabase Realtime</text>
</svg>
'''
    with open(os.path.join(ASSETS, "sync_badge.svg"), "w") as fh:
        fh.write(svg)
    print("sync_badge.svg written")


if __name__ == "__main__":
    hero()
    gif()
    badge()
