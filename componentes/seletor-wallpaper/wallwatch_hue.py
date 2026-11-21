"""Grupo de cor de cada wallpaper, pro filtro do seletor.

Copiar pra dentro do `scripts/wallwatch` (ver docs/SELETOR-WALLPAPER.md).
Mesmo critério do skwd-wall v1 (MIT, liixini): cor média da imagem em HSL.
  0..11 = matiz, 99 = tons de cinza (saturação abaixo de 10%).
Roda dentro do Python, sem chamar shell, então nome de arquivo com espaço ou aspas não quebra nada.
"""
import colorsys
import json
from pathlib import Path

from PIL import Image

MONO_THRESHOLD = 10  # % de saturação abaixo da qual vira "cinza"


def hue_bucket(path, mono_threshold=MONO_THRESHOLD):
    with Image.open(path) as im:
        r, g, b = im.convert("RGB").resize((1, 1), Image.BOX).getpixel((0, 0))
    h, _l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    hue, sat = h * 360, s * 100
    if sat < mono_threshold:
        return 99
    if hue >= 340 or hue < 25:
        return 0
    return int((hue - 25) // 30) + 1


def buckets_for(thumbs, cache_file):
    """Calcula o grupo de cada miniatura, reaproveitando o cache se a miniatura não mudou.

    thumbs: dict {nome: Path da miniatura}. Devolve {nome: grupo}.
    """
    cache_file = Path(cache_file)
    try:
        cache = json.loads(cache_file.read_text())
    except (OSError, ValueError):
        cache = {}
    out, changed = {}, False
    for name, thumb in thumbs.items():
        mtime = int(Path(thumb).stat().st_mtime)
        hit = cache.get(name)
        if hit and hit.get("mtime") == mtime:
            out[name] = hit["bucket"]
            continue
        try:
            b = hue_bucket(thumb)
        except Exception:
            b = 99
        cache[name] = {"mtime": mtime, "bucket": b}
        out[name] = b
        changed = True
    for gone in set(cache) - set(thumbs):
        del cache[gone]
        changed = True
    if changed:
        cache_file.parent.mkdir(parents=True, exist_ok=True)
        cache_file.write_text(json.dumps(cache))
    return out


if __name__ == "__main__":
    import sys
    folder = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
    thumbs = {p.stem: p for p in sorted(folder.glob("*.png"))}
    print(buckets_for(thumbs, "/tmp/wallpaper-hues-teste.json"))
