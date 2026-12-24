"""Les pièces de la banquise, modélisées par calcul comme le reste du décor (decor.py) : falaise de glace, pics, séracs, congères, brise-glace
pris dans la glace, radar, modules de la station polaire, chenillette.

  python3 tools/modeles/banquise.py                      écrit assets/models/Banquise.glb, sa fiche src/shared/Cartes/BanquiseFiche.luau
                                                         et assets/textures/Banquise_Tout_*
  python3 tools/modeles/banquise.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Banquise.
"""
import math
import numpy as np

from abysse import caillou, tige
from armes import cable
from decor import C, G, H, K, N, O, S, W, Piece, bloc, boulons, couronne, main, miroir, prisme, rond, tourne, va
from forge import anneau, tour_de

TAU = 2 * math.pi


def cristal(graine, r, haut, penche=(0, 0), n=6, pointe=.24):
    """Prisme de glace irrégulier, taillé en biseau au sommet."""
    h = np.random.default_rng(graine)
    a = np.sort(np.arange(n) * TAU / n + h.uniform(-.28, .28, n))
    k = h.uniform(.8, 1.15, n)
    base = np.stack([np.cos(a) * k * r, np.sin(a) * k * r], 1)
    d = h.uniform(0, TAU)
    v = []
    for z, e in ((0, 1.12), (haut * .55, .92), (haut * (1 - pointe), .7)):
        v += [(x * e + penche[0] * z, y * e + penche[1] * z, z) for x, y in base]
    v += [(x * .3 + penche[0] * haut, y * .3 + penche[1] * haut, haut + (x * math.cos(d) + y * math.sin(d)) * .55) for x, y in base]
    f = [list(range(n))[::-1], list(range(3 * n, 4 * n))]
    f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for j in range(3) for i in range(n)]
    return np.array(v), f


def nappe(contour, haut, bord=.5, bombe=.35):
    """Neige posée : contour (x, y), bombée au milieu, les bords ronds. `haut` : fonction (x, y) -> altitude du support."""
    c = np.array(contour, float)
    m = c.mean(0)
    n = len(c)
    v, f = [], []
    for e, z in ((1.0, -.3), (1.04, .12), (.96, bord * .75), (.7, bord * .95 + bombe * .5), (.35, bord + bombe * .9)):
        v += [(*(m + (q - m) * e), haut(*(m + (q - m) * e)) + z) for q in c]
    v.append((*m, haut(*m) + bord + bombe))
    for j in range(4):
        f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for i in range(n)]
    f += [[4 * n + i, 4 * n + (i + 1) % n, 5 * n] for i in range(n)]
    f.append(list(range(n))[::-1])
    return np.array(v), f


def falaise():
    """Module de la falaise de glace, 16 de large, 15 de haut : des colonnes serrées, la neige dessus."""
    p = Piece()
    h = np.random.default_rng(3)
    p(G, bloc(-8, 8, -2.4, .6, 0, 12.4, .3))
    x = -8.0
    hauts = []
    while x < 7.6:
        l = min(h.uniform(1.7, 3.2), 8 - x)
        if 8 - x - l < 1.2:
            l = 8 - x
        z, y = h.uniform(11.4, 15), h.uniform(.7, 1.9)
        pli = h.uniform(-.5, .5)
        profil = [(-1.6, 0), (y + .7, 0), (y + .25, z * .3), (y + pli * .5, z * .62), (y - .5, z * .9), (-.1, z), (-1.6, z)]
        p(G, prisme(profil, x + .03, x + l - .03, "x", .16))
        hauts.append((x, l, z, y))
        x += l
    for x, l, z, y in hauts:
        p(W, nappe([(x, -2.3), (x + l * .5, -2.5), (x + l, -2.3), (x + l * 1.02, -.6), (x + l * .8, y * .4), (x + l * .4, y * .5), (x, -.3)], lambda a, b, z=z: z - .1, .55, .35))
    # Éboulis au pied.
    for i in range(5):
        p(G, va(caillou(70 + i, h.uniform(.8, 1.6), h.uniform(.7, 1.1), h.uniform(.7, 1.5), 12, 8, .55), -6.6 + i * 3.2 + h.uniform(-.5, .5), 2.3, 0))
    p(W, nappe([(-8, .6), (8, .6), (8, 2.6), (5, 3.5), (1, 2.9), (-3, 3.6), (-8, 2.7)], lambda a, b: 0, .5, .3))
    return p


def pic():
    """Bouquet de pics de glace : 15 de haut, 5 de rayon."""
    p = Piece()
    for i, (x, y, r, z, dx, dy) in enumerate(((0, 0, 2.5, 15, .02, .03), (2.7, .9, 1.7, 9.6, .16, .05), (-2.4, 1.5, 1.8, 11, -.13, .07), (.7, -2.6, 1.5, 7.4, .04, -.2),
                                             (-1.9, -1.9, 1.2, 5.6, -.2, -.17), (3.1, -1.7, 1.0, 4.4, .3, -.14), (-3.7, 0, .9, 3.6, -.34, 0), (1.4, 3.1, 1.1, 5.2, .1, .28))):
        p(G, va(cristal(20 + i, r, z, (dx, dy)), x, y, -.1))
    p.luit(va(cristal(20, .5, 7, (.02, .03), 5), 1.15, -1.6, 0))
    p(W, nappe([(math.cos(a) * (4.7 + .5 * math.sin(3 * a)), math.sin(a) * (4.4 + .5 * math.cos(2 * a))) for a in np.arange(12) * TAU / 12], lambda a, b: 0, .5, .4))
    return p


def serac():
    """Blocs de glace soulevés et empilés, de quoi se cacher : 12 de large, 7 de haut, la neige dessus."""
    p = Piece()
    def pan(x, y, l, e, z, tour, penche, coupe):
        # Une dalle épaisse, taillée en biseau, dressée de travers.
        m = prisme([(-l / 2, -1.5), (l / 2, -1.5), (l / 2 + .3, z * (1 - coupe)), (l * .12, z), (-l * .34, z * (1 - coupe * .35)), (-l / 2 - .2, z * .7)], -e / 2, e / 2, "y", .22)
        return va(tourne(tourne(m, math.radians(penche), "x"), math.radians(tour)), x, y, 0)
    p(G, pan(-2.6, -.3, 5.4, 3.0, 6.9, 8, 9, .34), pan(2.4, .3, 5.6, 2.7, 5.8, -14, -8, .3), pan(.2, -1.4, 6.6, 1.5, 4.1, 3, 24, .4), pan(-.4, 1.7, 6.0, 1.5, 3.7, -6, -26, .3),
      pan(5.1, -.5, 2.4, 2.1, 3.7, 34, 12, .5), pan(-5.4, .7, 2.2, 1.9, 3.2, -28, -14, .5))
    for i, (x, y, r) in enumerate(((6.1, 1.5, .9), (-6.4, -1.2, 1), (3.1, -2.8, .8), (-3.4, 2.9, .9), (1, 3, .6))):
        p(G, va(caillou(30 + i, r, r * .85, r * .9, 9, 7, .5), x, y, 0))
    p(W, nappe([(-5.2, -1.5), (-3.4, -1.7), (-1.6, -1.5), (-.4, -.2), (-1.6, 1), (-3.4, 1.2), (-5.2, .8)], lambda a, b: 6.1 - .1 * (a + 3.4) ** 2 * (1 if a > -3.4 else .4), .4, .25),
      nappe([(.6, -.9), (2.2, -1.1), (4.4, -.9), (4.8, .5), (3, 1.4), (1, 1.2)], lambda a, b: 5.0 - .1 * (a - 2.6) ** 2, .4, .22),
      nappe([(math.cos(a) * (6.9 + .5 * math.sin(3 * a)), math.sin(a) * (3.7 + .4 * math.cos(4 * a))) for a in np.arange(18) * TAU / 18], lambda a, b: 0, .4, .1))
    return p


def congere():
    """Congère : 15 de large, 2 de haut, on marche dedans."""
    p = Piece()
    p(W, nappe([(math.cos(a) * (7.2 + .7 * math.sin(2 * a + 1)), math.sin(a) * (4.4 + .5 * math.sin(3 * a))) for a in np.arange(18) * TAU / 18], lambda a, b: 0, 1.0, .9),
      va(nappe([(math.cos(a) * 3.2, math.sin(a) * 2.2) for a in np.arange(12) * TAU / 12], lambda a, b: 0, .8, .5), 6.4, -2.4, 0))
    return p


def etrave():
    """Brise-glace pris dans la glace : l'avant, 24 de large, 46 de long, 30 de haut. L'étrave en Y = 0, vers l'avant."""
    p = Piece()
    # Coque : des couples de plus en plus larges ; (y, demi-largeur au pont, demi-largeur à la glace, recul de la glace)
    couples = [(0, .5, .2, 5), (-3.5, 4.2, 1.4, 5), (-8, 7.4, 4.3, 4), (-14, 10, 7.4, 2.5), (-22, 11.6, 10, 1), (-32, 12, 11.4, 0), (-46, 12, 11.6, 0)]
    pont, bas = 20.0, -2.0
    def tranche(z):
        t = (z - bas) / (pont - bas)
        return [((b + (a - b) * t ** .8), y - r * (1 - t) ** 1.3) for y, a, b, r in couples]
    etages = [(-2, N), (4, N), (4.4, O), (7, O), (7.4, C), (13.5, C), (20, C)]
    for s in (-1, 1):
        v, f = [], []
        k = len(couples)
        for z, _ in etages:
            v += [(s * x, y, z) for x, y in tranche(z)]
        for z, _ in etages:
            v += [(s * max(x - .6, .02), y - .4, z) for x, y in tranche(z)]
        E = len(etages)
        for j in range(E - 1):
            faces = [[j * k + i, j * k + i + 1, (j + 1) * k + i + 1, (j + 1) * k + i] for i in range(k - 1)]
            p(etages[j + 1][1], (np.array(v), faces))
        # Virures : lisses de renfort le long de la coque.
        for z, e, m in ((7.2, .5, N), (13.4, .35, S), (19.6, .7, N)):
            q = tranche(z)
            p(m, cable([(s * (x + .05), y, z) for x, y in q], e, 6, 3))
        for y in (-26, -33, -40):
            x = 11.75
            p(N, rond([(s * -.5, 1.5), (s * .55, 1.5), (s * .7, 1.2)][::s], 16, "x", (s * x, y, 16.6)))
            p.luit(rond([(s * .4, 1.05), (s * .78, 1.05)][::s], 14, "x", (s * x, y, 16.6)))
        # L'ancre et son écubier.
        p(N, rond([(s * -.6, 1.5), (s * .5, 1.7), (s * .7, 1.3)][::s], 14, "x", (s * 8.6, -10.6, 15)))
        p(S, bloc(*sorted((s * 8.9, s * 9.5)), -11, -10.2, 10.6, 15.2, .1), tourne(bloc(*sorted((s * 8.9, s * 9.7)), -12.8, -8.4, 10, 11.2, .2), 0))
    # Pont, pavois, guindeau, mât et la passerelle derrière.
    q = tranche(pont)
    p(N, (np.array([(s * max(x - .3, .02), y - .3, 18.6) for s in (-1, 1) for x, y in q]), [[i, i + 1, len(q) + i + 1, len(q) + i] for i in range(len(q) - 1)]))
    p(S, rond([(-3.4, 1.1), (-3, 1.7), (-2.2, 1.7), (-1.8, 1), (1.8, 1), (2.2, 1.7), (3, 1.7), (3.4, 1.1)], 14, "x", (0, -13, 20)))
    p(O, bloc(-2.6, 2.6, -15.4, -14.6, 18.6, 20.6, .1))
    p(C, prisme([(-46, 18.6), (-29, 18.6), (-29.6, 23.4), (-31, 28), (-46, 28)], -9, 9, "x", .3), prisme([(-46, 28), (-32.4, 28), (-33.6, 33), (-46, 33)], -11, 11, "x", .3))
    p(N, bloc(-10.4, 10.4, -45, -32.4, 30, 32, .1))
    p.luit(*[bloc(x - 1.3, x + 1.3, -32.9, -32.2, 30.1, 31.8, 0) for x in (-8.4, -5.1, -1.7, 1.7, 5.1, 8.4)], *[bloc(x - .9, x + .9, -30.4, -29.1, 22.6, 24.2, 0) for x in (-5.6, 0, 5.6)])
    p(H, bloc(-9.1, 9.1, -29.6, -28.9, 19, 20.4, .05))
    p(S, tige([(0, -34, 33), (0, -34, 42)], [.6, .3], 8), *[bloc(-3 + k, 3 - k, -34.2, -33.8, 36 + k * 2.4, 36.4 + k * 2.4, .05) for k in range(2)])
    p.luit(rond([(41.8, .5), (42.6, .4)], 10, "z", (0, -34, 0)))
    p(S, cable([(0, -34, 40), (0, -18, 27), (0, -2, 21)], .12, 4, 6))
    # La glace éclatée autour, la neige sur le pont.
    h = np.random.default_rng(8)
    q = tranche(.5)
    for s in (-1, 1):
        for i in range(9):
            y = -4.5 - i * 4.6 + h.uniform(-1, 1)
            x = np.interp(-y, [-b for _, b in q], [a for a, _ in q]) + h.uniform(.9, 2)
            haut = h.uniform(3.2, 7.5) * (1.15 - .05 * i)
            p(G, va(cristal(40 + i + 20 * (s > 0), h.uniform(1.5, 2.7), haut, (s * h.uniform(.15, .55), h.uniform(-.2, .3)), 5), s * x, y, -.5))
        for i in range(4):
            p(G, va(caillou(90 + i + 10 * (s > 0), h.uniform(1, 2), h.uniform(1, 1.7), h.uniform(.8, 1.7), 12, 9, .5), s * h.uniform(2, 13), h.uniform(-3, 3.5) - abs(i), 0))
    p(W, nappe([(-5, -8), (5, -8), (9, -16), (9.8, -28), (-9.8, -28), (-9, -16)], lambda a, b: 18.6, .4, .3),
      nappe([(-10.6, -34.2), (10.6, -34.2), (10.6, -45.6), (-10.6, -45.6)], lambda a, b: 33, .6, .5))
    return p


def radar():
    """Tour du radar, 21 de haut ; la parabole est à part."""
    p = Piece()
    p(N, rond([(0, 5.4), (.9, 5.4), (1.4, 4.6)], 8))
    p(H, rond([(.25, 5.5), (.75, 5.5)], 8))
    for k in range(4):
        a = k * TAU / 4 + TAU / 8
        p(C, tourne(prisme([(3.3, .9), (4.7, .9), (4.5, 3), (2.9, 17.4), (2.1, 17.4)], -.7, .7, "x", .14), a))
        p(S, *[tourne(m, a) for m in (cable([(3.3, 3.3, 2 + 7 * j), (-3.3 + j, 3.3 - .4 * j, 8.4 + 7 * j)], .17, 5, 2) for j in (0,))])
        p(S, tourne(bloc(-2.6, 2.6, 2.9, 3.3, 8.6, 9.1, .05), a + TAU / 8), tourne(bloc(-2.2, 2.2, 2.4, 2.8, 14, 14.5, .05), a + TAU / 8))
        p.luit(tourne(bloc(-.14, .14, 3.35, 3.85, 9.8, 13.4, 0), a))
    p(C, rond([(2, 1.5), (3, 1.9), (15.6, 1.4), (17, 2.6), (18.2, 3.4), (19.4, 3.4), (19.8, 3)], 12))
    p(O, anneau(18.5, 3.35, .2, .5, 12))
    p(N, rond([(19.6, 2.4), (21, 2.2)], 12))
    p(W, nappe([(math.cos(a) * 6.3, math.sin(a) * 6.1) for a in np.arange(14) * TAU / 14], lambda a, b: 0, .45, .3))
    return p


def parabole():
    """Parabole du radar, tournée vers l'avant et un peu vers le ciel ; son pied à l'origine."""
    p = Piece()
    p(N, rond([(0, 1.7), (1.6, 1.4)], 12), *[bloc(*sorted((s * 1.3, s * 2)), -1, 1, 1, 5.4, .12) for s in (-1, 1)])
    r = 7.6
    prof = [(r * t, 2.6 * t * t) for t in np.linspace(0, 1, 8)]
    ext = [(y, max(x, .05)) for x, y in prof] + [(y - .4, max(x, .05)) for x, y in prof[::-1]]
    plat = lambda m: va(tourne(m, math.radians(24), "x"), 0, 0, 5)
    p(C, plat(couronne([(a, b) for a, b in ext], 28, "y")))
    p(O, plat(couronne([(2.35, r - .1), (2.35, r + .3), (2.8, r + .3), (2.8, r - .1)], 28, "y")))
    p(S, *[plat(tourne(cable([(0, 2.1, 6), (0, 6.6, .5)], .13, 5, 2), i * TAU / 3, "y")) for i in range(3)])
    p(N, *[plat(tourne(cable([(0, -.4, 1), (0, 2.1, 7.2)], .16, 4, 3), i * TAU / 8, "y")) for i in range(8)], plat(rond([(-1.6, 1.7), (-.2, 1.7)], 12, "y")))
    p(N, plat(rond([(5.8, .8), (7.4, .7), (7.8, .3)], 10, "y")))
    p.luit(plat(rond([(5.6, .5), (5.9, .55)], 10, "y")))
    return p


def abri():
    """Module de la station polaire, sur ses patins : 21 de long (Y), 10 de large, 9,6 de haut."""
    p = Piece()
    coupe = [(-4.1, 1.6), (4.1, 1.6), (5, 2.8), (5, 6.4), (3.7, 8.6), (-3.7, 8.6), (-5, 6.4), (-5, 2.8)]
    p(C, prisme(coupe, -9.6, 9.6, "y", .25))
    for y in (-9.8, -3.3, 3.3, 9.8):
        p(O if abs(y) > 5 else N, prisme([(x * 1.06, 1.3 + (z - 1.3) * 1.04) for x, z in coupe], y - .5, y + .5, "y", .14))
    p(H, *[bloc(*sorted((s * 4.95, s * 5.15)), -9, 9, 3, 3.7, .03) for s in (-1, 1)])
    for s in (-1, 1):
        for y in (-6.6, 0, 6.6):
            p(N, bloc(*sorted((s * 4.8, s * 5.3)), y - 1.7, y + 1.7, 4.4, 6.4, .14))
            p.luit(bloc(*sorted((s * 5, s * 5.36)), y - 1.35, y + 1.35, 4.7, 6.1, 0))
        p(N, bloc(*sorted((s * 2.8, s * 4.2)), -10.4, 10.4, 0, .7, .2), *[bloc(*sorted((s * 3.1, s * 3.9)), y - .5, y + .5, .5, 1.9, .08) for y in (-7, 0, 7)])
    for s in (-1, 1):  # portes des deux bouts
        a = 0 if s > 0 else math.pi
        p(N, tourne(bloc(-2.2, 2.2, 9.8, 10.4, 1.4, 7, .16), a))
        p(O, tourne(bloc(-1.7, 1.7, 10.2, 10.6, 1.7, 6.6, .16), a))
        p.luit(tourne(bloc(-.9, .9, 10.4, 10.68, 5, 6, 0), a))
    p(S, rond([(8.4, .5), (11.6, .5), (11.8, .7), (12.2, .7)], 8, "z", (2.2, -5, 0)), cable([(-2.4, 6, 8.4), (-2.4, 6, 14.4)], .1, 5, 2))
    p(W, nappe([(-4.4, -9.8), (4.4, -9.8), (4.7, 0), (4.4, 9.8), (-4.4, 9.8), (-4.7, 0)], lambda a, b: 8.55, .6, .4),
      nappe([(-6.4, -11), (6.4, -11), (6.8, 0), (6.4, 11), (-6.4, 11), (-6.8, 0)], lambda a, b: 0, .4, .1))
    return p


def chenille():
    """Chenillette des neiges : 13 de long (l'avant vers +Y), 8 de large, 7,4 de haut."""
    p = Piece()
    for s in (-1, 1):
        profil = [(-6, 1), (-5, .1), (4.6, .1), (6, 1.2), (5.8, 2.6), (4.6, 3.1), (-5.4, 3.1), (-6.2, 2.2)]
        p(K, prisme(profil, *sorted((s * 2.2, s * 4.1)), "x", .16))
        p(S, *[rond([(s * 4, .95), (s * 4.25, .95), (s * 4.3, .5)][::s], 12, "x", (0, y, 1.45)) for y in (-4.4, -1.9, .6, 3.1)])
        p(N, *[bloc(*sorted((s * 2, s * 4.3)), y - .16, y + .16, -.04, .2, 0) for y in np.linspace(-4.6, 4.4, 10)])
        p(C, prisme([(-6.2, 3.3), (5.6, 3.3), (4.8, 3.9), (-6.2, 3.9)], *sorted((s * 1.9, s * 4.3)), "x", .1))
    p(C, prisme([(-6.2, 2.4), (5.6, 2.4), (6, 3.4), (5.2, 4.7), (2.8, 5), (1.8, 7.3), (-2.2, 7.4), (-2.6, 5), (-6.2, 4.8)], -2.7, 2.7, "x", .22))
    p(O, bloc(-2.75, 2.75, -6.3, -2.8, 4.4, 4.95, .08), prisme([(5.5, 2.7), (6.1, 3.3), (5.7, 4)], -2.75, 2.75, "x", .05))
    p.luit(prisme([(2.75, 5.2), (2.95, 5.2), (2, 7), (1.8, 7)], -2.2, 2.2, "x", 0), *[bloc(*sorted((s * 2.66, s * 2.8)), -1.8, 1.6, 5.4, 6.9, 0) for s in (-1, 1)],
           *[rond([(5.5, .45), (6.15, .4)], 10, "y", (x, 0, 3.6)) for x in (-1.9, 1.9)])
    p(H, bloc(-4.2, 4.2, 6.9, 7.5, .3, 2.9, .12))
    p(N, *[bloc(x - .3, x + .3, 5.4, 7, 1.2, 1.9, .06) for x in (-2, 2)])
    p(W, nappe([(-2.5, -6), (2.5, -6), (2.5, -3), (-2.5, -3)], lambda a, b: 4.9, .4, .3), nappe([(-2.3, -2), (2.3, -2), (2.2, 1.5), (-2.2, 1.5)], lambda a, b: 7.35, .35, .2))
    return p


PIECES = (("Falaise", falaise), ("Pic", pic), ("Serac", serac), ("Congere", congere), ("Etrave", etrave), ("Radar", radar), ("Parabole", parabole),
          ("Abri", abri), ("Chenille", chenille))

if __name__ == "__main__":
    main("Banquise", PIECES, pas=60.0, plaque=1.5, haut=10)
