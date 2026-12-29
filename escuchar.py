"""Lo que «musica» sabe de cada canción aparte de ponerla: gustos, letra y voces de la torreta."""
import difflib, hashlib, json, random, re, subprocess, time, unicodedata, urllib.error, urllib.parse, urllib.request
from pathlib import Path

DATOS = Path.home() / ".local/share/musica-escritorio"
GUSTOS, VOCES = DATOS / "gustos.json", DATOS / "voces"
LETRAS = Path.home() / ".cache/musica-escritorio/letras"
MUDO = Path.home() / ".local/share/glados/mudo"  # si GLaDOS está sin voz, la torreta también


def llano(t):
    t = "".join(c for c in unicodedata.normalize("NFD", str(t).lower()) if not unicodedata.combining(c))
    return " ".join(re.sub(r"[^\w\s]", " ", t).split())


# --- Gustos ---
def gustos():
    try:
        return {"vetadas": [], "gustan": []} | json.loads(GUSTOS.read_text())
    except (OSError, ValueError):
        return {"vetadas": [], "gustan": []}


def guardar(g):
    DATOS.mkdir(parents=True, exist_ok=True)
    tmp = GUSTOS.with_suffix(".tmp")
    tmp.write_text(json.dumps(g, ensure_ascii=False, indent=1))
    tmp.chmod(0o600)
    tmp.replace(GUSTOS)


def es(c, otra):
    """La misma canción: por su id, o por título y algún artista (MPRIS no da el id)."""
    if c.get("video_id") and c["video_id"] == otra.get("video_id"):
        return True
    if llano(c["title"]) != llano(otra["title"]):
        return False
    a, b = llano(c["artists"]), llano(otra["artists"])
    return bool(a and b) and (a in b or b in a)


def vetada(c):
    return any(es(c, v) for v in gustos()["vetadas"])


def apuntar(c, donde):
    """donde: vetadas o gustan. Lo último que se dice manda."""
    g = {k: [x for x in v if not es(c, x)] for k, v in gustos().items()}
    g[donde] = (g[donde] + [{k: c[k] for k in ("video_id", "title", "artists")}])[-500:]
    guardar(g)


def perdonar(texto):
    g, q = gustos(), llano(texto)
    fuera = [v for v in g["vetadas"] if q and q in llano(v["title"] + " " + v["artists"])]
    if fuera:
        g["vetadas"] = [v for v in g["vetadas"] if v not in fuera]
        guardar(g)
    return fuera


# --- Letra: LRCLIB, la misma base libre que usa Metrolist. Solo se le manda título y artista ---
def tiempos(lrc):
    lineas = []
    for l in lrc.splitlines():
        marcas = re.findall(r"\[(\d+):(\d+(?:\.\d+)?)\]", l)
        texto = re.sub(r"\[[^\]]*\]|<[^>]*>", "", l).strip()
        lineas += [[round((int(m) * 60 + float(s)) * 1000), texto] for m, s in marcas]
    return sorted(lineas)


def letra(titulo, artista, segundos):
    f = LETRAS / (hashlib.sha1(f"{titulo}|{artista}|{round(segundos)}".encode()).hexdigest() + ".json")
    if f.exists():
        return json.loads(f.read_text())
    limpio = re.sub(r"\s*[\(\[][^\)\]]*(?:official|oficial|video|audio|lyric|letra|visuali[sz]er|feat\.?|ft\.?|remaster)[^\)\]]*[\)\]]", "", titulo, flags=re.I).strip() or titulo
    primero = re.split(r",| & | y | feat\.? | ft\.? ", artista)[0].strip()
    if not llano(limpio):
        return []
    pares = [(limpio, primero)]
    if " - " in limpio:  # vídeos de YouTube: «Artista - Título»
        a, t = limpio.split(" - ", 1)
        pares.append((t.strip(), a.strip()))
    mejor = None
    for t, a in pares:
        p = urllib.request.Request("https://lrclib.net/api/search?" + urllib.parse.urlencode({"track_name": t, "artist_name": a}),
                                   headers={"User-Agent": "letra-escritorio/1.0"})
        try:
            with urllib.request.urlopen(p, timeout=12) as r:
                hay = json.load(r)
        except (OSError, ValueError):
            return []  # sin red: no se guarda, para probar otra vez
        hay = [x for x in hay if x.get("syncedLyrics") and abs(x["duration"] - segundos) <= 6 and llano(t) in llano(x["name"])]
        if hay:
            mejor = min(hay, key=lambda x: abs(x["duration"] - segundos))
            break
    lineas = tiempos(mejor["syncedLyrics"]) if mejor else []
    LETRAS.mkdir(parents=True, exist_ok=True)
    f.write_text(json.dumps(lineas, ensure_ascii=False))
    return lineas


# --- Elegir bien ---
VERSIONES = {"cover", "karaoke", "remix", "live", "directo", "vivo", "instrumental", "8d", "nightcore", "slowed", "sped", "tribute",
             "tributo", "acoustic", "acustico", "acustica", "reaction", "loop", "hour", "hora", "piano", "orchestral", "lofi", "mashup", "version"}


def parecido(p, c):
    """De 0 a 1, cuánto se parece una canción a lo pedido: {"titulo", "artista"} o solo {"busqueda"}."""
    titulo, artista, libre = (llano(p.get(k) or "") for k in ("titulo", "artista", "busqueda"))
    suyo, de = llano(c["title"]), llano(c["artists"])
    corto = llano(re.sub(r"[\(\[].*?[\)\]]", "", c["title"])) or suyo
    if titulo:
        nota = max(difflib.SequenceMatcher(None, titulo, x).ratio() for x in (suyo, corto))
        if f" {titulo} " in f" {suyo} ":
            nota = max(nota, 0.9)
        if artista:
            suyos = [x for x in (llano(y) for y in re.split(r",|&| y | con | feat", c["artists"])) if x] + [de]
            nota = 0.6 * nota + 0.4 * max(1.0 if x == artista or f" {artista} " in f" {x} " else difflib.SequenceMatcher(None, artista, x).ratio() for x in suyos)
        else:
            nota *= 0.8  # sin artista puede ser otra con el mismo nombre
    else:
        q, todo = set(libre.split()), set((suyo + " " + de).split())
        nota = 0.85 * len(q & todo) / len(q) if q else 0
        nota = min(nota, 0.4 + 0.45 * len(set(corto.split()) & q) / max(1, len(corto.split())))
    if (set(suyo.split()) & VERSIONES) - set(f"{titulo} {libre}".split()):
        nota -= 0.3
    return max(0.0, nota)


BUSQUEDAS = Path.home() / ".cache/musica-escritorio/busquedas"
CASTIGO = BUSQUEDAS.parent / "sin-buscar"  # cuándo rechazó YouTube la última búsqueda


def guardada(q, dias=14):
    f = BUSQUEDAS / (hashlib.sha1(llano(q).encode()).hexdigest() + ".json")
    try:
        if time.time() - f.stat().st_mtime < dias * 86400:
            return json.loads(f.read_text())
    except (OSError, ValueError):
        pass
    return None


def guardar_busqueda(q, r):
    BUSQUEDAS.mkdir(parents=True, exist_ok=True, mode=0o700)
    (BUSQUEDAS / (hashlib.sha1(llano(q).encode()).hexdigest() + ".json")).write_text(json.dumps(r, ensure_ascii=False))


def castigada():
    """YouTube rechaza las búsquedas si se le hacen muchas seguidas: se le deja en paz cinco minutos."""
    try:
        return time.time() - CASTIGO.stat().st_mtime < 300
    except OSError:
        return False


# --- Voces ---
def voz(que):
    """Una frase de la torreta en español, sacada de Portal 2: coger, volcar, pausa o adios."""
    hay = sorted(VOCES.glob(que + "-*.ogg"))
    if hay and not MUDO.exists():
        subprocess.run(["pw-play", "--volume", "0.8", str(hay[0] if que == "pausa" and random.random() < .5 else random.choice(hay))],
                       capture_output=True, timeout=10)
    return {"voz": que}
