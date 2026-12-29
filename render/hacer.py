"""Hoja de imágenes de la torreta: 21 abriéndose (la 0, dormida) y 64 cantando. Se ejecuta en una carpeta con mod/ y tex/."""
import os, sys
sys.path[:0] = [os.path.expanduser('~/Proyectos/glados/render'), os.path.dirname(os.path.abspath(__file__))]
from torreta import *
from PIL import Image
W, H, COL, CANTA = 220, 330, 10, 64
GIRO = 45
s, cam = preparar(W, H, 64)
m = Animada('npcs/turret/turret', 't', np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1]], float))
n = bpy.data.materials['turret_eye'].node_tree; ojo = n.nodes['Principled BSDF']
n.links.new(next(x for x in n.nodes if x.type == 'TEX_IMAGE').outputs[0], ojo.inputs['Emission Color'])
c = (0, 0, 32)
luz((70, -85, 90), c, 1.4e5, 50); luz((-80, -60, 50), c, 6e4, 50, (.8, .9, 1)); luz((0, 90, 90), c, 1.1e5, 40)
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 74; 
def camara(giro, alto=60):
    """Giro en grados: positivo, la torreta mira a la derecha, hacia la tarjeta."""
    a = math.radians(giro); x, y = 5.6 * math.cos(a), -5.6 * math.sin(a)  # un poco de lado, para que quepan las patas
    mirar(cam, (x - 200 * math.sin(a), y - 200 * math.cos(a), alto), (x, y, c[2]))
camara(GIRO)
if 'prueba' in sys.argv:
    hoja = Image.new('RGB', (W * 6, H), (60, 20, 25)); ojo.inputs['Emission Strength'].default_value = 5
    for i, (g, f) in enumerate(((25, 20), (35, 20), (45, 20), (55, 20), (35, 0), (45, 0))):
        camara(g); m.animar(m.fotograma('@deploy', f)); render(os.path.abspath('arte/f.png')); im = Image.open('arte/f.png'); hoja.paste(im, (i * W, 0), im)
    hoja.save(sys.argv[1]); print('FIN prueba'); sys.exit()
reposo = m.animar(m.fotograma('@deploy', 20))
mejor = None
for an in ('@recital_lo', '@recital_hi'):  # el tramo que empieza más cerca del reposo y más se mueve
    P = {f: m.animar(m.fotograma(an, f)) for f in range(500, 1800, 16)}
    for f in list(P)[:-8]:
        tramo = [P[f + 16 * k] for k in range(9) if f + 16 * k in P]
        nota = sum(np.abs(b - a).max() for a, b in zip(tramo, tramo[1:])) - 4 * np.abs(P[f] - reposo).max()
        if mejor is None or nota > mejor[0]: mejor = (nota, an, f)
print('TRAMO', mejor, flush=True)
F = [('@deploy', f, 0 if f < 8 else 5 * (f - 7) / 13) for f in range(21)] + [(mejor[1], mejor[2] + 2 * k, 5) for k in range(CANTA)]
hoja = Image.new('RGBA', (W * COL, H * -(-len(F) // COL)))
for i, (an, f, e) in enumerate(F):
    ojo.inputs['Emission Strength'].default_value = e
    # Dormida, el ojo queda apagado de verdad: la textura roja se oscurece
    ojo.inputs['Specular IOR Level'].default_value = .5
    m.animar(m.fotograma(an, f)); render(os.path.abspath('arte/f.png'))
    im = Image.open('arte/f.png'); hoja.paste(im, (i % COL * W, i // COL * H))
hoja.save(sys.argv[1], quality=88, method=4); print('FIN', len(F), hoja.size, os.path.getsize(sys.argv[1]))
