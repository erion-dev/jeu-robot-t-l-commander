"""Les pièces du fond marin, modélisées par calcul comme le reste du décor (decor.py) : sous-marin brisé en deux, baleine et poissons
mécaniques, méduse, coraux, algues, roches, module de la station.

  python3 tools/modeles/abysse.py                      écrit assets/models/Abysse.glb, sa fiche src/shared/Cartes/AbysseFiche.luau
                                                       et assets/textures/Abysse_Tout_*
  python3 tools/modeles/abysse.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Abysse.
"""
import math
import numpy as np

from armes import cable
from decor import C, H, K, N, O, R, S, V, Piece, bloc, boulons, couronne, main, miroir, prisme, rond, tourne, va
from forge import anneau, tore, tour_de

TAU = 2 * math.pi


def tige(points, rayons, n=6):
    """Tuyau dont le rayon change, fermé aux deux bouts."""
    p = [np.array(q, float) for q in points]
    v, f, u = [], [], np.array([1.0, 0.13, 0.21])
    for i, q in enumerate(p):
        d = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        u = u - d * (u @ d)
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        v += [q + rayons[i] * (math.cos(a) * u + math.sin(a) * w) for a in np.arange(n) * TAU / n]
    k = len(p)
    f = [list(range(n))[::-1], list(range((k - 1) * n, k * n))]
    f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for j in range(k - 1) for i in range(n)]
    return np.array(v), f


def caillou(graine, rx, ry, rz, plans=16, n=14, creux=0.72):
    """Roche taillée : une boule coupée par des plans au hasard, posée à plat."""
    h = np.random.default_rng(graine)
    v = [(0, 0, 1.0)]
    m = n // 2
    for j in range(1, m):
        a = math.pi * j / m
        v += [(math.sin(a) * math.cos(TAU * i / n + j * .5), math.sin(a) * math.sin(TAU * i / n + j * .5), math.cos(a)) for i in range(n)]
    v.append((0, 0, -1.0))
    f = [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)]
    for j in range(m - 2):
        f += [[1 + j * n + i, 1 + (j + 1) * n + i, 1 + (j + 1) * n + (i + 1) % n, 1 + j * n + (i + 1) % n] for i in range(n)]
    f += [[len(v) - 1, 1 + (m - 2) * n + (i + 1) % n, 1 + (m - 2) * n + i] for i in range(n)]
    v = np.array(v)
    for _ in range(plans):
        d = h.normal(size=3)
        d[2] = abs(d[2]) * .8
        d /= np.linalg.norm(d)
        loin = v @ d - h.uniform(creux, .95)
        v = v - np.clip(loin, 0, None)[:, None] * d
    v = v * (rx, ry, rz)
    v[:, 2] = np.maximum(v[:, 2] + rz * .3, 0)
    return v, f


R0 = 8.0  # rayon du sous-marin


def demi(p, sens, long):
    """Moitié de sous-marin couchée le long de Y, cassée en Y = 0, l'autre bout vers `sens`."""
    h = np.random.default_rng(4 if sens > 0 else 9)
    y = lambda t: t * sens
    # Peau extérieure en viroles ; les dernières, près de la cassure, sont déchirées.
    def virole(a, b, ra, rb, m=C):
        e = 0.55
        prof = [(y(a), ra), (y(a + .18), ra + .12), (y(b - .18), rb + .12), (y(b), rb), (y(b), rb - e), (y(a), ra - e)]
        p(m, couronne(prof[::int(sens)], 32, "y", (0, 0, R0)))
    bords = [5.5, 12.5, 19.5, 26.5, 33]
    for a, b in zip(bords, bords[1:]):
        virole(a + .12, b - .12, R0, R0)
        p(N, couronne([(y(b - .3), R0 - .3), (y(b - .3), R0 + .32), (y(b + .3), R0 + .32), (y(b + .3), R0 - .3)][::int(sens)], 32, "y", (0, 0, R0)))
    for i in range(26):  # lambeaux de tôle
        a0, a1 = TAU * i / 26 + .015, TAU * (i + 1) / 26 - .015
        l, o = h.uniform(1.2, 5.6), h.uniform(-.5, 1.9)
        r = lambda t, k: R0 + o * (1 - t / 5.4) ** 2 * k
        pts = []
        for t, serre in ((5.6, 0), (3.4 if l > 3 else 4.4, .1), (5.6 - l, .32)):
            for rr in (r(t, 1) - .28, r(t, 1)):
                for a in (a0 + (a1 - a0) * serre, a1 - (a1 - a0) * serre):
                    pts.append((math.cos(a) * rr, y(t), R0 + math.sin(a) * rr))
        q = lambda j, k, s: j * 4 + k * 2 + s
        f = [[q(0, 0, 0), q(0, 0, 1), q(0, 1, 1), q(0, 1, 0)], [q(2, 0, 0), q(2, 1, 0), q(2, 1, 1), q(2, 0, 1)]]
        for j in range(2):
            f += [[q(j, 1, 0), q(j, 1, 1), q(j + 1, 1, 1), q(j + 1, 1, 0)], [q(j, 0, 0), q(j + 1, 0, 0), q(j + 1, 0, 1), q(j, 0, 1)],
                  [q(j, 0, 0), q(j, 1, 0), q(j + 1, 1, 0), q(j + 1, 0, 0)], [q(j, 0, 1), q(j + 1, 0, 1), q(j + 1, 1, 1), q(j, 1, 1)]]
        p(C if i % 5 else N, (np.array(pts), f))
    # Dedans : couples, planchers, cloison du fond et une lueur.
    for a in (2.4, 5.0, 8.6):
        p(N, couronne([(y(a), R0 - 1.5), (y(a), R0 - .5), (y(a + .5), R0 - .5), (y(a + .5), R0 - 1.5)][::int(sens)], 28, "y", (0, 0, R0)))
    bout = lambda a, b: sorted((y(a), y(b)))
    p(S, bloc(-6.6, 6.6, *bout(3.6, 13), 4.2, 4.6, .05), bloc(-6.4, 6.4, *bout(6.2, 13), 10.6, 11, .05))
    p(N, rond([(y(12.6), 7.5), (y(13), 7.5)][::int(sens)], 28, "y", (0, 0, R0)))
    p(O, bloc(-1.7, 1.7, *bout(12.2, 12.7), 4.6, 9.4, .12))
    p.luit(*[bloc(x - .8, x + .8, *bout(12.35, 12.65), 6, 8.6, 0) for x in (-4.4, 4.4)])
    p(S, *[cable([(x, y(12.6), z), (x * 1.05, y(6), z - .3), (x * 1.1 + .4, y(2.2), z - .9), (x * 1.2, y(.4), z - 2.6)], .2, 5, 4) for x, z in ((-5, 13), (-2.4, 14.6), (3.2, 14.2), (5.6, 12))])
    # Flancs : ligne orange, hublots.
    for s in (-1, 1):
        p(O, bloc(*sorted((s * 7.55, s * 8.2)), *bout(6.4, 32), 9.3, 10.1, .06))
        for k in range(6):
            a = 9.2 + k * 4.1
            c = np.array((s * 7.35, y(a), 11.6))
            p(N, rond([(s * -.4, 1.25), (s * .75, 1.25), (s * .85, 1.05)][::s], 14, "x", c))
            p.luit(rond([(s * .5, .85), (s * .92, .85)][::s], 12, "x", c))
    return y, bout, virole


def proue():
    """Avant du sous-marin : le nez, le kiosque, un grand phare. 58 de long."""
    p = Piece()
    y, bout, virole = demi(p, 1, 58)
    nez = [(33, 8), (40, 7.9), (46, 7.2), (51, 5.8), (54.6, 3.8), (56.4, 1.6), (56.8, .2)]
    p(C, rond([(a + (.15 if i == 0 else 0), r) for i, (a, r) in enumerate(nez)], 32, "y", (0, 0, R0)))
    p(N, couronne([(40, 7.6), (40, 8.15), (40.7, 8.1), (40.7, 7.6)], 32, "y", (0, 0, R0)), couronne([(48.4, 6), (48.4, 6.95), (49, 6.8), (49, 6)], 32, "y", (0, 0, R0)))
    for x in (-3.1, 3.1):
        for z in (5.4, 8.6):  # tubes lance-torpilles
            p(N, rond([(46, 1.35), (53.6, 1.35), (53.8, 1.1), (52.9, 1.0)], 16, "y", (x, 0, z)))
            p(H, rond([(52, 1.42), (52.7, 1.42)], 16, "y", (x, 0, z)))
    p(N, rond([(53, 1.9), (57.4, 1.9), (57.7, 1.6)], 18, "y", (0, 0, 10.8)))
    p.luit(rond([(57.5, 1.5), (57.8, 1.3)], 16, "y", (0, 0, 10.8)))
    # Kiosque.
    profil = [(14, 15.2), (30.5, 15.2), (28.6, 23.2), (27.4, 24.2), (17.2, 24.2), (16.2, 23.2)]
    p(C, prisme(profil, -2.5, 2.5, "x", .3))
    p(N, bloc(-2.9, 2.9, 15, 30.8, 14.6, 16, .1), prisme([(16.4, 24), (28, 24), (27.4, 25), (17, 25)], -2.1, 2.1, "x", .1))
    p(O, prisme([(28.9, 22), (29.5, 22), (30.2, 19), (29.6, 19)], -2.6, 2.6, "x", .04), bloc(-2.62, 2.62, 19, 24, 21.4, 22.4, .05))
    p.luit(bloc(-2.0, 2.0, 27.2, 28.9, 22.2, 23, 0))
    p(S, *[rond([(24.6, .36), (h, .36), (h + .2, .5), (h + 1.2, .5)], 8, "z", (x, yy, 0)) for x, yy, h in ((0, 21, 33), (.9, 23.4, 30.6), (-.8, 19, 29.4))])
    p(C, *[prisme([(20, 19.6), (25, 19.6), (24, 20.2), (20.8, 20.2)], *sorted((s * 2.3, s * 8.2)), "x", .1) for s in (-1, 1)])
    p(N, bloc(-1, 1, 33.2, 46, 15.4, 16.1, .1))
    p(S, *[rond([(15.4, .13), (18.4, .13)], 6, "z", (s * 1.8, a, 0)) for s in (-1, 1) for a in (32, 36, 40, 44)])
    p(S, *[cable([(s * 1.8, 32, 18.2), (s * 1.8, 38, 18.0), (s * 1.8, 44, 18.2)], .1, 5, 3) for s in (-1, 1)])
    return p


def poupe():
    """Arrière du sous-marin : le cône, les gouvernes en croix et l'hélice carénée. 56 de long, vers -Y."""
    p = Piece()
    y, bout, virole = demi(p, -1, 56)
    p(C, rond([(-52, 2.2), (-47, 4.2), (-40, 6.6), (-33.15, 8)], 32, "y", (0, 0, R0)))
    p(N, couronne([(-41, 6), (-41, 6.6), (-40.4, 6.85), (-40.4, 6)], 32, "y", (0, 0, R0)))
    for i in range(4):
        a = i * TAU / 4 + TAU / 8
        q = prisme([(-51, 3), (-42, 5.6), (-44.5, 11.5), (-50.5, 11.5)], -.45, .45, "x", .15)
        p(C, va(tourne(q, a, "y"), z=R0))
        p(O, va(tourne(prisme([(-51.2, 9.4), (-44, 9.4), (-44.5, 10.4), (-51.2, 10.4)], -.52, .52, "x", .05), a, "y"), z=R0))
    p(N, couronne([(-55.8, 6.6), (-55.4, 7.4), (-51.6, 7.6), (-51, 6.9)], 32, "y", (0, 0, R0)), rond([(-55.4, .9), (-54.8, 1.5), (-51.6, 2.1)], 18, "y", (0, 0, R0)))
    p(H, couronne([(-54.4, 7.4), (-54.4, 7.62), (-53, 7.7), (-53, 7.4)], 32, "y", (0, 0, R0)))
    for i in range(7):
        pale = prisme([(-.75, 1.2), (.75, 1.2), (1.7, 5.9), (-.9, 6.3)], -.12, .12, "y", .04)
        pale = tourne(pale, .5, "z")
        p(S, va(tourne(pale, i * TAU / 7, "y"), y=-53.4, z=R0))
    p(N, bloc(-1, 1, -32, -15, 15.4, 16.1, .1))
    p(K, *[rond([(15.8, 1.3), (16.6, 1.3), (16.7, 1)], 14, "z", (0, a, 0)) for a in (-19, -27)])
    p(S, *[rond([(16.5, .9), (16.8, .7)], 14, "z", (0, a, 0)) for a in (-19, -27)])
    return p


def loft(etapes, n=20, creux=0.0):
    """Corps fermé le long de Y : étapes (y, demi-largeur, demi-hauteur, z, aplati du bas)."""
    v = []
    for y, l, h, z, bas in etapes:
        for i in range(n):
            a = TAU * i / n
            s = math.sin(a)
            v.append((l * math.cos(a), y, z + h * s * (bas if s < 0 else 1)))
    k = len(etapes)
    f = [list(range(n)), list(range((k - 1) * n, k * n))[::-1]]
    f += [[j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n] for j in range(k - 1) for i in range(n)]
    return np.array(v), f


def baleine():
    """Baleine mécanique : 60 de long, le nez vers +Y, centrée. La nageoire de queue est à part (Caudale)."""
    p = Piece()
    forme = [(29.5, 1.2, .8, -.6, 1), (28, 3.6, 2.2, -.5, 1), (23, 5.6, 4.3, 0, 1), (15, 6.6, 6, .3, 1), (5, 6.9, 6.4, .3, 1), (-5, 6.2, 5.7, .4, .95), (-14, 4.4, 4.2, .7, .9), (-22, 2.4, 2.5, 1, .9), (-27, 1.4, 1.5, 1.1, 1)]
    p(N, loft(forme, 22))
    # Plaques de blindage du dos, l'une sur l'autre comme des écailles.
    def a(y0):
        for (ya, la, ha, za, _), (yb, lb, hb, zb, _) in zip(forme, forme[1:]):
            if yb <= y0 <= ya:
                t = (y0 - ya) / (yb - ya)
                return la + (lb - la) * t, ha + (hb - ha) * t, za + (zb - za) * t
        return forme[-1][1:4]
    places = [27.4, 21.6, 15.4, 9.2, 3, -3.2, -9.2, -14.8, -20, -24.6]
    for j, (y0, y1) in enumerate(zip(places, places[1:])):
        for s in (-1, 1):
            for (d0, d1), m in (((.06, .62), C), ((.68, 1.2), C if j % 3 else O), ((1.28, 1.72), C)):
                v, f = [], []
                for q in (0, 1):
                    for yy, e in ((y0 - .12, .12), (y1 - .5, .5)):
                        l, h, z = a(max(yy, -27))
                        for t in range(4):
                            an = math.pi / 2 + s * (d0 + (d1 - d0) * t / 3)
                            k = 1 + (e if q else -.05) / max(l, h)
                            v.append((l * k * math.cos(an), yy, z + h * k * math.sin(an)))
                g = lambda q, r, t: q * 8 + r * 4 + t
                for t in range(3):
                    f += [[g(1, 0, t), g(1, 0, t + 1), g(1, 1, t + 1), g(1, 1, t)], [g(0, 0, t), g(0, 1, t), g(0, 1, t + 1), g(0, 0, t + 1)],
                          [g(0, 0, t), g(0, 0, t + 1), g(1, 0, t + 1), g(1, 0, t)], [g(0, 1, t), g(1, 1, t), g(1, 1, t + 1), g(0, 1, t + 1)]]
                f += [[g(0, 0, 0), g(1, 0, 0), g(1, 1, 0), g(0, 1, 0)], [g(0, 0, 3), g(0, 1, 3), g(1, 1, 3), g(1, 0, 3)]]
                p(m, (np.array(v), f))
    # Mâchoire et ventre rayé, yeux, ligne de lumière, évent.
    p(C, loft([(29.6, .8, .5, -1.6, 1), (27.6, 3.7, 1.2, -2, 1), (22, 5.8, 2.6, -2.4, 1), (14, 6.3, 3.6, -2.9, 1), (6, 5.6, 3.6, -3, 1), (1, 3.6, 2.6, -3.2, 1)], 20))
    p(N, *[tige([(x, 25.4 - abs(x) * .5, -4.4 + abs(x) * .22), (x * 1.05, 17, -6.7 + abs(x) * .16), (x, 6, -6.75 + abs(x) * .16)], [.12, .2, .1], 5) for x in (-3.6, -2.4, -1.2, 0, 1.2, 2.4, 3.6)])
    for s in (-1, 1):
        p(N, rond([(s * 4.7, 1.3), (s * 6.4, 1.3), (s * 6.55, 1)][::s], 14, "x", (0, 19, .5)))
        p.luit(rond([(s * 6, .85), (s * 6.75, .7)][::s], 12, "x", (0, 19, .5)))
        p.luit(tige([(s * 6.62, 15.6, -.6), (s * 7.0, 8, -.7), (s * 6.9, 1, -.6), (s * 5.95, -7, -.2), (s * 4.2, -15, .4)], [.1, .2, .22, .18, .08], 6))
        # Nageoire de côté, articulée.
        p(S, rond([(s * 5.6, 1.5), (s * 7.4, 1.5)][::s], 14, "x", (0, 11, -2.6)))
        nag = prisme([(7, 13), (12, 12.2), (17.6, 7.6), (20.6, 2.2), (17, 3.6), (11.5, 8), (7, 9)], -.35, .35, "z", .16)
        nag = va(tourne(nag, .32, "y"), z=-.6)
        p(C, nag if s > 0 else miroir(nag))
        bord = va(tourne(prisme([(9, 12.95), (12.2, 12.4), (17.9, 7.8), (17.2, 7.7), (12, 11.7), (9, 12.2)], -.42, .42, "z", .03), .32, "y"), z=-.6)
        p(O, bord if s > 0 else miroir(bord))
    p(N, rond([(6.2, 1.1), (7.1, 1.1), (7.2, .8)], 14, "z", (0, 13, 0)))
    p.luit(rond([(7, .6), (7.25, .5)], 12, "z", (0, 13, 0)))
    p(C, prisme([(-6, 5.6), (-13.5, 4.2), (-13, 7.4), (-11.4, 8.2)], -.35, .35, "x", .15))
    return p


def caudale():
    """Queue de la baleine : pivote autour de X, à l'origine."""
    p = Piece()
    p(S, rond([(-1.3, 1.2), (1.3, 1.2)], 14, "x"))
    p(N, loft([(.6, 1.2, 1.2, 0, 1), (-3, .9, .8, 0, 1), (-6.6, .7, .45, 0, 1)], 14))
    aile = [(0, -4.6), (4.6, -6.2), (9.4, -10.4), (10.6, -13), (6.6, -11.2), (2.4, -9.8), (0, -10.4)]
    p(C, prisme(aile, -.32, .32, "z", .16), miroir(prisme(aile, -.32, .32, "z", .16)))
    bord = [(1.6, -4.75), (4.8, -5.95), (9.7, -10.2), (9.1, -10.5), (4.5, -6.6), (1.6, -5.4)]
    p(O, prisme(bord, -.4, .4, "z", .03), miroir(prisme(bord, -.4, .4, "z", .03)))
    p.luit(*[rond([(-.42, .34), (.42, .34)], 10, "z", (s * 3.2, -8.2, 0)) for s in (-1, 1)])
    return p


def poisson():
    """Petit poisson mécanique, 3 de long, le nez vers +Y, centré."""
    p = Piece()
    p(C, loft([(1.5, .08, .1, 0, 1), (1.1, .3, .42, 0, 1), (.3, .42, .72, 0, 1), (-.5, .28, .5, 0, 1), (-1, .1, .2, 0, 1)], 8))
    p(O, prisme([(-.9, 0), (-1.75, .85), (-1.45, 0), (-1.75, -.85)], -.05, .05, "x", 0), prisme([(.5, .62), (-.45, 1.05), (-.4, .45)], -.05, .05, "x", 0))
    p.luit(*[rond([(s * .2, .15), (s * .42, .12)][::s], 6, "x", (0, .85, .12)) for s in (-1, 1)], bloc(-.44, .44, -.15, .35, -.05, .06, 0))
    return p


def meduse():
    """Méduse : cloche à facettes, lueur dedans, huit filaments. 13 de haut, le bord de la cloche en Z = 0."""
    p = Piece()
    p(V, rond([(-.5, 3.7), (.1, 4.3), (1.4, 4.1), (2.9, 3.1), (3.8, 1.7), (4.1, .2)], 16))
    p(N, rond([(-.55, 3.9), (-.3, 4.45), (.15, 4.45), (.3, 4.2)], 16), rond([(-1.4, 1.1), (-.4, 1.6)], 12))
    p.luit(rond([(-.7, 3.3), (-.45, 3.5)], 16), rond([(-2, .5), (-1.3, 1)], 10), *tour_de(bloc(-.16, .16, 3.2, 3.9, 1.6, 1.9, 0), 8, .4))
    h = np.random.default_rng(3)
    for i in range(8):
        a = i * TAU / 8
        l = h.uniform(6, 9.5)
        q = [(3.6 * math.cos(a) * k + .5 * math.sin(t * 2.2 + i), 3.6 * math.sin(a) * k + .5 * math.cos(t * 1.9 + i), -.4 - l * t) for t, k in ((0, 1), (.25, .96), (.5, .84), (.75, .8), (1, .62))]
        p(N if i % 2 else V, tige(q, [.2, .17, .14, .1, .04], 5))
        x, y, z = q[-1]
        p.luit(rond([(z - .3, .05), (z, .26), (z + .3, .05)], 6, "z", (x, y, 0)))
    for i in range(3):
        a = i * TAU / 3 + .3
        p(V, tige([(.8 * math.cos(a + t), .8 * math.sin(a + t), -1.2 - 1.5 * t) for t in (0, 1, 2, 3)], [.55, .5, .36, .08], 5))
    return p


def branche(p, h, base, vers, long, r, reste, bouts):
    """Une branche de corail, qui se partage."""
    vers = vers / np.linalg.norm(vers)
    mil = base + vers * long * .5 + h.normal(size=3) * long * .06
    fin = base + vers * long + np.array((0, 0, long * .08))
    p(V, tige([base - vers * r * .5, mil, fin], [r, r * .82, r * .62 if reste else r * .5], 7 if r > .5 else 5))
    if not reste:
        bouts.append(fin)
        return
    a0 = h.uniform(0, TAU)
    n = 3 if reste > 1 else 2
    for i in range(n):
        a = a0 + i * TAU / n + h.uniform(-.3, .3)
        cote = np.array((math.cos(a), math.sin(a), 0))
        branche(p, h, fin - vers * r * .4, vers * .75 + cote * h.uniform(.5, .8) + np.array((0, 0, .35)), long * h.uniform(.62, .85), r * .64, reste - 1, bouts)


def corail():
    """Corail branchu, 9 de haut : le bout des branches luit."""
    p = Piece()
    h, bouts = np.random.default_rng(11), []
    p(R, caillou(5, 2.6, 2.3, 1.5, 9, 10))
    for a, l in ((.4, 3.4), (2.5, 2.9), (4.5, 3.1)):
        branche(p, h, np.array((math.cos(a) * .7, math.sin(a) * .7, .8)), np.array((math.cos(a) * .55, math.sin(a) * .55, 1)), l, .78, 2, bouts)
    p.luit(*[rond([(b[2] - .28, .2), (b[2], .36), (b[2] + .3, .1)], 6, "z", (b[0], b[1], 0)) for b in bouts])
    return p


def eventail():
    """Corail en plateaux, étagé, 5 de haut."""
    p = Piece()
    p(R, caillou(8, 2.4, 2.4, 1.3, 9, 10))
    for x, y, z, r, i in ((0, 0, 4.6, 4.2, .1), (2.6, -1.2, 2.9, 3.0, -.25), (-2.4, 1.6, 2.4, 2.7, .3), (.8, 2.8, 3.6, 2.2, .2)):
        d = rond([(-.5, .5), (-.15, r * .7), (.18, r), (.34, r * .97), (.12, r * .6), (0, .1)], 18)
        w = d[0].copy()
        an = np.arctan2(w[:, 1], w[:, 0])
        w[:, :2] *= (1 + .07 * np.sin(5 * an + x) + .05 * np.sin(9 * an))[:, None]
        p(V, va(tourne((w, d[1]), i, "x"), x, y, z))
        p(V, tige([(x * .3, y * .3, .6), (x * .8, y * .8, z * .6), (x, y, z - .3)], [.7, .5, .8], 7))
    p.luit(*[rond([(z, .1), (z + .3, .3), (z + .5, .08)], 6, "z", (x, y, 0)) for x, y, z in ((1.6, .7, 4.9), (-1.2, -1.5, 5), (.2, 2, 4.9), (3.4, -1.9, 3.2), (-3, 1.3, 2.6), (-2.4, 2.5, 2.9))])
    return p


def algue():
    """Trois longues algues, 26 de haut, qui ondulent."""
    p = Piece()
    h = np.random.default_rng(21)
    for k, (x, y, l) in enumerate(((0, 0, 26), (1.6, 1.1, 20), (-1.3, 1.5, 16))):
        axe = lambda t: np.array((x + 1.1 * math.sin(t * 5 + k * 2) * t, y + .9 * math.cos(t * 4 + k) * t, l * t))
        p(V, tige([axe(t) for t in np.linspace(0, 1, 9)], [.3, .28, .26, .24, .22, .19, .16, .12, .04], 5))
        for i in range(int(l * .8)):
            t = (i + 1.4) / (l * .8 + 2)
            a = i * 2.4 + h.uniform(-.4, .4)
            d, haut = np.array((math.cos(a), math.sin(a), 0)), np.array((0, 0, 1.0))
            c, b = np.array((-math.sin(a), math.cos(a), 0)), axe(t)
            m = 2.9 * (1 - .45 * t)
            q = [b, b + d * m * .4 + haut * m * .35 + c * .42, b + d * m * .4 + haut * m * .35 - c * .42, b + d * m * .4 + haut * m * .52, b + d * m * .42 + haut * m * .2, b + d * m + haut * m * .75]
            p(V, (np.array(q), [[0, 3, 1], [0, 2, 3], [0, 1, 4], [0, 4, 2], [5, 1, 3], [5, 3, 2], [5, 4, 1], [5, 2, 4]]))
            if i % 5 == 2:
                p.luit(rond([(b[2] + .1, .05), (b[2] + .4, .26), (b[2] + .7, .05)], 6, "z", (b[0] + d[0] * .4, b[1] + d[1] * .4, 0)))
    return p


def roche():
    """Bloc de roche taillée, 11 de large, 7 de haut."""
    p = Piece()
    p(R, caillou(31, 5.6, 5.2, 5.6, 26, 20, .66), va(caillou(33, 2.6, 2.4, 2.2, 12, 12), 4.6, 2.2, 0), va(caillou(36, 1.9, 2.2, 1.6, 12, 12), -4.4, -3, 0))
    return p


def aiguille():
    """Cheminée du fond : 30 de haut, la bouche rougeoyante."""
    p = Piece()
    h = np.random.default_rng(40)
    for x, y, z, r in ((0, 0, 30, 5.4), (4.2, 1.8, 17, 3.7), (-3.4, 3.4, 11.5, 3.2)):
        v, f = tige([(x + .4 * math.sin(t * 7), y + .4 * math.cos(t * 6), z * t) for t in np.linspace(0, 1, 9)], [r, r * .8, r * .72, r * .58, r * .56, r * .45, r * .42, r * .36, r * .3], 12)
        v = v + h.normal(size=v.shape) * (r * .06, r * .06, 0)
        p(R, (v, f))
        p(N, rond([(z - .2, r * .26), (z + .3, r * .36), (z + .5, r * .3)], 10, "z", (x + .4 * math.sin(7), y + .4 * math.cos(6), 0)))
        p.luit(rond([(z + .1, r * .27), (z + .56, r * .2)], 10, "z", (x + .4 * math.sin(7), y + .4 * math.cos(6), 0)))
    p(R, caillou(44, 7, 6.4, 2.6, 16, 16))
    return p


def module():
    """Module habité de la station : cylindre blindé de rayon 8, hublots allumés, 15 de haut."""
    p = Piece()
    p(N, rond([(0, 8.4), (.7, 8.4), (1.3, 7.5), (10.6, 7.5), (11.4, 6.8)], 28))
    for i in range(8):
        p(C, tourne(prisme([(7.2, 1.7), (8.1, 1.9), (8.1, 4), (7.7, 4.4), (7.7, 9.4), (7.2, 10.2)], -2.75, 2.75, "x", .14), (i + .5) * TAU / 8))
        a = (i + .5) * TAU / 8
        p(N, tourne(rond([(7.4, 1.75), (8.3, 1.75), (8.45, 1.5)], 18, "y", (0, 0, 6.9)), a))
        p.luit(tourne(rond([(7.9, 1.25), (8.5, 1.15)], 16, "y", (0, 0, 6.9)), a))
        p(S, *[tourne(m, a) for m in boulons([(x, 8.1, 2.9) for x in (-2, 2)], .2)])
        p(H if i % 2 == 0 else O, tourne(bloc(-1.3, 1.3, 7.9, 8.22, 3.1, 3.7, .04), a))
        p(S, tourne(rond([(.2, .38), (10.8, .38)], 8, "z", (0, 7.9, 0)), i * TAU / 8))
    p(C, rond([(10.9, 7.3), (11.3, 7.4), (12.6, 6.2), (13.5, 4.4), (13.9, 2.6)], 28))
    p(O, anneau(10.75, 7.3, .3, .5, 28))
    p(N, rond([(13.6, 2.7), (14.3, 2.7), (14.6, 2.2)], 18))
    p.luit(rond([(14.3, 1.8), (14.75, 1.5)], 16))
    return p


def arceau():
    """Arceau de la galerie de verre : demi-cercle de 8 de rayon, le pied en Z = 0, dans le plan YZ."""
    p = Piece()
    pts = [(math.cos(t) * 8, math.sin(t) * 9.4) for t in np.linspace(0, math.pi, 13)]
    ext = [(math.cos(t) * 8.7, math.sin(t) * 10.1) for t in np.linspace(0, math.pi, 13)]
    for i in range(12):
        p(C if i % 3 else N, prisme([pts[i], ext[i], ext[i + 1], pts[i + 1]], -.55, .55, "x", .06))
    p.luit(*[prisme([(pts[i][0] * .985, pts[i][1] * .985), pts[i], pts[i + 1], (pts[i + 1][0] * .985, pts[i + 1][1] * .985)], -.12, .12, "x", 0) for i in range(3, 9)])
    p(N, *[bloc(-1, 1, *sorted((s * 7.6, s * 9.2)), 0, 1.4, .12) for s in (-1, 1)])
    return p


PIECES = (("Proue", proue), ("Poupe", poupe), ("Baleine", baleine), ("Caudale", caudale), ("Poisson", poisson), ("Meduse", meduse), ("Corail", corail),
          ("Eventail", eventail), ("Algue", algue), ("Roche", roche), ("Aiguille", aiguille), ("Module", module), ("Arceau", arceau))

if __name__ == "__main__":
    main("Abysse", PIECES, pas=70.0, plaque=1.6, suie=0.25, haut=14)
