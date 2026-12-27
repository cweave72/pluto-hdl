#!/usr/bin/env python3
"""Draws rx_timing.svg: receive timing of the AD9363 and the IDDR.

The script calculates all edges from the constants below. To change the
diagram, change a constant and run the script again. It needs only the Python
standard library.
"""
from pathlib import Path

# Times in ns.
T = 1e3 / 30.72             # DATA_CLK period
PHASE_DEG = 90.0            # phase of CLKOUT1
DATA_MAX = 1.5              # tDDRX, P0 after DATA_CLK (min = 0)
FRAME_MAX = 1.0             # tDDDV, RX_FRAME after DATA_CLK (min = 0)
SKEW = 0.15                 # BOARD_SKEW

T0, T1 = -2.0, 51.0         # range of the time axis
X0, X1 = 190, 1310          # the same range in pixels
W, H = 1340, 760

BLUE, GREEN, RED = '#1f4e79', '#2e8b57', '#c0392b'
DARK, GRAY, LIGHT = '#222222', '#777777', '#bbbbbb'

HALF = T / 2
SH = T * PHASE_DEG / 360    # first sample edge
EDGES = [k * HALF for k in range(-1, 5)]
SAMPLES = [SH, SH + HALF, SH + T]
out = []


def x(t):
    return X0 + (min(max(t, T0), T1) - T0) * (X1 - X0) / (T1 - T0)


def line(x1, y1, x2, y2, color=DARK, w=1.0, extra=''):
    out.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
               f'stroke="{color}" stroke-width="{w}" {extra}/>')


def text(px, py, s, size=14, anchor='middle', color=DARK, extra=''):
    out.append(f'<text x="{px:.1f}" y="{py:.1f}" font-size="{size}" '
               f'text-anchor="{anchor}" fill="{color}" stroke="white" '
               f'stroke-width="5" paint-order="stroke" {extra}>{s}</text>')


def poly(pts, color, w=2.2, fill='none'):
    p = ' '.join(f'{a:.1f},{b:.1f}' for a, b in pts)
    out.append(f'<polyline points="{p}" stroke="{color}" stroke-width="{w}" '
               f'fill="{fill}" stroke-linejoin="round"/>')


def label(y, name, sub):
    text(X0 - 14, y - 3, name, 15, 'end', extra='font-weight="bold"')
    text(X0 - 14, y + 15, sub, 13, 'end', GRAY)


def dim(t1, t2, y, s, above=False):
    """Dimension arrow between two times."""
    line(x(t1), y, x(t2), y, DARK, 1.1,
         'marker-start="url(#a)" marker-end="url(#a)"')
    text((x(t1) + x(t2)) / 2, y - 6 if above else y + 16, s, 13)


def clock(y, offset, color):
    """Square wave with a rising edge at offset."""
    hi, lo = y - 20, y + 20
    k = -2
    pts = []
    while offset + k * HALF < T1:
        t, rise = offset + k * HALF, k % 2 == 0
        if t > T0:
            if not pts:
                pts.append((x(T0), lo if rise else hi))
            pts += [(x(t), lo if rise else hi), (x(t), hi if rise else lo)]
        k += 1
    pts.append((x(T1), pts[-1][1]))
    poly(pts, color)


def hatch(t1, t2, y, h=20):
    out.append(f'<rect x="{x(t1):.1f}" y="{y - h}" width="{x(t2) - x(t1):.1f}" '
               f'height="{2 * h}" fill="url(#h)" stroke="none"/>')


def bus(y, t1, t2, s, color=GRAY, unknown=False, d=5):
    """One value of a bus, valid from t1 to t2."""
    a, b = x(t1), x(t2)
    left = [(a, y)] if t1 > T0 else [(a, y - 20), (a, y + 20)]
    right = [(b, y)] if t2 < T1 else []
    la, rb = (a + d if t1 > T0 else a), (b - d if t2 < T1 else b)
    top = [(la, y - 20), (rb, y - 20)]
    bot = [(rb, y + 20), (la, y + 20)]
    fill = 'url(#h)' if unknown else 'white'
    p = ' '.join(f'{i:.1f},{j:.1f}' for i, j in (
        (left[:1] if t1 > T0 else []) + top + right + bot))
    out.append(f'<polygon points="{p}" fill="{fill}" stroke="none"/>')
    poly((left[:1] if t1 > T0 else []) + top + right, color, 2)
    poly((left[:1] if t1 > T0 else []) + bot[::-1] + right, color, 2)
    if s:
        w = 8.2 * len(s) + 12
        c = (a + b) / 2
        if unknown:
            out.append(f'<rect x="{c - w / 2:.1f}" y="{y - 11}" '
                       f'width="{w:.1f}" height="22" fill="white"/>')
        text(c, y + 5, s, 14, color=GRAY if unknown else DARK)


Y_CLK, Y_SH, Y_FR, Y_D, Y_Q1, Y_Q2, Y_AX = 135, 220, 305, 390, 515, 625, 695

# Vertical guides.
for t in (e for e in EDGES[1:] if e < T1):
    line(x(t), 92, x(t), Y_AX, LIGHT, 1.2, 'stroke-dasharray="5 4"')
    text(x(t), 86, f'{t:.3f}', 13, color=BLUE)
for t in SAMPLES:
    line(x(t), Y_SH - 24, x(t), Y_AX, RED, 1.3, 'stroke-dasharray="5 4"')
    text(x(t), Y_SH - 30, f'{t:.3f}', 13, color=GREEN)

# Clocks.
label(Y_CLK, 'DATA_CLK', '30.72 MHz')
clock(Y_CLK, 0, BLUE)
text(x(HALF / 2), Y_CLK + 5, f'T/2 = {HALF:.3f} ns', 13)
label(Y_SH, 'CLKOUT1', f'MMCM, +{PHASE_DEG:.0f}°')
clock(Y_SH, SH, GREEN)
for t, s in zip(SAMPLES, ('sample I0', 'sample Q0', 'sample I1')):
    out.append(f'<circle cx="{x(t):.1f}" cy="{Y_SH}" r="4.5" fill="{RED}"/>')
    text(x(t) + 10, Y_SH + 5, s, 13, 'start')

# RX_FRAME: high for I, low for Q.
label(Y_FR, 'RX_FRAME', 'high = I')
lo_t, hi_t = -SKEW, FRAME_MAX + SKEW
pts = [(x(T0), Y_FR + 20)]
for k, t in enumerate(EDGES[1:]):
    hatch(t + lo_t, t + hi_t, Y_FR)
    a, b = (Y_FR + 20, Y_FR - 20) if k % 2 == 0 else (Y_FR - 20, Y_FR + 20)
    if t + hi_t < T1:
        pts += [(x(t + lo_t), a), (x(t + hi_t), b)]
pts.append((x(T1), pts[-1][1]))
poly(pts, DARK)

# RX data.
label(Y_D, 'RX_D[11:0]', 'P0')
lo_t, hi_t = -SKEW, DATA_MAX + SKEW
names = ['Q', 'I0', 'Q0', 'I1', 'Q1']
for k, n in enumerate(names):
    t = EDGES[k]
    a, b = t + hi_t, t + HALF + lo_t
    if k:
        hatch(t + lo_t, t + hi_t, Y_D)
    if x(b) - x(a) > 20:
        bus(Y_D, a, b, n if x(b) - x(a) > 60 else '')
win = HALF - DATA_MAX - 2 * SKEW
dim(hi_t, SH, Y_D + 33, f'setup {SH - hi_t:.3f}')
dim(SH, HALF + lo_t, Y_D + 33, f'hold {HALF + lo_t - SH:.3f}')
dim(HALF + hi_t, T + lo_t, Y_D + 33, f'valid window {win:.3f}')
sub = 't<tspan dy="4" font-size="10">DDRX</tspan><tspan dy="-4">'
text(x(hi_t) + 6, Y_D - 28,
     f'{sub} and skew: {lo_t:.2f} to {hi_t:.2f}</tspan>', 13, 'start')

# IDDR outputs. Both change at the rising edge one period after the I sample.
for y, name, val, cap in ((Y_Q1, 'IDDR Q1', 'I0', SAMPLES[0]),
                          (Y_Q2, 'IDDR Q2', 'Q0', SAMPLES[1])):
    label(y, name, 'to the FPGA logic')
    bus(y, T0, SAMPLES[2], 'previous sample', GRAY, True)
    bus(y, SAMPLES[2], T1, val, BLUE)
    out.append(f'<circle cx="{x(cap):.1f}" cy="{y - 38}" r="4.5" '
               f'fill="{RED}"/>')
    text(x(cap) + 10, y - 44, f'{val} captured in the IDDR', 13, 'start')
    line(x(cap) + 6, y - 34, x(SAMPLES[2]) - 7, y - 14, RED, 1.3,
         'stroke-dasharray="6 3" marker-end="url(#r)"')

# Time axis.
line(x(T0), Y_AX, x(T1), Y_AX, DARK, 1.3)
for t in range(0, int(T1) + 1, 5):
    line(x(t), Y_AX, x(t), Y_AX + 6, DARK, 1.3)
    text(x(t), Y_AX + 22, str(t), 13)
text((X0 + X1) / 2, Y_AX + 44, 'Time (ns)', 14)

title = 'AD9363 receive timing and IDDR capture (SAME_EDGE_PIPELINED)'
head = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" \
width="{W}" height="{H}" font-family="DejaVu Sans, Arial, sans-serif">
<title>{title}</title>
<defs>
<pattern id="h" width="7" height="7" patternUnits="userSpaceOnUse">
<path d="M0,7 L7,0" stroke="#c4c4c4" stroke-width="1"/></pattern>
<marker id="a" viewBox="0 0 8 8" refX="7.5" refY="4" markerWidth="8" \
markerHeight="8" orient="auto-start-reverse">
<path d="M0,1 L8,4 L0,7 z" fill="{DARK}"/></marker>
<marker id="r" viewBox="0 0 8 8" refX="7.5" refY="4" markerWidth="8" \
markerHeight="8" orient="auto"><path d="M0,1 L8,4 L0,7 z" fill="{RED}"/></marker>
</defs>
<rect width="{W}" height="{H}" fill="white"/>
'''
text(W / 2, 32, title, 20, extra='font-weight="bold"')
text(W / 2, 56, f'1R1T, CMOS dual port, DDR. T = {T:.3f} ns. Delays at the '
     'FPGA pins.', 14, color=GRAY)
Path(__file__).with_name('rx_timing.svg').write_text(
    head + '\n'.join(out) + '\n</svg>\n')
