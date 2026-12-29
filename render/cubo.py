"""El cubo reflector de láser, en dos imágenes: apagado y con el láser dentro. Se ejecuta en una carpeta con mod/ y tex/."""
import os, sys
sys.path.insert(0, os.path.expanduser('~/Proyectos/glados/render'))
from esc import *
from PIL import Image
L = 192
GIRO, ALTO = 32, 20
s, cam = preparar(L, L, 128)
m = Modelo('props/reflection_cube', 'cubo')
bpy.data.materials['reflecto_cube_shell'].node_tree.nodes['Principled BSDF'].inputs['Metallic'].default_value = .15
# Las lentes: vidrio azulado que se aclara e irisa hacia el borde, y se enciende con el láser
v = bpy.data.materials['reflecto_cube_glass']; n = v.node_tree; p = n.nodes['Principled BSDF']
for e in list(p.inputs['Base Color'].links): n.links.remove(e)
p.inputs['Alpha'].default_value = 1; p.inputs['Roughness'].default_value = .08
peso = n.nodes.new('ShaderNodeLayerWeight'); peso.inputs[0].default_value = .45
def rampa(entrada, *colores):
    r = n.nodes.new('ShaderNodeValToRGB'); n.links.new(peso.outputs['Facing'], r.inputs[0]); n.links.new(r.outputs[0], p.inputs[entrada])
    c = r.color_ramp; c.elements[0].color = colores[0][1]; c.elements[1].position, c.elements[1].color = colores[-1]
    for pos, col in colores[1:-1]: c.elements.new(pos).color = col
rampa('Base Color', (0, (.03, .10, .16, 1)), (.45, (.08, .32, .45, 1)), (.8, (.25, .22, .65, 1)), (1, (.55, .75, .9, 1)))
rampa('Emission Color', (0, (1, .16, .09, 1)), (.25, (.9, .035, .02, 1)), (.7, (.4, .006, .008, 1)), (1, (.15, 0, .02, 1)))
c = (0, 0, 0)
luz((-70, -60, 80), c, 1.1e5, 50); luz((-80, 50, 30), c, 5e4, 50, (.8, .9, 1)); luz((60, 60, 80), c, 7e4, 40)
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 58
def camara(giro, alto):
    """La lente por la que sale el láser (-Y) queda a la derecha; el giro la acerca a la vista."""
    a, b = math.radians(giro), math.radians(alto)
    mirar(cam, (-200 * math.cos(a) * math.cos(b), -200 * math.sin(a) * math.cos(b), 200 * math.sin(b)), c)
def foto(encendido):
    p.inputs['Emission Strength'].default_value = 1.5 if encendido else 0
    p.inputs['Coat Weight'].default_value = .1 if encendido else .25
    render(os.path.abspath('arte/cubo.png')); return Image.open('arte/cubo.png').convert('RGBA')
if 'prueba' in sys.argv:
    hoja = Image.new('RGB', (L * 6, L), (40, 20, 24))
    for i, (g, al, e) in enumerate(((0, 0, 1), (20, 12, 1), (32, 20, 1), (45, 20, 1), (32, 20, 0), (-30, 20, 1))):
        camara(g, al); im = foto(e); hoja.paste(im, (i * L, 0), im)
    hoja.save(sys.argv[1]); print('FIN'); sys.exit()
camara(GIRO, ALTO)
for nombre, e in (('cubo', 0), ('cubo-laser', 1)): foto(e).save(f'{sys.argv[1]}/{nombre}.webp', quality=92, method=4)
print('FIN cubo')
