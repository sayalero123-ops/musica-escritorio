#!/usr/bin/python3
"""Pasa a la barra de Plasma lo que mide cava del sonido del PC, por D-Bus. Lo arranca y lo para el widget."""
import os, subprocess, sys, tempfile
import dbus, dbus.lowlevel

BARRAS, NOMBRE = 36, "es.saya.Barras"
bus = dbus.SessionBus()
if bus.request_name(NOMBRE, dbus.bus.NAME_FLAG_DO_NOT_QUEUE) != dbus.bus.REQUEST_NAME_REPLY_PRIMARY_OWNER:
    sys.exit("ya está en marcha")
with tempfile.NamedTemporaryFile("w", suffix=".cava", dir=os.environ.get("XDG_RUNTIME_DIR")) as f:
    f.write(f"""[general]
bars = {BARRAS}
framerate = 24
lower_cutoff_freq = 40
higher_cutoff_freq = 12000
[input]
method = pipewire
source = auto
[output]
method = raw
channels = mono
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 100
[smoothing]
noise_reduction = 65
""")
    f.flush()
    cava = subprocess.Popen(["cava", "-p", f.name], stdout=subprocess.PIPE, text=True)
    antes = None
    for linea in cava.stdout:
        linea = linea.strip().rstrip(";")
        if linea == antes:  # en silencio no hay nada que contar
            continue
        antes = linea
        m = dbus.lowlevel.SignalMessage("/barras", NOMBRE, "niveles")
        m.append(linea, signature="s")
        bus.send_message(m)
        bus.flush()
sys.exit(cava.wait())
