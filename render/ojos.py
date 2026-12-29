"""Centro del ojo en cada imagen de la hoja (0 a 1), para que el láser salga justo de ahí."""
import sys
import numpy as np
from PIL import Image
h = np.asarray(Image.open(sys.argv[1]).convert('RGBA')).astype(int); W, H = 220, 330; L = []
for i in range(85):
    t = h[i // 10 * H:i // 10 * H + H, i % 10 * W:i % 10 * W + W]
    r = (t[..., 0] > 110) & (t[..., 0] - t[..., 1] > 60) & (t[..., 3] > 200)
    y, x = np.nonzero(r); L.append((round(float(x.min() + x.max()) / 2 / W, 4), round(float(y.min() + y.max()) / 2 / H, 4), len(x)))
print(min(n for *_, n in L), max(n for *_, n in L), file=sys.stderr)
print('.pragma library\n// Lo escribe render/ojos.py\nconst OJOS = ' + str([[x, y] for x, y, _ in L]))
