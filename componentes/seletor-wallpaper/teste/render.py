"""Renderiza o carrossel offscreen e salva prints, simulando teclado e filtro por cor."""
import colorsys
import glob
import os
import sys

from PIL import Image
from PySide6.QtCore import QTimer, QUrl, Qt, QEvent
from PySide6.QtGui import QGuiApplication, QKeyEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow, QQuickItem
import shiboken6

HERE = os.path.dirname(os.path.abspath(__file__))


def hue_bucket(path, mono_threshold=10):
    """Mesmo critério do skwd-wall v1: média da imagem em HSL -> 0..11 ou 99 (cinza)."""
    with Image.open(path) as im:
        r, g, b = im.convert("RGB").resize((1, 1), Image.BOX).getpixel((0, 0))
    h, _l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    hue, sat = h * 360, s * 100
    if sat < mono_threshold:
        return 99
    if hue >= 340 or hue < 25:
        return 0
    return int((hue - 25) // 30) + 1


thumbs = sorted(glob.glob(os.environ.get("THUMBS", os.path.expanduser("~/.cache/bnsplit/wallpaper-thumbnails")) + "/*.png"))
walls = [
    {"image": t, "thumb": t, "title": os.path.basename(t), "ext": ".png", "bucket": hue_bucket(t)}
    for t in thumbs
]
print("grupos:", {w["title"]: w["bucket"] for w in walls})

app = QGuiApplication(sys.argv)
engine = QQmlApplicationEngine()
engine.rootContext().setContextProperty("wallpapers", walls)
engine.warnings.connect(lambda ws: [print("QML WARN:", w.toString()) for w in ws])
engine.load(QUrl.fromLocalFile(os.path.join(HERE, "preview.qml")))
if not engine.rootObjects():
    print("FALHOU AO CARREGAR")
    sys.exit(1)
win = engine.rootObjects()[0]
qwin = shiboken6.wrapInstance(shiboken6.getCppPointer(win)[0], QQuickWindow)
carousel = win.findChild(object, "carousel")
qwin.requestActivate()
lv = win.findChild(QQuickItem, "sliceList")
print("lista:", lv)

steps = []


def shot(name):
    def f():
        qwin.grabWindow().save(os.path.join(HERE, name))
        print("print:", name, "| índice:", carousel.property("currentIndex"))
    return f


def key(k, mods=Qt.NoModifier):
    def f():
        lv.forceActiveFocus()
        target = lv
        for t in (QEvent.KeyPress, QEvent.KeyRelease):
            QGuiApplication.sendEvent(target, QKeyEvent(t, k, mods))
    return f


def set_filter(v):
    def f():
        win.setProperty("hueFilter", v)
    return f


plan = [
    (1500, shot("shot1-inicio.png")),
    (100, key(Qt.Key_Right)), (100, key(Qt.Key_Right)), (100, key(Qt.Key_Right)),
    (1200, shot("shot2-tres-pra-direita.png")),
    (100, key(Qt.Key_Right, Qt.ShiftModifier)),
    (1200, shot("shot3-shift-direita.png")),
    (100, set_filter(int(sys.argv[1]) if len(sys.argv) > 1 else 0)),
    (1200, shot("shot4-filtro.png")),
    (100, key(Qt.Key_Return)),
    (300, app.quit),
]

t = 0
for delay, fn in plan:
    t += delay
    QTimer.singleShot(t, fn)
app.exec()
