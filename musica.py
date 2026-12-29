#!/usr/bin/python3
"""Mando de Metrolist para la barra, la torreta y GLaDOS. Responde siempre con una línea de JSON.

musica clave                    pide la clave de la API en una ventana y la guarda en el llavero
musica estado                   lo que suena, y si se oculta el contenido explícito
musica buscar <texto>           hasta 8 canciones
musica poner <id>               la pone ya y sigue con parecidas
musica elegir <json>            como poner, con {"video_id","title","artists"}: le quita el veto si lo tenía
musica candidatas <json>        {"titulo","artista"} o {"busqueda"}: las que pueden ser, primero de tus listas
musica pinchar <texto>          pone la que más se parezca
musica listas                   los nombres de tus listas
musica lista <nombre>           pone la que más se parezca («mezclar» delante la pone en aleatorio)
musica torreta [no|vuelve]      la saca (GLaDOS al pinchar), la esconde con ella, o la devuelve si estaba
musica sesion <json>            {"canciones":[{"b":"artista canción","f":"frase"}],"minutos":60}: las pone seguidas
musica vetar                    la que suena no vuelve a salir, y pasa a la siguiente
musica perdonar <texto>         le quita el veto
musica mas                      apunta que gusta la que suena, y sigue con parecidas
musica gustos                   lo apuntado
musica cancion <json>           {"title","artists","segundos","letra"}: si está vetada, y su letra con tiempos
musica voz <coger|volcar|pausa|adios>   la torreta dice algo
musica orden <pause|resume|toggle|next|previous>
musica guardar                  guarda lo que suena en la lista «Guardadas»
musica volumen <0-100>          solo el de Metrolist
musica dormir <minutos>         0 lo quita
musica explicito [alternar|ocultar|mostrar]
Con MUSICA_RETENER=1, poner, pinchar y lista la dejan cargada en pausa (para que GLaDOS hable antes).
musica abrir                    arranca Metrolist en segundo plano
"""
import difflib, json, os, re, subprocess, sys, time, unicodedata, urllib.error, urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
import escuchar

PUERTO = 8777  # el 8765 de serie lo usa Mando PC
AJUSTES = Path.home() / ".config/metrolist/settings.properties"
APP = Path.home() / ".local/opt/metrolist"
BUS = ("busctl", "--user", "--timeout=5", "call", "org.mpris.MediaPlayer2.metrolist", "/org/mpris/MediaPlayer2")
LISTA = "Guardadas"
LISTAS = Path.home() / ".cache/musica-escritorio/listas.json"
BIBLIOTECA = LISTAS.with_name("biblioteca.json")
RECHAZO = "YouTube está rechazando las búsquedas; suele pasarse en un rato. Lo que tienes en tus listas sí puedo ponerlo"
LLAVE = ("servicio", "musica-escritorio")


class Fallo(Exception):
    pass


class Rechazo(Fallo):
    """YouTube no deja buscar."""


class NoExiste(Fallo):
    """Orden que esta versión de Metrolist aún no tiene (la 14.2.1 trae pocas)."""


def abierta():
    r = subprocess.run(["busctl", "--user", "status", BUS[4]], capture_output=True)
    return r.returncode == 0


def clave():
    r = subprocess.run(["secret-tool", "lookup", *LLAVE], capture_output=True, text=True)
    if not r.stdout.strip():
        raise Fallo("falta la clave de Metrolist: ejecuta «musica clave»")
    return r.stdout.strip()


def api(operacion, espera=20, **datos):
    p = urllib.request.Request(f"http://127.0.0.1:{PUERTO}/api/v1/{operacion}", json.dumps(datos).encode(),
                               {"Authorization": f"Bearer {clave()}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(p, timeout=espera) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        if e.code == 404:
            raise NoExiste(f"esta versión de Metrolist no sabe hacer «{operacion}»") from None
        if e.code == 401:
            raise Fallo("Metrolist no acepta la clave: ejecuta «musica clave»") from None
        try:
            raise Fallo(json.load(e)["error"]) from None
        except (ValueError, KeyError):
            raise Fallo(f"Metrolist ha respondido {e.code}") from None
    except OSError:
        raise Fallo("Metrolist está cerrada o su API no responde") from None


def ajuste(nombre, valor=None):
    """Lee un ajuste, o lo escribe. Escribir solo vale con Metrolist cerrada: abierta, pisaría el archivo."""
    texto = AJUSTES.read_text(encoding="latin-1")
    patron = re.compile(rf"^{nombre}=(.*)$", re.M)
    if valor is None:
        m = patron.search(texto)
        return m[1].strip() if m else ""
    linea = f"{nombre}={valor}"
    nuevo = patron.sub(lambda _: linea, texto) if patron.search(texto) else texto.rstrip("\n") + f"\n{linea}\n"
    tmp = AJUSTES.with_suffix(".musica")
    tmp.write_text(nuevo, encoding="latin-1")
    tmp.chmod(AJUSTES.stat().st_mode & 0o777)
    tmp.replace(AJUSTES)


def abrir():
    if abierta():
        return
    apps = sorted(APP.glob("metrolist-desktop-linux-x64-*.AppImage"), key=lambda f: f.stat().st_mtime)
    if not apps:
        raise Fallo(f"no encuentro Metrolist en {APP}")
    # Fuera de plasmashell: reiniciar la barra no corta la música
    subprocess.run(["systemd-run", "--user", "--quiet", "--collect", str(apps[-1]), "--minimized"], check=True)
    esperar(abierta, 30, "Metrolist no ha arrancado")


def cerrar():
    subprocess.run([*BUS, "org.mpris.MediaPlayer2", "Quit"], capture_output=True)
    esperar(lambda: subprocess.run(["pgrep", "-u", str(os.getuid()), "-f", "lib/native/com.metrolist.desktop"],
                                   capture_output=True).returncode != 0, 15, "Metrolist no se ha cerrado")


def esperar(condicion, segundos, fallo):
    fin = time.monotonic() + segundos
    while not condicion():
        if time.monotonic() > fin:
            raise Fallo(fallo)
        time.sleep(0.2)


def con_ajustes(**cambios):
    """Cambia ajustes que la API no ofrece: cierra Metrolist, los escribe y la vuelve a abrir."""
    estaba = abierta()
    if estaba:
        cerrar()
    try:
        for k, v in cambios.items():
            ajuste(k, v)
    finally:
        if estaba:
            abrir()


def explicito(orden=None):
    oculto = ajuste("hideExplicit") == "true"
    if orden is None:
        return {"oculto": oculto}
    quiero = {"alternar": not oculto, "ocultar": True, "mostrar": False}[orden]
    if quiero == oculto:
        return {"oculto": oculto}
    antes = None
    if abierta():
        try:
            antes = api("now_playing")
        except Fallo:
            pass
    con_ajustes(hideExplicit=str(quiero).lower())
    if antes and antes.get("is_playing") and antes.get("song"):
        reanudar(antes)
    return {"oculto": quiero}


def reanudar(antes):
    """Sigue con la misma canción y por el mismo sitio. Metrolist recupera la cola al abrirse, pero en pausa."""
    esperar(lambda: responde("now_playing"), 10, "la API no responde tras el reinicio")
    cancion = antes["song"]["video_id"]
    for intento in (lambda: api("playback_control", action="resume"), lambda: api("play", video_ids=[cancion])):
        intento()
        fin = time.monotonic() + 5
        while time.monotonic() < fin:
            ahora = api("now_playing")
            if ahora.get("song", {}).get("video_id") == cancion and ahora.get("duration_seconds"):
                subprocess.run(["playerctl", "-p", "metrolist", "position", str(antes["position_seconds"])], capture_output=True)
                return
            time.sleep(0.2)


def responde(operacion):
    try:
        return api(operacion)
    except Fallo:
        return None


def con_foto(c):
    return c | {"foto": f"https://i.ytimg.com/vi/{c['video_id']}/mqdefault.jpg"}


def buscar(texto, cuantas=8):
    """Para la barra: lo de YouTube y, si no deja buscar, lo que haya en tus listas."""
    try:
        return [con_foto(c) for c in en_red(texto)[:cuantas]]
    except Rechazo:
        r = en_listas({"busqueda": texto}, cuantas, 0.35)
        if not r:
            raise
        return [con_foto(c) for c in r]


def en_red(texto):
    r = escuchar.guardada(texto)
    if r is not None:
        return r
    if escuchar.castigada():
        raise Rechazo(RECHAZO)
    try:
        r = api("search_songs", query=texto, limit=8)
    except Fallo as e:
        if "search failed" not in str(e):
            raise
        escuchar.CASTIGO.parent.mkdir(parents=True, exist_ok=True)
        escuchar.CASTIGO.touch()
        raise Rechazo(RECHAZO) from None
    escuchar.CASTIGO.unlink(missing_ok=True)
    escuchar.guardar_busqueda(texto, r)
    return r


def biblioteca():
    """Todas las canciones de tus listas, sin repetir. Se rehace si cambia alguna lista."""
    todas = listas()
    marca = {p["playlist_id"]: p["song_count"] for p in todas}
    try:
        b = json.loads(BIBLIOTECA.read_text())
        if b["marca"] == marca:
            return b["canciones"]
    except (OSError, ValueError, KeyError):
        pass
    r = {}
    for p in todas:
        for c in canciones(api("get_playlist", espera=60, playlist_id=p["playlist_id"])):
            r.setdefault(c["video_id"], {k: c.get(k) for k in ("video_id", "title", "artists", "duration_seconds")})
    r = list(r.values())
    BIBLIOTECA.write_text(json.dumps({"marca": marca, "canciones": r}, ensure_ascii=False))
    BIBLIOTECA.chmod(0o600)
    quienes = {}
    for c in r:
        a = re.split(r",| & | con ", c["artists"] or "")[0].strip()
        quienes[a] = quienes.get(a, 0) + 1
    f = BIBLIOTECA.with_name("artistas.json")  # para que GLaDOS sepa por dónde van los gustos
    f.write_text(json.dumps([a for a in sorted(quienes, key=quienes.get, reverse=True) if a][:40], ensure_ascii=False))
    f.chmod(0o600)
    return r


def en_listas(p, cuantas=6, minimo=0.5):
    notas = [(escuchar.parecido(p, c), c) for c in biblioteca() if c["artists"]]
    return [c for n, c in sorted(notas, key=lambda x: -x[0])[:cuantas] if n >= minimo]


def candidatas(p):
    """Lo que puede ser la canción pedida, de más a menos parecida. segura: no hace falta pensárselo."""
    propias = en_listas(p)
    hay, rechazo = list(propias), None
    if not propias or escuchar.parecido(p, propias[0]) < 0.9:
        try:
            hay += en_red(" ".join(str(p.get(k) or "") for k in ("artista", "titulo")).strip() or p["busqueda"])
        except Rechazo as e:
            rechazo = e
    unicas = {c["video_id"]: c for c in reversed(hay)}
    buenas = [c for c in unicas.values() if not escuchar.vetada(c)]
    if unicas and not buenas:
        raise Fallo("la tienes vetada")
    notas = sorted(((escuchar.parecido(p, c), c) for c in buenas), key=lambda x: -x[0])
    if rechazo and (not notas or notas[0][0] < 0.6):  # lo de tus listas ni se acerca: no es que no exista, es que no se ha podido buscar
        raise rechazo
    return {"segura": bool(notas) and notas[0][0] >= 0.88, "nota": round(notas[0][0], 2) if notas else 0, "lista": [c for _, c in notas[:10]],
            "rechazo": str(rechazo or "")}


def retener():
    """Pausa nada más pedirla: vale aunque aún esté cargando, así que no llega a sonar."""
    if os.environ.get("MUSICA_RETENER") == "1":
        api("playback_control", action="pause")


def poner(video):
    api("play", video_ids=[video])
    retener()
    try:  # sin esta orden sigue igualmente con parecidas si está puesto «Cargar más canciones» en la app
        api("start_radio", video_id=video)
    except Fallo:
        pass
    return api("now_playing")


def elegida(c):
    """La ha elegido la persona en la barra: si estaba vetada, deja de estarlo."""
    g = escuchar.gustos()
    if escuchar.vetada(c):
        escuchar.guardar(g | {"vetadas": [v for v in g["vetadas"] if not escuchar.es(c, v)]})
    return poner(c["video_id"])


def pinchar(texto):
    r = candidatas({"busqueda": texto})
    if not r["lista"]:
        raise Fallo(f"no encuentro «{texto}»")
    poner(r["lista"][0]["video_id"])
    return r["lista"][0]


def sesion(plan):
    """Busca cada una, quita vetadas y repetidas, y recorta a los minutos pedidos."""
    pedidas = [c for c in plan["canciones"] if c.get("b")][:80]
    halladas, rechazo = [], None
    segundos = 0
    for c in pedidas:  # de una en una, y solo a YouTube las que no están en sus listas: si no, se bloquea
        if segundos >= plan["minutos"] * 60:
            break
        try:
            r = candidatas({k: c.get(k) for k in ("titulo", "artista")} | {"busqueda": c["b"]})
            h = r["lista"][0] if r["nota"] >= 0.55 else None
        except Rechazo as e:
            h, rechazo = None, e
        except Fallo:
            h = None
        halladas.append(h)
        segundos += (h.get("duration_seconds") or 210) if h else 0
    lista, total, frase = [], 0, ""
    for c, h in zip(pedidas, halladas):
        frase = str(c.get("f") or "") or frase  # si su canción se cae, la frase pasa a la siguiente
        if not h or escuchar.vetada(h) or any(escuchar.es(h, x) for x in lista):
            continue
        lista.append({k: h[k] for k in ("video_id", "title", "artists")} | {"frase": frase})
        total, frase = total + (h.get("duration_seconds") or 210), ""
        if total >= plan["minutos"] * 60:
            break
    if not lista:
        raise rechazo or Fallo("no he encontrado ninguna de esas canciones")
    api("play", espera=60, video_ids=[c["video_id"] for c in lista])
    retener()
    return {"canciones": lista, "minutos": round(total / 60)}


def sonando():
    n = api("now_playing")
    if not n.get("song"):
        raise Fallo("no suena nada")
    return n


def vetar():
    c = sonando()["song"]
    escuchar.apuntar(c, "vetadas")
    api("playback_control", action="next")
    return c


def mas():
    """Sigue con parecidas a esta sin que se note: la vuelve a cargar y salta a donde iba."""
    n = sonando()
    escuchar.apuntar(n["song"], "gustan")
    n["position_seconds"] = n.get("position_seconds") or 0
    api("play", video_ids=[n["song"]["video_id"]])
    try:
        api("start_radio", video_id=n["song"]["video_id"])
    except Fallo:
        pass
    def cargada():  # ya es la nueva: ha vuelto al principio
        a = api("now_playing")
        return a.get("duration_seconds") and (a.get("position_seconds") or 0) < min(5, n["position_seconds"])
    if n["position_seconds"] > 5:
        esperar(cargada, 8, "Metrolist no ha vuelto a cargar la canción")
        subprocess.run(["playerctl", "-p", "metrolist", "position", str(n["position_seconds"])], capture_output=True)
    if not n.get("is_playing"):
        api("playback_control", action="pause")
    return n["song"]


def cancion(c):
    return {"vetada": escuchar.vetada(c), "letra": escuchar.letra(c["title"], c["artists"], c["segundos"]) if c.get("letra") else None}


def llano(t, letras=True):
    t = "".join(c for c in unicodedata.normalize("NFD", t.lower()) if not unicodedata.combining(c) and c != "\ufe0f")
    return " ".join((re.sub(r"[^\w\s]", " ", t) if letras else t).split())


def listas():
    """Las que tienen algo. Se guardan los nombres para que GLaDOS los sepa aunque Metrolist esté cerrada."""
    r = [p for p in api("list_playlists") if p.get("song_count") != 0]
    LISTAS.parent.mkdir(parents=True, exist_ok=True)
    LISTAS.write_text(json.dumps([p["name"] for p in r], ensure_ascii=False))
    LISTAS.chmod(0o600)
    return r


def buscar_lista(nombre):
    todas = listas()
    for letras in (False, True):  # primero tal cual, con sus emojis; luego solo las letras
        q, pares = llano(nombre, letras), [(llano(p["name"], letras), p) for p in todas]
        if not q:
            continue
        for vale in (lambda n: n == q, lambda n: n.startswith(q), lambda n: q in n):
            if r := [p for n, p in pares if n and vale(n)]:
                return min(r, key=lambda p: len(p["name"]))
    nombres = {n: p for n, p in pares if n}
    if cerca := difflib.get_close_matches(q, nombres, 1, 0.6):
        return nombres[cerca[0]]
    raise Fallo(f"no tienes ninguna lista que se llame «{nombre}»")


def poner_lista(nombre):
    mezclar, nombre = nombre.startswith("mezclar "), nombre.removeprefix("mezclar ")
    if nombre.startswith("id:"):  # la barra ya sabe cuál es
        p = next((p for p in listas() if p["playlist_id"] == nombre[3:]), None)
        if not p:
            raise Fallo("esa lista ya no existe")
    else:
        p = buscar_lista(nombre)
    r = api("play", espera=60, playlist_id=p["playlist_id"], shuffle=mezclar)
    retener()
    return {"nombre": p["name"], "canciones": r["queued_songs"]}


def torreta(que=""):
    """La enseña el widget de la barra, que se entera por su configuración."""
    guion = {"": 'w.writeConfig("torreta",true);w.writeConfig("escondida",false);',
             "no": 'if(String(w.readConfig("torreta"))=="true"){w.writeConfig("torreta",false);w.writeConfig("escondida",true)}',
             "vuelve": 'if(String(w.readConfig("escondida"))=="true"){w.writeConfig("torreta",true);w.writeConfig("escondida",false)}'}[que]
    r = subprocess.run(["qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.evaluateScript",
                        'panels().forEach(function(p){p.widgets("local.musica").forEach(function(w){w.currentConfigGroup=["General"];'
                        + guion + 'w.reloadConfig();print("ok")})})'], capture_output=True, text=True, timeout=10)
    if "ok" not in r.stdout:
        raise Fallo("no encuentro el widget de la música")
    return {"torreta": que or "sale"}


def guardar():
    c = api("now_playing").get("song")
    if not c:
        raise Fallo("no suena nada")
    lista = next((p for p in api("list_playlists") if p["name"] == LISTA and p.get("editable", True)), None)
    pista = [{"video_id": c["video_id"], "title": c["title"], "artist": c["artists"]}]
    if not lista:
        api("create_playlist", name=LISTA, tracks=pista)
    elif all(x["video_id"] != c["video_id"] for x in canciones(api("get_playlist", playlist_id=lista["playlist_id"]))):
        api("add_to_playlist", playlist_id=lista["playlist_id"], tracks=pista)
    return c


def canciones(r):
    return r if isinstance(r, list) else r.get("songs", [])


def dormir(minutos):
    """Lo lleva systemd: vale con cualquier versión de Metrolist y suena aunque se reinicie la barra."""
    if not 0 <= minutos <= 720:
        raise Fallo("el tiempo debe estar entre 0 y 720 minutos")
    subprocess.run(["systemctl", "--user", "stop", "musica-dormir.timer"], capture_output=True)
    if minutos:
        subprocess.run(["systemd-run", "--user", "--quiet", "--collect", "--unit=musica-dormir", f"--on-active={minutos}m",
                        "--timer-property=AccuracySec=1s", sys.executable, os.path.realpath(__file__), "orden", "pause"], check=True)
    return {"minutos": minutos}


def volumen(v):
    v = max(0, min(100, v))
    subprocess.run(["playerctl", "-p", "metrolist", "volume", str(v / 100)], check=True, capture_output=True)
    return {"volumen": v}


def guardar_clave():
    r = subprocess.run(["kdialog", "--title", "Música del escritorio", "--password",
                        "Pega el token de acceso que te ha dado Metrolist:"], capture_output=True, text=True)
    t = r.stdout.strip()
    if r.returncode or not t:
        raise Fallo("no se ha guardado ninguna clave")
    subprocess.run(["secret-tool", "store", "--label=Metrolist (música del escritorio)", *LLAVE], input=t, text=True, check=True)
    api("now_playing")
    return {"clave": "guardada y aceptada"}


def main(a):
    orden, resto = (a[0] if a else ""), " ".join(a[1:]).strip()
    if orden == "clave": return guardar_clave()
    if orden == "estado": return {"abierta": abierta(), **explicito(), "suena": api("now_playing") if abierta() else None}
    if orden == "explicito": return explicito(resto or None)
    if orden == "torreta": return torreta(resto)
    if orden == "gustos": return escuchar.gustos()
    if orden == "perdonar": return escuchar.perdonar(resto)
    if orden == "cancion": return cancion(json.loads(resto))
    if orden == "voz": return escuchar.voz(resto)
    if orden not in ("buscar", "poner", "pinchar", "orden", "guardar", "dormir", "volumen", "abrir", "listas", "lista", "sesion", "vetar", "mas", "elegir", "candidatas"): raise Fallo("orden desconocida")
    abrir()
    if orden == "abrir": return {"abierta": True}
    if orden == "guardar": return guardar()
    if orden == "listas": return listas()
    if orden == "vetar": return vetar()
    if orden == "mas": return mas()
    if not resto: raise Fallo(f"a «{orden}» le falta un dato")
    if orden == "buscar": return buscar(resto)
    if orden == "poner": return poner(resto)
    if orden == "elegir": return elegida(json.loads(resto))
    if orden == "candidatas": return candidatas(json.loads(resto))
    if orden == "sesion": return sesion(json.loads(resto))
    if orden == "pinchar": return pinchar(resto)
    if orden == "lista": return poner_lista(resto)
    if orden == "orden": return api("playback_control", action=resto)
    if orden == "dormir": return dormir(int(resto))
    if orden == "volumen": return volumen(int(resto))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    try:
        print(json.dumps(main(sys.argv[1:]), ensure_ascii=False))
    except (Fallo, KeyError, ValueError, OSError, subprocess.SubprocessError) as e:
        print(json.dumps({"error": str(e)}, ensure_ascii=False))
        sys.exit(1)
