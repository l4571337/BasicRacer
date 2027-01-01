"""Paint the first Story Mode garage page as a layered Krita document.

Run inside Krita's Python environment (PyKrita + PyQt5), not with system Python.
The accompanying autorun wrapper imports this file and calls main(). By default
the runtime PNG goes to assets/story and the editable KRA to docs/story (which
is Godot-ignored). STORY_ART_OUTPUT, STORY_ART_KRA, and STORY_ART_STATUS can
override those paths for an isolated test run.

The artwork is original procedural comic-style linework and color. Every named
Krita paint layer is also composited to a PNG so the game and the editable KRA
stay reproducible without external image dependencies.
"""

import hashlib
import math
import os
from pathlib import Path
import random
import traceback

from krita import Krita
from PyQt5.QtCore import QPointF, QRectF, Qt, QTimer
from PyQt5.QtGui import (
    QBrush,
    QColor,
    QFont,
    QImage,
    QLinearGradient,
    QPainter,
    QPainterPath,
    QPen,
    QPolygonF,
    QRadialGradient,
)

WIDTH = 1280
HEIGHT = 720
INK = "#17283a"
CREAM = "#fff1d2"
GOLD = "#f2c14e"
CORAL = "#e98468"
TEAL = "#4f8b8b"
LAVENDER = "#a99ac8"


def color(value, alpha=255):
    result = QColor(value)
    result.setAlpha(alpha)
    return result


def pen(value=INK, width=3.0, alpha=255):
    result = QPen(color(value, alpha), width)
    result.setCapStyle(Qt.RoundCap)
    result.setJoinStyle(Qt.RoundJoin)
    return result


def points(values):
    return QPolygonF([QPointF(float(x), float(y)) for x, y in values])


def polygon(painter, values, fill, outline=INK, width=3.0):
    shape = points(values)
    if fill is not None:
        painter.setBrush(QBrush(color(fill) if isinstance(fill, str) else fill))
    else:
        painter.setBrush(Qt.NoBrush)
    painter.setPen(pen(outline, width) if outline else Qt.NoPen)
    painter.drawPolygon(shape)


def polyline(painter, values, stroke=INK, width=3.0, alpha=255):
    painter.setBrush(Qt.NoBrush)
    painter.setPen(pen(stroke, width, alpha))
    painter.drawPolyline(points(values))


def rounded(painter, rect, radius, fill, outline=INK, width=3.0):
    painter.setBrush(QBrush(color(fill) if isinstance(fill, str) else fill) if fill is not None else Qt.NoBrush)
    painter.setPen(pen(outline, width) if outline else Qt.NoPen)
    painter.drawRoundedRect(QRectF(*rect), radius, radius)


def ellipse(painter, rect, fill, outline=INK, width=3.0):
    painter.setBrush(QBrush(color(fill) if isinstance(fill, str) else fill) if fill is not None else Qt.NoBrush)
    painter.setPen(pen(outline, width) if outline else Qt.NoPen)
    painter.drawEllipse(QRectF(*rect))


def line(painter, x1, y1, x2, y2, stroke=INK, width=3.0, alpha=255):
    painter.setPen(pen(stroke, width, alpha))
    painter.drawLine(QPointF(x1, y1), QPointF(x2, y2))


def label(painter, rect, text, size=16, fill=INK, bold=False, italic=False, align=Qt.AlignCenter):
    font = QFont("DejaVu Sans", size)
    font.setBold(bold)
    font.setItalic(italic)
    painter.setFont(font)
    painter.setPen(pen(fill, 1.0))
    painter.drawText(QRectF(*rect), int(align), text)


def new_image():
    image = QImage(WIDTH, HEIGHT, QImage.Format_ARGB32)
    image.fill(Qt.transparent)
    return image


def begin_paint(image):
    painter = QPainter(image)
    painter.setRenderHint(QPainter.Antialiasing, True)
    painter.setRenderHint(QPainter.TextAntialiasing, True)
    painter.setRenderHint(QPainter.SmoothPixmapTransform, True)
    return painter


def draw_wall(painter):
    gradient = QLinearGradient(0, 0, 0, HEIGHT)
    gradient.setColorAt(0.0, color("#203b4b"))
    gradient.setColorAt(0.58, color("#315463"))
    gradient.setColorAt(1.0, color("#1d3542"))
    painter.fillRect(QRectF(0, 0, WIDTH, HEIGHT), gradient)

    glow = QRadialGradient(QPointF(1015, 315), 330)
    glow.setColorAt(0.0, color("#f7d9a0", 38))
    glow.setColorAt(0.55, color("#9fc4ca", 18))
    glow.setColorAt(1.0, color("#17283a", 0))
    painter.fillRect(QRectF(680, 0, 600, 650), glow)

    # Broad, imperfect plaster bands and panel seams keep the wall illustrated
    # without competing with the live character on the right.
    painter.setPen(Qt.NoPen)
    painter.setBrush(color("#8fb0b3", 12))
    for y, h in ((112, 34), (268, 22), (414, 42)):
        painter.drawRoundedRect(QRectF(0, y, WIDTH, h), 18, 18)
    for x in (28, 536, 792, 1244):
        line(painter, x, 84, x - 5, 515, "#122c3a", 3, 85)
        line(painter, x + 4, 84, x - 1, 515, "#72909a", 1, 45)

    floor = QLinearGradient(0, 500, 0, HEIGHT)
    floor.setColorAt(0.0, color("#36545a"))
    floor.setColorAt(1.0, color("#1c323c"))
    painter.fillRect(QRectF(0, 500, WIDTH, 220), floor)
    rounded(painter, (-10, 492, 1300, 24), 4, "#172c38", None)
    line(painter, 0, 493, WIDTH, 493, "#78908e", 3, 130)
    for y in (552, 626, 700):
        line(painter, 0, y, WIDTH, y + 8, "#122a35", 3, 100)
        line(painter, 0, y + 4, WIDTH, y + 12, "#67817e", 1, 45)
    for x, y in ((90, 500), (360, 552), (690, 500), (980, 552), (1180, 626)):
        line(painter, x, y, x - 34, y + 52, "#142c37", 2, 80)

    # A few hand-drawn wall cracks, kept away from Mina's silhouette.
    polyline(painter, [(528, 92), (518, 112), (526, 128), (516, 148)], "#142c3a", 2, 100)
    polyline(painter, [(518, 112), (505, 119)], "#142c3a", 2, 100)


def pine(painter, x, y, scale=1.0, fill="#285449"):
    line(painter, x, y - 28 * scale, x, y + 8 * scale, "#493f38", max(1.0, 3 * scale))
    for offset, width, height in ((0, 18, 34), (12, 23, 38), (26, 28, 42)):
        polygon(
            painter,
            [(x, y - (offset + height) * scale), (x - width * scale, y - offset * scale),
             (x + width * scale, y - offset * scale)],
            fill,
            "#234653",
            max(1.0, 1.5 * scale),
        )


def draw_window(painter):
    # Warm light cast onto the wall, then the deep comic outline and sill.
    polygon(painter, [(82, 382), (500, 382), (710, 520), (180, 520)], color("#ffe6a7", 18), None)
    rounded(painter, (52, 82, 480, 334), 12, color("#0d2230", 80), None)
    rounded(painter, (60, 76, 468, 330), 10, "#e7d7b5", INK, 6)
    rounded(painter, (78, 94, 432, 294), 3, "#8bd3ff", INK, 4)

    sky = QLinearGradient(0, 96, 0, 386)
    sky.setColorAt(0.0, color("#72c6e5"))
    sky.setColorAt(0.58, color("#b9d9d5"))
    sky.setColorAt(1.0, color("#ffd39a"))
    painter.fillRect(QRectF(82, 98, 424, 286), sky)

    sun_glow = QRadialGradient(QPointF(425, 156), 70)
    sun_glow.setColorAt(0.0, color("#fff4b0", 210))
    sun_glow.setColorAt(0.45, color("#ffe8a0", 75))
    sun_glow.setColorAt(1.0, color("#ffe8a0", 0))
    painter.fillRect(QRectF(350, 90, 150, 140), sun_glow)
    ellipse(painter, (400, 131, 50, 50), "#fff1a8", None)

    # Rounded comic clouds.
    painter.setPen(Qt.NoPen)
    painter.setBrush(color("#fff7e8", 185))
    for rect in ((116, 137, 92, 24), (138, 124, 48, 38), (350, 196, 90, 22), (374, 184, 42, 32)):
        painter.drawRoundedRect(QRectF(*rect), 14, 14)

    polygon(painter, [(82, 340), (176, 208), (246, 296), (342, 176), (506, 340), (506, 384), (82, 384)],
            "#789aa5", "#405e6d", 3)
    polygon(painter, [(176, 208), (139, 254), (163, 246), (178, 263), (194, 244), (213, 255)],
            "#f7f1df", None)
    polygon(painter, [(342, 176), (298, 232), (326, 219), (343, 238), (362, 216), (386, 232)],
            "#fff5e4", None)
    polygon(painter, [(82, 384), (198, 262), (284, 350), (392, 238), (506, 356), (506, 384)],
            "#4f7480", "#354f60", 3)
    polygon(painter, [(198, 262), (166, 300), (190, 289), (204, 305), (220, 288), (234, 302)],
            "#eef2e6", None)
    polygon(painter, [(392, 238), (356, 282), (383, 269), (397, 286), (414, 267), (432, 283)],
            "#f5f1e4", None)
    polygon(painter, [(82, 356), (160, 330), (246, 356), (340, 324), (424, 352), (506, 330), (506, 384), (82, 384)],
            "#3f6d62", None)
    for x, y, scale in ((112, 366, 0.55), (146, 372, 0.72), (454, 368, 0.62), (480, 374, 0.48), (264, 374, 0.45)):
        pine(painter, x, y, scale)

    # Glass reflections sit below the frame and muntins.
    polygon(painter, [(104, 104), (158, 104), (280, 382), (226, 382)], color("#ffffff", 24), None)
    polygon(painter, [(372, 104), (398, 104), (492, 264), (492, 306)], color("#ffffff", 18), None)

    # Cream frame with dark ink on both sides.
    rounded(painter, (282, 88, 16, 306), 3, "#f4e7ca", INK, 3)
    rounded(painter, (72, 238, 444, 16), 3, "#f4e7ca", INK, 3)
    rounded(painter, (48, 398, 492, 26), 7, "#f0dfbc", INK, 5)
    line(painter, 62, 404, 526, 404, "#fff7df", 3, 180)
    rounded(painter, (82, 72, 424, 24), 8, "#c98567", INK, 4)
    for x in range(96, 500, 32):
        line(painter, x, 77, x + 8, 91, "#8f554b", 2, 100)


def draw_pegboard(painter):
    rounded(painter, (556, 112, 222, 262), 12, color("#102733", 75), None)
    rounded(painter, (548, 104, 222, 262), 12, "#a96f4d", INK, 5)
    rounded(painter, (562, 118, 194, 234), 7, "#d6a56d", "#714b3d", 3)
    painter.setPen(Qt.NoPen)
    painter.setBrush(color("#705342", 95))
    for y in range(136, 344, 22):
        for x in range(578, 748, 22):
            painter.drawEllipse(QPointF(x, y), 2.2, 2.2)

    # Hammer.
    line(painter, 608, 168, 596, 260, "#493f3d", 10)
    line(painter, 608, 168, 596, 260, "#b97b50", 6)
    rounded(painter, (578, 150, 64, 24), 6, "#607d88", INK, 4)
    polygon(painter, [(642, 150), (658, 156), (642, 174)], "#607d88", INK, 3)

    # Wrench and screwdrivers.
    line(painter, 680, 172, 666, 266, "#4c626c", 11)
    line(painter, 680, 172, 666, 266, "#b8c6c3", 6)
    ellipse(painter, (664, 146, 32, 32), None, "#4c626c", 7)
    polygon(painter, [(664, 158), (680, 145), (696, 158)], "#d6a56d", None)
    for x, handle in ((718, CORAL), (742, GOLD)):
        line(painter, x, 184, x - 8, 254, "#53666c", 5)
        rounded(painter, (x - 9, 148, 18, 48), 8, handle, INK, 3)
        line(painter, x - 7, 254, x - 10, 270, "#d5ddd8", 3)

    # Small shelf, parts boxes, and a handwritten setup card.
    rounded(painter, (570, 302, 176, 16), 4, "#755046", INK, 3)
    rounded(painter, (584, 266, 54, 36), 4, "#6f9a92", INK, 3)
    label(painter, (584, 271, 54, 24), "BOLTS", 9, CREAM, True)
    rounded(painter, (648, 274, 42, 28), 4, "#e7d7b5", INK, 3)
    line(painter, 656, 284, 682, 284, "#8c6a58", 2)
    line(painter, 656, 291, 676, 291, "#8c6a58", 2)
    polygon(painter, [(704, 264), (742, 264), (738, 302), (708, 302)], "#fff0c9", INK, 2)
    label(painter, (706, 268, 34, 18), "SETUP", 8, INK, True)
    polyline(painter, [(712, 291), (720, 284), (732, 294)], CORAL, 2)

    # A loosely coiled cable adds a cute hand-drawn silhouette.
    path = QPainterPath(QPointF(770, 132))
    path.cubicTo(QPointF(800, 160), QPointF(778, 196), QPointF(792, 224))
    path.cubicTo(QPointF(804, 252), QPointF(778, 270), QPointF(786, 292))
    painter.setBrush(Qt.NoBrush)
    painter.setPen(pen("#263e4a", 4))
    painter.drawPath(path)


def draw_workbench(painter):
    # Legs and lower shelf are mostly covered by the dialogue panel, but remain
    # present in the editable painting for other layouts.
    rounded(painter, (82, 448, 28, 150), 5, "#674334", INK, 4)
    rounded(painter, (692, 448, 28, 150), 5, "#674334", INK, 4)
    rounded(painter, (102, 534, 598, 20), 4, "#6f4939", INK, 4)
    polygon(painter, [(40, 424), (732, 424), (782, 452), (26, 452)], "#b87b50", INK, 5)
    rounded(painter, (26, 450, 756, 42), 4, "#835239", INK, 5)
    line(painter, 42, 433, 738, 433, "#e0a56f", 3, 170)
    for y, x1, x2 in ((463, 54, 330), (477, 420, 748), (438, 180, 480), (443, 540, 700)):
        polyline(painter, [(x1, y), ((x1 + x2) * 0.5, y - 3), (x2, y + 1)], "#5f3d32", 2, 105)
    for x in (62, 748):
        ellipse(painter, (x - 5, 461, 10, 10), "#d5b07a", "#4c352f", 2)

    # A small plant at the far left balances the window.
    polygon(painter, [(104, 392), (154, 392), (146, 428), (114, 428)], "#d77f62", INK, 4)
    ellipse(painter, (102, 384, 54, 16), "#f0aa7d", INK, 3)
    for dx, dy, angle in ((-18, -42, -0.5), (0, -58, 0.1), (20, -40, 0.55)):
        painter.save()
        painter.translate(130 + dx * 0.25, 392 + dy * 0.35)
        painter.rotate(angle * 57)
        ellipse(painter, (-10, dy * 0.45, 20, 42), "#5c9470", "#284c45", 2)
        painter.restore()


def draw_invitation_and_helmet(painter):
    # Soft contact shadows anchor the props to the bench.
    painter.setPen(Qt.NoPen)
    painter.setBrush(color("#172533", 65))
    painter.drawEllipse(QRectF(314, 414, 238, 24))
    painter.drawEllipse(QRectF(552, 414, 148, 22))

    # Handwritten invitation, deliberately large enough to read above dialogue.
    painter.save()
    painter.translate(420, 366)
    painter.rotate(-7)
    rounded(painter, (-98, -52, 200, 112), 5, color("#172533", 55), None)
    rounded(painter, (-104, -58, 200, 112), 5, "#fff3d4", INK, 4)
    polygon(painter, [(-38, -64), (34, -64), (30, -45), (-42, -45)], color("#e98468", 215), None)
    label(painter, (-92, -43, 176, 26), "ALPINE RING", 17, INK, True)
    label(painter, (-92, -15, 176, 24), "ONE CLEAN RUN", 14, "#9a5547", True)
    label(painter, (-90, 12, 110, 22), "Mina -", 12, INK, False, True, Qt.AlignLeft)
    # A tiny hand-drawn circuit and finish flag.
    path = QPainterPath(QPointF(12, 38))
    path.cubicTo(QPointF(-2, 12), QPointF(62, 4), QPointF(70, 24))
    path.cubicTo(QPointF(78, 45), QPointF(30, 48), QPointF(12, 38))
    painter.setBrush(Qt.NoBrush)
    painter.setPen(pen("#5c7f86", 2))
    painter.drawPath(path)
    line(painter, 70, 10, 70, 34, INK, 2)
    polygon(painter, [(71, 10), (88, 15), (71, 21)], CORAL, INK, 1)
    painter.restore()

    # Pencil beside the note.
    painter.save()
    painter.translate(300, 424)
    painter.rotate(11)
    rounded(painter, (-70, -6, 126, 12), 3, GOLD, INK, 2)
    polygon(painter, [(56, -6), (76, 0), (56, 6)], "#e8c99a", INK, 2)
    polygon(painter, [(70, -2), (76, 0), (70, 2)], INK, None)
    rounded(painter, (-76, -6, 14, 12), 3, CORAL, INK, 2)
    painter.restore()

    # Mina's cream helmet with lavender panels and a gold center stripe.
    ellipse(painter, (558, 334, 126, 100), "#f4e8cf", INK, 5)
    rounded(painter, (554, 388, 134, 40), 15, "#e6d7bd", INK, 5)
    polygon(painter, [(560, 374), (578, 348), (592, 342), (580, 389), (560, 400)], LAVENDER, INK, 3)
    polygon(painter, [(682, 374), (664, 348), (650, 342), (662, 389), (682, 400)], LAVENDER, INK, 3)
    rounded(painter, (614, 336, 18, 62), 8, GOLD, INK, 2)
    rounded(painter, (576, 380, 94, 34), 13, "#31485a", INK, 4)
    polygon(painter, [(586, 386), (642, 386), (626, 394), (586, 396)], color("#a9d8df", 150), None)
    line(painter, 566, 414, 676, 414, "#fff6df", 3, 170)
    # Small star emblem.
    star = []
    for index in range(10):
        angle = -math.pi / 2 + index * math.pi / 5
        radius = 10 if index % 2 == 0 else 4
        star.append((625 + math.cos(angle) * radius, 365 + math.sin(angle) * radius))
    polygon(painter, star, GOLD, INK, 1.5)

    # Mug and two quiet steam curls at the right end of the bench.
    rounded(painter, (714, 384, 42, 42), 8, "#7fb1aa", INK, 4)
    ellipse(painter, (748, 392, 24, 26), None, INK, 4)
    ellipse(painter, (718, 380, 34, 10), "#d9f0df", INK, 3)
    for x in (726, 742):
        path = QPainterPath(QPointF(x, 374))
        path.cubicTo(QPointF(x - 10, 360), QPointF(x + 12, 350), QPointF(x, 334))
        painter.setBrush(Qt.NoBrush)
        painter.setPen(pen("#f5e7cb", 2, 145))
        painter.drawPath(path)


def draw_comic_light(painter):
    # Sparse halftone and grain are concentrated on the painted set, leaving a
    # clean pocket for the live 3D character at x=810..1230.
    rng = random.Random(3847115971111863931 % (2 ** 32))
    painter.setPen(Qt.NoPen)
    for index in range(1500):
        x = rng.randrange(0, 805)
        y = rng.randrange(82, 500)
        alpha = rng.randrange(5, 15)
        painter.setBrush(color("#fff4d6" if index % 3 else "#102636", alpha))
        painter.drawEllipse(QPointF(x, y), 0.7, 0.7)
    for y in range(450, 492, 9):
        for x in range(52, 240, 9):
            painter.setBrush(color("#102636", 24))
            painter.drawEllipse(QPointF(x + (y % 18) * 0.25, y), 1.5, 1.5)

    # Dust motes in the window light.
    for x, y, radius in ((280, 208, 3), (344, 286, 2), (474, 242, 3), (534, 336, 2), (388, 396, 3), (664, 300, 2)):
        ellipse(painter, (x - radius, y - radius, radius * 2, radius * 2), color("#fff3c4", 115), None)
        line(painter, x - radius * 2, y, x + radius * 2, y, "#fff3c4", 1, 75)
        line(painter, x, y - radius * 2, x, y + radius * 2, "#fff3c4", 1, 75)

    # Short ink accents and warm edge highlights complete the comic language.
    for values in (
        [(36, 344), (26, 362), (34, 380)],
        [(516, 448), (532, 456), (520, 466)],
        [(796, 382), (804, 398), (798, 414)],
        [(524, 286), (534, 298), (528, 312)],
    ):
        polyline(painter, values, "#f7dfac", 2, 110)


def composite_layers(layers):
    result = new_image()
    painter = begin_paint(result)
    for _, image in layers:
        painter.drawImage(0, 0, image)
    painter.end()
    return result


def add_krita_layer(document, name, image, previous):
    node = document.createNode(name, "paintlayer")
    document.rootNode().addChildNode(node, previous)
    data = image.constBits().asstring(image.sizeInBytes())
    node.setPixelData(data, 0, 0, WIDTH, HEIGHT)
    node.setOpacity(255)
    return node


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main():
    repo = Path(__file__).resolve().parents[1]
    output = Path(os.environ.get("STORY_ART_OUTPUT", str(repo / "assets" / "story")))
    if os.environ.get("STORY_ART_KRA"):
        kra_path = Path(os.environ["STORY_ART_KRA"])
    elif "STORY_ART_OUTPUT" in os.environ:
        # An isolated test keeps both products in its temporary directory.
        kra_path = output / "garage_invitation.kra"
    else:
        kra_path = repo / "docs" / "story" / "garage_invitation.kra"
    status = Path(os.environ.get("STORY_ART_STATUS", str(output / "status.txt")))
    png_path = output / "garage_invitation.png"
    output.mkdir(parents=True, exist_ok=True)
    kra_path.parent.mkdir(parents=True, exist_ok=True)
    status.parent.mkdir(parents=True, exist_ok=True)
    document = None

    def finish(ok, detail):
        try:
            if ok:
                detail += "\nKRA_SHA256 " + sha256(kra_path)
                detail += "\nPNG_SHA256 " + sha256(png_path)
            status.write_text(("OK\n" if ok else "ERROR\n") + detail + "\n", encoding="utf-8")
        except Exception:
            status.write_text("ERROR\n" + traceback.format_exc(), encoding="utf-8")

    try:
        app = Krita.instance()
        document = app.createDocument(
            WIDTH, HEIGHT, "Mina - The Invitation", "RGBA", "U8", "sRGB built-in", 72
        )
        app.activeWindow().addView(document)

        layers = []

        def paint_layer(name, callback):
            image = new_image()
            painter = begin_paint(image)
            callback(painter)
            painter.end()
            layers.append((name, image))

        paint_layer("01 Wall and floor", draw_wall)
        paint_layer("02 Alpine window", draw_window)
        paint_layer("03 Pegboard and tools", draw_pegboard)
        paint_layer("04 Workbench", draw_workbench)
        paint_layer("05 Invitation and helmet", draw_invitation_and_helmet)
        paint_layer("06 Comic ink and light", draw_comic_light)

        previous = None
        for name, image in layers:
            previous = add_krita_layer(document, name, image, previous)
        document.setActiveNode(previous)
        document.refreshProjection()

        png_ok = composite_layers(layers).save(str(png_path), "PNG")
        if not png_ok:
            raise RuntimeError("Could not write composited PNG: " + str(png_path))
        kra_ok = document.saveAs(str(kra_path))
        if not kra_ok:
            raise RuntimeError("Krita saveAs rejected: " + str(kra_path))

        # Do not call waitForDone() in the autorun: it blocked the earlier paint
        # test. A timer lets Krita's event loop finish the save, then records
        # hashes and layer metadata for the external validation step.
        def saved():
            finish(True, "1280x720\nLAYERS %d\n%s\nKRA %s\nPNG %s" % (
                len(layers), "\n".join(name for name, _ in layers), kra_path, png_path
            ))

        QTimer.singleShot(4000, saved)
    except Exception:
        finish(False, traceback.format_exc())


if __name__ == "__main__":
    main()
