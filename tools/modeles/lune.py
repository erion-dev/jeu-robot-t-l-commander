"""Les pièces de la base lunaire, modélisées par calcul comme le reste du décor (decor.py) : bord de cratère, rochers, petit cratère, dôme,
module, alunisseur, astromobile, panneaux solaires, antenne, fusée, foreuse.

  python3 tools/modeles/lune.py                      écrit assets/models/Lune.glb, sa fiche src/shared/Cartes/LuneFiche.luau
                                                     et assets/textures/Lune_Tout_*
  python3 tools/modeles/lune.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Lune.
"""
import math
import numpy as np

from abysse import caillou, tige
from armes import cable
from decor import C, H, K, N, O, R, S, Piece, bloc, boulons, couronne, main, prisme, rond, tourne, va
from forge import anneau, tour_de

TAU = 2 * math.pi


def sphere(r, n=24, k=9, bas=-math.pi / 2, haut=math.pi / 2, centre=(0, 0, 0)):
    return rond([(r * math.sin(a), max(r * math.cos(a), .02)) for a in np.linspace(bas, haut, k)], n, "z", centre)


def rempart():
    """Module du bord du cratère, 18 de large, 15 de haut : des blocs de roche serrés, l'éboulis au pied. La face vers +Y."""
    p = Piece()
    h = np.random.default_rng(4)
    p(R, prisme([(-6, 0), (1.6, 0), (.6, 5), (-.6, 9), (-3, 12.4), (-6, 13)], -9, 9, "x", .3))
    for i, x in enumerate(np.linspace(-7.4, 7.4, 5)):
        p(R, va(caillou(10 + i, h.uniform(2.3, 3), h.uniform(2, 2.8), h.uniform(4.4, 5.6), 18, 12, .74), x, -.2 + h.uniform(-.4, .4), 0))
        p(R, va(caillou(20 + i, h.uniform(2.2, 3), h.uniform(2, 2.6), h.uniform(3.2, 4.4), 18, 12, .74), x + h.uniform(-1, 1), -2.6, 6.4 + h.uniform(-.6, .6)))
    for i in range(6):
        p(R, va(caillou(40 + i, h.uniform(.6, 1.4), h.uniform(.6, 1.2), h.uniform(.5, 1), 10, 8, .7), -7.6 + i * 3 + h.uniform(-.6, .6), 2.6 + h.uniform(0, .8), 0))
    return p


def rocher():
    """Gros rocher lunaire et ses éclats : 12 de large, 8 de haut."""
    p = Piece()
    p(R, va(caillou(3, 4.6, 4.1, 4.2, 26, 16, .76), 0, 0, 0), va(caillou(5, 2.6, 2.4, 2.2, 18, 12, .74), 4, 2, 0), va(caillou(6, 2, 2.3, 1.5, 16, 12, .74), -4.2, -1.8, 0))
    for i, (x, y, r) in enumerate(((5.8, -2, .8), (-5.6, 2.2, 1), (1.4, 5, .9), (-2, -5, .7), (6.6, .4, .5))):
        p(R, va(caillou(50 + i, r, r * .9, r * .8, 9, 8, .7), x, y, 0))
    return p


def cratere():
    """Petit cratère d'impact : un bourrelet de 22 de large, 1,2 de haut ; on marche dessus."""
    p = Piece()
    h = np.random.default_rng(9)
    n = 40
    prof = [(11, -.3), (10.2, .25), (9, .85), (8, 1.2), (7.2, 1.05), (6.2, .4), (4.6, .1), (2, .04)]
    bosse = 1 + .07 * np.sin(np.arange(n) * TAU / n * 3 + 1) + .05 * np.sin(np.arange(n) * TAU / n * 7) + h.uniform(-.025, .025, n)
    v, f = [], []
    for r, z in prof:
        v += [(math.cos(i * TAU / n) * r * bosse[i], math.sin(i * TAU / n) * r * bosse[i], z * (bosse[i] ** 3 if z > .1 else 1)) for i in range(n)]
    v.append((0, 0, .03))
    k = len(prof)
    f = [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for j in range(k - 1) for i in range(n)]
    f += [[(k - 1) * n + i, (k - 1) * n + (i + 1) % n, k * n] for i in range(n)]
    f.append(list(range(n))[::-1])
    p(R, (np.array(v), f))
    for i in range(9):
        a = h.uniform(0, TAU)
        r = h.uniform(.3, .7)
        p(R, va(caillou(70 + i, r, r, r * .7, 9, 7, .7), math.cos(a) * h.uniform(8, 11.4), math.sin(a) * h.uniform(8, 11.4), .1))
    return p


def dome():
    """Dôme de la base : 26 de large, 14 de haut, des hublots en couronne et des nervures."""
    p = Piece()
    p(N, rond([(0, 13), (1, 13), (1.6, 12.4)], 32))
    p(H, rond([(.2, 13.08), (.85, 13.08)], 32))
    p(C, rond([(1.4, 12.2), (4.6, 12)], 32), rond([(4.4 + 9 * math.sin(a), 12 * math.cos(a)) for a in np.linspace(.32, 1.42, 8)], 32))
    p(N, anneau(3.9, 11.9, .35, .7, 32), anneau(7, 11.2, .35, .6, 32))
    p.luit(rond([(4.6, 11.75), (7.1, 11.3)], 32))
    for k in range(12):
        a = k * TAU / 12
        p(C, tourne(bloc(-.42, .42, 11.2, 12.3, 4.4, 7.2, .08), a))
        if k % 2 == 0:
            p(N, tourne(cable([(0, 11.7 * math.cos(b) + .25, 4.5 + 9 * math.sin(b)) for b in np.linspace(.32, 1.42, 5)], .28, 5, 3), a))
    p(O, anneau(12.7, 2.4, .5, .8, 20))
    p(N, rond([(13, 2.4), (14, 2), (14.4, 1.2)], 18))
    p(S, tige([(0, 0, 14), (0, 0, 20)], [.24, .12], 6))
    p.luit(rond([(19.8, .32), (20.5, .26)], 8))
    # Le sas, vers l'avant.
    p(C, prisme([(-3.6, 0), (3.6, 0), (3.6, 4.6), (2.2, 6.6), (-2.2, 6.6), (-3.6, 4.6)], 10.6, 16.4, "y", .3))
    p(O, prisme([(-3.75, 0), (3.75, 0), (3.75, 4.7), (2.3, 6.78), (-2.3, 6.78), (-3.75, 4.7)], 15, 15.8, "y", .1))
    p(N, bloc(-2.3, 2.3, 16.2, 16.6, .4, 5.2, .15))
    p.luit(bloc(-1.4, 1.4, 16.5, 16.7, 3.4, 4.4, 0), *[bloc(*sorted((s * 2.7, s * 3.2)), 16.3, 16.56, 1, 4, 0) for s in (-1, 1)])
    return p


def module():
    """Module cylindrique couché, sur pieds : 24 de long (Y), 9 de large, 10 de haut."""
    p = Piece()
    p(C, va(rond([(-10.6, 3.2), (-9.4, 4.1), (9.4, 4.1), (10.6, 3.2)], 24, "y"), 0, 0, 5.4))
    for y in (-9.4, -4.7, 0, 4.7, 9.4):
        p(O if y == 0 else N, va(rond([(y - .4, 4.1), (y - .34, 4.4), (y + .34, 4.4), (y + .4, 4.1)], 24, "y"), 0, 0, 5.4))
    for s in (-1, 1):
        for y in (-7, 7):
            p(N, prisme([(s * 2, 3.4), (s * 4, 4), (s * 4.8, .6), (s * 3.6, .6)][::s], y - .5, y + .5, "y", .1), bloc(*sorted((s * 3, s * 5.6)), y - 1.2, y + 1.2, 0, .7, .15))
        for y in (-7, -2.35, 2.35, 7):
            p(N, va(rond([(s * 3.6, 1.35), (s * 4.32, 1.35), (s * 4.4, 1.1)][::s], 16, "x"), 0, y, 6))
            p.luit(va(rond([(s * 4.2, 1), (s * 4.46, 1)][::s], 16, "x"), 0, y, 6))
        p(N, va(rond([(s * 10.4, 2.6), (s * 11.8, 2.6), (s * 12, 2.2)][::s], 20, "y"), 0, 0, 5.4))
        p.luit(va(rond([(s * 11.8, 1.1), (s * 12.1, 1.1)][::s], 16, "y"), 0, 0, 5.4))
        p(H, va(rond([(s * 10.9, 2.66), (s * 11.4, 2.66)][::s], 20, "y"), 0, 0, 5.4))
    p(N, bloc(-2, 2, -6, 6, 9.2, 10, .15), bloc(-1.2, 1.2, 1, 4, 9.9, 10.6, .1))
    p(S, *[tige([(x, -8, 9), (x, 8, 9)], [.2, .2], 6) for x in (-2.8, 2.8)])
    return p


def alunisseur():
    """Alunisseur posé sur ses quatre jambes : 24 de large, 22 de haut ; on passe dessous."""
    p = Piece()
    # Étage de descente, à huit côtés.
    huit = lambda r: [(math.cos((i + .5) * TAU / 8) * r, math.sin((i + .5) * TAU / 8) * r) for i in range(8)]
    p(O, prisme(huit(6.6), 7, 11, "z", .25))
    p(N, prisme(huit(6.9), 6.6, 7.2, "z", .1), prisme(huit(6.9), 10.8, 11.4, "z", .1))
    p(N, rond([(3.6, 2.6), (3.8, 2.7), (5.4, 1.6), (6.8, 1.1)], 20))
    p.luit(rond([(3.9, 2.2), (4.1, 2.1)], 18))
    for k in range(4):
        a = k * TAU / 4
        q = lambda m: tourne(m, a)
        p(C, q(tige([(0, 6, 10), (0, 11.2, 1.4)], [.65, .45], 8)))
        p(S, *[q(tige([(s * 2.6, 6, 7.4), (0, 10, 3.4)], [.26, .26], 6)) for s in (-1, 1)])
        p(N, q(rond([(0, 1.9), (.5, 1.9), (.9, .7), (1.5, .5)], 14, "z", (0, 11.4, 0))))
        p(H, q(bloc(-1.6, 1.6, 6.05, 6.35, 7.8, 10.2, .04)))
        p(S, *[tourne(m, a + TAU / 8) for m in boulons([(x, 6.15, z) for x in (-1.6, 1.6) for z in (8, 10)], .2)])
    # Échelle.
    p(S, *[tige([(x, 6.9, 10.6), (x, 11.6, 1.6)], [.12, .12], 4) for x in (-.9, .9)], *[tige([(-.9, 6.9 + 4.7 * t, 10.6 - 9 * t), (.9, 6.9 + 4.7 * t, 10.6 - 9 * t)], [.1, .1], 4) for t in np.linspace(.08, .95, 8)])
    # Étage de remontée : la cabine et ses yeux.
    p(C, prisme([(-4, 11.4), (3.4, 11.4), (5, 13.4), (4.4, 16.4), (1.6, 18.8), (-3, 18.8), (-4.6, 16)], -3.6, 3.6, "x", .35))
    p(C, *[va(sphere(2.2, 16, 9), s * 4.2, -1, 14.4) for s in (-1, 1)])
    p(N, *[prisme([(4.7, 14), (5.05, 14), (4.5, 16.5), (3.9, 16.9)], *sorted((s * .5, s * 3)), "x", .08) for s in (-1, 1)], bloc(-1.4, 1.4, 4.3, 5.2, 11.6, 13.4, .12))
    p.luit(*[prisme([(4.95, 14.3), (5.16, 14.3), (4.66, 16.2), (4.3, 16.2)], *sorted((s * .8, s * 2.7)), "x", 0) for s in (-1, 1)])
    p(O, bloc(-3.7, 3.7, -4.2, 1, 17.4, 18, .05))
    p(N, rond([(18.6, 1.5), (19.4, 1.5), (19.8, 1)], 16))
    p(S, tige([(2.4, -2, 18.6), (2.4, -2, 22)], [.16, .1], 5))
    p(C, va(tourne(couronne([(.5 * t * t, max(1.9 * t, .04)) for t in np.linspace(0, 1, 5)] + [(.5 * t * t - .15, max(1.9 * t, .04)) for t in np.linspace(1, 0, 5)], 18, "y"), .7, "x"), -2.4, -1.6, 20.6))
    p(S, tige([(-2.4, -2, 18.6), (-2.4, -1.8, 20.4)], [.18, .18], 5))
    p.luit(rond([(21.8, .26), (22.4, .2)], 8, "z", (2.4, -2, 0)))
    return p


def astromobile():
    """Astromobile à six roues : 14 de long (l'avant vers +Y), 9 de large, 7 de haut."""
    p = Piece()
    for s in (-1, 1):
        for y in (-4.6, 0, 4.6):
            p(K, rond([(s * 2.9, 1.5), (s * 3, 1.75), (s * 4.3, 1.75), (s * 4.4, 1.5)][::s], 18, "x", (0, y, 1.75)))
            p(S, rond([(s * 4.2, 1), (s * 4.5, .8), (s * 4.5, .3)][::s], 12, "x", (0, y, 1.75)))
            p(N, *[va(tourne(bloc(*sorted((s * 2.95, s * 4.35)), -.16, .16, 1.62, 1.9, 0), i * TAU / 10, "x"), 0, y, 1.75) for i in range(10)])
        p(C, prisme([(-6.4, 3.4), (6.2, 3.4), (5.6, 4), (-6.2, 4)], *sorted((s * 2.6, s * 4.5)), "x", .1))
        p(N, tige([(s * 2.4, -4.6, 1.75), (s * 2.4, 0, 3), (s * 2.4, 4.6, 1.75)], [.35, .4, .35], 6))
    p(C, prisme([(-6.2, 2.4), (5.8, 2.4), (6.4, 3.6), (5.4, 4.6), (4.4, 6.6), (.2, 6.9), (-.4, 4.4), (-6.2, 4.2)], -2.5, 2.5, "x", .22))
    p(O, bloc(-2.55, 2.55, -5.8, -.8, 3.7, 4.2, .05))
    p.luit(prisme([(5.5, 4.5), (5.68, 4.6), (4.7, 6.3), (4.4, 6.3)], -2, 2, "x", 0), *[bloc(*sorted((s * 2.44, s * 2.58)), 1, 4, 4.8, 6.2, 0) for s in (-1, 1)], *[rond([(5.9, .42), (6.5, .38)], 10, "y", (x, 0, 3.3)) for x in (-1.7, 1.7)])
    p(N, bloc(-1.9, 1.9, -5.8, -1.4, 4.1, 5.4, .15))
    p(S, tige([(-1.8, .6, 6.8), (-1.8, .6, 9.4)], [.12, .08], 5), *[bloc(x - .08, x + .08, -6, -5.8, 4.2, 5.8, 0) for x in (-2, 2)])
    p(H, bloc(-2.4, 2.4, 6.2, 6.5, 2.6, 3, .03))
    return p


def panneau():
    """Panneau solaire sur son mât : 18 de large, 11 de haut, penché vers l'avant."""
    p = Piece()
    p(N, rond([(0, 1.9), (.5, 1.9), (.9, 1.1)], 14))
    p(C, rond([(.8, .6), (6, .5)], 12))
    p(O, anneau(3, .58, .14, .6, 12))
    def plat(m):
        return va(tourne(m, math.radians(-48), "x"), 0, 0, 6.6)
    p(N, plat(bloc(-9, 9, -.3, 0, -.4, .4, .05)), plat(rond([(-1.6, .7), (1.6, .7)], 12, "x")))
    for s in (-1, 1):
        x0, x1 = sorted((s * .7, s * 9))
        p(C, plat(bloc(x0, x1, 0, .34, -4.4, 4.4, .08)))
        p(K, *[plat(bloc(x0 + .2 + i * 2, x0 + 2.05 + i * 2, .3, .42, z + .1, z + 2.05, 0)) for i in range(4) for z in (-4.3, -2.15, 0, 2.15)])
        p(S, plat(bloc(x0, x1, .32, .46, -.06, .06, 0)))
    p.luit(*[plat(bloc(*sorted((s * 8.7, s * 9.06)), -.02, .5, -4.2, -3, 0)) for s in (-1, 1)])
    return p


def antenne():
    """Grande antenne : une coupe de 18 de large sur un trépied, 20 de haut, tournée vers le ciel et l'avant."""
    p = Piece()
    p(N, *[tourne(bloc(-1.2, 1.2, 4.6, 7, 0, .7, .12), k * TAU / 3) for k in range(3)])
    p(C, *[tourne(tige([(0, 5.8, .6), (0, 1.2, 9)], [.6, .5], 8), k * TAU / 3) for k in range(3)])
    p(S, *[tourne(tige([(0, 3.9, 4), (3.38, -1.95, 4)], [.2, .2], 5), k * TAU / 3) for k in range(3)])
    p(N, rond([(8.4, 1.5), (9.8, 1.9), (10.6, 1.4)], 16))
    r = 9
    prof = [(3.4 * t * t, max(r * t, .05)) for t in np.linspace(0, 1, 8)]
    def plat(m):
        return va(tourne(m, math.radians(38), "x"), 0, .8, 12)
    p(C, plat(couronne(prof + [(a - .35, b) for a, b in prof[::-1]], 30, "y")))
    p(O, plat(couronne([(3.2, r - .1), (3.2, r + .25), (3.65, r + .25), (3.65, r - .1)], 30, "y")))
    p(N, *[plat(tourne(cable([(0, -.45, .9), (0, .5, 4.6), (0, 2.7, 8.6)], .16, 4, 3), k * TAU / 10, "y")) for k in range(10)], plat(rond([(-1.8, 1.4), (-.2, 1.4)], 14, "y")))
    p(S, *[plat(tourne(tige([(0, 2, 6.6), (0, 7.4, .5)], [.14, .14], 5), k * TAU / 3, "y")) for k in range(3)])
    p(N, plat(rond([(7, .9), (8.6, .8), (9, .4)], 12, "y")))
    p.luit(plat(rond([(6.8, .5), (7.1, .6)], 10, "y")))
    return p


def fusee():
    """Fusée debout sur ses ailerons, 58 de haut, 22 de large au pied."""
    p = Piece()
    p(C, rond([(7, 5), (8, 5.6), (22, 6), (34, 5.6), (42, 4.4)], 28), rond([(42, 4.4), (48, 2.8), (53, 1.2), (54.6, .5)], 28))
    p(O, rond([(35, 5.62), (38.4, 5.1)], 28, "z"), rond([(43.4, 4.12), (45.4, 3.6)], 28))
    p(N, *[anneau(z, r, .12, .5, 28) for z, r in ((14, 5.75), (26, 5.92), (34.4, 5.55), (41.6, 4.4))], rond([(4.6, 3.4), (7.2, 4.9)], 24))
    p(S, rond([(54.4, .3), (58, .1)], 6))
    for k in range(4):
        a = k * TAU / 4 + TAU / 8
        p(O, tourne(prisme([(5, 17), (5, 7.4), (9.6, 1.4), (10.6, 0), (11, 0), (11, 3.4), (8.6, 10.6)], -.5, .5, "x", .15), a))
        p(N, tourne(rond([(0, 1.6), (.5, 1.6), (.9, .7)], 12, "z", (0, 10.4, 0)), a))
        p(N, tourne(rond([(2.4, 1.7), (2.6, 1.8), (5, .9)], 14, "z", (0, 2.6, 0)), a))
        p.luit(tourne(rond([(2.7, 1.4), (2.9, 1.3)], 14, "z", (0, 2.6, 0)), a))
    for z in (20, 29):
        p(N, *[tourne(rond([(5.5, 1.5), (6.15, 1.5), (6.3, 1.2)], 16, "y", (0, 0, z)), k * TAU / 4) for k in range(4)])
        p.luit(*[tourne(rond([(6, 1.1), (6.34, 1.05)], 16, "y", (0, 0, z)), k * TAU / 4) for k in range(4)])
    p(H, rond([(10.4, 5.76), (12.2, 5.82)], 28))
    return p


def fret():
    """Caisses de fret sanglées sur un traîneau : 9 de long, 6 de large, 6 de haut."""
    p = Piece()
    p(S, *[cable([(s * 2.3, 5, 1.1), (s * 2.3, 4.2, .35), (s * 2.3, 0, .3), (s * 2.3, -4.4, .3)], .32, 6, 4) for s in (-1, 1)])
    p(N, bloc(-2.8, 2.8, -4.3, 4, .5, 1, .1))
    p(C, bloc(-2.7, 2.7, -4.2, -.2, .95, 4.6, .3), bloc(-2.6, 2.6, .2, 3.8, .95, 5.9, .3))
    p(O, bloc(-2.76, 2.76, -2.6, -1.8, .95, 4.66, .06), bloc(-2.66, 2.66, 1.6, 2.4, .95, 5.96, .06))
    p(N, *[bloc(*sorted((s * 2.5, s * 2.78)), y - .7, y + .7, 2.2, 3.2, .1) for s in (-1, 1) for y in (-3.4, 3.1)])
    p.luit(*[bloc(*sorted((s * 2.62, s * 2.74)), .5, 1.2, 4.2, 5, 0) for s in (-1, 1)], bloc(-1, 1, 3.7, 3.88, 4.4, 5, 0))
    return p


PIECES = (("Rempart", rempart), ("Rocher", rocher), ("Cratere", cratere), ("Dome", dome), ("Habitacle", module), ("Alunisseur", alunisseur),
          ("Astromobile", astromobile), ("Panneau", panneau), ("Antenne", antenne), ("Fusee", fusee), ("Fret", fret))

if __name__ == "__main__":
    main("Lune", PIECES, pas=60.0, plaque=1.3, haut=10)
