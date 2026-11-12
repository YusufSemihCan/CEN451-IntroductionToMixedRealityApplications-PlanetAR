"""Builds docs/PlanetsAR_StudyGuide.pdf – a self-study guide to the Planets AR project.

Run from anywhere (needs:  pip install reportlab):
    python docs/tools/make_pdf.py

How it works (explained in the guide, section 10):
  * reportlab "platypus" lays out a list of *flowables* (Paragraph, Table, Image, Spacer…) called the story.
  * Styles (ParagraphStyle) define fonts, sizes and colours.
  * Diagrams are reportlab.graphics Drawings made of Rect, Line, String and Polygon shapes.
"""
import math
import os

from reportlab.graphics.shapes import Drawing, Line, Polygon, Rect, String
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.pdfmetrics import registerFontFamily
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (Image, KeepTogether, PageBreak, Paragraph, Preformatted,
                                SimpleDocTemplate, Spacer, Table, TableStyle)

# ------------------------------------------------------------------ paths
HERE = os.path.dirname(os.path.abspath(__file__))          # docs/tools
DOCS = os.path.dirname(HERE)                               # docs
PROJECT = os.path.dirname(DOCS)                            # repository root
IMAGES = os.path.join(DOCS, "images")
OUT = os.path.join(DOCS, "PlanetsAR_StudyGuide.pdf")

AUTHOR = "Yusuf Semih Can"
STUDENT_NO = "2022555475"

# ------------------------------------------------------------------ fonts
# Segoe UI (Windows) has the symbols we use (ω, π, →, ≈, ², …). Built-in Helvetica does not.
FONT_DIR = r"C:\Windows\Fonts"
pdfmetrics.registerFont(TTFont("UI", os.path.join(FONT_DIR, "segoeui.ttf")))
pdfmetrics.registerFont(TTFont("UI-B", os.path.join(FONT_DIR, "segoeuib.ttf")))
pdfmetrics.registerFont(TTFont("UI-I", os.path.join(FONT_DIR, "segoeuii.ttf")))
pdfmetrics.registerFont(TTFont("UI-SB", os.path.join(FONT_DIR, "seguisb.ttf")))
pdfmetrics.registerFont(TTFont("Mono", os.path.join(FONT_DIR, "consola.ttf")))
registerFontFamily("UI", normal="UI", bold="UI-B", italic="UI-I", boldItalic="UI-B")

INK = colors.HexColor("#14213D")
ACCENT = colors.HexColor("#0E7C86")
SOFT = colors.HexColor("#E8F3F4")
MUTED = colors.HexColor("#5B6475")
LINE = colors.HexColor("#C9D3DD")
NOTE_BG = colors.HexColor("#FFF7E6")
NOTE_BORDER = colors.HexColor("#E0A23B")

ss = {
    "title": ParagraphStyle("title", fontName="UI-B", fontSize=32, leading=38, textColor=INK, alignment=TA_CENTER),
    "subtitle": ParagraphStyle("subtitle", fontName="UI", fontSize=13.5, leading=19, textColor=MUTED, alignment=TA_CENTER),
    "h1": ParagraphStyle("h1", fontName="UI-B", fontSize=17, leading=22, textColor=INK, spaceBefore=12, spaceAfter=6, keepWithNext=1),
    "h2": ParagraphStyle("h2", fontName="UI-SB", fontSize=12.5, leading=17, textColor=ACCENT, spaceBefore=8, spaceAfter=3, keepWithNext=1),
    "h3": ParagraphStyle("h3", fontName="UI-SB", fontSize=10.5, leading=14, textColor=INK, spaceBefore=5, spaceAfter=2, keepWithNext=1),
    "body": ParagraphStyle("body", fontName="UI", fontSize=10, leading=14.5, textColor=INK, spaceAfter=5),
    "bullet": ParagraphStyle("bullet", fontName="UI", fontSize=10, leading=14, textColor=INK, leftIndent=12, bulletIndent=2, spaceAfter=2),
    "caption": ParagraphStyle("caption", fontName="UI-I", fontSize=8.5, leading=11, textColor=MUTED, alignment=TA_CENTER, spaceAfter=8),
    "cell": ParagraphStyle("cell", fontName="UI", fontSize=8.6, leading=11.2, textColor=INK),
    "cellmono": ParagraphStyle("cellmono", fontName="Mono", fontSize=8.0, leading=10.6, textColor=INK),
    "cellb": ParagraphStyle("cellb", fontName="UI-SB", fontSize=8.6, leading=11.2, textColor=colors.white),
    "code": ParagraphStyle("code", fontName="Mono", fontSize=7.9, leading=10.3, textColor=INK, backColor=SOFT,
                           borderPadding=(6, 6, 6, 6), leftIndent=6, rightIndent=6, spaceBefore=4, spaceAfter=10),
    "eq": ParagraphStyle("eq", fontName="Mono", fontSize=9.5, leading=13, textColor=INK, alignment=TA_CENTER, spaceBefore=2, spaceAfter=6),
    "note": ParagraphStyle("note", fontName="UI", fontSize=9.5, leading=13.5, textColor=INK, backColor=NOTE_BG,
                           borderColor=NOTE_BORDER, borderWidth=0.8, borderPadding=(6, 7, 6, 7), leftIndent=7, rightIndent=7,
                           spaceBefore=6, spaceAfter=10),
}


# ------------------------------------------------------------------ helpers

def P(text, style="body"):
    return Paragraph(text, ss[style])


def M(text):
    """Inline monospace (code) inside a Paragraph."""
    return f"<font name='Mono'>{text}</font>"


def bullets(items):
    return [Paragraph(t, ss["bullet"], bulletText="•") for t in items]


def code(text):
    return KeepTogether([Preformatted(text.strip("\n"), ss["code"])])


def note(text):
    return Paragraph("<b>Tip · </b>" + text, ss["note"])


def table(rows, widths, header=True, mono_cols=()):
    data = []
    for r, row in enumerate(rows):
        cells = []
        for c, value in enumerate(row):
            if header and r == 0:
                style = ss["cellb"]
            elif c in mono_cols:
                style = ss["cellmono"]
            else:
                style = ss["cell"]
            # Paragraphs ignore newlines/indentation, so convert them to HTML-ish markup.
            value = value.replace("\t", "    ").replace("    ", "&nbsp;" * 4).replace("\n", "<br/>")
            cells.append(Paragraph(value, style))
        data.append(cells)
    t = Table(data, colWidths=widths, repeatRows=1 if header else 0)
    style = [
        ("GRID", (0, 0), (-1, -1), 0.4, LINE),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("TOPPADDING", (0, 0), (-1, -1), 3.2), ("BOTTOMPADDING", (0, 0), (-1, -1), 3.2),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#F5F8FA")]),
    ]
    if header:
        style.append(("BACKGROUND", (0, 0), (-1, 0), ACCENT))
    t.setStyle(TableStyle(style))
    return t


def shot_parts(name, width_mm, caption):
    img = Image(os.path.join(IMAGES, name), width=width_mm * mm, height=width_mm * mm * 720 / 1280)
    return [img, Spacer(1, 3), P(caption, "caption")]


def shot(name, width_mm, caption):
    return KeepTogether(shot_parts(name, width_mm, caption))


def two_shots(a, cap_a, b, cap_b):
    return Table([[shot_parts(a, 80, cap_a), shot_parts(b, 80, cap_b)]], colWidths=[86 * mm, 86 * mm],
                 style=[("VALIGN", (0, 0), (-1, -1), "TOP")])


# ------------------------------------------------------------------ diagrams

def box(d, x, y, w, h, title, sub=None, fill=SOFT, stroke=ACCENT):
    d.add(Rect(x, y, w, h, rx=5, ry=5, fillColor=fill, strokeColor=stroke, strokeWidth=0.8))
    if sub:
        lines = sub.split("\n")
        top = y + h / 2 + 3 + (len(lines) - 1) * 4.5
        d.add(String(x + w / 2, top, title, fontName="UI-SB", fontSize=9, fillColor=INK, textAnchor="middle"))
        for i, line in enumerate(lines):
            d.add(String(x + w / 2, top - 12 - i * 9.5, line, fontName="UI", fontSize=7.4, fillColor=MUTED, textAnchor="middle"))
    else:
        d.add(String(x + w / 2, y + h / 2 - 3, title, fontName="UI-SB", fontSize=9, fillColor=INK, textAnchor="middle"))


def arrow(d, x1, y1, x2, y2, color=ACCENT):
    d.add(Line(x1, y1, x2, y2, strokeColor=color, strokeWidth=1.1))
    a = math.atan2(y2 - y1, x2 - x1)
    s = 5
    p1 = (x2 - s * math.cos(a - 0.45), y2 - s * math.sin(a - 0.45))
    p2 = (x2 - s * math.cos(a + 0.45), y2 - s * math.sin(a + 0.45))
    d.add(Polygon([x2, y2, p1[0], p1[1], p2[0], p2[1]], fillColor=color, strokeColor=color))


GREEN = (colors.HexColor("#DFF3EA"), colors.HexColor("#2E8B57"))
BLUE = (colors.HexColor("#E7ECF7"), colors.HexColor("#3D5A98"))
ORANGE = (colors.HexColor("#FDF1E1"), colors.HexColor("#C77D1A"))
PURPLE = (colors.HexColor("#F1EAF7"), colors.HexColor("#7A4EA3"))


def stack_diagram():
    W, H = 470, 250
    d = Drawing(W, H)
    layers = [
        ("Planets AR – our code (GDScript + shaders)", "main.gd · ar_content.gd · solar_system.gd · planet_view.gd · planet_data.gd · *.gdshader", *GREEN),
        ("PocketAR 0.0.2 addon", "ARView (GDScript) · C++ GDExtension (libpocketar) · Kotlin Android plugin (AAR) · export plugin", SOFT, ACCENT),
        ("Godot Engine 4.7.2", "scene tree · XRServer · XROrigin3D / XRCamera3D / XRAnchor3D · Mobile renderer (Vulkan)", *BLUE),
        ("Google ARCore SDK 1.56 + Google Play Services for AR", "motion tracking (SLAM) · plane detection · hit tests · anchors", *ORANGE),
        ("Android 10+ phone", "rear camera · IMU (gyroscope + accelerometer) · GPU with Vulkan 1.1", *PURPLE),
    ]
    h, gap = 40, 9
    for i, (t, s, fill, stroke) in enumerate(layers):
        y = H - (i + 1) * (h + gap) + gap
        box(d, 10, y, W - 20, h, t, s, fill, stroke)
    return d


def frame_diagram():
    W, H = 470, 150
    d = Drawing(W, H)
    bw, bh, y = 98, 58, 70
    xs = [4, 122, 240, 358]
    box(d, xs[0], y, bw, bh, "1. Sensors", "camera image\n+ IMU samples")
    box(d, xs[1], y, bw, bh, "2. ARCore", "visual-inertial\nodometry (SLAM)")
    box(d, xs[2], y, bw, bh, "3. Frame packet", "pose · projection\nimage · planes")
    box(d, xs[3], y, bw + 4, bh, "4. ARView", "moves XRCamera3D,\nuploads camera texture")
    for a, b in zip(xs[:-1], xs[1:]):
        arrow(d, a + bw + 2, y + bh / 2, b - 2, y + bh / 2)
    box(d, 122, 4, 216, 44, "5. Godot renderer", "draws camera image first, then the 3D planets\nwith the SAME pose + lens → they line up")
    arrow(d, xs[3] + bw / 2, y - 2, 338 + 2, 30)
    d.add(String(W / 2, H - 8, "repeats every frame (≈ 30–60 times per second)", fontName="UI-I", fontSize=8, fillColor=MUTED, textAnchor="middle"))
    return d


def build_diagram():
    W, H = 470, 200
    d = Drawing(W, H)
    box(d, 4, 130, 110, 54, "Your project", "scripts, scenes,\ntextures, shaders", *GREEN)
    box(d, 132, 130, 100, 54, "Godot export", "imports assets,\npacks them (.pck)", *BLUE)
    box(d, 250, 130, 100, 54, "android/ folder", "Gradle project from\nthe build template", *BLUE)
    box(d, 368, 130, 98, 54, "Gradle (JDK 17)", "compiles & links\nwith AGP 8.6", *ORANGE)
    arrow(d, 116, 157, 130, 157)
    arrow(d, 234, 157, 248, 157)
    arrow(d, 352, 157, 366, 157)
    box(d, 250, 52, 100, 54, "Dependencies", "PocketAR AAR +\nARCore (Maven)", *ORANGE)
    arrow(d, 350, 79, 404, 128)
    box(d, 368, 52, 98, 54, "Android SDK", "android-36 platform,\nbuild-tools, NDK", *PURPLE)
    arrow(d, 417, 108, 417, 128)
    box(d, 132, 52, 100, 54, "PlanetsAR.apk", "signed with the\ndebug keystore", *GREEN)
    arrow(d, 417, 50, 417, 30)
    d.add(Line(417, 30, 182, 30, strokeColor=ACCENT, strokeWidth=1.1))
    arrow(d, 182, 30, 182, 50)
    box(d, 4, 52, 110, 54, "Phone", "adb install, or open\nthe APK file", *PURPLE)
    arrow(d, 130, 79, 116, 79)
    d.add(String(300, 18, "apksigner signs · zipalign aligns", fontName="UI-I", fontSize=7.5, fillColor=MUTED, textAnchor="middle"))
    return d


def tap_diagram():
    W, H = 470, 175
    d = Drawing(W, H)
    box(d, 4, 110, 92, 46, "Touch", "finger tap at\nscreen (x, y)")
    box(d, 120, 110, 110, 46, "screen_to_ray()", "un-project through\ncamera lens")
    box(d, 254, 110, 104, 46, "Ray–sphere test", "did the ray hit\na planet?")
    box(d, 380, 110, 86, 46, "Info panel", "show NASA facts", *GREEN)
    arrow(d, 98, 133, 118, 133)
    arrow(d, 232, 133, 252, 133)
    arrow(d, 360, 133, 378, 133)
    d.add(String(369, 140, "yes", fontName="UI", fontSize=7.5, fillColor=MUTED, textAnchor="middle"))
    box(d, 254, 30, 104, 50, "raycast(planes)", "intersect detected\nupward planes")
    arrow(d, 306, 108, 306, 82)
    d.add(String(316, 94, "no", fontName="UI", fontSize=7.5, fillColor=MUTED))
    box(d, 120, 30, 110, 50, "create_anchor_", "from_hit(hit)\n→ ARCore anchor")
    arrow(d, 252, 55, 232, 55)
    box(d, 4, 30, 92, 50, "XRAnchor3D", "content becomes\nits child", *GREEN)
    arrow(d, 118, 55, 98, 55)
    d.add(String(W / 2, 8, "Placement only happens while 'placing' is on (first launch, or after pressing Move).",
                 fontName="UI-I", fontSize=8, fillColor=MUTED, textAnchor="middle"))
    return d


def class_diagram():
    W, H = 470, 120
    d = Drawing(W, H)
    box(d, 175, 74, 120, 40, "ARContent", "pick · select · get_lift", SOFT, ACCENT)
    box(d, 40, 8, 150, 44, "SolarSystem", "view 'All': Sun + 8 planets", *GREEN)
    box(d, 280, 8, 150, 44, "PlanetView", "one body: Earth, Mars, …", *GREEN)
    arrow(d, 115, 54, 200, 72)
    arrow(d, 355, 54, 270, 72)
    d.add(String(150, 64, "extends", fontName="UI-I", fontSize=7.5, fillColor=MUTED, textAnchor="middle"))
    d.add(String(322, 64, "extends", fontName="UI-I", fontSize=7.5, fillColor=MUTED, textAnchor="middle"))
    return d


# ------------------------------------------------------------------ page footer

def on_page(canvas, doc):
    canvas.saveState()
    if doc.page > 1:
        canvas.setFont("UI", 8)
        canvas.setFillColor(MUTED)
        canvas.drawString(18 * mm, 12 * mm, f"Planets AR – Study Guide · {AUTHOR} ({STUDENT_NO})")
        canvas.drawRightString(A4[0] - 18 * mm, 12 * mm, f"{doc.page}")
        canvas.setStrokeColor(LINE)
        canvas.line(18 * mm, 15.5 * mm, A4[0] - 18 * mm, 15.5 * mm)
    canvas.restoreState()


# ================================================================== CONTENT
story = []

apk = os.path.join(PROJECT, "build", "PlanetsAR.apk")
apk_mb = f"{os.path.getsize(apk) / 1e6:.0f} MB" if os.path.exists(apk) else "≈ 100 MB"

# ---------------------------------------------------------------- cover
story += [Spacer(1, 32 * mm), P("Planets AR", "title"), Spacer(1, 3),
          P("Study guide: how the whole project works", "subtitle"),
          P("AR concepts · Godot · every library and dependency · the code · the Python you need", "subtitle"),
          Spacer(1, 10 * mm)]
story.append(shot("earth_place.png", 150, "Single-planet view of Earth: day side, city lights on the night side, clouds, tilted axis and the Moon "
                  "(desktop simulation – on the phone the coloured test pattern is the live camera image)."))
story += [Spacer(1, 10 * mm),
          P(f"<b>{AUTHOR}</b> · Student no. {STUDENT_NO}", "subtitle"),
          P("CEN451 – Introduction to Mixed Reality Applications · November 2026", "subtitle"),
          PageBreak()]

# ---------------------------------------------------------------- 0. how to read
story.append(P("How to use this guide", "h1"))
story.append(P("This document explains everything in the project from the ground up, so that you can answer any question "
               "about it. Each part answers one kind of question:"))
story.append(table([
    ["Part", "Answers the question…"],
    ["1. The app", "What does it do, and how do I use it?"],
    ["2. How mobile AR works", "How can a phone know where the table is? (tracking, planes, hit tests, anchors, rendering)"],
    ["3. Technology stack", "Which libraries and tools are used, which version, why, and where do they live?"],
    ["4. Godot concepts", "What are nodes, scenes, signals, resources, transforms?"],
    ["5. GDScript for Python users", "Which Python knowledge do I need, and what is different in GDScript?"],
    ["6. Code walkthrough", "What does each file and function do?"],
    ["7. Shaders", "How are the Sun glow, Earth's night lights, clouds and atmosphere drawn?"],
    ["8. The maths", "Which formulas are behind orbits, picking, gestures and lighting?"],
    ["9. Build, install, test", "How does source code become an APK on my phone?"],
    ["10. Python: the PDF generator", "How was this PDF made, and how do I regenerate it?"],
    ["11. Demo checklist", "How do I show Earth to the teacher?"],
    ["12. Glossary", "Short definitions of every term."],
], [48 * mm, 122 * mm]))
story.append(note("Read parts 1–3 first for the big picture. Then keep the project open in VS Code next to part 6 and "
                  "follow the code file by file."))

story.append(PageBreak())

# ---------------------------------------------------------------- 1. app
story.append(P("1. The app", "h1"))
story.append(P(
    "Planets AR puts a model of the Solar System, or a single planet, on a real table seen through the phone camera. "
    "The models stay <b>fixed to the table</b>. You can walk around them and lean in, because the phone continuously "
    "tracks its own position in the room."))
story.append(P("Two kinds of view", "h2"))
story += bullets([
    "<b>View: All</b>: the Sun and eight planets orbiting with their real period ratios, on tilted axes, lit by the Sun. Earth has its Moon, Saturn its rings.",
    "<b>View: one body</b> (Sun, Mercury … Neptune): that body alone, about 25 cm wide, with sunlight from one side so you see "
    "day and night. Earth has extra detail: <b>clouds, city lights on the night side, a blue atmosphere rim, its 23.4° axis and the Moon</b> "
    "(real size ratio, always showing Earth the same face).",
    "Choose with the <b>View</b> button. The choice is <b>remembered</b> the next time the app starts.",
])
story.append(two_shots("picker.png", "The View picker: All planets or any single body.",
                       "all_place.png", "View: All – the full Solar System on the desk."))
story.append(P("Controls", "h2"))
story.append(table([
    ["Action", "What happens"],
    ["Tap a cyan surface", "Places the current view there (only while placing: first time, or after pressing Move)."],
    ["Tap a planet", "Opens its fact sheet (real NASA values). Tap empty space or Close to hide it."],
    ["One-finger drag", "Rotates the content around the vertical axis."],
    ["Two-finger pinch / twist", "Resizes (0.12× – 3×) / rotates."],
    ["View", "Opens the picker: All planets, Sun, Mercury … Neptune."],
    ["Move", "Next tap on a surface moves the content there."],
    ["Pause / Play, Speed", "Freeze animation; cycle speed 1×, 4×, 16×, ¼×."],
    ["Orbits / Labels / Planes", "Show or hide orbit lines (and Earth's axis + Moon orbit), name labels, detected planes."],
    ["Reset", "Restarts the AR session: clears the map and the placement."],
], [42 * mm, 128 * mm]))
story.append(two_shots("earth_info.png", "Tapping Earth opens its fact sheet.",
                       "saturn.png", "Single-planet view of Saturn with its rings."))

story.append(Spacer(1, 4))

# ---------------------------------------------------------------- 2. AR
story.append(P("2. How mobile AR works", "h1"))
story.append(P("A phone has no depth sensor, laser or external tracker, yet it knows where it is in a room to within a few "
               "millimetres. Google's <b>ARCore</b> does this with four building blocks, and the app uses all four."))
story.append(P("2.1 Motion tracking (visual-inertial odometry, SLAM)", "h2"))
story.append(P(
    "In every camera frame ARCore finds <b>feature points</b>: small high-contrast spots such as wood grain, a book corner "
    "or a rug pattern. When the phone moves, the points shift across the image. From this <i>parallax</i> ARCore works out "
    "their 3D positions and, at the same time, the camera's own pose. This is <b>SLAM</b>: Simultaneous Localisation And Mapping. "
    "The <b>IMU</b> (gyroscope + accelerometer, sampled hundreds of times per second) fills the gaps between frames. "
    "The output, every frame, is a <b>6-DoF pose</b>: 3 numbers for position (metres) and 3 for rotation."))
story.append(P("This is why the app shows hints: tracking fails on blank white surfaces (<i>insufficient features</i>), in the dark "
               "(<i>insufficient light</i>) and when you swing the phone too fast (<i>excessive motion</i>)."))
story.append(P("2.2 Plane detection", "h2"))
story.append(P("ARCore groups feature points that lie on one flat surface into a <b>plane</b>, described by a pose (centre + normal), "
               f"extents and a boundary polygon. Planes grow and merge as you scan. The app asks only for horizontal planes "
               f"({M('PLANE_FINDING_HORIZONTAL')}) and draws them in cyan."))
story.append(P("2.3 Hit testing (raycasting)", "h2"))
story.append(P("A tap is 2D. To find the 3D point under the finger, the tap is <b>un-projected</b> through the camera lens model "
               "into a ray, and the ray is intersected with the plane polygons. The nearest hit gives a pose on the real surface."))
story.append(P("2.4 Anchors", "h2"))
story.append(P("ARCore keeps correcting its map, so a fixed coordinate can drift a little. An <b>anchor</b> is a pose that ARCore "
               "keeps attached to the physical world: when the map is corrected, the anchor moves with it. The content is a child of "
               "an anchor, which keeps it glued to the table."))
story.append(P("2.5 Rendering: making virtual and real line up", "h2"))
story.append(P(f"Each frame the virtual camera ({M('XRCamera3D')}) gets <b>exactly</b> the real camera's pose and projection "
               "(focal length and principal point from the camera calibration). The camera image is drawn first, then the 3D content. "
               "Same viewpoint and same lens, so the virtual objects appear to sit on the real table."))
story.append(frame_diagram())
story.append(P("Figure 1 – The per-frame AR pipeline.", "caption"))

story.append(Spacer(1, 4))

# ---------------------------------------------------------------- 3. stack
story.append(P("3. Technology stack: libraries and dependencies", "h1"))
story.append(stack_diagram())
story.append(P("Figure 2 – Software layers, from hardware (bottom) to our code (top).", "caption"))
story.append(P("3.1 Everything the project depends on", "h2"))
story.append(P("Every piece of software involved, from the engine to the Android build tools. Paths are on this PC."))
story.append(table([
    ["Component", "Version", "What it is / why we need it", "Where it is"],
    ["Godot Engine (.NET edition)", "4.7.2", "Game engine + editor: scene tree, rendering, input, export to Android. The .NET edition also "
     "supports C#, but this project only uses GDScript.", "OneDrive\\Masaüstü\\Godot_v4.7.2-stable_mono_win64"],
    ["GDScript", "Godot 4.7", "Godot's Python-like scripting language. All app logic is written in it.", "scripts/*.gd"],
    ["Godot shading language", "Godot 4.7", "GLSL-like language for GPU programs (shaders).", "shaders/*.gdshader"],
    ["PocketAR", "0.0.2, MIT", "Godot addon for phone AR: wraps ARCore (Android) and ARKit (iOS) behind one ARView node.", "addons/pocketar/"],
    ["Google ARCore SDK", "1.56.0", "Google's AR library (tracking, planes, anchors). Downloaded by Gradle from Google's Maven "
     f"repository as {M('com.google.ar:core:1.56.0')}.", "inside the APK"],
    ["Google Play Services for AR", "from Play Store", "The ARCore runtime installed on the phone. The SDK talks to it. Installed automatically if missing.", "on the phone"],
    ["Godot Android export templates", "4.7.2 mono", "Pre-compiled Godot engine for Android + the Gradle build template (android_source.zip).",
     "%APPDATA%\\Godot\\export_templates\\4.7.2.stable.mono"],
    ["OpenJDK (Eclipse Temurin)", "17", "Java runtime that runs Gradle and the Android tools; also provides keytool.", "%LOCALAPPDATA%\\Programs\\jdk17"],
    ["Android SDK", "platform 36", "Android APIs and tools (see 3.4).", "%LOCALAPPDATA%\\Android\\Sdk"],
    ["Android NDK", "29.0.14206865", "Native (C/C++) toolchain. Godot uses it to strip debug symbols from .so libraries.", "Sdk\\ndk\\"],
    ["Gradle + Android Gradle Plugin", "AGP 8.6.1", "Build system that turns the android/ project into an APK.", "downloaded on first build"],
    ["Kotlin", "2.1.21", "Language of Godot's Android code and PocketAR's Android plugin (compiled, inside AARs).", "inside the APK"],
    ["Planet textures", "2K, CC BY 4.0", "Equirectangular colour maps by Solar System Scope (credit required).", "textures/"],
    ["Planet data", "–", "NASA Planetary Fact Sheet values, typed into planet_data.gd.", "scripts/planet_data.gd"],
    ["Python + reportlab", "3.x, 4.x/5.x", "Only for generating this PDF; not part of the app.", "docs/tools/make_pdf.py"],
], [36 * mm, 21 * mm, 72 * mm, 41 * mm]))

story.append(P("3.2 Godot, GDExtension and addons", "h2"))
story.append(P("Godot is written in C++. Its features can be extended in three ways, and PocketAR uses all three:"))
story += bullets([
    "<b>GDScript files</b>, like ours. PocketAR's " + M("ar_view.gd") + " and " + M("ar_plane_visualizer.gd") + " are GDScript.",
    "<b>GDExtension</b>: a native C++ library loaded at start-up that registers new classes. " + M("pocketar.gdextension") +
    " lists one library per platform (" + M(".dll") + " Windows, " + M(".so") + " Linux/Android, " + M(".dylib") + " macOS, " +
    M(".xcframework") + " iOS). It provides " + M("PocketAR, ARFramePacket, ARRaycastHit, ARAnchorTracker, ARCoreInterface, ScriptedARInterface") + ".",
    "<b>Android plugin (AAR)</b>: an Android library archive with Kotlin code + the native " + M("libpocketar.so") +
    ". It handles the camera permission, ARCore installation and the Android activity life cycle.",
])
story.append(P("An <b>editor plugin</b> (" + M("plugin.cfg") + " + " + M("plugin.gd") + ") registers the <b>export plugin</b> "
               "(" + M("export_plugin.gd") + "). During Android export it forces a Gradle build, adds the AAR, adds the ARCore Maven "
               "dependency and writes the manifest entry " + M('com.google.ar.core = "optional"') + "."))
story.append(table([
    ["PocketAR file", "Purpose"],
    ["ar_view.tscn / ar_view.gd", "The ARView Control: camera background, SubViewport with XROrigin3D + XRCamera3D, HUD layer, "
     "session signals, raycast(), screen_to_ray(), anchors."],
    ["ar_plane_visualizer.gd", "Draws detected planes as cyan meshes (debug / guidance)."],
    ["camera.gdshader, camera_3d.gdshader, camera_sample.gdshaderinc", "Convert the camera's YUV image to RGB and draw it behind the scene."],
    ["composite.gdshader", "Combines camera and scene in ISOLATED_CAMERA mode (we use IN_SCENE)."],
    ["pocketar.gdextension", "Tells Godot which native library to load on which platform."],
    ["bin/", "Pre-compiled native libraries (Windows/Linux/macOS/iOS) and the Android AARs (debug + release)."],
    ["plugin.cfg, plugin.gd, export_plugin.gd", "Editor + export integration (see above)."],
    ["docs/api.md, LICENSE, THIRD_PARTY_NOTICES.md, release.json", "API contract, MIT licence, notices, build provenance."],
], [58 * mm, 112 * mm], mono_cols=(0,)))
story.append(P("3.3 AR Foundation (Unity) vs this project", "h2"))
story.append(P("The course talks about Unity's AR Foundation. The same concepts exist here under different names:"))
story.append(table([
    ["Concept", "Unity AR Foundation", "Godot + PocketAR (this project)"],
    ["AR session", "ARSession", "ARView (session_state, reset())"],
    ["Tracked camera", "XROrigin + AR Camera", "XROrigin3D + XRCamera3D"],
    ["Camera background", "ARCameraManager + ARCameraBackground", "ARView camera quad (IN_SCENE)"],
    ["Planes", "ARPlaneManager", "plane_finding_mode + ARPlaneVisualizer"],
    ["Raycast", "ARRaycastManager.Raycast()", "ARView.raycast() → ARRaycastHit"],
    ["Anchors", "ARAnchorManager / ARAnchor", "create_anchor_from_hit() + XRAnchor3D"],
    ["Android back-end", "ARCore XR Plug-in", "ARCore 1.56 via PocketAR's AAR"],
], [34 * mm, 62 * mm, 74 * mm]))

story.append(P("3.4 The Android toolchain, piece by piece", "h2"))
story.append(table([
    ["Tool", "Package", "Job"],
    ["sdkmanager", "cmdline-tools", "Installs the other SDK packages and accepts licences."],
    ["adb", "platform-tools", "Android Debug Bridge: talks to a phone over USB (install, logs, shell)."],
    ["aapt2", "build-tools 36.1.0", "Compiles resources and the AndroidManifest; can dump an APK's contents."],
    ["zipalign / apksigner", "build-tools", "Align the APK for fast loading; sign it so Android accepts it."],
    ["android.jar", "platforms;android-36", "The Android API the app compiles against (target SDK 36)."],
    ["NDK (strip, clang)", "ndk;29.0.14206865", "Native toolchain; strips debug symbols from .so files."],
    ["keytool", "JDK 17", "Created the debug keystore (debug.keystore, password 'android')."],
    ["Gradle", "downloaded by the wrapper", "Runs the build: compile Kotlin/Java, merge manifests, fetch Maven deps, package the APK."],
], [33 * mm, 40 * mm, 97 * mm], mono_cols=(0, 1)))
story.append(build_diagram())
story.append(P("Figure 3 – From project to APK to phone.", "caption"))
story.append(P("3.5 What is inside the APK?", "h2"))
story += bullets([
    M("AndroidManifest.xml") + ": package " + M("edu.cen451.planetsar") + ", min SDK 29, target SDK 36, permission " +
    M("CAMERA") + ", meta-data " + M("com.google.ar.core = optional") + ".",
    M("lib/arm64-v8a/") + ": native code (Godot engine " + M("libgodot_android.so") + ", " + M("libpocketar.so") + ", ARCore " +
    M("libarcore_sdk_c.so") + ").",
    M("classes.dex") + ": compiled Kotlin/Java (Godot's Android layer, PocketAR plugin, ARCore Java API).",
    M("assets/") + ": your project packed by Godot: scripts, scenes, imported textures (compressed for the GPU) and shaders.",
    f"Size ≈ {apk_mb} as a <b>debug</b> build. A release build (no debug symbols) would be much smaller.",
])

story.append(Spacer(1, 4))

# ---------------------------------------------------------------- 4. Godot concepts
story.append(P("4. Godot concepts you need", "h1"))
story.append(P("4.1 Nodes, the scene tree and scenes", "h2"))
story.append(P("Everything in Godot is a <b>node</b>. Nodes form a tree, the <b>scene tree</b>. A node's type decides what it can do: "
               + M("Node3D") + " has a 3D position, " + M("MeshInstance3D") + " draws a mesh, " + M("Label") + " shows text, " +
               M("Button") + " can be pressed. A <b>scene</b> (" + M(".tscn") + " file) is a saved branch of nodes. Our "
               + M("main.tscn") + " contains just one " + M("Control") + " node with " + M("main.gd") +
               " attached; everything else is created by code at run time."))
story.append(code("""
PlanetsAR (Control, main.gd)
└─ ARView (Control, ar_view.gd)                 ← instantiated from addons/pocketar/ar_view.tscn
   ├─ VirtualScene (SubViewport)                 ← separate 3D world for AR content
   │  ├─ XROrigin3D
   │  │  ├─ XRCamera3D                           ← pose + lens copied from the phone camera
   │  │  ├─ SceneRoot (Node3D)
   │  │  │  ├─ Parking (hidden)                  ← content waits here until placed
   │  │  │  └─ ARPlaneVisualizer
   │  │  └─ XRAnchor3D                           ← created when you tap a plane
   │  │     └─ Content (SolarSystem or PlanetView)
   │  └─ WorldEnvironment                        ← ambient light settings
   └─ HUD (CanvasLayer) → UI (MarginContainer)   ← status bar, info panel, picker, toolbar
"""))
story.append(P("4.2 Life-cycle callbacks", "h2"))
story.append(table([
    ["Callback", "Called when…", "Used in this project for"],
    ["_init()", "the object is created (.new())", "PlanetView stores which body to show"],
    ["_ready()", "the node and its children entered the tree", "building meshes, starting AR, building the UI"],
    ["_process(delta)", "every frame; delta = seconds since last frame", "orbits, spin, Moon, sun direction for shaders"],
    ["_unhandled_input(event)", "an input event no UI control consumed", "taps, drags, pinches, mouse clicks"],
    ["_notification(what)", "engine notifications (pause/resume)", "ARView pauses AR when the app goes to background"],
], [38 * mm, 62 * mm, 70 * mm], mono_cols=(0,)))
story.append(P("4.3 Signals", "h2"))
story.append(P("A <b>signal</b> is Godot's event system (the observer pattern). An object <i>emits</i> a signal, and functions "
               "<i>connected</i> to it are called. It keeps code decoupled: the content does not need to know about the info panel."))
story.append(code("""
signal body_selected(index: int)                    # ar_content.gd: declare
body_selected.emit(index)                           # ar_content.gd: emit
content.body_selected.connect(_on_body_selected)    # main.gd: connect → _on_body_selected(index) runs
button.pressed.connect(func() -> void: content.select(-1))   # connect a lambda
"""))
story.append(P("4.4 Resources", "h2"))
story.append(P("<b>Resources</b> are data objects that nodes use: " + M("SphereMesh, ArrayMesh, StandardMaterial3D, ShaderMaterial, "
               "Texture2D, Shader, Environment, Theme, StyleBoxFlat") + ". " + M('load("res://textures/2k_mars.jpg")') +
               " loads one at run time; " + M("preload(…)") + " loads it when the script is compiled. " + M("res://") +
               " is the project folder (read-only on the phone); " + M("user://") + " is a writable per-app folder (we save " +
               M("settings.cfg") + " there)."))
story.append(P("4.5 3D maths types", "h2"))
story.append(table([
    ["Type", "Meaning"],
    ["Vector3(x, y, z)", "A point or direction in metres. Godot: +Y up, −Z forward (camera looks along −Z)."],
    ["Basis", "3×3 matrix = rotation + scale (three axis vectors x, y, z)."],
    ["Transform3D(basis, origin)", "Basis + position: maps local coordinates to the parent's coordinates."],
    ["node.transform / global_transform", "Relative to the parent / relative to the world."],
    ["a * b (transforms)", "Apply b first, then a. Parent × child gives the child's world transform."],
    ["affine_inverse()", "Undo a transform (world → local)."],
    ["rotate_y(angle), rotate_object_local(axis, angle)", "Rotate around the parent's Y axis / around the node's own axis."],
], [62 * mm, 108 * mm], mono_cols=(0,)))
story.append(P("4.6 UI: Controls and containers", "h2"))
story.append(P("2D UI uses " + M("Control") + " nodes. <b>Containers</b> lay out their children automatically: " + M("VBoxContainer") +
               " (vertical), " + M("HBoxContainer") + " (horizontal), " + M("HFlowContainer") + " (wraps like text), " +
               M("GridContainer") + " (grid), " + M("MarginContainer") + " (padding), " + M("PanelContainer") + " (background). A " +
               M("Theme") + " sets fonts and colours for all of them. " + M("mouse_filter") + " decides whether a Control eats touches "
               "(STOP) or lets them through (IGNORE); that is how buttons do not also place planets."))

story.append(Spacer(1, 4))

# ---------------------------------------------------------------- 5. GDScript for Python
story.append(P("5. GDScript for Python programmers", "h1"))
story.append(P("GDScript was designed to look like Python, so most Python knowledge transfers directly. "
               "<b>From Python you need:</b> variables and types, if / for / while, functions with parameters and return values, "
               "lists and dictionaries, classes, inheritance and methods, and indentation-based blocks. "
               "You do <b>not</b> need Python libraries, packages or virtual environments for the app (only for the PDF, part 10)."))
story.append(table([
    ["Topic", "Python", "GDScript"],
    ["Variable", "x = 5", "var x = 5   ·   var x: int = 5   ·   var x := 5"],
    ["Constant", "MAX = 3  (by convention)", "const MAX = 3   (really constant)"],
    ["Function", "def area(r):\n    return 3.14 * r * r", "func area(r: float) -> float:\n\treturn PI * r * r"],
    ["Nothing", "None", "null"],
    ["Booleans", "True / False, and, or, not", "true / false, and, or, not (also &amp;&amp; || !)"],
    ["List", "[1, 2, 3]", "[1, 2, 3]  (Array)   ·   typed: Array[int]"],
    ["Dictionary", "{'a': 1}; d['a']", "{'a': 1}; d['a']  or  d.a"],
    ["Loop n times", "for i in range(10):", "for i in 10:   or   for i in range(10):"],
    ["Format text", "f'{x:.1f} m'", "'%.1f m' % x   ·   'Speed %sx' % str(s)"],
    ["Class", "class Planet(Base):", "one file = one class:\nclass_name Planet\nextends Base"],
    ["Constructor", "def __init__(self, i):", "func _init(i):"],
    ["self", "always written", "optional (fields are in scope)"],
    ["Call parent", "super().select(i)", "super.select(i)"],
    ["Import", "import math", "global class_name, or preload('res://x.gd')"],
    ["Lambda", "lambda x: x * 2  (one expression)", "func(x): return x * 2  (may span lines)"],
    ["Integer division", "7 // 2  → 3", "7 / 2  → 3 (both ints)"],
    ["Pattern match", "match v:  case 1: …", "match v:  1: …"],
    ["Errors", "try / except", "no exceptions: check return values (== OK), push_error()"],
    ["Decorators", "@property, @staticmethod", "annotations: @onready, @export, @tool; static func"],
], [30 * mm, 58 * mm, 82 * mm], mono_cols=(1, 2)))
story.append(P("5.1 Typing", "h2"))
story.append(P("Python type hints are only documentation. In GDScript, types you write are <b>checked when the script compiles</b>, "
               "and typed code runs faster. " + M("var t: float = 0.0") + " declares a float; " + M("var mesh := SphereMesh.new()") +
               " infers the type from the right-hand side (" + M(":=") + "). " + M("-> void") + " means the function returns nothing. "
               + M("as") + " casts: " + M("var touch := event as InputEventScreenTouch") + "."))
story.append(P("5.2 The same function in both languages", "h2"))
story.append(P("The ray–sphere test from " + M("ar_content.gd") + ", first as Python, then as the real GDScript:"))
story.append(code("""
# ---- Python (o, d, c are numpy arrays) ----
import math
def ray_sphere(o, d, c, r):
    oc = o - c
    b = oc.dot(d)
    k = oc.dot(oc) - r * r
    disc = b * b - k
    if disc < 0:
        return -1.0
    t = -b - math.sqrt(disc)
    if t < 0:
        t = -b + math.sqrt(disc)
    return t if t >= 0 else -1.0
"""))
story.append(code("""
# ---- GDScript (scripts/ar_content.gd) ----
static func ray_sphere(origin: Vector3, direction: Vector3, centre: Vector3, radius: float) -> float:
    var oc: Vector3 = origin - centre          # Vector3 is built in – no numpy needed
    var b: float = oc.dot(direction)
    var k: float = oc.dot(oc) - radius * radius
    var disc: float = b * b - k
    if disc < 0.0:
        return -1.0
    var t: float = -b - sqrt(disc)             # sqrt() is global – no import
    if t < 0.0:
        t = -b + sqrt(disc)
    return t if t >= 0.0 else -1.0
"""))
story.append(P("Same structure, same indentation rules. Differences: " + M("func") + " instead of " + M("def") + ", " + M("var") +
               " + optional types, built-in vector maths, and no imports."))
story.append(P("5.3 Godot-specific syntax you will see", "h2"))
story += bullets([
    M("extends ARContent") + " / " + M("class_name PlanetView") + ": inheritance and a global class name (usable everywhere without import).",
    M("signal name(args)") + ", " + M("name.emit(…)") + ", " + M("name.connect(callable)") + ": signals (4.3).",
    M("func(on: bool) -> void: content.set_labels_visible(on)") + ": a lambda (anonymous function), here stored by a button.",
    M("$Panel/Label") + ": shorthand for " + M('get_node("Panel/Label")') + " (used in PocketAR's sample, not in our code).",
    M("@onready var x = $Node") + ": assign when the node is ready.",
    M("await get_tree().create_timer(0.6).timeout") + ": pause this function until the signal fires (like Python's await).",
    M("call_deferred()") + ": run at the end of the current frame.",
    M("TAU") + " = 2π, " + M("PI") + ", " + M("INF") + ", " + M("deg_to_rad()") + ", " + M("clampf()") + ", " + M("maxf()") + ": built-in maths.",
    M("##") + " comments are documentation comments that show up in Godot's help.",
])

story.append(Spacer(1, 4))

# ---------------------------------------------------------------- 6. code walkthrough
story.append(P("6. Code walkthrough", "h1"))
story.append(table([
    ["File", "Lines", "Role"],
    ["main.tscn", "≈ 10", "Entry scene: a full-screen Control running main.gd."],
    ["scripts/main.gd", "≈ 610", "AR session, views, placement & anchors, gestures, status, UI, desktop demo mode."],
    ["scripts/ar_content.gd", "≈ 45", "Base class (interface) shared by both views + ray–sphere helper."],
    ["scripts/solar_system.gd", "≈ 270", "View 'All': builds and animates the whole system; static mesh/material builders."],
    ["scripts/planet_view.gd", "≈ 180", "Single-body view: big planet, sunlight, Earth extras, Moon, axis."],
    ["scripts/planet_data.gd", "≈ 115", "All numbers and texts: display sizes + NASA facts."],
    ["shaders/*.gdshader", "15–30 each", "Sun glow, Earth day/night, clouds, atmosphere (part 7)."],
    ["project.godot", "≈ 40", "Project settings: main scene, Mobile/Vulkan renderer, plugin enabled, PocketAR requirements."],
    ["export_presets.cfg", "≈ 35", "Android export preset (part 9)."],
    ["fixtures/*.jsonl", "2 lines each", "Recorded AR sessions for desktop testing."],
], [44 * mm, 20 * mm, 106 * mm], mono_cols=(0,)))
story.append(class_diagram())
story.append(P("Figure 4 – main.gd only knows ARContent, so it can show either view without caring which one it is (polymorphism).", "caption"))

story.append(P("6.1 planet_data.gd: the data", "h2"))
story.append(P("One constant array, " + M("BODIES") + ", with one dictionary per body. <b>Display</b> values "
               "(" + M("radius_m, orbit_m, spin_s, tilt_deg") + ") control the 3D model; <b>real</b> values in " + M("facts") +
               " are shown in the info panel. Index 0 is the Sun, 3 is Earth. Keeping data separate from code means you can change "
               "a planet without touching any logic."))
story.append(code("""
{
    "name": "Earth", "texture": "res://textures/2k_earth_daymap.jpg",
    "radius_m": 0.018, "orbit_m": 0.29, "period_years": 1.0, "spin_s": 4.0, "tilt_deg": 23.44,
    "color": Color(0.3, 0.5, 0.9), "moon": true,
    "night_texture": "res://textures/2k_earth_nightmap.jpg",      # PlanetView extras
    "clouds_texture": "res://textures/2k_earth_clouds.jpg",
    "facts": { "Diameter": "12,756 km", "Year": "365.25 days", ... },
    "blurb": "Our home – the only known world with liquid surface water and life. ...",
},
"""))

story.append(P("6.2 ar_content.gd: the shared interface", "h2"))
story.append(P("Declares what every view must offer: " + M("body_selected") + " signal, " + M("time_scale") + ", " + M("paused") +
               ", " + M("pick()") + ", " + M("select()") + ", " + M("set_orbits_visible()") + ", " + M("set_labels_visible()") +
               ", " + M("get_lift()") + " (how high above the table the content floats). Subclasses <b>override</b> these."))

story.append(P("6.3 solar_system.gd: view 'All'", "h2"))
story += bullets([
    "<b>_build()</b> loops over BODIES. Per planet it creates OrbitPivot → Holder → Tilt → Body (see 8.1), plus a label, "
    "an orbit line, Saturn's rings, Earth's Moon and the Sun's light + glow.",
    "<b>_process(delta)</b> rotates each OrbitPivot by ω·Δt (revolution), counter-rotates the Holder so the axis keeps its "
    "direction, and spins each Body around its own axis.",
    "<b>pick()</b> tests the tap ray against a sphere around every planet and returns the closest hit.",
    "<b>select()</b> adds a pulsing cyan torus around the chosen planet (a " + M("Tween") + " animates its scale).",
    "<b>Static builders</b> " + M("make_sphere, make_body_material, make_rings, make_sun_glow") + " are reused by PlanetView. "
    "Saturn's rings are built vertex by vertex with " + M("SurfaceTool") + "; orbits are " + M("ArrayMesh") + " line strips.",
])
story.append(P("6.4 planet_view.gd: one body on its own", "h2"))
story.append(code("""
PlanetView (user scale / yaw)
├─ SunLight (DirectionalLight3D)  fixed direction → visible day/night line
├─ Label3D
├─ Tilt  (rotation.z = axial tilt)
│  ├─ Body (sphere, 96 segments)  spins → day/night cycle (Earth: 10 s per day at 1×)
│  ├─ Clouds      (Earth)  sphere 1.2 % larger, spins a bit faster
│  ├─ Atmosphere  (Earth)  sphere 4 % larger, additive blue rim
│  ├─ Rings       (Saturn)
│  └─ Axis        thin cylinder, shows the tilt
└─ MoonPivot → Moon  (Earth)  real size ratio 0.273; child of the pivot ⇒ same face to Earth
"""))
story.append(P("Each frame " + M("_process") + " sends the direction <i>towards</i> the Sun (" + M("_sun.global_basis.z") +
               ") to the Earth and atmosphere shaders, so city lights and the blue rim follow the light even when you rotate the globe."))

story.append(P("6.5 main.gd: the conductor", "h2"))
story.append(table([
    ["Section / function", "What it does"],
    ["_ready()", "Loads the saved view, reads command-line flags (--demo, --view), starts AR."],
    ["_start_ar()", "Creates ARView, chooses backend (ARCore on Android, recorded fixture on PC), sets environment, "
     "connects session signals, creates Parking + plane visualizer, builds UI, calls _set_view()."],
    ["_set_view(index)", "Frees the old content, creates SolarSystem or PlanetView(index), copies speed/pause/toggles, puts it on "
     "the same parent (so a placed view stays placed), sets ambient light, saves the choice."],
    ["_load_view() / _save_view()", "Read/write user://settings.cfg with Godot's ConfigFile (an INI file)."],
    ["_place(hit)", "Creates an ARCore anchor from the hit, an XRAnchor3D node for it, reparents the content and applies the user transform."],
    ["_release_anchor()", "Removes the anchor and parks the content (used by Move, Reset, session reset)."],
    ["_apply_user_transform()", "content.transform = anchor-local base · (yaw, scale, lift)."],
    ["_on_tap(point)", "Planet pick first; else, if placing, plane raycast → _place()."],
    ["_unhandled_input(event)", "Gesture recogniser: tap vs drag vs pinch/twist, ignoring touches that start on the HUD."],
    ["_update_status()", "Turns session_state / tracking_reason into a helpful message; shows Retry when needed."],
    ["_build_ui(), _make_theme()", "Builds every panel and button in code, scaled to the screen (ui_scale)."],
    ["_on_body_selected(index)", "Fills the info panel from PlanetData."],
    ["_run_demo()", "Desktop-only automation for screenshots (taps the desk, selects a body)."],
], [44 * mm, 126 * mm], mono_cols=(0,)))
story.append(P("Placement in code", "h3"))
story.append(code("""
var hits := ar.raycast(point, PocketAR.ALIGNMENT_MASK_HORIZONTAL_UPWARD)   # 1. hit test
if hits.is_empty(): return
anchor = ar.create_anchor_from_hit(hits[0])        # 2. ARCore anchor on that plane
anchor_node = ar.add_anchor_node(anchor)           # 3. XRAnchor3D follows it every frame
content.reparent(anchor_node, false)               # 4. our content becomes its child
_base_local = anchor.transform.affine_inverse() * hits[0].pose
_apply_user_transform()                            # 5. yaw, scale, lift above the table
"""))
story.append(P("The session life cycle", "h3"))
story.append(P("ARView reports " + M("session_state") + ": " + M("CHECKING → (NEEDS_INSTALL / INSTALLING / PERMISSION_DENIED) → "
               "READY → INITIALIZING → TRACKING <-> PAUSED") + ", or " + M("UNSUPPORTED / FAILED") + ". A <b>session generation</b> "
               "number changes on every reset; when it changes, all anchors are invalid, so " + M("_on_generation_changed") +
               " clears the placement."))

story.append(Spacer(1, 4))

# ---------------------------------------------------------------- 7. shaders
story.append(P("7. Shaders", "h1"))
story.append(P("A <b>shader</b> is a small program that runs on the GPU for every vertex (" + M("vertex()") + ") and every pixel "
               "(" + M("fragment()") + ") of a mesh. Godot's shading language is close to GLSL. Values set from GDScript are called "
               + M("uniform") + "s. Useful built-ins: " + M("UV") + " (texture coordinate 0–1), " + M("NORMAL") + " (surface direction, "
               "view space), " + M("VIEW") + " (direction to the camera), " + M("ALBEDO") + " (base colour), " + M("EMISSION") +
               " (self-glow), " + M("ALPHA") + " (opacity). " + M("render_mode") + " switches features: " + M("unshaded") +
               " (no lighting), " + M("blend_add") + " (add colour, for glows), " + M("depth_draw_never") + "."))
story.append(table([
    ["Shader", "Idea"],
    ["sun_glow.gdshader", "Billboard quad (always faces the camera); colour fades with distance from the centre: a = (1 − d)^2.2; additive blending."],
    ["earth.gdshader", "Day texture as ALBEDO (lit normally). Night factor = smoothstep(0.05, −0.25, n·s); EMISSION = night map × night factor. "
     "So city lights glow only where the Sun is below the horizon."],
    ["clouds.gdshader", "White clouds; the greyscale cloud texture is used as ALPHA (opacity)."],
    ["atmosphere.gdshader", "Fresnel rim: (1 − n·v)^3 is 0 facing you and 1 at the edge; multiplied by the day side; additive blue."],
], [36 * mm, 134 * mm], mono_cols=(0,)))
story.append(code("""
// earth.gdshader – the key lines
vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);   // view space → world space
float sun_facing = dot(n_world, normalize(sun_dir));                 // 1 noon · 0 sunset · −1 midnight
float night = smoothstep(0.05, -0.25, sun_facing);                   // 0 day → 1 night (soft edge)
EMISSION = texture(night_tex, UV).rgb * night * night_strength;
"""))

# ---------------------------------------------------------------- 8. maths
story.append(P("8. The maths", "h1"))
story.append(P("8.1 Hierarchical transforms", "h2"))
story.append(P("M<sub>world</sub> = M<sub>anchor</sub> · M<sub>content</sub> · R<sub>y</sub>(θ<sub>orbit</sub>) · T(r<sub>orbit</sub>) · "
               "R<sub>y</sub>(−θ<sub>orbit</sub>) · R<sub>z</sub>(tilt) · R<sub>y</sub>(θ<sub>spin</sub>)", "eq"))
story.append(P("Each node does one job. The counter-rotation R<sub>y</sub>(−θ<sub>orbit</sub>) keeps the tilted axis pointing the same way "
               "in space all year: that is the cause of Earth's seasons. Venus (177°) and Uranus (98°) are tilted past 90°, so a normal "
               "spin looks retrograde."))
story.append(P("8.2 Orbits and spin", "h2"))
story.append(P("ω = 2π / T,   θ ← θ + ω · Δt · speed,   T = period<sub>years</sub> × 24 s", "eq"))
story.append(P("One Earth year = 24 s at 1×. Mercury 5.8 s, Neptune 66 min (true ratios). Single-planet view: one Earth day = 10 s; "
               "the Moon orbits in 27.3 days = 273 s."))
story.append(P("8.3 Scale", "h2"))
story.append(P("At true scale, with Earth 1 cm wide, the Sun would be 1.1 m wide and 117 m away, and Neptune 3.5 km away. So sizes and "
               "distances use separate compressed scales:"))
story.append(table([
    ["Body", "Real diameter", "Display radius", "Real distance", "Display orbit", "Period"],
    ["Sun", "1,392,700 km", "7.0 cm", "–", "–", "–"],
    ["Mercury", "4,879 km", "1.0 cm", "0.39 AU", "16 cm", "0.24 yr"],
    ["Venus", "12,104 km", "1.7 cm", "0.72 AU", "22 cm", "0.62 yr"],
    ["Earth", "12,756 km", "1.8 cm", "1.00 AU", "29 cm", "1.00 yr"],
    ["Mars", "6,792 km", "1.3 cm", "1.52 AU", "36 cm", "1.88 yr"],
    ["Jupiter", "142,984 km", "4.5 cm", "5.20 AU", "50 cm", "11.86 yr"],
    ["Saturn", "120,536 km", "3.8 cm", "9.54 AU", "64 cm", "29.46 yr"],
    ["Uranus", "51,118 km", "2.6 cm", "19.2 AU", "76 cm", "84.0 yr"],
    ["Neptune", "49,528 km", "2.5 cm", "30.1 AU", "87 cm", "164.8 yr"],
], [22 * mm, 30 * mm, 27 * mm, 27 * mm, 27 * mm, 27 * mm]))
story.append(P("View 'All', 1× zoom (the app starts at 0.5×). Single-planet view: every body is shown 25 cm in radius at 1×.", "caption"))
story.append(P("8.4 Picking a planet: ray–sphere intersection", "h2"))
story.append(P("|o + t·d − c|² = r²   ⇒   t² + 2b·t + k = 0", "eq"))
story.append(P("b = (o − c)·d,   k = |o − c|² − r²   ⇒   t = −b ± √(b² − k)", "eq"))
story.append(P("o = camera position, d = unit ray direction, c = planet centre, r = radius (inflated 1.6× so small planets are easy to "
               "tap). No real solution (b² − k &lt; 0) means a miss; the smallest t ≥ 0 is the nearest hit."))
story.append(P("8.5 Gestures", "h2"))
story += bullets([
    "<b>Tap</b>: finger down and up within 350 ms, moving less than 24 px.",
    "<b>Drag</b>: yaw += Δx · 0.008 rad.",
    "<b>Pinch</b>: scale = scale<sub>0</sub> · (distance between fingers now / at start), clamped to 0.12–3.",
    "<b>Twist</b>: yaw = yaw<sub>0</sub> − (angle of the finger-to-finger vector now − at start).",
])
story.append(P("8.6 Lighting", "h2"))
story.append(P("Diffuse (Lambert) lighting is proportional to max(0, n·l), where n is the surface normal and l the direction to the light. "
               "n·l = 0 is the terminator (the day/night line). The same dot product drives Earth's city lights and the atmosphere's day side."))

story.append(Spacer(1, 4))

# ---------------------------------------------------------------- 9. build
story.append(P("9. Build, install and test", "h1"))
story.append(P("9.1 Project settings PocketAR needs (project.godot)", "h2"))
story.append(table([
    ["Setting", "Value", "Why"],
    ["renderer/rendering_method", "mobile", "PocketAR targets the Mobile renderer."],
    ["rendering_device/driver.android", "vulkan", "Camera image is drawn with RenderingDevice (Vulkan) shaders."],
    ["rendering_device/fallback_to_opengl3", "false", "OpenGL (Compatibility) is not supported."],
    ["driver/threads/thread_model", "1 (Safe)", "AR calls must happen on the main thread."],
    ["viewport/hdr_2d", "false", "Outer viewport must be SDR."],
    ["staging_buffer/block_size_kb", "4096", "Large enough to upload camera images each frame."],
    ["editor_plugins/enabled", "pocketar/plugin.cfg", "Activates the export plugin."],
], [62 * mm, 34 * mm, 74 * mm], mono_cols=(0, 1)))
story.append(P("9.2 Android export preset (export_presets.cfg)", "h2"))
story.append(table([
    ["Option", "Value", "Why"],
    ["gradle_build/use_gradle_build", "true", "Required to include the AAR + ARCore Maven dependency."],
    ["architectures/arm64-v8a", "true (only)", "ARCore and PocketAR ship 64-bit ARM libraries."],
    ["gradle_build/min_sdk / target_sdk", "29 / 36", "Android 10+ (PocketAR minimum) / current target."],
    ["permissions/camera", "true", "The camera is the tracking input."],
    ["package/unique_name", "edu.cen451.planetsar", "The app's identity on Android."],
    ["pocketar/ar_required", "false", "AR Optional: installs everywhere, explains if unsupported."],
], [62 * mm, 40 * mm, 68 * mm], mono_cols=(0, 1)))
story.append(P("9.3 Commands", "h2"))
story.append(code("""
# Build a debug APK (what was used for this project)
godot --headless --path . --install-android-build-template --export-debug Android build/PlanetsAR.apk

# Install on a phone connected by USB (USB debugging enabled)
adb install -r build/PlanetsAR.apk

# Inspect an APK
aapt2 dump badging build/PlanetsAR.apk
"""))
story.append(P(f"The build produces a signed debug APK of about {apk_mb}. In the editor: <i>Project → Export… → Android → Export Project</i>. "
               "The editor must know the JDK and SDK paths (<i>Editor Settings → Export → Android</i>)."))
story.append(P("9.4 Installing without a cable", "h2"))
story.append(P("Copy the APK to the phone (Drive, Telegram, USB), open it in the Files app, allow <i>Install unknown apps</i> for that app, "
               "and confirm Play Protect's warning (normal for self-built debug apps)."))
story.append(P("9.5 Testing on the PC (no phone)", "h2"))
story.append(P("On desktop, " + M("main.gd") + " uses PocketAR's " + M("ScriptedARInterface") + ", which replays a <b>fixture</b>: "
               "a JSON-lines file with the camera lens on line 1 and, per frame, the camera transform and detected planes. "
               "All app logic runs unchanged. Screenshots were captured with Godot's movie writer:"))
story.append(code("""
godot --path . --resolution 1280x720 --fixed-fps 30 --quit-after 120 \\
      --write-movie shot.png -- --demo=place --view=Earth
#  --demo=planes | place | info | picker     --view=All | Sun | Mercury | … | Neptune
"""))

# ---------------------------------------------------------------- 10. python
story.append(P("10. Python: the PDF generator", "h1"))
story.append(P("Python is used for one thing only: " + M("docs/tools/make_pdf.py") + " builds this PDF with the <b>reportlab</b> library. "
               "The app itself contains no Python."))
story.append(P("10.1 Running it", "h2"))
story.append(code("""
py -m venv .venv                  # optional: a virtual environment keeps packages separate
.venv\\Scripts\\activate
pip install reportlab             # the only dependency
python docs/tools/make_pdf.py     # writes docs/PlanetsAR_StudyGuide.pdf
"""))
story.append(P("10.2 How the script works", "h2"))
story += bullets([
    "<b>Fonts</b>: " + M("pdfmetrics.registerFont(TTFont('UI', 'segoeui.ttf'))") + " embeds Windows' Segoe UI, which contains symbols like ω, π and →.",
    "<b>Styles</b>: a dictionary " + M("ss") + " of " + M("ParagraphStyle") + " objects (font, size, colour, spacing).",
    "<b>Story</b>: a Python list of <i>flowables</i>: " + M("Paragraph") + " (text with mini-HTML: &lt;b&gt;, &lt;i&gt;, &lt;sub&gt;, &lt;font&gt;), "
    + M("Table") + ", " + M("Image") + ", " + M("Preformatted") + " (code), " + M("Spacer") + ", " + M("PageBreak") + ".",
    "<b>Helpers</b> such as " + M("P()") + ", " + M("table()") + ", " + M("code()") + " and " + M("shot()") + " keep the content short.",
    "<b>Diagrams</b> are " + M("Drawing") + " objects built from " + M("Rect, Line, String, Polygon") + "; " + M("arrow()") +
    " computes the arrow-head with " + M("math.atan2, cos, sin") + ".",
    "<b>Layout</b>: " + M("SimpleDocTemplate(...).build(story, onFirstPage=..., onLaterPages=...)") +
    " flows the story onto A4 pages; " + M("on_page()") + " draws the footer on every page.",
])
story.append(P("Python knowledge used here: modules and imports, functions with default arguments, lists, dictionaries, f-strings, "
               "loops with " + M("enumerate") + " and " + M("zip") + ", tuple unpacking (" + M("*GREEN") + "), and " + M("os.path") + " for file paths."))

story.append(Spacer(1, 4))

# ---------------------------------------------------------------- 11. demo checklist
story.append(P("11. Demo checklist: showing Earth", "h1"))
story += bullets([
    "<b>Before class:</b> open the app once, tap <b>View → Earth</b>. The choice is saved, so the app opens on Earth next time.",
    "Charge the phone; make sure <i>Google Play Services for AR</i> is installed and up to date (Play Store).",
    "Pick a <b>well-lit table with texture</b> (wood, a book, a placemat). Avoid glossy, glass or plain white surfaces.",
    "Hold the phone about 50 cm above the table and move it slowly sideways until cyan planes appear, then tap.",
    "Show: <b>drag</b> to spin the globe and find the day/night line with city lights; <b>pinch</b> to make it bigger; "
    "walk around it (it stays on the table: that is the anchor); tap Earth for its facts; <b>Speed 16×</b> to watch the Moon orbit.",
    "Talking points: SLAM tracking with camera + IMU, plane detection, raycast hit test, anchor, the virtual camera copying the real "
    "camera pose and lens, the 23.4° axial tilt, tidal locking of the Moon (it always shows the same face).",
    "If tracking is lost: move slowly back over the textured area. If the globe is in a bad place: <b>Move</b>, then tap a new spot.",
])

# ---------------------------------------------------------------- 12. glossary
story.append(P("12. Glossary", "h1"))
story.append(P("Short definitions of the terms used in this guide, in alphabetical order."))
story.append(table([
    ["Term", "Meaning"],
    ["AAR", "Android Archive: an Android library (code + resources + native libs)."],
    ["Anchor", "A pose that ARCore keeps attached to the real world as its map improves."],
    ["APK", "Android Package: the installable app file."],
    ["ARCore", "Google's AR platform for Android."],
    ["Billboard", "A flat quad that always turns to face the camera."],
    ["Debug keystore", "A signing key for development builds. Android installs only signed APKs."],
    ["6-DoF", "Six degrees of freedom: 3 for position + 3 for rotation."],
    ["Equirectangular", "A world map projection (longitude → x, latitude → y), used to wrap textures on spheres."],
    ["Feature point", "A distinctive image spot ARCore can recognise across frames."],
    ["Fixture", "A recorded AR session used for testing on a PC."],
    ["Fresnel", "Surfaces look brighter/more reflective at grazing angles; used for the atmosphere rim."],
    ["GDExtension", "Godot's system for loading native (C/C++) libraries that add new classes."],
    ["Gradle", "The Android build system."],
    ["Hit test / raycast", "Intersecting a ray (from a screen tap) with detected real-world geometry."],
    ["IMU", "Inertial Measurement Unit: gyroscope + accelerometer."],
    ["Intrinsics", "Camera lens parameters: focal length (fx, fy) and principal point (cx, cy)."],
    ["Maven", "Online repository of Java/Android libraries (Gradle downloads ARCore from Google's Maven)."],
    ["NDK", "Native Development Kit: C/C++ toolchain for Android."],
    ["Plane", "A flat real-world surface detected by ARCore (pose, extents, polygon)."],
    ["Pose", "Position + orientation."],
    ["SDK", "Software Development Kit."],
    ["Shader", "A GPU program that computes vertex positions and pixel colours."],
    ["Signal", "Godot's event mechanism: emit → connected functions run."],
    ["SLAM / VIO", "Simultaneous Localisation And Mapping / Visual-Inertial Odometry: tracking with camera + IMU."],
    ["Terminator", "The line between day and night on a planet."],
    ["Transform", "Matrix that maps a node's local coordinates to its parent's (rotation, scale, position)."],
    ["Vulkan", "Modern low-level graphics API used by Godot's Mobile renderer on Android."],
], [34 * mm, 136 * mm]))

story.append(P("13. Limitations and ideas", "h1"))
story += bullets([
    "No occlusion (real objects do not hide planets); no light estimation; circular, coplanar orbits.",
    "Anchors are not saved between sessions (Cloud Anchors could do that).",
    "Ideas: Galilean moons, dwarf planets, true-scale distance mode, seasons demo (sunlight hitting Earth's tilted axis through a year), voice narration.",
])
story.append(P("14. Credits and further reading", "h1"))
story += bullets([
    "Godot Engine 4.7.2 (MIT) – docs.godotengine.org · PocketAR 0.0.2 by Double Symmetry (MIT) – github.com/doublesymmetry/pocketar",
    "Google ARCore – developers.google.com/ar (fundamentals, supported devices)",
    "Planet textures: Solar System Scope, solarsystemscope.com/textures (CC BY 4.0) · Data: NASA GSFC Planetary Fact Sheet",
    "reportlab – docs.reportlab.com",
])

doc = SimpleDocTemplate(OUT, pagesize=A4, leftMargin=18 * mm, rightMargin=18 * mm, topMargin=16 * mm, bottomMargin=20 * mm,
                        title="Planets AR – Study Guide", author=f"{AUTHOR} ({STUDENT_NO})",
                        subject="How the Planets AR mobile AR project works")
doc.build(story, onFirstPage=on_page, onLaterPages=on_page)
print("wrote", OUT)
