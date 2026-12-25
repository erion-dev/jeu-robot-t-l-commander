"""Les pièces de la base lunaire, modélisées par calcul comme le reste du décor (decor.py) : bord de cratère, rochers, petit cratère, dôme,
module, alunisseur, astromobile, panneaux solaires, antenne, fusée, foreuse.

  python3 tools/modeles/lune.py                      écrit assets/models/Lune.glb, sa fiche src/shared/Cartes/LuneFiche.luau
                                                     et assets/textures/Lune_Base_*, Lune_Engins_* et Lune_Roche_*
  python3 tools/modeles/lune.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Lune.
"""
import math
import numpy as np

from abysse import caillou, tige
from armes import cable
import peinture as P
from decor import C, ECHELLE, F, H, K, L, N, O, R, S, Piece, bloc, boulons, couronne, main, prisme, rond, tourne, va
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


def cailloux():
    """Pierres éparpillées sur 15 studs : la plus haute fait 0,8 ; on marche au travers."""
    p = Piece()
    h = np.random.default_rng(31)
    for i in range(15):
        a, d = h.uniform(0, TAU), 7.4 * h.random() ** .6
        r = .16 + .62 * h.random() ** 2.4
        p(R, va(tourne(caillou(90 + i, r * h.uniform(.9, 1.4), r, r * h.uniform(.6, .95), 9, 7, .68), h.uniform(0, 6)), math.cos(a) * d, math.sin(a) * d, -.04))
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
    p(F, prisme(huit(6.6), 7, 11, "z", .25))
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
    p(F, bloc(-3.7, 3.7, -4.2, 1, 17.4, 18, .05))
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
        p(L, *[plat(bloc(x0 + .2 + i * 2, x0 + 2.05 + i * 2, .3, .42, z + .1, z + 2.05, 0)) for i in range(4) for z in (-4.3, -2.15, 0, 2.15)])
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


# ---- Peinture : trois jeux de textures, la roche, la base, les engins. Tout est couvert de poussière grise.

POUDRE = np.array([.375, .365, .345])  # la même que la matière « Regolithe » (tools/matieres.py) : un cratère se fond dans le sol


def cellules(p, echelle, graine):
    """Points semés dans l'espace, un par case : distance au plus proche (en cases) et son tirage, de 0 à 1."""
    table = np.random.default_rng(graine).random((4, 65536), np.float32)
    q = (p * echelle + graine * 7.31).reshape(-1, 3).astype(np.float32)
    i = np.floor(q).astype(np.int32)
    f = q - i
    pres, tirage = np.full(len(q), 9, np.float32), np.zeros(len(q), np.float32)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                n = ((i[:, 0] + dx) * 73856093 ^ (i[:, 1] + dy) * 19349663 ^ (i[:, 2] + dz) * 83492791) >> 7 & 65535
                d = (dx + table[0][n] - f[:, 0]) ** 2 + (dy + table[1][n] - f[:, 1]) ** 2 + (dz + table[2][n] - f[:, 2]) ** 2
                mieux = d < pres
                pres[mieux], tirage[mieux] = d[mieux], table[3][n[mieux]]
    return np.sqrt(pres).reshape(p.shape[:-1]), tirage.reshape(p.shape[:-1])


def fentes(p, echelle, graine, large):
    """Fissures : lignes où un nuage passe par sa valeur moyenne."""
    tord = p + .35 / echelle * (P.nuage(p, echelle * 2.3, graine + 5)[..., None] - .5)
    return (1 - P.pas(0, large, np.abs(P.nuage(tord, echelle, graine) - .5))) * P.pas(.42, .60, P.nuage(p, echelle * .6, graine + 9))


def impacts(p, echelle, graine, part, haut, clair):
    """Petits impacts ronds : creux et bourrelet dans le relief, halo clair autour des plus jeunes."""
    d, t = cellules(p, echelle, graine)
    r = .16 + .30 * t
    ici = (t < part) * P.pas(1.9, 1.0, d / r)
    x = d / r
    haut += (t < part) * (np.where(x < 1, x ** 2 - 1, 0) * .5 + .32 * np.exp(-((x - 1.05) / .2) ** 2)) * r / echelle * ECHELLE * .55
    clair += ici * (.16 * np.exp(-((x - 1.1) / .3) ** 2) - .20 * P.pas(1, .1, x))


def fin(r, couleur, metal, rugo, haut):
    """Relief et images, sans l'usure du métal peint."""
    s = dict(r, pos=r["pos"] * ECHELLE)
    noir = np.zeros(haut.shape, np.float32)
    return P.finir(s, couleur, metal, rugo, haut, noir, noir > 1, usure=0.0, propre=noir < 1)


def peindre_roche(r, noms):
    """Roche fendue, criblée d'impacts, la poussière posée sur tout ce qui est plat ; un cratère est tout en poussière."""
    p, nor, z = r["pos"], r["nor"], r["pos"][..., 2]
    numero = np.round(r["id"][..., 0]).astype(int)
    creux, arete = np.clip(1 - r["ao"][..., 0], 0, 1), np.clip(r["arete"][..., 0] * 5, 0, 1)
    sol = numero == noms.index("Cratere_Corps") + 1
    gros, moyen, fin_, grain = P.nuage(p, .35, 51), P.nuage(p, 1.4, 52), P.nuage(p, 5.0, 53), P.bruit(p, 17.0, 54)
    # La roche : couches penchées, pans plus sombres, fissures à deux échelles.
    couche = z * .9 + p[..., 0] * .22 + 1.8 * P.nuage(p, .3, 55)
    strate = P.bruit(np.stack([couche * 2.2, np.zeros_like(z), np.zeros_like(z)], -1), 1.0, 56)
    feuille = P.bruit(np.stack([couche * 8, p[..., 0] * .3, p[..., 1] * .3], -1), 1.0, 57)
    large, fine = fentes(p, .42, 61, .022), fentes(p, 1.5, 71, .035)
    fente = np.clip(large + .7 * fine, 0, 1)
    clair = .62 + .55 * (gros - .5) + .55 * (moyen - .5) + .5 * (fin_ - .5) + .28 * (grain - .5) + .36 * (strate - .5) + .20 * (feuille - .5)
    haut = (.16 * moyen + .07 * fin_ + .022 * grain + .10 * strate + .035 * feuille - .11 * large - .05 * fine) * ECHELLE * 1.5
    # Des éclats sont partis : la cassure est plus claire, son bord est net.
    casse = P.pas(.60, .63, P.nuage(p, .8, 81)) * (1 - sol)
    haut -= casse * .05
    clair += .13 * casse
    impacts(p, .55, 91, .55, haut, clair)
    impacts(p, 1.5, 92, .45, haut, clair)
    clair = clair * (1 - .62 * fente) * (1 - .55 * creux ** .8) + .42 * arete * (.4 + .9 * moyen)
    roche = np.array([.265, .261, .257]) * np.clip(clair, .10, 1.9)[..., None]
    # Le sol remué d'un cratère : poussière, pierres à demi enfouies, traînées qui partent du bord.
    d, t = cellules(p, 1.1, 101)
    e, w = cellules(p, 2.8, 102)
    pierre = np.maximum(np.sqrt(np.clip(1 - (d / (.10 + .22 * t)) ** 2, 0, 1)) * (t < .55), np.sqrt(np.clip(1 - (e / (.14 + .22 * w)) ** 2, 0, 1)) * (w < .6) * .55)
    rayon, angle = np.hypot(p[..., 0], p[..., 1]), np.arctan2(p[..., 1], p[..., 0])
    rais = P.bruit(np.stack([np.cos(angle) * 5, np.sin(angle) * 5, rayon * .07], -1), 1.0, 103)
    terre = 1 + .30 * (gros - .5) + .42 * (moyen - .5) + .40 * (fin_ - .5) + .34 * (grain - .5) + .5 * P.pas(.5, .85, rais) * P.pas(4.5, 7.5, rayon) * P.pas(11.4, 9, rayon) - .30 * P.pas(6.4, 3, rayon)
    relief = (.10 * moyen + .10 * fin_ + .03 * grain) * ECHELLE * 1.3
    impacts(p, .8, 104, .6, relief, terre)
    impacts(p, 2.2, 105, .6, relief, terre)
    pose = P.pas(0, .5, pierre)
    terre = terre * (1 - .45 * pose) * (1 - .35 * creux)
    relief += pierre * .055
    # La poussière tient sur ce qui est couché, et remplit les fentes et le pied des blocs.
    plat = P.pas(.50, .86, nor[..., 2] + .34 * (moyen - .5) + .22 * (fin_ - .5))
    tas = P.pas(1.5, .1, z + 1.3 * (moyen - .5)) * P.pas(-.2, .5, nor[..., 2] + .3)
    poudre = np.where(sol, 1, np.clip(.92 * plat + .75 * tas + .35 * fente * plat, 0, .94)).astype(np.float32)
    k = poudre[..., None]
    couleur = roche * (1 - k) + POUDRE * np.clip(terre, .2, 1.7)[..., None] * k
    haut = haut * (1 - .8 * poudre) + np.where(sol, relief, relief * .5) * poudre + .012 * poudre
    return fin(r, couleur, np.zeros_like(z), .90 + .06 * poudre + .05 * (fin_ - .5), haut)


def tirage(a, b, c, graine):
    """Un nombre de 0 à 1 par case (a, b) de la pièce c."""
    return P.bruit(np.stack([a, b, c], -1).astype(np.float32) + .5, 1.0, graine)


def peindre_base(r, noms):
    """Ce qu'on a construit : tôles à deux échelles, rivets, trappes, ouïes, isolant matelassé, inscriptions ; or froissé ; cellules solaires."""
    p, nor = r["pos"], np.abs(r["nor"])
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    classe = np.round(r["classe"][..., 0]).astype(int)
    numero = np.round(r["id"][..., 0]).astype(int)
    qui = lambda nom: numero == (noms.index(f"{nom}_Corps") + 1 if f"{nom}_Corps" in noms else -1)
    dessus = nor[..., 2] > .75
    cote = ~dessus & (nor[..., 0] > nor[..., 1])
    u, v = np.where(cote, y, x), np.where(dessus, y, z)
    # Sur ce qui est rond, les tôles suivent le tour.
    ici = qui("Dome") & (z < 13.3) & (z > 1.3) & (np.hypot(x, y) < 12.6)
    u, v = np.where(ici, np.arctan2(y, x) * 24 * 3.2 / TAU, u), np.where(ici, np.arctan2(z - 4.5, np.hypot(x, y)) * 9.5, v)
    ici = qui("Habitacle") & (np.abs(np.hypot(x, z - 5.4) - 4.1) < .4)
    u, v = np.where(ici, y, u), np.where(ici, np.arctan2(z - 5.4, x) * 4.1, v)
    ici = qui("Fusee") & (np.hypot(x, y) < 6.4)
    u, v = np.where(ici, np.arctan2(y, x) * 14 * 3.2 / TAU, u), np.where(ici, z, v)
    forme = z.shape
    f0 = np.zeros(forme, np.float32)
    couleur = np.zeros(forme + (3,), np.float32) + P.GRIS.astype(np.float32)
    metal, rugo, haut, joint = f0 + .75, f0 + .5, f0.copy(), f0.copy()
    n1, n2, n3 = P.nuage(p, .8, 41), P.nuage(p, 3.0, 42), P.bruit(p, 14.0, 43)

    # ---- Tôle peinte
    lu, lv = 3.2, 2.9
    a, b = u / lu + .37, v / lv + .21
    ca, cb = np.floor(a), np.floor(b)
    t1, t2, t3 = (tirage(ca, cb, numero, g) for g in (3, 4, 5))
    # Une tôle sur deux est recoupée.
    fend_u, fend_v = t2 < .34, t2 > .66
    fa, fb = (a - ca) * lu, (b - cb) * lv  # studs depuis le coin de la tôle
    ru, rv = np.where(fend_u, lu / 2, lu), np.where(fend_v, lv / 2, lv)
    ia, ib = np.minimum(fa % ru, ru - fa % ru), np.minimum(fb % rv, rv - fb % rv)
    bord_ = np.minimum(ia, ib)
    grand = np.minimum(np.minimum(fa, lu - fa), np.minimum(fb, lv - fb))
    j = np.maximum(1 - P.pas(.03, .075, grand), .75 * (1 - P.pas(.02, .055, bord_)))
    t4 = tirage(ca * 2 + np.floor(fa / ru), cb * 2 + np.floor(fb / rv), numero, 6)
    ton = 1.0 + .30 * (t1 - .5) + .20 * (t4 - .5) + .10 * (n1 - .5) + .06 * (n2 - .5)
    # Rivets le long des joints.
    pas_ = .62
    rang = np.minimum(np.hypot(ia - .20, (fb % pas_) - pas_ / 2) + 9 * (ib < .30), np.hypot(ib - .20, (fa % pas_) - pas_ / 2) + 9 * (ia < .30))
    rivet = np.sqrt(np.clip(1 - (rang / .085) ** 2, 0, 1)) * (t3 > .18)
    # Le milieu de la tôle, centré : trappe, ouïes, isolant ou inscription, au hasard.
    mu, mv = fa - lu / 2, fb - lv / 2
    entier = ~fend_u & ~fend_v
    boite = np.maximum(np.abs(mu) - 1.02, np.abs(mv) - .86)
    trappe = entier & (t3 > .18) & (t3 < .44)
    j = np.where(trappe, np.maximum(j, 1 - P.pas(.025, .06, np.abs(boite))), j)
    vis = np.hypot(np.abs(mu) - .82, np.abs(mv) - .66)
    rivet = np.where(trappe, np.maximum(rivet, np.sqrt(np.clip(1 - (vis / .10) ** 2, 0, 1))), rivet)
    poignee = trappe * P.pas(.05, .0, np.maximum(np.abs(mu) - .34, np.abs(mv + .1) - .09))
    ouie = entier & (t3 > .44) & (t3 < .62) & (boite < 0)
    lame = (fb * 4.2) % 1
    isole = (t3 > .62) & (t3 < np.where(qui("Fusee"), .64, .71))
    coussin = np.abs(np.sin(np.pi * (u + v) / .78) * np.sin(np.pi * (u - v) / .78)) ** .5
    # Inscriptions : de petits signes sombres, sur une ou deux lignes ; parfois une étiquette orange.
    ecrit = (t3 > .74) | trappe
    lu_, lv_ = mu + np.where(trappe, .7, .95), mv - np.where(trappe, .42, .55)
    ligne, signe = np.floor(-lv_ / .30), np.floor(lu_ / .17)
    dans = ecrit & (ligne >= 0) & (ligne < 1 + (t1 > .5)) & (signe >= 0) & (signe < 5 + 5 * t2)
    dx, dy = lu_ - signe * .17, -lv_ - ligne * .30
    trait = tirage(np.floor(dx / .055) + signe * 9, np.floor(dy / .055) + ligne * 7 + cb * 31, numero + ca * 3, 7)
    encre = dans & (dx < .125) & (dy < .20) & (trait > .40)
    etiquette = (t3 > .90) & (np.abs(mu) < .55) & (np.abs(mv + .45) < .26)
    raye = ((mu + mv) / .30) % 1 < .5

    m = classe == C
    peint = P.BLANC * 1.12 * ton[..., None]
    peint = np.where((ouie & (lame < .45))[..., None], P.NOIR * 1.6, peint)
    peint = np.where(isole[..., None], np.array([.37, .36, .335]) * (.68 + .42 * coussin)[..., None] * ton[..., None], peint)
    peint = np.where(encre[..., None], peint * .22, peint)
    peint = np.where(etiquette[..., None], np.where(raye[..., None], P.ORANGE, P.NOIR), peint)
    peint = np.where((poignee > .5)[..., None], P.NOIR * 2, peint)
    # Coulures de poussière sous les joints et les vis.
    traine = P.bruit(np.stack([u * 5.5, v * .35, numero * 3.0], -1), 1.0, 8) * P.bruit(np.stack([u * 1.3, v * .5, numero * 3.0], -1), 1.0, 9)
    peint = peint * (1 - .38 * P.pas(.30, .62, traine) * (~isole))[..., None]
    couleur[m] = peint[m]
    joint = np.where(m, j, joint).astype(np.float32)
    metal[m], rugo[m] = 0, (.42 + .22 * n1 + .25 * isole)[m]
    relief = .030 * rivet + .02 * poignee + np.where(ouie, .035 * lame, 0) + np.where(isole, .035 * coussin, 0) + .006 * (t4 - .5) * P.pas(0, .1, bord_)
    haut = np.where(m, relief, haut).astype(np.float32)

    # ---- Orange, rayures, acier, caoutchouc
    m = classe == O
    barre = 1 - P.pas(.03, .07, np.abs((u / 2.4 + .3) % 1 - .5) * 2.4)
    couleur[m], metal[m], rugo[m] = (P.ORANGE * (.86 + .3 * n1 - .06 * barre)[..., None])[m], 0, (.36 + .2 * n2)[m]
    joint = np.where(m, .8 * barre, joint).astype(np.float32)
    m = classe == H
    raies = ((u + v) / 1.15) % 1 < .5
    couleur[m & raies], couleur[m & ~raies] = P.ORANGE, P.NOIR
    metal[m], rugo[m] = 0, .45
    m = classe == N
    nerf = (.5 + .5 * np.sin(v * TAU / .46)) ** 4 * (tirage(np.floor(u / 1.9), np.floor(v / 2.6), numero, 12) > .6)
    couleur[m] = (P.GRIS * (.80 + .5 * n1 + .35 * nerf)[..., None])[m]
    haut = np.where(m, .02 * nerf, haut).astype(np.float32)
    m = classe == S
    brosse = P.bruit(p * np.array([6, 6, .9], np.float32), 2.0, 9)
    couleur[m] = (np.array([.33, .335, .35]) * (.75 + .5 * brosse)[..., None])[m]
    metal[m], rugo[m] = 1, (.26 + .2 * brosse)[m]
    m = classe == K
    couleur[m], metal[m], rugo[m] = (.022, .022, .025), 0, .85
    m = classe == R
    couleur[m], metal[m], rugo[m] = (.2, .2, .2), 0, .9

    # ---- Feuille d'or froissée : des facettes, et des bandes d'adhésif
    m = classe == F
    if m.any():
        q = np.stack([u, v, numero * 5.0], -1).astype(np.float32)
        pli = np.abs(P.bruit(q, 1.7, 21) - .5) + .55 * np.abs(P.bruit(q, 3.9, 22) - .5) + .3 * np.abs(P.bruit(q, 8.0, 23) - .5)
        bande = np.maximum(1 - P.pas(.09, .12, np.abs((u / 2.7 + .1) % 1 - .5) * 2.7), 1 - P.pas(.09, .12, np.abs((v / 2.1 + .35) % 1 - .5) * 2.1))
        dore = np.array([.95, .48, .085]) * (.45 + 1.15 * P.pas(.05, .55, pli))[..., None]
        dore = dore * (1 - .45 * bande[..., None]) + np.array([.30, .13, .03]) * .45 * bande[..., None]
        couleur[m], metal[m], rugo[m] = dore[m], .92, (.20 + .22 * n2 + .2 * bande)[m]
        haut = np.where(m, .11 * pli * (1 - .8 * bande) + .012 * bande, haut).astype(np.float32)
        joint = np.where(m, 0, joint)

    # ---- Cellules solaires : bleu nuit, fils d'argent, coins coupés
    m = classe == L
    if m.any():
        # Le panneau est penché de 48° : ses deux axes à plat.
        w = (z - 6.6) * math.cos(math.radians(48)) - (y * -math.sin(math.radians(48)))
        cu, cw = x / .92, w / .92
        eu, ew = np.abs(cu % 1 - .5), np.abs(cw % 1 - .5)
        cellule = (np.maximum(eu, ew) < .47) & (eu + ew < .86)
        fil = np.maximum(1 - P.pas(.012, .03, np.abs(np.abs(cu % 1 - .5) - .2)), .45 * ((cw * 11) % 1 < .16))
        t = tirage(np.floor(cu), np.floor(cw), numero, 25)
        bleu = np.array([.012, .030, .115]) * (.75 + .9 * t + .5 * n1)[..., None]
        bleu = bleu * (1 - .7 * fil[..., None]) + np.array([.40, .43, .47]) * .7 * fil[..., None]
        couleur[m] = np.where(cellule[..., None], bleu, np.array([.33, .34, .36]))[m]
        metal[m], rugo[m] = np.where(cellule, .35, .1)[m], np.where(cellule, .14 + .12 * n2, .4)[m]
        haut = np.where(m, .008 * cellule, haut).astype(np.float32)

    ombre = (.46 + .54 * np.clip(r["ao"][..., 0], 0, 1)) * (1 - .28 * P.pas(.15, -.75, r["nor"][..., 2]))
    couleur = couleur * ombre[..., None]
    s = dict(r, pos=p * ECHELLE)
    peinte = (classe == C) | (classe == O) | (classe == H)
    lisse = (classe == F) | (classe == L)
    # La poussière grise, en dernier : au pied de tout, et sur ce qui est couché.
    plat = P.pas(.72, .97, r["nor"][..., 2]) * P.pas(.40, .66, n1 + .25 * (n2 - .5))
    bas = P.pas(3.0, .1, z + 1.6 * (n1 - .5) + .8 * (n2 - .5))
    poudre = np.clip(.62 * plat + .80 * bas, 0, .88) * np.where(lisse, .45, 1)
    r2 = P.finir(s, couleur, metal, rugo, haut, joint, peinte, usure=np.where(lisse, 0.0, .72), propre=lisse, crasse=(.24, .235, .23))
    lin = np.where(r2["Couleur"] <= .04045, r2["Couleur"] / 12.92, ((r2["Couleur"] + .055) / 1.055) ** 2.4)
    k = poudre[..., None]
    lin = lin * (1 - k) + POUDRE * .82 * (.8 + .4 * n2 + .15 * (n3 - .5))[..., None] * k
    r2["Couleur"] = np.where(lin <= .0031308, lin * 12.92, 1.055 * np.clip(lin, 1e-6, 1) ** (1 / 2.4) - .055)
    r2["Rugosite"] = r2["Rugosite"] * (1 - poudre) + .95 * poudre
    r2["Metal"] = r2["Metal"] * (1 - poudre)
    return r2


ROCHES = ("Rempart", "Rocher", "Cratere", "Cailloux")
BASE = ("Dome", "Habitacle", "Astromobile", "Fret")
ENGINS = ("Alunisseur", "Panneau", "Antenne", "Fusee")
PIECES = (("Rempart", rempart), ("Rocher", rocher), ("Cratere", cratere), ("Cailloux", cailloux), ("Dome", dome), ("Habitacle", module), ("Alunisseur", alunisseur),
          ("Astromobile", astromobile), ("Panneau", panneau), ("Antenne", antenne), ("Fusee", fusee), ("Fret", fret))

if __name__ == "__main__":
    main("Lune", PIECES, pas=60.0, haut=10, peintres={"Roche": (ROCHES, peindre_roche), "Base": (BASE, peindre_base), "Engins": (ENGINS, peindre_base)})
