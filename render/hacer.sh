#!/bin/bash
# Rehace las imágenes de la torreta y de los dos cubos con el Portal 2 instalado. Uso: hacer.sh [prueba|cubo]
set -e
AQUI=$(dirname "$(readlink -f "$0")"); T=$(mktemp -d -p /var/tmp); trap 'rm -rf "$T"' EXIT; cd "$T"
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$HOME/Proyectos/glados/render"
uv venv -q --python 3.13 bl; uv pip install -q --python bl/bin/python bpy==5.3.1 pillow numpy
mkdir tex arte
bl/bin/python - <<'P'
import extraer, glob, os, re, vpk, vtf
for n, e in vpk.indice(str(extraer.portal2()/'portal2/pak01_dir.vpk')):
    if re.match(r'models/npcs/turret/turret\.(mdl|vvd|dx90\.vtx)$|materials/models/npcs/turret/turret_(frame01|frame02|casing|eye)\.vtf$|models/props/reflection_cube\.(mdl|vvd|dx90\.vtx)$|materials/models/props/reflecto_cube_(shell|glass)\.vtf$|models/props/metal_box\.(mdl|vvd|dx90\.vtx)$|materials/models/props/metal_box(_skin001)?\.vtf$', n):
        os.makedirs('mod/' + os.path.dirname(n), exist_ok=True); open('mod/' + n, 'wb').write(vpk.leer(e))
for f in glob.glob('mod/materials/models/*/**/*.vtf', recursive=True): vtf.abrir(f).convert('RGB').save('tex/' + os.path.basename(f)[:-4] + '.png')
P
if [ "$1" != prueba ]; then
    bl/bin/python "$AQUI/cubo.py" "$AQUI/../widget/contents/ui" > cubo.log 2>&1 || { tail -20 cubo.log; exit 1; }
    bl/bin/python "$AQUI/companion.py" "$AQUI/../widget/contents/ui" > cubo.log 2>&1 || { tail -20 cubo.log; exit 1; }
    [ "$1" != cubo ] || exit 0
fi
S=${1:+/tmp/torreta-prueba.webp}; S=${S:-$AQUI/../widget/contents/ui/torreta.webp}
bl/bin/python "$AQUI/hacer.py" "$S" $1 > render.log 2>&1 || { tail -20 render.log; exit 1; }
grep -E '^(TRAMO|FIN)' render.log
[ -n "$1" ] || bl/bin/python "$AQUI/ojos.py" "$S" > "$AQUI/../widget/contents/ui/ojos.js"
