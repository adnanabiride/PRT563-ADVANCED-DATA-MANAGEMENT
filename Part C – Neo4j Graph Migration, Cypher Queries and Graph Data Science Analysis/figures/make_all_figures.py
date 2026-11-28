"""
PRT563 Assessment 4 - Group 2
make_all_figures.py - draws every SVG diagram used in the report and repository:

    figure1_study_design.svg / .png     Figure 1  study design
    figure2_graph_model.svg / .png      Figure 2  Neo4j graph data model (Task 1)
    figure3_optimisations.svg / .png    Figure 3  the five optimisations (Model A vs Model B)
    figure6_q1_conflict.svg / .png      Figure 6  Q1 conflict-of-interest cycle
    A2_revised_UML.svg / .png           revised Assessment 2 UML class diagram

HOW TO RUN - Google Colab (free, nothing to install on your computer)
  1. https://colab.research.google.com -> File -> Upload notebook -> All_figures.ipynb
  2. Runtime -> Run all. The pictures appear and a zip with all files downloads.

HOW TO RUN - your own computer (Python 3.9+)
      pip install pillow cairosvg
      python make_all_figures.py
  (needs the Arial or Liberation Sans font; Windows and Mac have Arial already)

HOW IT WORKS
  Each diagram is written as an SVG: a text file that lists every box, line and
  word with its x/y position. Box widths are measured from the real font so text
  never overflows. The PNG copies are converted from the SVG with cairosvg.
"""
import os, glob, html, json, math, re

from PIL import ImageFont


def font_path(style):
    """Liberation Sans (Linux) has exactly the same letter widths as Arial (Windows/Mac)."""
    names = {'Regular': ['LiberationSans-Regular.ttf', 'arial.ttf', 'Arial.ttf'],
             'Bold': ['LiberationSans-Bold.ttf', 'arialbd.ttf', 'Arial Bold.ttf'],
             'Italic': ['LiberationSans-Italic.ttf', 'ariali.ttf', 'Arial Italic.ttf'],
             'BoldItalic': ['LiberationSans-BoldItalic.ttf', 'arialbi.ttf', 'Arial Bold Italic.ttf']}[style]
    dirs = ['/usr/share/fonts/truetype/liberation/', '/usr/share/fonts/truetype/liberation2/',
            'C:/Windows/Fonts/', '/Library/Fonts/', '/System/Library/Fonts/Supplemental/']
    for d in dirs:
        for n in names:
            if os.path.exists(d + n):
                return d + n
    hits = glob.glob('/usr/share/fonts/**/LiberationSans-' + style + '.ttf', recursive=True)
    if hits:
        return hits[0]
    raise SystemExit('Font not found. In Colab run first:  !apt-get -qq install -y fonts-liberation')


# node counts after import.txt (validation 8.1) - shown in brackets in Figure 2
NODE_COUNTS = {'BillingAccount': 22, 'Campus': 5, 'CourseOffering': 32, 'Enrolment': 26, 'Guardian': 11,
               'HostEmployer': 8, 'Invoice': 42, 'InvoiceLine': 73, 'Payment': 33, 'Person': 42, 'Placement': 11,
               'PlacementAgreement': 11, 'Program': 4, 'QCAASubject': 4, 'Qualification': 2, 'Staff': 10,
               'Student': 24, 'Subject': 8, 'Term': 4, 'VETUnit': 4}

# logical accesses per query from the modelling experiment (report Section 4) - used by Figure 3
EXPERIMENT_COSTS = {'A (baseline)': {'Q1': 98, 'Q2': 194, 'Q3': 392, 'Q4': 1034, 'W1': 39.291666666666664, 'W2': 19.545454545454547}, 'B (optimised)': {'Q1': 62, 'Q2': 176, 'Q3': 264, 'Q4': 827, 'W1': 31.041666666666668, 'W2': 14.454545454545455}, 'B - labels': {'Q1': 90, 'Q2': 188, 'Q3': 264, 'Q4': 837, 'W1': 32.708333333333336, 'W2': 15.318181818181818}, 'B - fold': {'Q1': 70, 'Q2': 182, 'Q3': 264, 'Q4': 1024, 'W1': 36.75, 'W2': 14.454545454545455}, 'B - pivot': {'Q1': 62, 'Q2': 168, 'Q3': 264, 'Q4': 827, 'W1': 31.916666666666668, 'W2': 14.772727272727273}, 'B - materialise': {'Q1': 62, 'Q2': 176, 'Q3': 392, 'Q4': 827, 'W1': 31.041666666666668, 'W2': 18.363636363636363}, 'B - next_term': {'Q1': 62, 'Q2': 184, 'Q3': 264, 'Q4': 827, 'W1': 31.041666666666668, 'W2': 14.454545454545455}, 'B - typed': {'Q1': 62, 'Q2': 176, 'Q3': 264, 'Q4': 827, 'W1': 31.041666666666668, 'W2': 14.454545454545455}}

OUT = 'figures'
os.makedirs(OUT, exist_ok=True)
RAW = {}


def portable(svg_text):
    """Make the SVG look the same in every program (Word, cairosvg, browsers): white
    label halos become a white copy behind the text; underlines become real lines."""
    def halo(m):
        plain = m.group(0).replace(' paint-order="stroke" stroke="white" stroke-width="3"', '')
        back = re.sub(r'fill="[^"]*"', 'fill="white"', m.group(0), count=1).replace(' paint-order="stroke"', '')
        return back + plain
    svg_text = re.sub(r'<text [^>]*paint-order="stroke"[^>]*>.*?</text>', halo, svg_text)

    def underline(m):
        x, y, size, colour, name = float(m.group(1)), float(m.group(2)), float(m.group(3)), m.group(4), m.group(5)
        w = tw(html.unescape(name), F_REG, size)
        line = (f'<line x1="{x:.1f}" y1="{y + 1.8:.1f}" x2="{x + w:.1f}" y2="{y + 1.8:.1f}" '
                f'stroke="{colour}" stroke-width="0.8"/>')
        return m.group(0).replace('<tspan text-decoration="underline">', '<tspan>') + line
    return re.sub(r'<text x="([\d.]+)" y="([\d.]+)" font-size="([\d.]+)" fill="([^"]+)"[^>]*>'
                  r'<tspan text-decoration="underline">([^<]*)</tspan>.*?</text>', underline, svg_text)


def save(name, svg, scale=3):
    RAW[name] = svg
    svg = portable(svg)
    path = os.path.join(OUT, name + '.svg')
    open(path, 'w', encoding='utf-8').write(svg)
    try:
        import cairosvg
        cairosvg.svg2png(url=path, write_to=os.path.join(OUT, name + '.png'), scale=scale, background_color='white')
        print('saved', name + '.svg and .png')
    except ImportError:
        print('saved', name + '.svg  (pip install cairosvg for the PNG)')


# =========================== DRAWING TOOLKIT ===========================
F_REG = ImageFont.truetype(font_path('Regular'), 12)
F_BOLD = ImageFont.truetype(font_path('Bold'), 12)
F_ITAL = ImageFont.truetype(font_path('Italic'), 12)


def tw(text, font=F_REG, size=12):
    return font.getlength(text) * size / 12.0


ROW = 16.5
HEAD = 21
PADX = 7


class Box:
    """sections: list of dicts {title, count, rows: [(text, style)], sub: bool}
    style: '' | 'key' | 'derived' ; text may contain ': Type' suffix (drawn grey)."""

    def __init__(self, bid, x, y, color, sections, min_w=0):
        self.id, self.x, self.y, self.color, self.sections = bid, x, y, color, sections
        w = min_w
        h = 0
        for s in sections:
            title = s['title'] + (f" ({s['count']})" if s.get('count') is not None else '')
            w = max(w, tw(title, F_BOLD) + 2 * PADX)
            h += HEAD
            for text, style in s['rows']:
                f = F_ITAL if style == 'derived' else F_REG
                w = max(w, tw(text, f) + 2 * PADX)
                h += ROW
            h += 3
        self.w, self.h = round(w), round(h)

    # anchor helpers
    def top(self, f=0.5):
        return (self.x + self.w * f, self.y)

    def bottom(self, f=0.5):
        return (self.x + self.w * f, self.y + self.h)

    def left(self, f=0.5):
        return (self.x, self.y + self.h * f)

    def right(self, f=0.5):
        return (self.x + self.w, self.y + self.h * f)

    def svg(self):
        c = self.color
        out = [f'<g id="{self.id}">',
               f'<rect x="{self.x}" y="{self.y}" width="{self.w}" height="{self.h}" rx="4" ry="4" '
               f'fill="white" stroke="{c}" stroke-width="1.4"/>']
        yy = self.y
        for i, s in enumerate(self.sections):
            sub = s.get('sub', False)
            fill = c if not sub else c
            op = '1' if not sub else '0.13'
            if i == 0:
                out.append(f'<path d="M{self.x},{yy + HEAD} v{-HEAD + 4} a4,4 0 0 1 4,-4 h{self.w - 8} '
                           f'a4,4 0 0 1 4,4 v{HEAD - 4} z" fill="{fill}" fill-opacity="{op}"/>')
            else:
                out.append(f'<rect x="{self.x + 0.7}" y="{yy}" width="{self.w - 1.4}" height="{HEAD}" '
                           f'fill="{fill}" fill-opacity="{op}"/>')
                out.append(f'<line x1="{self.x}" y1="{yy}" x2="{self.x + self.w}" y2="{yy}" '
                           f'stroke="{c}" stroke-width="0.8"/>')
            tcol = 'white' if not sub else c
            cnt = (f'<tspan font-weight="normal" font-size="10.5" fill-opacity="0.85"> ({s["count"]})</tspan>'
                   if s.get('count') is not None else '')
            out.append(f'<text x="{self.x + PADX}" y="{yy + 14.8}" font-size="12" font-weight="bold" '
                       f'fill="{tcol}">{html.escape(s["title"])}{cnt}</text>')
            yy += HEAD
            for text, style in s['rows']:
                name, _, typ = text.partition(': ')
                deco = ' text-decoration="underline"' if style == 'key' else ''
                ital = ' font-style="italic"' if style == 'derived' else ''
                t = f'<tspan{deco}>{html.escape(name)}</tspan>'
                if typ:
                    t += f'<tspan fill="#7a8591">: {html.escape(typ)}</tspan>'
                out.append(f'<text x="{self.x + PADX}" y="{yy + 12.2}" font-size="12" fill="#1d2329"{ital}>{t}</text>')
                yy += ROW
            yy += 3
        out.append('</g>')
        return '\n'.join(out)


def arrowhead(p1, p2, color, size=7):
    import math
    ang = math.atan2(p2[1] - p1[1], p2[0] - p1[0])
    a1, a2 = ang + math.radians(155), ang - math.radians(155)
    q1 = (p2[0] + size * math.cos(a1), p2[1] + size * math.sin(a1))
    q2 = (p2[0] + size * math.cos(a2), p2[1] + size * math.sin(a2))
    return f'<path d="M{p2[0]:.1f},{p2[1]:.1f} L{q1[0]:.1f},{q1[1]:.1f} L{q2[0]:.1f},{q2[1]:.1f} z" fill="{color}"/>'


def rounded_path(pts, r=7):
    """Polyline with rounded corners."""
    if len(pts) < 3:
        return 'M' + ' L'.join(f'{x:.1f},{y:.1f}' for x, y in pts)
    import math
    d = f'M{pts[0][0]:.1f},{pts[0][1]:.1f}'
    for i in range(1, len(pts) - 1):
        p0, p1, p2 = pts[i - 1], pts[i], pts[i + 1]
        v1 = (p1[0] - p0[0], p1[1] - p0[1])
        v2 = (p2[0] - p1[0], p2[1] - p1[1])
        l1, l2 = math.hypot(*v1), math.hypot(*v2)
        rr = min(r, l1 / 2, l2 / 2)
        a = (p1[0] - v1[0] / l1 * rr, p1[1] - v1[1] / l1 * rr)
        b = (p1[0] + v2[0] / l2 * rr, p1[1] + v2[1] / l2 * rr)
        d += f' L{a[0]:.1f},{a[1]:.1f} Q{p1[0]:.1f},{p1[1]:.1f} {b[0]:.1f},{b[1]:.1f}'
    d += f' L{pts[-1][0]:.1f},{pts[-1][1]:.1f}'
    return d


def edge(pts, color, label=None, props=None, lpos=None, anchor='middle', dashed=False, head=True):
    """pts: list of points; lpos: (x, y) of the label's first line baseline."""
    dash = ' stroke-dasharray="5,3"' if dashed else ''
    out = [f'<path d="{rounded_path(pts)}" fill="none" stroke="{color}" stroke-width="1.4"{dash}/>']
    if head:
        out.append(arrowhead(pts[-2], pts[-1], color))
    if label and lpos:
        lx, ly = lpos
        out.append(f'<text x="{lx}" y="{ly}" font-size="11" font-weight="bold" fill="{color}" '
                   f'text-anchor="{anchor}" paint-order="stroke" stroke="white" stroke-width="3">{html.escape(label)}</text>')
        if props:
            for i, line in enumerate(props):
                out.append(f'<text x="{lx}" y="{ly + 12.5 * (i + 1)}" font-size="10" fill="#56616b" '
                           f'text-anchor="{anchor}" paint-order="stroke" stroke="white" stroke-width="3">'
                           f'{html.escape(line)}</text>')
    return '\n'.join(out)


def svg_doc(w, h, parts, bg='white'):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}px" height="{h}px" viewBox="0 0 {w} {h}" '
            f'font-family="Liberation Sans, Arial, Helvetica, sans-serif">'
            f'<rect width="{w}" height="{h}" fill="{bg}"/>' + '\n'.join(parts) + '</svg>')


# ---------------------------------------------------------------- circle nodes (arrows.app style)
import math as _m


def cnode(x, y, r, color, lines, fill=None, ring=None, text_color='white', size=10.5):
    """Circle node with 1-3 centred text lines (first line bold)."""
    fill = fill or color
    out = []
    if ring:
        out.append(f'<circle cx="{x}" cy="{y}" r="{r + 3.2}" fill="none" stroke="{ring}" stroke-width="3"/>')
    out.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{color}" stroke-width="1.5"/>')
    n = len(lines)
    for i, t in enumerate(lines):
        yy = y + (i - (n - 1) / 2) * (size + 2) + size * 0.35
        w = 'bold' if i == 0 else 'normal'
        fs = size if i == 0 else size - 1.5
        out.append(f'<text x="{x}" y="{yy:.1f}" font-size="{fs}" font-weight="{w}" fill="{text_color}" '
                   f'text-anchor="middle">{html.escape(t)}</text>')
    return '\n'.join(out)


def carrow(p1, r1, p2, r2, color, label=None, props=None, curve=0.0, dashed=False, lab_off=(0, -6),
           size=10, anchor='middle'):
    """Straight or gently curved arrow between two circles (centre, radius)."""
    (x1, y1), (x2, y2) = p1, p2
    dx, dy = x2 - x1, y2 - y1
    L = _m.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    sx, sy = x1 + ux * (r1 + 1), y1 + uy * (r1 + 1)
    ex, ey = x2 - ux * (r2 + 2), y2 - uy * (r2 + 2)
    dash = ' stroke-dasharray="5,3"' if dashed else ''
    out = []
    if curve:
        mx, my = (sx + ex) / 2 - uy * curve, (sy + ey) / 2 + ux * curve
        out.append(f'<path d="M{sx:.1f},{sy:.1f} Q{mx:.1f},{my:.1f} {ex:.1f},{ey:.1f}" fill="none" '
                   f'stroke="{color}" stroke-width="1.5"{dash}/>')
        out.append(arrowhead((mx, my), (ex, ey), color))
        lx, ly = (sx + 2 * mx + ex) / 4, (sy + 2 * my + ey) / 4
    else:
        out.append(f'<path d="M{sx:.1f},{sy:.1f} L{ex:.1f},{ey:.1f}" fill="none" stroke="{color}" '
                   f'stroke-width="1.5"{dash}/>')
        out.append(arrowhead((sx, sy), (ex, ey), color))
        lx, ly = (sx + ex) / 2, (sy + ey) / 2
    if label:
        out.append(f'<text x="{lx + lab_off[0]:.1f}" y="{ly + lab_off[1]:.1f}" font-size="{size}" font-weight="bold" '
                   f'fill="{color}" text-anchor="{anchor}" paint-order="stroke" stroke="white" stroke-width="3">'
                   f'{html.escape(label)}</text>')
        if props:
            for i, p in enumerate(props):
                out.append(f'<text x="{lx + lab_off[0]:.1f}" y="{ly + lab_off[1] + (size + 1) * (i + 1):.1f}" font-size="{size - 1}" '
                           f'fill="#56616b" text-anchor="{anchor}" paint-order="stroke" stroke="white" stroke-width="3">'
                           f'{html.escape(p)}</text>')
    return '\n'.join(out)


def text(x, y, s, size=11, weight='normal', color='#1d2329', anchor='start', italic=False):
    it = ' font-style="italic"' if italic else ''
    return (f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{weight}" fill="{color}" '
            f'text-anchor="{anchor}"{it}>{html.escape(s)}</text>')

# =========================== FIGURE 1 - study design ===========================
def make_figure1():


    INK, INK2 = '#1d2329', '#56616b'
    BLUE, GREEN, ORANGE, RED, GREY = '#2E5A87', '#2F7D4F', '#B26A1B', '#8E3B46', '#56616B'
    P = []
    BW, BH = 268, 128
    FS, TS = 14, 15


    def box(x, y, color, title, lines):
        P.append(f'<rect x="{x}" y="{y}" width="{BW}" height="{BH}" rx="8" fill="#ffffff" stroke="{color}" stroke-width="1.8"/>')
        P.append(f'<rect x="{x}" y="{y}" width="{BW}" height="27" rx="8" fill="{color}"/>'
                 f'<rect x="{x}" y="{y + 15}" width="{BW}" height="12" fill="{color}"/>')
        P.append(f'<text x="{x + 10}" y="{y + 19.5}" font-size="{TS}" font-weight="bold" fill="white">{html.escape(title)}</text>')
        for i, t in enumerate(lines):
            P.append(f'<text x="{x + 10}" y="{y + 48 + i * 19}" font-size="{FS}" fill="{INK}">{html.escape(t)}</text>')


    def arrow(pts, color='#898781'):
        P.append(f'<path d="{rounded_path(pts)}" fill="none" stroke="{color}" stroke-width="2"/>')
        P.append(arrowhead(pts[-2], pts[-1], color, size=9))


    X = [10, 318, 626]
    Y = [8, 186, 364]
    box(X[0], Y[0], GREY, '1  Source (Assessment 2)', ['SQLite: 26 tables, 600 rows', 'A2 feedback fixed: debt', 'query, category triggers,', 'complete UML', ''])
    box(X[1], Y[0], GREY, '2  Export', ['26 CSV files, one per table', 'header row; NULL = empty', 'field; loaded unchanged', 'into both graph models'])
    box(X[2], Y[0], BLUE, '3  Graph modelling', ['EER -> property graph', 'Model A: general rules', 'Model B: + 5 optimisations', 'keys -> 28 constraints'])
    box(X[2], Y[1], BLUE, '4  Implementation', ['import.txt: constraints,', 'indexes, LOAD CSV,', 'derived NEXT_TERM and', 'balances: 323 nodes, 633 rels'])
    box(X[1], Y[1], GREEN, '5  Verification', ['count and integrity checks', '3,143 cell-level checks over', 'all 600 rows: 0 mismatches', 'Cypher checked by Neo4j parser'])
    box(X[0], Y[1], ORANGE, '6  Modelling experiment', ['6-query workload on Model A,', 'Model B and 5 ablations;', 'cost = scans + seeks +', 'expansions + property reads'])
    box(X[0], Y[2], ORANGE, '7  Query use cases', ['Q1 conflict of interest', 'Q2 blue card sweep', 'Q3 campus debt (A2 fix)', 'Q4 prerequisite breaches'])
    box(X[1], Y[2], RED, '8  Centrality (GDS)', ['7 algorithms vs ground truth', '(efficiency loss, students', 'taught); Spearman, bootstrap', 'CI, robustness to data loss'])
    box(X[2], Y[2], RED, '9  Similarity (GDS)', ['NodeSimilarity x 3 metrics', 'x 2 feature sets; KNN x 3;', 'purity, leave-one-out vs', 'baselines, ties, agreement'])
    # arrows: 1->2->3 (row 1), 3 down to 4, 4 left to 5, 5 left to 6, then 5 down to 7/8/9 via bus
    mid = lambda b: b + BH / 2
    arrow([(X[0] + BW, mid(Y[0])), (X[1], mid(Y[0]))])
    arrow([(X[1] + BW, mid(Y[0])), (X[2], mid(Y[0]))])
    arrow([(X[2] + BW / 2, Y[0] + BH), (X[2] + BW / 2, Y[1])])
    arrow([(X[2], mid(Y[1])), (X[1] + BW, mid(Y[1]))])
    arrow([(X[1], mid(Y[1])), (X[0] + BW, mid(Y[1]))])
    yb = Y[1] + BH + 25
    arrow([(X[1] + BW / 2, Y[1] + BH), (X[1] + BW / 2, Y[2])])
    P.append(f'<path d="M{X[0] + BW / 2},{yb} L{X[2] + BW / 2},{yb}" stroke="#898781" stroke-width="2" fill="none"/>')
    arrow([(X[0] + BW / 2, yb), (X[0] + BW / 2, Y[2])])
    arrow([(X[2] + BW / 2, yb), (X[2] + BW / 2, Y[2])])
    P.append(f'<circle cx="{X[1] + BW / 2}" cy="{yb}" r="3.5" fill="#898781"/>')
    svg = svg_doc(904, 502, P)
    save('figure1_study_design', svg, 3)
    print('ok')

# =========================== FIGURE 2 - graph data model ===========================
def make_figure2():


    LC = NODE_COUNTS
    C = {'people': '#2E5A87', 'academic': '#2F7D4F', 'placement': '#B26A1B', 'finance': '#8E3B46', 'ref': '#56616B'}


    def S(title, count, rows, sub=False):
        return dict(title=title, count=count, rows=rows, sub=sub)


    K, D, N = 'key', 'derived', ''

    # ------------------------------------------------------------------ boxes
    B = {}
    B['Payment'] = Box('Payment', 20, 16, C['finance'], [S(':Payment', LC['Payment'], [
        ('payment_id', K), ('paid_date: Date', N), ('amount_paid: Float', N), ('payment_method', N)])])
    B['InvoiceLine'] = Box('InvoiceLine', 205, 16, C['finance'], [S(':InvoiceLine', LC['InvoiceLine'], [
        ('(invoice_no, line_no)', K), ('description', N), ('line_amount: Float', N)])])
    B['Invoice'] = Box('Invoice', 20, 150, C['finance'], [S(':Invoice', LC['Invoice'], [
        ('invoice_no', K), ('issue_date, due_date: Date', N), ('invoice_status', N),
        ('/total_amount, /amount_paid, /balance_owing', D)])])
    B['Term'] = Box('Term', 468, 150, C['ref'], [S(':Term', LC['Term'], [
        ('term_code', K), ('(academic_year, term_number)', K), ('start_date, end_date: Date', N)])])
    B['CourseOffering'] = Box('CourseOffering', 900, 150, C['academic'], [S(':CourseOffering', LC['CourseOffering'], [
        ('(subject_code, campus_code, term_code)', K), ('delivery_mode', N), ('max_capacity: Int', N)])])
    B['Subject'] = Box('Subject', 1236, 96, C['academic'], [
        S(':Subject', LC['Subject'], [('subject_code', K), ('subject_title', K), ('nominal_hours: Int', N)]),
        S(':QCAASubject', LC['QCAASubject'], [('syllabus_year: Int', N), ('subject_category', N)], True),
        S(':VETUnit', LC['VETUnit'], [('uoc_code', K), ('training_package_code', N)], True)])
    B['BillingAccount'] = Box('BillingAccount', 20, 358, C['finance'], [S(':BillingAccount', LC['BillingAccount'], [
        ('account_no', K), ('account_opened: Date', N), ('account_status', N)])])
    # people (one node, several labels)
    B['Guardian'] = Box('Guardian', 310, 370, C['people'], [S(':Guardian', LC['Guardian'], [('preferred_contact', N)], True)])
    B['Student'] = Box('Student', 528, 370, C['people'], [S(':Student', LC['Student'], [
        ('student_no', K), ('usi', K), ('year_level: Int', N), ('commenced_date: Date', N)], True)])
    B['Staff'] = Box('Staff', 736, 370, C['people'], [S(':Staff', LC['Staff'], [
        ('staff_no', K), ('position_title', N), ('employment_type', N), ('blue_card_expiry: Date', N)], True)])
    B['Person'] = Box('Person', 310, 510, C['people'], [S(':Person', LC['Person'], [
        ('person_id', K), ('email', K), ('given_name, family_name', N), ('preferred_name', N),
        ('date_of_birth: Date', N), ('street_address, suburb', N), ('state, postcode', N),
        ('phone_mobile, phone_home', N), ('phone_work', N)])])
    B['Campus'] = Box('Campus', 900, 358, C['ref'], [S(':Campus', LC['Campus'], [
        ('campus_code', K), ('campus_name', K), ('suburb, state, postcode', N), ('opened_date: Date', N)])])
    B['Enrolment'] = Box('Enrolment', 900, 526, C['academic'], [S(':Enrolment', LC['Enrolment'], [
        ('(student_person_id, program_code)', K), ('enrolment_date: Date', N), ('enrolment_status', N),
        ('funding_source', N)])])
    B['Program'] = Box('Program', 1236, 526, C['academic'], [S(':Program', LC['Program'], [
        ('program_code', K), ('program_name', K), ('aqf_level: Int', N), ('duration_terms: Int', N)])])
    B['Qualification'] = Box('Qualification', 900, 692, C['academic'], [S(':Qualification', LC['Qualification'], [
        ('qualification_id', K), ('certificate_no', K), ('qualification_name', N), ('awarded_date: Date', N)])])
    B['Placement'] = Box('Placement', 430, 812, C['placement'], [S(':Placement', LC['Placement'], [
        ('(student_person_id, employer_abn, start_date)', K), ('end_date: Date', N), ('hours_per_week: Int', N)])])
    B['HostEmployer'] = Box('HostEmployer', 20, 812, C['placement'], [S(':HostEmployer', LC['HostEmployer'], [
        ('employer_abn', K), ('employer_name', K), ('industry_sector', N), ('contact_email', N)])])
    B['PlacementAgreement'] = Box('PlacementAgreement', 900, 812, C['placement'], [S(':PlacementAgreement', LC['PlacementAgreement'], [
        ('agreement_id', K), ('insurance_policy_no', K), ('signed_date, expiry_date: Date', N)])])

    b = B
    # ------------------------------------------------------------------ edges
    E = []
    cp, cf, ca, cr, cpl = C['people'], C['finance'], C['academic'], C['ref'], C['placement']

    # finance
    E.append(edge([b['Payment'].bottom(0.5), (b['Payment'].bottom(0.5)[0], b['Invoice'].y)], cf,
                  'SETTLES', None, (b['Payment'].x + b['Payment'].w / 2 + 6, 136), 'start'))
    x_il = b['InvoiceLine'].x + b['InvoiceLine'].w * 0.5
    E.append(edge([(x_il, b['Invoice'].y), (x_il, b['InvoiceLine'].y + b['InvoiceLine'].h)], cf,
                  'HAS_LINE', None, (x_il + 6, 136), 'start'))
    yI = b['Invoice'].y + 38
    E.append(edge([(b['Invoice'].x + b['Invoice'].w, yI), (b['Term'].x, yI)], cr,
                  'FOR_TERM', None, ((b['Invoice'].x + b['Invoice'].w + b['Term'].x) / 2, yI - 6)))
    xb = b['BillingAccount'].x + 70
    E.append(edge([(xb, b['Invoice'].y + b['Invoice'].h), (xb, b['BillingAccount'].y)], cf,
                  'BILLED_TO', None, (xb + 6, b['BillingAccount'].y - 12), 'start'))
    # RAISED_FOR: invoice -> student (enters student top-left)
    xr0 = b['Invoice'].x + b['Invoice'].w - 40
    xr1 = b['Student'].x + 40
    yr = 296
    E.append(edge([(xr0, b['Invoice'].y + b['Invoice'].h), (xr0, yr), (xr1, yr), (xr1, b['Student'].y)], cf,
                  'RAISED_FOR', None, ((xr0 + xr1) / 2 + 20, yr - 5)))
    # people
    yg = b['Guardian'].y + 12
    E.append(edge([(b['Guardian'].x, yg), (b['BillingAccount'].x + b['BillingAccount'].w, yg)], cf,
                  'HOLDS_ACCOUNT', ['{account_no}'], ((b['Guardian'].x + b['BillingAccount'].x + b['BillingAccount'].w) / 2, yg - 18)))
    yga = b['Guardian'].y + 12
    E.append(edge([(b['Guardian'].x + b['Guardian'].w, yga), (b['Student'].x, yga)], cp,
                  'GUARDIAN_OF', None, ((b['Guardian'].x + b['Guardian'].w + b['Student'].x) / 2, yga - 6)))
    E.append(f'<text x="{(b["Guardian"].x + b["Guardian"].w + b["Student"].x) / 2}" y="{yga + 16}" font-size="10" '
             f'fill="#56616b" text-anchor="middle">{{relationship_type,</text>'
             f'<text x="{(b["Guardian"].x + b["Guardian"].w + b["Student"].x) / 2}" y="{yga + 28}" font-size="10" '
             f'fill="#56616b" text-anchor="middle">is_primary_contact}}</text>')
    # student -> billing account (below guardian)
    xs_ba = b['Student'].x + 14
    y_ba = b['Student'].y + b['Student'].h + 22
    xb2 = b['BillingAccount'].x + b['BillingAccount'].w - 30
    E.append(edge([(xs_ba, b['Student'].y + b['Student'].h), (xs_ba, y_ba), (xb2, y_ba),
                   (xb2, b['BillingAccount'].y + b['BillingAccount'].h)], cf,
                  'HOLDS_ACCOUNT', ['{account_no}'], ((b['BillingAccount'].x + b['BillingAccount'].w + b['Guardian'].x - 14) / 2, y_ba - 6)))
    # TOOK: student -> course offering
    xt0 = b['Student'].x + b['Student'].w - 26
    yt = 272
    xt1 = b['CourseOffering'].x + 30
    E.append(edge([(xt0, b['Student'].y), (xt0, yt), (xt1, yt), (xt1, b['CourseOffering'].y + b['CourseOffering'].h)], ca,
                  'TOOK', ['{enrolled_on, status, result_type, grade_letter,', 'competency_outcome, awarded_date}'],
                  (b['Term'].x + b['Term'].w + 12, yt - 30), 'start'))
    # LEADS: staff -> course offering
    xl0 = b['Staff'].x + b['Staff'].w - 40
    yl = 305
    xl1 = b['CourseOffering'].x + 65
    E.append(edge([(xl0, b['Staff'].y), (xl0, yl), (xl1, yl), (xl1, b['CourseOffering'].y + b['CourseOffering'].h)], cp,
                  'LEADS', None, ((xl0 + xl1) / 2 + 8, yl - 5)))
    # SUPERVISES loop on staff bottom side
    sxa, sxb = b['Staff'].x + 45, b['Staff'].x + 95
    sy = b['Staff'].y + b['Staff'].h
    E.append(edge([(sxa, sy), (sxa, sy + 22), (sxb, sy + 22), (sxb, sy)], cp,
                  'SUPERVISES', None, ((sxa + sxb) / 2, sy + 37)))
    # HAS_ENROLMENT: student bottom -> enrolment
    xe0 = b['Student'].x + b['Student'].w - 26
    ye = b['Enrolment'].y + 30
    E.append(edge([(xe0, b['Student'].y + b['Student'].h), (xe0, ye), (b['Enrolment'].x, ye)], ca,
                  'HAS_ENROLMENT', None, ((xe0 + b['Enrolment'].x) / 2 + 10, ye - 6)))
    # UNDERTAKES: student -> placement
    xu = b['Student'].x + 40
    E.append(edge([(xu, b['Student'].y + b['Student'].h), (xu, b['Placement'].y)], cpl,
                  'UNDERTAKES', None, (xu + 6, b['Placement'].y - 10), 'start'))
    # placement cluster
    yp = b['Placement'].y + 30
    E.append(edge([(b['Placement'].x, yp), (b['HostEmployer'].x + b['HostEmployer'].w, yp)], cpl,
                  'HOSTED_BY', None, ((b['Placement'].x + b['HostEmployer'].x + b['HostEmployer'].w) / 2, yp - 6)))
    E.append(edge([(b['Placement'].x + b['Placement'].w, yp), (b['PlacementAgreement'].x, yp)], cpl,
                  'GOVERNED_BY', None, ((b['Placement'].x + b['Placement'].w + b['PlacementAgreement'].x) / 2, yp - 6)))
    xh = b['HostEmployer'].x + 40
    E.append(edge([(xh, b['HostEmployer'].y), (xh, b['BillingAccount'].y + b['BillingAccount'].h)], cf,
                  'HOLDS_ACCOUNT', ['{account_no}'], (xh + 6, b['HostEmployer'].y - 30), 'start'))
    # academic
    yo = b['CourseOffering'].y + 34
    E.append(edge([(b['CourseOffering'].x, yo), (b['Term'].x + b['Term'].w, yo)], cr,
                  'IN_TERM', None, ((b['CourseOffering'].x + b['Term'].x + b['Term'].w) / 2, yo - 6)))
    E.append(edge([(b['CourseOffering'].x + b['CourseOffering'].w, yo), (b['Subject'].x, yo)], ca,
                  'OF_SUBJECT', None, ((b['CourseOffering'].x + b['CourseOffering'].w + b['Subject'].x) / 2, yo - 6)))
    xc = b['CourseOffering'].x + 110
    E.append(edge([(xc, b['CourseOffering'].y + b['CourseOffering'].h), (xc, b['Campus'].y)], cr,
                  'AT_CAMPUS', None, (xc + 6, b['Campus'].y - 8), 'start'))
    xec = b['Enrolment'].x + 60
    E.append(edge([(xec, b['Enrolment'].y), (xec, b['Campus'].y + b['Campus'].h)], cr,
                  'AT_CAMPUS', None, (xec + 6, b['Enrolment'].y - 8), 'start'))
    yep = b['Enrolment'].y + 30
    E.append(edge([(b['Enrolment'].x + b['Enrolment'].w, yep), (b['Program'].x, yep)], ca,
                  'IN_PROGRAM', None, ((b['Enrolment'].x + b['Enrolment'].w + b['Program'].x) / 2, yep - 6)))
    xq = b['Enrolment'].x + 60
    E.append(edge([(xq, b['Enrolment'].y + b['Enrolment'].h), (xq, b['Qualification'].y)], ca,
                  'AWARDED', None, (xq + 6, b['Qualification'].y - 10), 'start'))
    xi = b['Program'].x + 60
    E.append(edge([(xi, b['Program'].y), (xi, b['Subject'].y + b['Subject'].h)], ca,
                  'INCLUDES', ['{is_core, sequence_no}'], (xi + 6, b['Program'].y - 38), 'start'))
    # REQUIRES loop on subject right side
    rx = b['Subject'].x + b['Subject'].w
    ry0, ry1 = b['Subject'].y + 30, b['Subject'].y + 64
    E.append(edge([(rx, ry0), (rx + 26, ry0), (rx + 26, ry1), (rx, ry1)], ca,
                  'REQUIRES', None, (rx + 30, (ry0 + ry1) / 2 + 4), 'start'))
    # NEXT_TERM loop on term top
    tx0, tx1 = b['Term'].x + b['Term'].w - 70, b['Term'].x + b['Term'].w - 30
    E.append(edge([(tx0, b['Term'].y), (tx0, b['Term'].y - 22), (tx1, b['Term'].y - 22), (tx1, b['Term'].y)], cr,
                  'NEXT_TERM', None, (tx1 + 8, b['Term'].y - 12), 'start', dashed=True))

    # ------------------------------------------------------------------ person frame (one node, several labels)
    fx0 = b['Guardian'].x - 14
    fy0 = b['Guardian'].y - 14
    fx1 = b['Staff'].x + b['Staff'].w + 14
    fy1 = b['Person'].y + b['Person'].h + 14
    frame = (f'<rect x="{fx0}" y="{fy0}" width="{fx1 - fx0}" height="{fy1 - fy0}" rx="10" ry="10" fill="#EEF3F9" '
             f'stroke="{cp}" stroke-width="1.3" stroke-dasharray="6,4"/>')
    cap_x = b['Student'].x + 62
    cap_y = b['Enrolment'].y + 64
    cap = [f'<text x="{cap_x}" y="{cap_y}" font-size="11.5" font-weight="bold" fill="{cp}">ONE :Person node per person</text>',
           f'<text x="{cap_x}" y="{cap_y + 16}" font-size="11" fill="{cp}">role labels :Student, :Staff, :Guardian are</text>',
           f'<text x="{cap_x}" y="{cap_y + 30}" font-size="11" fill="{cp}">added to the same node (overlapping,</text>',
           f'<text x="{cap_x}" y="{cap_y + 44}" font-size="11" fill="{cp}">total specialisation - no IS_A hop)</text>']

    # legend
    lx, ly = 1236, 668
    legend = [f'<text x="{lx}" y="{ly}" font-size="11.5" font-weight="bold" fill="#1d2329">Notation</text>',
              f'<text x="{lx}" y="{ly + 17}" font-size="11" fill="#1d2329"><tspan text-decoration="underline">underlined</tspan> = uniqueness constraint</text>',
              f'<text x="{lx}" y="{ly + 33}" font-size="11" fill="#1d2329"><tspan font-style="italic">/italic</tspan> = materialised derived value</text>',
              f'<text x="{lx}" y="{ly + 49}" font-size="11" fill="#1d2329">(n) = node count after migration</text>',
              f'<text x="{lx}" y="{ly + 65}" font-size="11" fill="#1d2329">{{...}} = relationship properties</text>',
              f'<text x="{lx}" y="{ly + 81}" font-size="11" fill="#1d2329">dashed = derived relationship</text>',
              f'<text x="{lx}" y="{ly + 97}" font-size="11" fill="#1d2329">HOLDS_ACCOUNT.account_no unique =</text>',
              f'<text x="{lx}" y="{ly + 111}" font-size="11" fill="#1d2329">one holder per account (category)</text>']
    dom = [('people', 'people'), ('academic', 'academic'), ('ref', 'reference / time'),
           ('placement', 'work placement'), ('finance', 'finance')]
    for i, (k, t) in enumerate(dom):
        yy = ly + 132 + i * 16
        legend.append(f'<rect x="{lx}" y="{yy - 9}" width="11" height="11" rx="2" fill="{C[k]}"/>'
                      f'<text x="{lx + 17}" y="{yy + 1}" font-size="11" fill="#1d2329">{t}</text>')

    W = max(bx.x + bx.w for bx in B.values()) + 110
    H = max(bx.y + bx.h for bx in B.values()) + 30
    parts = [frame] + cap + [e for e in E] + [bx.svg() for bx in B.values()] + legend
    svg = svg_doc(W, H, parts)
    save('figure2_graph_model', svg, 3)

# =========================== FIGURE 3 - optimisations ===========================
def make_figure3():


    C = {'people': '#2E5A87', 'academic': '#2F7D4F', 'finance': '#8E3B46', 'ref': '#56616B'}
    d = {'costs': {k: {q: {'accesses': v} for q, v in c.items()} for k, c in EXPERIMENT_COSTS.items()}}
    c = d['costs']
    qs = ['Q1', 'Q2', 'Q3', 'Q4', 'W1', 'W2']
    B = c['B (optimised)']


    def effect(k):
        v = c[f'B - {k}']
        ch = {q: 100 * (v[q]['accesses'] - B[q]['accesses']) / B[q]['accesses'] for q in qs}
        top = sorted(ch.items(), key=lambda x: -abs(x[1]))[:2]
        return ', '.join(f'{q} {x:+.0f}%' for q, x in top if abs(x) >= 0.5)


    W, ROWH, TOP = 1000, 150, 44
    GREYT = '#56616b'
    P = [text(16, 26, 'Optimisation', 15, 'bold'), text(236, 26, 'Model A - direct translation', 15, 'bold'),
         text(668, 26, 'Model B - optimised', 15, 'bold'),
         f'<line x1="10" y1="36" x2="{W - 10}" y2="36" stroke="#c3c2b7" stroke-width="1.2"/>']
    R = 36


    def row_y(i):
        return TOP + ROWH * i + ROWH / 2


    rows = [('O1', 'Specialisation', 'as labels', 'labels'), ('O2', 'Junction + 1:1', 'dependant folded', 'fold'),
            ('O3', 'Multi-valued', 'attribute pivoted', 'pivot'), ('O4', 'Derived value', 'materialised', 'materialise'),
            ('O5', 'Sequence made', 'explicit', 'next_term')]
    for i, (code, l1, l2, key) in enumerate(rows):
        y = row_y(i)
        P.append(text(16, y - 14, code, 17, 'bold'))
        P.append(text(52, y - 14, l1, 15, 'bold'))
        P.append(text(52, y + 5, l2, 15, 'bold'))
        P.append(text(52, y + 30, 'removing it:', 13, color=GREYT))
        P.append(text(52, y + 47, effect(key) or 'no change', 13, color=GREYT))
        if i:
            P.append(f'<line x1="10" y1="{TOP + ROWH * i}" x2="{W - 10}" y2="{TOP + ROWH * i}" stroke="#e1e0d9" stroke-width="1.2"/>')
        P.append(f'<path d="M618,{y} l20,0" stroke="#898781" stroke-width="2.5"/><path d="M638,{y - 6} l10,6 l-10,6 z" fill="#898781"/>')

    cp, ca, cf, cr = C['people'], C['academic'], C['finance'], C['ref']
    # O1 ------------------------------------------------------------------------
    y = row_y(0) - 8
    P.append(cnode(250, y, R, cp, ['Staff'], size=14))
    P.append(cnode(405, y, R, cp, ['Person'], size=14))
    P.append(cnode(560, y, R, cp, ['Guardian'], size=13))
    P.append(carrow((250, y), R, (405, y), R, cp, 'IS_A', size=13))
    P.append(carrow((560, y), R, (405, y), R, cp, 'IS_A', size=13))
    P.append(text(405, y + 62, 'one person = up to 4 nodes', 13, color=GREYT, anchor='middle'))
    P.append(cnode(712, y + 8, 46, cp, ['Person', ':Staff', ':Guardian'], size=13.5))
    P.append(text(772, y, 'one node,', 14))
    P.append(text(772, y + 18, 'several labels', 14))
    P.append(text(772, y + 38, '(p:Staff&Guardian)', 13, color=GREYT))
    # O2 ------------------------------------------------------------------------
    y = row_y(1) - 30
    P.append(cnode(238, y, R, cp, ['Student'], size=13.5))
    P.append(cnode(410, y, R + 6, ca, ['Subject', 'Enrolment'], size=12.5))
    P.append(cnode(565, y, R + 4, ca, ['Course', 'Offering'], size=12.5))
    P.append(cnode(410, y + 80, 21, ca, ['Result'], size=11))
    P.append(carrow((238, y), R, (410, y), R + 6, ca, None))
    P.append(text(322, y - 19, 'HAS_SUBJECT_', 11.5, 'bold', ca, 'middle'))
    P.append(text(322, y - 6, 'ENROLMENT', 11.5, 'bold', ca, 'middle'))
    P.append(carrow((410, y), R + 6, (565, y), R + 4, ca, None))
    P.append(text(488, y - 8, 'FOR_', 11.5, 'bold', ca, 'middle'))
    P.append(text(488, y + 22, 'OFFERING', 11.5, 'bold', ca, 'middle'))
    P.append(carrow((410, y), R + 6, (410, y + 80), 21, ca, None))
    P.append(text(420, y + 56, 'HAS_RESULT', 11.5, 'bold', ca))
    y2 = row_y(1)
    P.append(cnode(700, y2, R, cp, ['Student'], size=13.5))
    P.append(cnode(935, y2, R + 4, ca, ['Course', 'Offering'], size=12.5))
    P.append(carrow((700, y2), R, (935, y2), R + 4, ca, 'TOOK', ['{status, grade_letter,', 'competency_outcome, ...}'],
                    lab_off=(0, -44), size=14))
    # O3 ------------------------------------------------------------------------
    y = row_y(2)
    P.append(cnode(262, y, R, cp, ['Person'], size=14))
    P.append(cnode(470, y - 34, 30, cr, ['Phone', 'MOBILE'], size=11.5))
    P.append(cnode(470, y + 36, 30, cr, ['Phone', 'WORK'], size=11.5))
    P.append(carrow((262, y), R, (470, y - 34), 30, cr, 'HAS_PHONE', lab_off=(-6, -10), size=12))
    P.append(carrow((262, y), R, (470, y + 36), 30, cr, 'HAS_PHONE', lab_off=(-6, 22), size=12))
    P.append(text(512, y + 5, 'filter on', 13, color=GREYT))
    P.append(text(512, y + 21, 'type', 13, color=GREYT))
    P.append(cnode(712, y, R + 4, cp, ['Person'], size=14))
    P.append(text(768, y - 16, 'phone_mobile', 14))
    P.append(text(768, y + 3, 'phone_home', 14))
    P.append(text(768, y + 22, 'phone_work', 14))
    P.append(text(875, y + 3, '(at most one', 13, color=GREYT))
    P.append(text(875, y + 20, 'of each type)', 13, color=GREYT))
    # O4 ------------------------------------------------------------------------
    y = row_y(3) - 10
    P.append(cnode(248, y, R, cf, ['Payment'], size=12.5))
    P.append(cnode(405, y, R, cf, ['Invoice'], size=13.5))
    P.append(cnode(562, y, R, cf, ['Invoice', 'Line'], size=12.5))
    P.append(carrow((248, y), R, (405, y), R, cf, 'SETTLES', size=12))
    P.append(carrow((405, y), R, (562, y), R, cf, 'HAS_LINE', size=12))
    P.append(text(405, y + 62, 'balance summed at every query', 13, color=GREYT, anchor='middle'))
    P.append(cnode(712, y + 10, R + 4, cf, ['Invoice'], size=14))
    P.append(text(768, y + 1, '/total_amount', 14, italic=True))
    P.append(text(768, y + 20, '/amount_paid', 14, italic=True))
    P.append(text(768, y + 39, '/balance_owing', 14, italic=True))
    P.append(text(890, y + 20, '(refreshed', 13, color=GREYT))
    P.append(text(890, y + 37, 'by import 7.2)', 13, color=GREYT))
    # O5 ------------------------------------------------------------------------
    y = row_y(4) - 10
    for j, t in enumerate(['2026T2', '2026T3', '2026T4']):
        P.append(cnode(262 + j * 150, y, R, cr, ['Term', t], size=12.5))
    P.append(text(412, y + 62, 'next term = ORDER BY start_date', 13, color=GREYT, anchor='middle'))
    for j, t in enumerate(['2026T2', '2026T3', '2026T4']):
        P.append(cnode(700 + j * 125, y + 8, R - 2, cr, ['Term', t], size=12))
    for j in range(2):
        P.append(carrow((700 + j * 125, y + 8), R - 2, (700 + (j + 1) * 125, y + 8), R - 2, cr, None, dashed=True))
    P.append(text(825, y + 70, '[:NEXT_TERM] chain', 13.5, 'bold', cr, 'middle'))

    H = TOP + ROWH * len(rows) + 6
    svg = svg_doc(W, H, P)
    save('figure3_optimisations', svg, 3)
    print('ok', W, H)

# =========================== FIGURE 6 - Q1 conflict cycle ===========================
def make_figure6():


    PEOPLE, ACAD, GREY = '#2E5A87', '#2F7D4F', '#7a8591'
    RED, GREEN = '#d03b3b', '#0a8a0a'
    P = []
    pri, eth, off1, sub, off2, mee, aar = (95, 140), (95, 388), (390, 270), (620, 270), (620, 92), (860, 92), (860, 320)
    R1, R2 = 70, 62
    P.append(f'<path d="M{pri[0]},{pri[1]} L{eth[0]},{eth[1]} L{off1[0]},{off1[1]} z" fill="{RED}" fill-opacity="0.07" stroke="none"/>')
    P.append(carrow(pri, R1, eth, R2, RED, 'GUARDIAN_OF', ["{'Mother'}"], lab_off=(8, -12), anchor='start', size=14))
    P.append(carrow(eth, R2, off1, R2, RED, 'TOOK', ["{status: 'ENROLLED'}"], lab_off=(14, 28), anchor='middle', size=14))
    P.append(carrow(pri, R1, off1, R2, RED, 'LEADS', None, lab_off=(22, -10), size=14))
    P.append(carrow(off1, R2, sub, R2, GREY, 'OF_SUBJECT', None, lab_off=(0, -8), size=13))
    P.append(carrow(off2, 50, sub, R2, GREY, 'OF_SUBJECT', None, lab_off=(-12, 4), anchor='end', size=13))
    P.append(carrow(mee, R1, off2, 50, GREEN, 'LEADS', None, lab_off=(0, -8), size=14))
    P.append(carrow(mee, R1, aar, R2, GREY, 'GUARDIAN_OF', None, lab_off=(10, 30), anchor='start', size=13))
    P.append(cnode(*pri, R1, PEOPLE, ['Priya Raman', ':Staff:Student', ':Guardian'], size=15))
    P.append(cnode(*eth, R2, PEOPLE, ['Ethan Brady', ':Student'], size=15))
    P.append(cnode(*off1, R2, ACAD, ['SUB-0004', '@RDLD 2026T3'], size=15))
    P.append(cnode(*sub, R2, ACAD, ['SUB-0004', 'Industry', 'Placement'], size=15))
    P.append(cnode(*off2, 50, ACAD, ['SUB-0004', '@CBLT T4'], size=14))
    P.append(cnode(*mee, R1, PEOPLE, ['Meena', 'Chandra', ':Staff:Guardian'], size=15))
    P.append(cnode(*aar, R2, PEOPLE, ['Aarav', 'Chandra', ':Student'], size=15))
    P.append(text(200, 490, 'CONFLICT: the pattern closes on the same node - she would assess her own son;', 15, 'bold', RED))
    P.append(text(200, 510, 'not yet graded, so the assessor can still be changed.', 15, 'bold', RED))
    P.append(text(688, 178, 'ELIGIBLE ASSESSOR', 14.5, 'bold', GREEN))
    P.append(text(688, 197, 'leads SUB-0004, not related', 13.5, color='#56616b'))
    P.append(text(688, 215, 'to Ethan, blue card valid', 13.5, color='#56616b'))
    P.append(text(688, 233, 'past the end of term', 13.5, color='#56616b'))
    P.append(text(975, 410, 'no shared', 13.5, color='#56616b', anchor='end'))
    P.append(text(975, 428, 'class: no', 13.5, color='#56616b', anchor='end'))
    P.append(text(975, 446, 'conflict', 13.5, color='#56616b', anchor='end'))
    svg = svg_doc(985, 525, P)
    save('figure6_q1_conflict', svg, 3)
    print('ok')

# =========================== A2 revised UML ===========================
def make_uml():


    F = {k: ImageFont.truetype(font_path(f), 100) for k, f in
         (('r', 'Regular'), ('b', 'Bold'), ('i', 'Italic'), ('bi', 'BoldItalic'))}


    def tw(s, size=12, style='r'):
        return F[style].getlength(s) * size / 100


    INK, INK2, LINE = '#1d2329', '#56616b', '#3a4550'
    DOM = {'people': ('#2E5A87', '#DCE6F2'), 'academic': ('#2F7D4F', '#DCEFE3'), 'placement': ('#B26A1B', '#F6E6D3'),
           'finance': ('#8E3B46', '#F2DDE0'), 'ref': ('#56616B', '#E3E6EA'), 'service': ('#5E4B8B', '#E9E4F3')}
    ROW, PAD, FS = 16, 8, 12
    P = []          # svg parts
    BOXES = {}
    SEGS = []       # (p, q, owner-a, owner-b) for the crossing check
    LABELS = []     # label rectangles for overlap check


    class C:
        def __init__(self, key, name, x, y, dom, attrs=(), ops=(), stereo=None, abstract=False):
            self.key, self.name, self.x, self.y, self.dom = key, name, x, y, dom
            self.attrs, self.ops, self.stereo, self.abstract = list(attrs), list(ops), stereo, abstract
            w = tw(name, 13, 'bi' if abstract else 'b') + 2 * PAD
            if stereo:
                w = max(w, tw(stereo, 11, 'r') + 2 * PAD)
            for a in self.attrs + self.ops:
                w = max(w, tw(a, FS) + 2 * PAD)
            self.w = math.ceil(w / 2) * 2
            self.hh = 24 + (14 if stereo else 0)
            self.ha = (len(self.attrs) * ROW + 6) if self.attrs else 8
            self.ho = (len(self.ops) * ROW + 6) if self.ops else 8
            self.h = self.hh + self.ha + self.ho
            BOXES[key] = self

        @property
        def r(self): return self.x + self.w

        @property
        def b(self): return self.y + self.h

        @property
        def cx(self): return self.x + self.w / 2

        @property
        def cy(self): return self.y + self.h / 2

        def svg(self):
            st, fill = DOM[self.dom]
            x, y, w = self.x, self.y, self.w
            o = [f'<rect x="{x}" y="{y}" width="{w}" height="{self.h}" fill="white" stroke="{st}" stroke-width="1.5"/>',
                 f'<rect x="{x}" y="{y}" width="{w}" height="{self.hh}" fill="{fill}" stroke="{st}" stroke-width="1.5"/>']
            ty = y + 17
            if self.stereo:
                o.append(f'<text x="{x + w / 2}" y="{ty}" font-size="11" fill="{INK}" text-anchor="middle">'
                         f'{html.escape(self.stereo)}</text>')
                ty += 14
            style = ' font-style="italic"' if self.abstract else ''
            o.append(f'<text x="{x + w / 2}" y="{ty}" font-size="13" font-weight="bold" fill="{INK}" text-anchor="middle"'
                     f'{style}>{html.escape(self.name)}</text>')
            yy = y + self.hh
            for i, a in enumerate(self.attrs):
                o.append(f'<text x="{x + PAD}" y="{yy + 15 + i * ROW}" font-size="{FS}" fill="{INK}">{html.escape(a)}</text>')
            yy += self.ha
            o.append(f'<line x1="{x}" y1="{yy}" x2="{x + w}" y2="{yy}" stroke="{st}" stroke-width="1"/>')
            for i, a in enumerate(self.ops):
                o.append(f'<text x="{x + PAD}" y="{yy + 15 + i * ROW}" font-size="{FS}" fill="{INK}">{html.escape(a)}</text>')
            return '\n'.join(o)


    # ---------------------------------------------------------------------------------------------- drawing helpers
    def poly(pts, dashed=False, color=LINE, width=1.3, owners=('', '')):
        d = 'M' + ' L'.join(f'{x:.1f},{y:.1f}' for x, y in pts)
        dash = ' stroke-dasharray="6,4"' if dashed else ''
        P.append(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}"{dash}/>')
        for p, q in zip(pts, pts[1:]):
            SEGS.append((p, q, owners))


    def _dir(p, q):
        L = math.hypot(q[0] - p[0], q[1] - p[1])
        return (q[0] - p[0]) / L, (q[1] - p[1]) / L


    def diamond(at, frm, filled):
        """UML aggregation/composition diamond with its tip at `at`, lying along the segment towards `frm`."""
        ux, uy = _dir(at, frm)
        L, W = 18, 7
        m = (at[0] + ux * L / 2, at[1] + uy * L / 2)
        e = (at[0] + ux * L, at[1] + uy * L)
        s1 = (m[0] - uy * W, m[1] + ux * W)
        s2 = (m[0] + uy * W, m[1] - ux * W)
        P.append(f'<path d="M{at[0]:.1f},{at[1]:.1f} L{s1[0]:.1f},{s1[1]:.1f} L{e[0]:.1f},{e[1]:.1f} '
                 f'L{s2[0]:.1f},{s2[1]:.1f} z" fill="{LINE if filled else "white"}" stroke="{LINE}" stroke-width="1.3"/>')
        return e


    def triangle(at, frm):
        """hollow generalisation / realisation triangle, tip at `at`."""
        ux, uy = _dir(at, frm)
        L, W = 15, 9
        b = (at[0] + ux * L, at[1] + uy * L)
        s1 = (b[0] - uy * W, b[1] + ux * W)
        s2 = (b[0] + uy * W, b[1] - ux * W)
        P.append(f'<path d="M{at[0]:.1f},{at[1]:.1f} L{s1[0]:.1f},{s1[1]:.1f} L{s2[0]:.1f},{s2[1]:.1f} z" '
                 f'fill="white" stroke="{LINE}" stroke-width="1.3"/>')
        return b


    def open_arrow(at, frm, color=LINE):
        ux, uy = _dir(at, frm)
        L, W = 11, 5.5
        b = (at[0] + ux * L, at[1] + uy * L)
        s1 = (b[0] - uy * W, b[1] + ux * W)
        s2 = (b[0] + uy * W, b[1] - ux * W)
        P.append(f'<path d="M{s1[0]:.1f},{s1[1]:.1f} L{at[0]:.1f},{at[1]:.1f} L{s2[0]:.1f},{s2[1]:.1f}" fill="none" '
                 f'stroke="{color}" stroke-width="1.3"/>')


    def label(x, y, s, size=11.5, anchor='start', italic=False, bold=False, color=INK, check=True):
        st = (' font-style="italic"' if italic else '') + (' font-weight="bold"' if bold else '')
        P.append(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{color}" text-anchor="{anchor}"{st} '
                 f'paint-order="stroke" stroke="white" stroke-width="3" stroke-linejoin="round">{html.escape(s)}</text>')
        w = tw(s, size, 'bi' if (italic and bold) else 'i' if italic else 'b' if bold else 'r')
        x0 = x - (w if anchor == 'end' else w / 2 if anchor == 'middle' else 0)
        if check:
            LABELS.append((s, (x0, y - size * 0.8, x0 + w, y + size * 0.25)))


    def mult(x, y, s, anchor='start'):
        label(x, y, s, 11.5, anchor)


    def name(x, y, s, arrow=None, anchor='middle'):
        """association name in italics with an optional reading-direction triangle (UML 2)."""
        t = s + {'r': ' ▶', 'l': '', 'u': ' ▲', 'd': ' ▼', None: ''}[arrow]
        if arrow == 'l':
            t = '◀ ' + s
        label(x, y, t, 11.5, anchor, italic=True, color=INK2)


    def lollipop(cls, side, at, text, text_pos):
        """provided-interface (ball) notation: the class realises «interface» AccountHolder."""
        x, y = at
        L = 26
        if side == 'l':
            end = (x - L, y)
        elif side == 'r':
            end = (x + L, y)
        elif side == 'b':
            end = (x, y + L)
        else:
            end = (x, y - L)
        ux, uy = _dir((x, y), end)
        c = (end[0] + ux * 7, end[1] + uy * 7)
        poly([(x, y), end], owners=(cls, 'lollipop'))
        P.append(f'<circle cx="{c[0]:.1f}" cy="{c[1]:.1f}" r="7" fill="white" stroke="{LINE}" stroke-width="1.4"/>')
        label(text_pos[0], text_pos[1], text, 11, 'middle', italic=False, color=INK2)


    def note(x, y, w, lines, size=11):
        h = 12 + len(lines) * (size + 4)
        P.append(f'<path d="M{x},{y} L{x + w - 12},{y} L{x + w},{y + 12} L{x + w},{y + h} L{x},{y + h} z" '
                 f'fill="#FFFBEA" stroke="#B8A55C" stroke-width="1.1"/>'
                 f'<path d="M{x + w - 12},{y} L{x + w - 12},{y + 12} L{x + w},{y + 12}" fill="none" stroke="#B8A55C" stroke-width="1.1"/>')
        for i, (t, bold) in enumerate(lines):
            t = t.replace('    ', '\u00a0' * 6, 1) if t.startswith('    ') else t
            fw = ' font-weight="bold"' if bold else ''
            P.append(f'<text x="{x + 8}" y="{y + 16 + i * (size + 4)}" font-size="{size}" fill="{INK}"{fw}>'
                     f'{html.escape(t)}</text>')
        BOXES['note_' + str(len(BOXES))] = type('N', (), dict(x=x, y=y, w=w, h=h, r=x + w, b=y + h, key='note'))()
        return h


    # ---------------------------------------------------------------------------------------------- classes
    FROZ = ' {frozen}'
    person = C('Person', 'Person', 810, 70, 'people',
               ['- personId: Integer' + FROZ, '- givenName: String', '- familyName: String', '- preferredName: String [0..1]',
                '- dateOfBirth: Date' + FROZ, '- email: String', '- address: AddressDomain', '- phoneNumber: String [0..*]',
                '- /age: Integer'],
               ['+ calculateAge(): Integer', '+ getPersonId(): Integer', '...'], abstract=False)
    guardian = C('Guardian', 'Guardian', 380, 380, 'people', ['- preferredContact: String'],
                 ['+ getPreferredContact(): String'])
    student = C('Student', 'Student', 800, 380, 'people',
                ['- studentNo: String' + FROZ, '- usi: String' + FROZ, '- yearLevel: Integer', '- commencedDate: Date'],
                ['+ isMinor(): Boolean', '+ countCompletedUnits(): Integer'])
    staff = C('Staff', 'Staff', 1300, 380, 'people',
              ['- staffNo: String' + FROZ, '- positionTitle: String', '- employmentType: String', '- blueCardExpiry: Date'],
              ['+ isBlueCardValid(on: Date): Boolean'])
    guardianship = C('Guardianship', 'Guardianship', 590, 468, 'people',
                     ['- relationshipType: String', '- isPrimaryContact: Boolean'], ['+ getRelationshipType(): String'])
    # finance
    ah = C('AccountHolder', 'AccountHolder', 40, 580, 'finance', [], ['+ holderName(): String', '+ billingEmail(): String'],
           stereo='«interface»')
    ba = C('BillingAccount', 'BillingAccount', 40, 740, 'finance',
           ['- accountNo: String' + FROZ, '- accountOpened: Date', '- accountStatus: String'], ['+ isActive(): Boolean'])
    invoice = C('Invoice', 'Invoice', 320, 700, 'finance',
                ['- invoiceNo: String' + FROZ, '- issueDate: Date', '- dueDate: Date', '- invoiceStatus: String',
                 '- /totalAmount: Decimal'],
                ['+ calculateBalance(): Decimal', '+ isOverdue(on: Date): Boolean'])
    iline = C('InvoiceLine', 'InvoiceLine', 307, 950, 'finance', ['- description: String', '- lineAmount: Decimal'],
              ['+ getLineAmount(): Decimal'])
    payment = C('Payment', 'Payment', 540, 950, 'finance',
                ['- paymentId: String' + FROZ, '- paidDate: Date', '- amountPaid: Decimal', '- paymentMethod: String'],
                ['+ getAmountPaid(): Decimal'])
    # placement
    he = C('HostEmployer', 'HostEmployer', 320, 1170, 'placement',
           ['- employerAbn: String' + FROZ, '- employerName: String', '- industrySector: String', '- contactEmail: String'])
    placement = C('Placement', 'Placement', 607, 1272, 'placement',
                  ['- startDate: Date', '- endDate: Date [0..1]', '- hoursPerWeek: Integer'],
                  ['+ isCovered(on: Date): Boolean'])
    pa = C('PlacementAgreement', 'PlacementAgreement', 300, 1400, 'placement',
           ['- agreementId: String' + FROZ, '- signedDate: Date', '- expiryDate: Date', '- insurancePolicyNo: String'],
           ['+ isValid(on: Date): Boolean'])
    # academic
    program = C('Program', 'Program', 870, 1330, 'academic',
                ['- programCode: String' + FROZ, '- programName: String', '- aqfLevel: Integer', '- durationTerms: Integer'],
                ['+ coreSubjects(): Subject [*]'])
    pgs = C('ProgramSubject', 'ProgramSubject', 1160, 1440, 'academic', ['- isCore: Boolean', '- sequenceNo: Integer'])
    se = C('SubjectEnrolment', 'SubjectEnrolment', 1040, 530, 'academic', ['- enrolledOn: Date', '- status: String'],
           ['+ isComplete(): Boolean'])
    result = C('Result', 'Result', 1024, 680, 'academic',
               ['- resultType: String', '- gradeLetter: String [0..1]', '- competencyOutcome: String [0..1]',
                '- awardedDate: Date'], ['+ isPass(): Boolean'])
    cr = C('ComplianceReporter', 'ComplianceReporter', 996, 850, 'service', ['- reportPeriod: String'],
           ['+ generateQCAAExtract(term: Term): File', '+ generateASQAExtract(term: Term): File'])
    enrol = C('Enrolment', 'Enrolment', 1040, 1000, 'academic',
              ['- enrolmentDate: Date', '- enrolmentStatus: String', '- fundingSource: String'], ['+ isActive(): Boolean'])
    qual = C('Qualification', 'Qualification', 1040, 1160, 'academic',
             ['- qualificationId: String' + FROZ, '- qualificationName: String', '- certificateNo: String' + FROZ,
              '- awardedDate: Date'])
    campus = C('Campus', 'Campus', 1270, 900, 'ref',
               ['- campusCode: String' + FROZ, '- campusName: String', '- suburb: String', '- state: String',
                '- postcode: String', '- openedDate: Date'], ['+ activeStudentCount(): Integer'])
    co = C('CourseOffering', 'CourseOffering', 1400, 600, 'academic', ['- deliveryMode: String', '- maxCapacity: Integer'],
           ['+ remainingPlaces(): Integer', '+ enrolledCount(): Integer'])
    term = C('Term', 'Term', 1600, 740, 'ref',
             ['- termCode: String' + FROZ, '- academicYear: Integer', '- termNumber: Integer', '- startDate: Date',
              '- endDate: Date'], ['+ next(): Term [0..1]'])
    subject = C('Subject', 'Subject', 1395, 1330, 'academic',
                ['- subjectCode: String' + FROZ, '- subjectTitle: String', '- nominalHours: Integer'],
                ['+ allPrerequisites(): Subject [*]'], abstract=True)
    qcaa = C('QCAASubject', 'QCAASubject', 1330, 1512, 'academic', ['- syllabusYear: Integer', '- subjectCategory: String'])
    vet = C('VETUnit', 'VETUnit', 1510, 1512, 'academic', ['- uocCode: String' + FROZ, '- trainingPackageCode: String'])

    # ---------------------------------------------------------------------------------------------- relationships
    # generalisation PERSON {complete, overlapping}
    yb = 340
    tri_y = person.b
    tb = triangle((person.cx, tri_y), (person.cx, tri_y + 20))
    poly([tb, (person.cx, yb)], owners=('Person', 'gen'))
    poly([(guardian.cx, yb), (staff.cx, yb)], owners=('gen', 'gen'))
    for k in (guardian, student, staff):
        poly([(k.cx, yb), (k.cx, k.y)], owners=('gen', k.key))
    label(person.cx + 10, yb - 12, '{complete, overlapping}', 11.5, 'start', italic=False, color=INK2)

    # guardianOf (association class Guardianship)
    yg = guardian.y + 30
    poly([(guardian.r, yg), (student.x, yg)], owners=('Guardian', 'Student'))
    mult(guardian.r + 6, yg - 6, '*')
    mult(student.x - 6, yg - 6, '1..*', 'end')
    name((guardian.r + student.x) / 2, yg - 8, 'guardianOf', 'r')
    xm = guardianship.cx
    poly([(xm, yg), (xm, guardianship.y)], dashed=True, owners=('assoc', 'Guardianship'))

    # supervises (reflexive, Staff)
    sx0, sy0, sy1 = staff.r, staff.y + 36, staff.y + 88
    poly([(sx0, sy0), (sx0 + 44, sy0), (sx0 + 44, sy1), (sx0, sy1)], owners=('Staff', 'Staff'))
    mult(sx0 + 5, sy0 - 5, '0..1')
    mult(sx0 + 5, sy1 + 14, '*')
    name(sx0 + 50, (sy0 + sy1) / 2 + 4, 'supervises', 'd', 'start')

    # lollipops: Student, Guardian, HostEmployer realise «interface» AccountHolder
    lollipop('Guardian', 'l', (guardian.x, guardian.y + 30), 'AccountHolder', (guardian.x - 40, guardian.y + 8))
    lollipop('Student', 'r', (student.r, student.y + 28), 'AccountHolder', (student.r + 40, student.y + 8))
    lollipop('HostEmployer', 'l', (he.x, he.y + 34), 'AccountHolder', (he.x - 40, he.y + 12))

    # heldBy: BillingAccount -> AccountHolder (exactly one holder: the category rule)
    xh = ah.cx
    poly([(xh, ba.y), (xh, ah.b)], owners=('BillingAccount', 'AccountHolder'))
    open_arrow((xh, ah.b), (xh, ba.y))
    mult(xh + 7, ah.b + 16, '1')
    mult(xh + 7, ba.y - 6, '*')
    name(xh - 8, (ah.b + ba.y) / 2 + 4, 'heldBy', None, 'end')

    # billedTo: BillingAccount 1 -- * Invoice
    yi = ba.y + 40
    poly([(ba.r, yi), (invoice.x, yi)], owners=('BillingAccount', 'Invoice'))
    mult(ba.r + 6, yi - 6, '1')
    mult(invoice.x - 6, yi - 6, '*', 'end')
    name((ba.r + invoice.x) / 2, yi + 16, 'billedTo')

    # raisedFor: Student 1 -- * Invoice
    xr0 = student.x + 30
    yr = 640
    xr1 = invoice.x + 100
    poly([(xr0, student.b), (xr0, yr), (xr1, yr), (xr1, invoice.y)], owners=('Student', 'Invoice'))
    mult(xr0 + 6, student.b + 16, '1')
    mult(xr1 + 6, invoice.y - 6, '*')
    name((xr0 + xr1) / 2, yr - 7, 'raisedFor', 'r')

    # qualified composition Invoice [lineNo] ◆ -- 0..1 InvoiceLine  (diamond at the WHOLE end = Invoice)
    qx0, qw, qh = invoice.x + 14, 112, 20
    P.append(f'<rect x="{qx0}" y="{invoice.b}" width="{qw}" height="{qh}" fill="white" stroke="{DOM["finance"][0]}" stroke-width="1.3"/>'
             f'<text x="{qx0 + qw / 2}" y="{invoice.b + 14}" font-size="11.5" fill="{INK}" text-anchor="middle">lineNo: Integer</text>')
    BOXES['qualifier'] = type('Q', (), dict(x=qx0, y=invoice.b, w=qw, h=qh, r=qx0 + qw, b=invoice.b + qh, key='qualifier'))()
    xq = qx0 + qw / 2
    dtip = (xq, invoice.b + qh)
    de = diamond(dtip, (xq, iline.y), True)
    poly([de, (xq, iline.y)], owners=('qualifier', 'InvoiceLine'))
    mult(xq + 7, iline.y - 6, '0..1')
    name(xq + 8, (de[1] + iline.y) / 2 + 4, 'consistsOf', None, 'start')

    # settledBy: Invoice 1 --> * Payment (navigable one way)
    xs = payment.x + 60
    ys = invoice.y + 104
    poly([(invoice.r, ys), (xs, ys), (xs, payment.y)], owners=('Invoice', 'Payment'))
    open_arrow((xs, payment.y), (xs, ys))
    mult(invoice.r + 6, ys - 6, '1')
    mult(xs + 9, payment.y - 6, '*')
    name(xs + 8, (ys + payment.y) / 2 + 4, 'settledBy', None, 'start')

    # placedWith: Student * -- * HostEmployer (association class Placement)
    xp = student.x + 100
    yp = he.y + 34
    poly([(xp, student.b), (xp, yp), (he.r, yp)], owners=('Student', 'HostEmployer'))
    mult(xp + 6, student.b + 16, '*')
    mult(he.r + 6, yp - 6, '*')
    name((he.r + xp) / 2 - 10, yp - 8, 'placedWith', 'l')
    xpm = placement.x + 90
    poly([(xpm, yp), (xpm, placement.y)], dashed=True, owners=('assoc', 'Placement'))

    # governedBy: Placement * -- 1 PlacementAgreement
    yga = pa.y + 40
    poly([(placement.x + 40, placement.b), (placement.x + 40, yga), (pa.r, yga)], owners=('Placement', 'PlacementAgreement'))
    mult(placement.x + 46, placement.b + 16, '*')
    mult(pa.r + 6, yga - 6, '1')
    name(pa.r + 70, yga + 17, 'governedBy', None, 'middle')

    # enrolledIn: Student * -- * Program (association class Enrolment)
    xe = student.x + 160
    poly([(xe, student.b), (xe, program.y)], owners=('Student', 'Program'))
    mult(xe + 6, student.b + 16, '1..*')
    mult(xe + 6, program.y - 6, '*')
    name(xe - 8, program.y - 26, 'enrolledIn', 'd', 'end')
    ye = enrol.y + 40
    poly([(xe, ye), (enrol.x, ye)], dashed=True, owners=('assoc', 'Enrolment'))

    # awarded: Enrolment 1 --> 0..1 Qualification {addOnly}
    xa = enrol.x + 60
    poly([(xa, enrol.b), (xa, qual.y)], owners=('Enrolment', 'Qualification'))
    open_arrow((xa, qual.y), (xa, enrol.b))
    mult(xa + 8, qual.y - 6, '0..1 {addOnly}')
    mult(xa + 8, enrol.b + 15, '1')
    name(xa - 8, (enrol.b + qual.y) / 2 + 4, 'awarded', None, 'end')

    # at: Enrolment * -- 1 Campus
    yc = enrol.y + 30
    poly([(enrol.r, yc), (campus.x, yc)], owners=('Enrolment', 'Campus'))
    mult(enrol.r + 6, yc - 6, '*')
    mult(campus.x - 6, yc - 6, '1', 'end')
    name((enrol.r + campus.x) / 2, yc + 17, 'at')

    # takes: Student * -- * CourseOffering (association class SubjectEnrolment)
    yt0 = student.y + 70
    xt = 1230
    yt1 = co.y + 40
    poly([(student.r, yt0), (xt, yt0), (xt, yt1), (co.x, yt1)], owners=('Student', 'CourseOffering'))
    mult(student.r + 6, yt0 + 16, '*')
    mult(co.x - 6, yt1 - 6, '*', 'end')
    name((student.r + xt) / 2 + 4, yt0 - 7, 'takes', 'r')
    yse = se.y + 30
    poly([(se.r, yse), (xt, yse)], dashed=True, owners=('SubjectEnrolment', 'assoc'))

    # result: SubjectEnrolment ◆ 1 -- 0..1 Result {addOnly}
    xres = se.x + 70
    de2 = diamond((xres, se.b), (xres, result.y), True)
    poly([de2, (xres, result.y)], owners=('SubjectEnrolment', 'Result'))
    mult(xres + 8, result.y - 6, '0..1 {addOnly}')

    # «use» dependencies of ComplianceReporter
    for tgt, xx in ((result, cr.x + 70), (enrol, cr.x + 70)):
        if tgt is result:
            a, b = (xx, cr.y), (xx, result.b)
        else:
            a, b = (xx, cr.b), (xx, enrol.y)
        poly([a, b], dashed=True, owners=('ComplianceReporter', tgt.key))
        open_arrow(b, a)
        label(xx + 8, (a[1] + b[1]) / 2 + 4, '«use»', 11, 'start', color=INK2)

    # leads: Staff 1 -- * CourseOffering
    xl = co.x + 40
    poly([(xl, staff.b), (xl, co.y)], owners=('Staff', 'CourseOffering'))
    mult(xl + 7, staff.b + 16, '1')
    mult(xl + 7, co.y - 6, '*')
    name(xl - 8, (staff.b + co.y) / 2 + 4, 'leads', 'd', 'end')

    # ternary association "scheduled" (Subject x Campus x Term) with association class CourseOffering
    dx, dy = co.cx, 800
    DW, DH = 26, 18
    P.append(f'<path d="M{dx},{dy - DH} L{dx + DW},{dy} L{dx},{dy + DH} L{dx - DW},{dy} z" fill="white" stroke="{LINE}" stroke-width="1.4"/>')
    BOXES['ternary'] = type('T', (), dict(x=dx - DW, y=dy - DH, w=2 * DW, h=2 * DH, r=dx + DW, b=dy + DH, key='ternary'))()
    poly([(dx, co.b), (dx, dy - DH)], dashed=True, owners=('CourseOffering', 'ternary'))
    poly([(dx + DW, dy), (term.x, dy)], owners=('ternary', 'Term'))
    mult(term.x - 6, dy - 6, '*', 'end')
    xcamp = campus.x + 90
    poly([(dx - DW, dy), (xcamp, dy), (xcamp, campus.y)], owners=('ternary', 'Campus'))
    mult(xcamp + 7, campus.y - 6, '*')
    poly([(dx, dy + DH), (dx, subject.y)], owners=('ternary', 'Subject'))
    mult(dx + 7, subject.y - 6, '*')
    label(dx + DW + 10, dy + 18, 'scheduled', 11.5, 'start', italic=True, color=INK2)

    # comprises: Program ◇ 1..* -- 1..* Subject (shared aggregation, association class ProgramSubject)
    yco = program.y + 40
    de3 = diamond((program.r, yco), (subject.x, yco), False)
    poly([de3, (subject.x, yco)], owners=('Program', 'Subject'))
    mult(program.r + 22, yco - 7, '1..*')
    mult(subject.x - 6, yco - 6, '1..*', 'end')
    name(program.r + 80, yco + 17, 'comprises')
    poly([(pgs.cx, yco), (pgs.cx, pgs.y)], dashed=True, owners=('assoc', 'ProgramSubject'))

    # prerequisiteOf (reflexive, Subject)
    px0, py0, py1 = subject.r, subject.y + 30, subject.y + 76
    poly([(px0, py0), (px0 + 42, py0), (px0 + 42, py1), (px0, py1)], owners=('Subject', 'Subject'))
    mult(px0 + 5, py0 - 5, '*')
    mult(px0 + 5, py1 + 14, '*')
    label(px0 + 48, (py0 + py1) / 2 + 4, 'prerequisiteOf', 11.5, 'start', italic=True, color=INK2)

    # generalisation SUBJECT {complete, disjoint}
    yb2 = subject.b + 42
    tb2 = triangle((subject.cx, subject.b), (subject.cx, subject.b + 20))
    poly([tb2, (subject.cx, yb2)], owners=('Subject', 'gen2'))
    poly([(qcaa.cx, yb2), (vet.cx, yb2)], owners=('gen2', 'gen2'))
    for k in (qcaa, vet):
        poly([(k.cx, yb2), (k.cx, k.y)], owners=('gen2', k.key))
    label(subject.cx + 10, yb2 - 10, '{complete, disjoint}', 11.5, 'start', color=INK2)

    # ---------------------------------------------------------------------------------------------- notes
    note(40, 380, 240, [('Category (union type)', True), ('Each BillingAccount has exactly', False),
                         ('one holder: a Student, Guardian', False), ('or HostEmployer, all of which', False),
                         ('realise «interface» AccountHolder.', False)])
    note(40, 890, 240, [('Enforced in SQLite by UNIQUE', False), ('account_no indexes + 6 triggers;', False),
                         ('in Neo4j by a uniqueness', False), ('constraint on HOLDS_ACCOUNT', False),
                         ('.account_no (import.txt s.1).', False)])
    note(1060, 70, 700, [('Revised for Assessment 4 (Assessment 2 feedback)', True),
                         ('1  Academic classes added: Program, ProgramSubject, Subject {abstract}, QCAASubject, VETUnit,', False),
                         ('    Term, Enrolment, Result, Qualification; placement classes added: HostEmployer,', False),
                         ('    Placement, PlacementAgreement.', False),
                         ('2  Composition corrected: the filled diamond sits at the Invoice (whole) end.', False),
                         ('3  Billing-account category modelled through «interface» AccountHolder (exactly one holder).', False),
                         ('4  phoneNumber is [0..*] (20 of the 42 people have no phone); staffedBy removed \u2013 not in the', False),
                         ('    schema: a trainer\'s campuses follow from the offerings they lead. Shared aggregation', False),
                         ('    is now Program ◇ Subject: a subject exists independently and is shared by programs.', False),
                         ('Associations without an arrowhead are bidirectional; ▶ gives the reading direction of a name.', False)],
         size=12)
    label(40, 44, 'The Industry School – UML class diagram (Assessment 2, revised)', 20, 'start', bold=True, check=False)

    W, H = 1800, 1620
    # ---------------------------------------------------------------------------------------------- checks
    def rect_hits_seg(r, p, q, pad=0.5):
        x0, y0, x1, y1 = r.x + pad, r.y + pad, r.r - pad, r.b - pad
        if abs(p[0] - q[0]) < 1e-6:
            x = p[0]
            ya, yb_ = sorted((p[1], q[1]))
            return x0 < x < x1 and ya < y1 and yb_ > y0
        y = p[1]
        xa, xb = sorted((p[0], q[0]))
        return y0 < y < y1 and xa < x1 and xb > x0


    problems = []
    keys = list(BOXES)
    for i in range(len(keys)):
        for j in range(i + 1, len(keys)):
            a, b = BOXES[keys[i]], BOXES[keys[j]]
            if a.x < b.r and b.x < a.r and a.y < b.b and b.y < a.b:
                problems.append(f'box overlap {keys[i]} / {keys[j]}')
    for p, q, own in SEGS:
        for k, bx in BOXES.items():
            if rect_hits_seg(bx, p, q):
                problems.append(f'segment {own} {p}->{q} passes through {k}')
    for s, (x0, y0, x1, y1) in LABELS:
        for k, bx in BOXES.items():
            if x0 < bx.r and bx.x < x1 and y0 < bx.b and bx.y < y1:
                problems.append(f'label "{s}" overlaps {k}')
        if x1 > W - 4 or y1 > H - 4:
            problems.append(f'label "{s}" outside canvas')
    for k, bx in BOXES.items():
        if bx.r > W - 10 or bx.b > H - 10:
            problems.append(f'box {k} outside canvas ({bx.r:.0f}, {bx.b:.0f})')
    # segment crossings (orthogonal segments only)
    segs = [(p, q, o) for p, q, o in SEGS if abs(p[0] - q[0]) < 1e-6 or abs(p[1] - q[1]) < 1e-6]
    for i in range(len(segs)):
        for j in range(i + 1, len(segs)):
            (p1, q1, o1), (p2, q2, o2) = segs[i], segs[j]
            v1 = abs(p1[0] - q1[0]) < 1e-6
            v2 = abs(p2[0] - q2[0]) < 1e-6
            if v1 == v2:
                continue
            (vp, vq), (hp, hq) = ((p1, q1), (p2, q2)) if v1 else ((p2, q2), (p1, q1))
            x = vp[0]; y = hp[1]
            ya, yb_ = sorted((vp[1], vq[1])); xa, xb = sorted((hp[0], hq[0]))
            if xa + 0.5 < x < xb - 0.5 and ya + 0.5 < y < yb_ - 0.5:
                problems.append(f'crossing {o1} x {o2} at ({x:.0f},{y:.0f})')

    parts = P[:]
    body = [b.svg() for b in BOXES.values() if hasattr(b, 'svg')]
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}px" height="{H}px" viewBox="0 0 {W} {H}" '
           f'font-family="Liberation Sans, Arial, Helvetica, sans-serif"><rect width="{W}" height="{H}" fill="white"/>'
           + '\n'.join(body) + '\n' + '\n'.join(parts) + '</svg>')
    save('A2_revised_UML', svg, 2)
    print('classifiers:', sum(1 for b in BOXES.values() if hasattr(b, 'svg')))
    print('\n'.join(problems) if problems else 'layout checks: OK')


if True:  # run everything
    for make in (make_figure1, make_figure2, make_figure3, make_figure6, make_uml):
        make()
    print('Done - all files are in the folder:', os.path.abspath(OUT))
