"""
Tiny ER-diagram renderer: turns a Python description of entities and
relationships into a self-contained SVG image (no internet, no extra libraries).

Used by each project's tools/draw_erd.py.
"""
from html import escape

ROW_H = 18
HEAD_H = 28
BOX_W = 300


def box_height(ent):
    return HEAD_H + ROW_H * len(ent["attrs"]) + 8


def _edge_point(ent, tx, ty, off=0):
    """Point on the border of ent's box on the line from its centre toward (tx, ty)."""
    x, y, w, h = ent["x"], ent["y"], BOX_W, box_height(ent)
    cx, cy = x + w / 2, y + h / 2
    dx, dy = tx - cx, ty - cy
    if dx == 0 and dy == 0:
        return cx, cy
    # perpendicular offset for parallel lines
    if off:
        length = (dx * dx + dy * dy) ** 0.5
        cx += -dy / length * off
        cy += dx / length * off
    sx = (w / 2) / abs(dx) if dx else float("inf")
    sy = (h / 2) / abs(dy) if dy else float("inf")
    s = min(sx, sy)
    return cx + dx * s, cy + dy * s


def render(title, entities, relationships, width, height, subtitle=""):
    by = {e["name"]: e for e in entities}
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="0 0 {width} {height}" font-family="Arial, Helvetica, sans-serif">',
        '<rect width="100%" height="100%" fill="#ffffff"/>',
        f'<text x="20" y="32" font-size="22" font-weight="bold" fill="#1a1a1a">{escape(title)}</text>',
    ]
    if subtitle:
        out.append(f'<text x="20" y="54" font-size="13" fill="#555">{escape(subtitle)}</text>')

    # relationships first (under boxes)
    for r in relationships:
        a, b = by[r["from"]], by[r["to"]]
        off = r.get("offset", 0)
        acx, acy = a["x"] + BOX_W / 2, a["y"] + box_height(a) / 2
        bcx, bcy = b["x"] + BOX_W / 2, b["y"] + box_height(b) / 2
        x1, y1 = _edge_point(a, bcx, bcy, off)
        x2, y2 = _edge_point(b, acx, acy, -off)
        dash = ' stroke-dasharray="6,4"' if r.get("dashed") else ""
        out.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
                   f'stroke="#34495e" stroke-width="1.6"{dash}/>')
        # cardinality labels near each end
        for (px, py, qx, qy, lab) in ((x1, y1, x2, y2, r["from_card"]), (x2, y2, x1, y1, r["to_card"])):
            vx, vy = qx - px, qy - py
            ln = max((vx * vx + vy * vy) ** 0.5, 1)
            lx, ly = px + vx / ln * 22 + (-vy / ln) * 11, py + vy / ln * 22 + (vx / ln) * 11
            out.append(f'<text x="{lx:.1f}" y="{ly + 4:.1f}" font-size="12" font-weight="bold" '
                       f'fill="#c0392b" text-anchor="middle">{escape(lab)}</text>')
        # relationship name at midpoint
        mx, my = (x1 + x2) / 2, (y1 + y2) / 2
        label = escape(r["label"])
        tw = 6.6 * len(r["label"]) + 10
        out.append(f'<rect x="{mx - tw / 2:.1f}" y="{my - 10:.1f}" width="{tw:.1f}" height="18" rx="4" '
                   f'fill="#fdf6e3" stroke="#b9a66b" stroke-width="0.8"/>')
        out.append(f'<text x="{mx:.1f}" y="{my + 3:.1f}" font-size="11.5" font-style="italic" '
                   f'fill="#5d4c1f" text-anchor="middle">{label}</text>')

    # entity boxes
    for e in entities:
        x, y, h = e["x"], e["y"], box_height(e)
        colour = e.get("colour", "#2c5f8a")
        out.append(f'<rect x="{x}" y="{y}" width="{BOX_W}" height="{h}" rx="6" fill="#f7fbff" '
                   f'stroke="{colour}" stroke-width="1.8"/>')
        out.append(f'<path d="M{x},{y + 6} a6,6 0 0 1 6,-6 h{BOX_W - 12} a6,6 0 0 1 6,6 v{HEAD_H - 6} h-{BOX_W} z" '
                   f'fill="{colour}"/>')
        out.append(f'<text x="{x + BOX_W / 2}" y="{y + 19}" font-size="14" font-weight="bold" '
                   f'fill="#fff" text-anchor="middle">{escape(e["name"])}</text>')
        for i, (key, name, typ) in enumerate(e["attrs"]):
            ty = y + HEAD_H + 15 + i * ROW_H
            if key:
                kc = {"PK": "#b8860b", "FK": "#2e7d32", "UK": "#6a1b9a", "PK,FK": "#b8860b"}.get(key, "#444")
                out.append(f'<text x="{x + 8}" y="{ty}" font-size="10.5" font-weight="bold" fill="{kc}">{escape(key)}</text>')
            weight = ' font-weight="bold"' if key and "PK" in key else ""
            deco = ' text-decoration="underline"' if key and "PK" in key else ""
            out.append(f'<text x="{x + 50}" y="{ty}" font-size="12" fill="#1a1a1a"{weight}{deco}>{escape(name)}</text>')
            out.append(f'<text x="{x + BOX_W - 8}" y="{ty}" font-size="11" fill="#777" text-anchor="end">{escape(typ)}</text>')

    # legend
    lx, ly = 20, height - 30
    out.append(f'<text x="{lx}" y="{ly}" font-size="12" fill="#333">'
               'Legend: <tspan fill="#b8860b" font-weight="bold">PK</tspan> primary key · '
               '<tspan fill="#2e7d32" font-weight="bold">FK</tspan> foreign key · '
               '<tspan fill="#6a1b9a" font-weight="bold">UK</tspan> unique · '
               '<tspan fill="#c0392b" font-weight="bold">1, 0..1, 0..*, 1..*</tspan> cardinality at that end · '
               'dashed line = lookup / non-identifying</text>')
    out.append("</svg>")
    return "\n".join(out)
