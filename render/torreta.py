"""La torreta de Portal 2 con sus animaciones originales (abrirse y la ópera). Usa los módulos de ~/Proyectos/glados/render."""
import struct
from esc import *

def cuat(b, n):
    if n == 48:
        x, y, z = struct.unpack('<3H', b[:6]); w = -1 if z & 0x8000 else 1; z &= 0x7fff
        q = [(x - 32768) / 32768, (y - 32768) / 32768, (z - 16384) / 16384]
    else:
        v = struct.unpack('<Q', b[:8])[0]; w = -1 if v >> 63 else 1
        q = [((v >> d & 0x1fffff) - 1048576) / 1048576.5 for d in (0, 21, 42)]
    return (*q, w * max(0, 1 - sum(c * c for c in q)) ** .5)
def medio(h):
    s, e, m = h >> 15, h >> 10 & 31, h & 1023
    return (-1) ** s * (m / 1024 * 2 ** -14 if e == 0 else (1 + m / 1024) * 2 ** (e - 15))
def euler(r):
    (sx, sy, sz), (cx, cy, cz) = np.sin(np.array(r) / 2), np.cos(np.array(r) / 2)
    return (sx * cy * cz - cx * sy * sz, cx * sy * cz + sx * cy * sz, cx * cy * sz - sx * sy * cz, cx * cy * cz + sx * sy * sz)

class Animada(Modelo):
    def __init__(s, ruta, nombre, giro=G):
        s.b = (mdl.R / (ruta + '.mdl')).read_bytes(); super().__init__(ruta, nombre, giro)
        b = s.b; n, o = struct.unpack_from('<ii', b, 180); _, ob = struct.unpack_from('<ii', b, 156)
        s.anims = {mdl.cstr(b, o + i * 100 + struct.unpack_from('<i', b, o + i * 100 + 4)[0]): o + i * 100 for i in range(n)}
        s.base = [np.array(struct.unpack_from('<9f', b, ob + i * 216 + 60)).reshape(3, 3) for i in range(len(s.d['H']))]
    def valor(s, o, f):
        """Una curva comprimida: tramos de (valores guardados, fotogramas que cubren)."""
        while True:
            val, tot = s.b[o], s.b[o + 1]
            if not tot: return 0
            if f < tot: return struct.unpack_from('<h', s.b, o + 2 * (1 + min(f, val - 1)))[0]
            f -= tot; o += 2 * (val + 1)
    def fotograma(s, nombre, f):
        b, a = s.b, s.anims[nombre]; L = [(h['pos'], h['q']) for h in s.d['H']]
        bloque, ini = struct.unpack_from('<ii', b, a + 52); sec, cada = struct.unpack_from('<ii', b, a + 80)
        if cada:
            k = f // cada; f -= k * cada; bloque, ini = struct.unpack_from('<ii', b, a + sec + 8 * k)
        assert bloque == 0, 'animación en un .ani aparte'
        o = a + ini
        while b[o] != 255:
            i, fl, sig = struct.unpack_from('<BBh', b, o); p = o + 4; pos, q = L[i]; base = s.base[i]
            if fl & 2: q = cuat(b[p:p + 6], 48); p += 6
            if fl & 32: q = cuat(b[p:p + 8], 64); p += 8
            if fl & 1: pos = np.array([medio(h) for h in struct.unpack_from('<3H', b, p)]); p += 6
            def curvas(p):
                return np.array([s.valor(p + d, f) if d else 0 for d in struct.unpack_from('<3h', b, p)])
            if fl & 8: q = euler(curvas(p) * base[2] + (0 if fl & 16 else base[0])); p += 6
            if fl & 4: pos = curvas(p) * base[1] + (0 if fl & 16 else L[i][0])
            L[i] = (pos, q)
            if not sig: break
            o += sig
        return L
    def animar(s, L):
        """Coloca los huesos con [(posición, cuaternión)] relativos a su padre."""
        W, A = [], []
        for h, (pos, q) in zip(s.d['H'], L):
            M = np.eye(4); M[:3, :3] = mdl.qmat(q); M[:3, 3] = pos
            W.append(M if h['padre'] < 0 else W[h['padre']] @ M); A.append(W[-1] @ h['p2b'])
        s.A = A = np.array(A); B = s.d['V']['b']
        M = sum(s.W[:, k, None, None] * A[np.minimum(B[:, k], len(A) - 1)] for k in range(3))
        P = np.einsum('nij,nj->ni', M[:, :3, :3], s.P) + M[:, :3, 3]; N = np.einsum('nij,nj->ni', M[:, :3, :3], s.N)
        N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
        for ob, u in s.obs:
            ob.data.vertices.foreach_set('co', (P[u] @ s.G.T).ravel())
            ob.data.normals_split_custom_set_from_vertices((N[u] @ s.G.T).tolist()); ob.data.update()
        return P @ s.G.T
