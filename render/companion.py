"""El cubo de compañía de frente, quieto: la imagen en grises y, aparte, lo que era rosa, para pintarlo con la skin. En una carpeta con mod/ y tex/."""
import os, sys
sys.path.insert(0, os.path.expanduser('~/Proyectos/glados/render'))
from esc import *
import numpy as np
from PIL import Image, ImageFilter
L = 720
s, cam = preparar(L, L, 128)
m = Modelo('props/metal_box', 'comp')
n = bpy.data.materials['metal_box'].node_tree
t = next(x for x in n.nodes if x.type == 'TEX_IMAGE'); t.image = bpy.data.images.load(os.path.abspath('tex/metal_box_skin001.png'))
c = (0, 0, 0)
luz((-70, -110, 80), c, 1.5e5, 60); luz((90, -90, 10), c, 5e4, 60); luz((0, -60, -90), c, 2e4, 60)
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 36.6  # la cara mide 36: llena la imagen
mirar(cam, (0, -200, 0), c)
render(os.path.abspath('arte/c.png'))
a = np.asarray(Image.open('arte/c.png').convert('RGBA')).astype(float)
rgb, alfa = a[..., :3], a[..., 3]
gris = rgb @ [.299, .587, .114]
rosa = np.clip((rgb[..., 0] - rgb[..., 1] - 12) / 22, 0, 1) * alfa / 255
def guarda(g, al, f): Image.fromarray(np.dstack([g, g, g, al]).clip(0, 255).astype('uint8'), 'RGBA').resize((L // 2 * 2, L // 2 * 2)).save(f'{sys.argv[1]}/{f}.webp', quality=92, method=4)
guarda(gris, alfa, 'companion')
guarda(np.minimum(255, gris * 1.25), np.asarray(Image.fromarray((rosa * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.2))).astype(float), 'companion-color')
print('FIN', round(rosa.mean(), 3))
