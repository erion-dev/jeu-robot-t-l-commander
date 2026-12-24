"""Les pièces de la gare souterraine, modélisées par calcul comme le reste du décor (decor.py) : rame de métro, colonnes et arches
carrelées, bouche de tunnel, feux, portillons, distributeur, banc, horloge, kiosque.

  python3 tools/modeles/gare.py                      écrit assets/models/Gare.glb, sa fiche src/shared/Cartes/GareFiche.luau
                                                     et assets/textures/Gare_Tout_*
  python3 tools/modeles/gare.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Gare.
"""
import math
import numpy as np

from abysse import tige
from armes import cable
from decor import C, H, K, N, O, S, T, Piece, bloc, boulons, couronne, main, prisme, rond, tourne, va
from forge import anneau, tour_de

TAU = 2 * math.pi
CAISSE = [(-3.5, 1.5), (3.5, 1.5), (3.75, 2.2), (3.75, 6.4), (3.2, 8.2), (2.1, 9), (-2.1, 9), (-3.2, 8.2), (-3.75, 6.4), (-3.75, 2.2)]


def bogie(p, y):
    p(N, bloc(-2.9, 2.9, y - 3.4, y + 3.4, .7, 1.7, .15))
    for s in (-1, 1):
        for d in (-2.2, 2.2):
            p(S, rond([(s * 2.35, 1.05), (s * 2.75, 1.05), (s * 2.8, .8), (s * 3, .8)][::s], 16, "x", (0, y + d, 1.05)))
        p(N, bloc(*sorted((s * 2.9, s * 3.3)), y - 3.2, y + 3.2, .9, 1.5, .08))


def flancs(p, a, b, portes, vitres):
    """Côtés d'une voiture entre a et b (Y) : bande orange, vitres éclairées, portes."""
    for s in (-1, 1):
        x0, x1 = s * 3.7, s * 3.86
        p(O, bloc(*sorted((x0, x1)), a, b, 2.5, 3.1, .03))
        p(N, bloc(*sorted((x0, x1)), a, b, 1.7, 2.1, .03), bloc(*sorted((s * 3.7, s * 3.82)), a, b, 4.1, 6.5, .03))
        p.luit(*[bloc(*sorted((s * 3.76, s * 3.9)), y - w, y + w, 4.4, 6.2, 0) for y, w in vitres])
        for y in portes:
            p(S, bloc(*sorted((x0, s * 3.94)), y - 1.7, y + 1.7, 1.7, 7, .06))
            p(N, bloc(*sorted((s * 3.8, s * 3.98)), y - .06, y + .06, 1.8, 6.9, 0))
            p.luit(*[bloc(*sorted((s * 3.8, s * 3.99)), y + d - .5, y + d + .5, 4.3, 6.3, 0) for d in (-.85, .85)])


def motrice():
    """Tête de la rame, 32 de long, le nez en Y = 0 (vers l'avant), 7,8 de large, 9,6 de haut."""
    p = Piece()
    p(C, prisme(CAISSE, -31.6, -4.4, "y", .22))
    # Le nez : la caisse se resserre et recule vers le haut.
    n = len(CAISSE)
    v = []
    for y, k, z0 in ((-4.4, 1.0, 0), (-1.8, .95, .1), (-.4, .86, .25), (0, .74, .4)):
        v += [(x * k, y - max(z - 3.6, 0) * .42 * (1 if y > -4 else 0), 1.5 + (z - 1.5) * (1 - z0 * .1)) for x, z in CAISSE]
    f = [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for j in range(3) for i in range(n)] + [list(range(3 * n, 4 * n))]
    p(C, (np.array(v), f))
    p(N, prisme([(-1.55, 4.35), (.12, 4.35), (-1.45, 8), (-3, 8)], -2.45, 2.45, "x", .1))
    p.luit(prisme([(-1.4, 4.6), (.2, 4.6), (-1.24, 7.7), (-2.8, 7.7)], -2.1, 2.1, "x", 0))
    # Chasse-corps en éperon, rayures de danger, phares.
    p(N, prisme([(-3, .5), (.9, .35), (1.5, 1), (.5, 2.6), (-3, 2.6)], -3.2, 3.2, "x", .15))
    p(H, prisme([(.86, .5), (1.56, 1.05), (.62, 2.5), (.3, 2.5)], -2.9, 2.9, "x", .03))
    for s in (-1, 1):
        p(N, rond([(-1, .8), (.35, .8), (.45, .6)], 14, "y", (s * 1.9, 0, 3.4)))
        p.luit(rond([(.2, .56), (.52, .5)], 12, "y", (s * 1.9, 0, 3.4)))
        p(O, prisme([(-4.4, 2.5), (-1, 2.5), (-1.5, 3.1), (-4.4, 3.1)], *sorted((s * 3.3, s * 3.84)), "x", .03))
    flancs(p, -31, -5, (-9.4, -17.6, -25.8), ((-13.5, 1.9), (-21.7, 1.9), (-29, 1.2)))
    bogie(p, -7), bogie(p, -26)
    p(N, bloc(-2, 2, -13, -9, 8.9, 9.6, .12), bloc(-2, 2, -25, -20, 8.9, 9.7, .12), bloc(-1.2, 1.2, -32.4, -31.5, 2, 7.4, .1))
    p(S, *[bloc(-1.7 + .7 * k, -1.4 + .7 * k, -24.6, -20.4, 9.65, 9.8, 0) for k in range(5)])
    return p


def voiture():
    """Voiture de la rame, 32 de long, centrée."""
    p = Piece()
    p(C, prisme(CAISSE, -15.6, 15.6, "y", .22))
    flancs(p, -15.2, 15.2, (-10.4, 0, 10.4), ((-5.2, 2.6), (5.2, 2.6), (-13.8, .9), (13.8, .9)))
    bogie(p, -10), bogie(p, 10)
    for s in (-1, 1):
        p(N, bloc(-1.4, 1.4, *sorted((s * 15.5, s * 16.4)), 1.9, 7.6, .1))
        p(N, bloc(-2, 2, *sorted((s * 5, s * 10)), 8.9, 9.6, .12))
    return p


def colonne():
    """Colonne carrelée, 24 de haut, 5 de côté au pied : elle s'ouvre en haut pour porter la voûte."""
    p = Piece()
    p(N, bloc(-2.5, 2.5, -2.5, 2.5, 0, 1.1, .2))
    p(H, *[tourne(bloc(-2, 2, 2.42, 2.58, .25, .9, .02), k * TAU / 4) for k in range(4)])
    p(T, bloc(-1.9, 1.9, -1.9, 1.9, 1, 17, .3))
    p(O, bloc(-2.02, 2.02, -2.02, 2.02, 6.2, 6.7, .1))
    p(N, bloc(-2.15, 2.15, -2.15, 2.15, 16.6, 17.6, .15))
    for k in range(4):
        p(C, tourne(prisme([(1.2, 17.4), (2.1, 17.4), (3, 20.4), (5.4, 22.8), (5.4, 24), (1.2, 24)], -1.2, 1.2, "x", .16), k * TAU / 4))
        p(S, *[tourne(m, k * TAU / 4) for m in boulons([(x, 2.02, 17.1) for x in (-1.3, 1.3)], .2)])
        p.luit(tourne(bloc(-1.2, 1.2, 1.88, 2.04, 12.6, 14.6, 0), k * TAU / 4))
    p(N, bloc(-1.4, 1.4, -1.4, 1.4, 17, 24, .1))
    return p


def arche():
    """Arc de la voûte, 60 de large (X), 26 de haut ; il se pose sur les murs."""
    p = Piece()
    pas_ = 16
    pts = [(math.cos(t) * 30, math.sin(t) * 25) for t in np.linspace(0, math.pi, pas_ + 1)]
    ext = [(math.cos(t) * 32.2, math.sin(t) * 27.2) for t in np.linspace(0, math.pi, pas_ + 1)]
    for i in range(pas_):
        p(C if i % 4 else O, prisme([pts[i], ext[i], ext[i + 1], pts[i + 1]], -1.1, 1.1, "y", .08))
        m = [(a * .985, b * .985) for a, b in (pts[i], pts[i + 1])]
        if i % 2:
            p.luit(prisme([m[0], pts[i], pts[i + 1], m[1]], -.3, .3, "y", 0))
    return p


def tunnel():
    """Bouche du tunnel : 19 de large, 17 de haut ; le trou fait 13 sur 13. L'avant (+Y) vers la gare."""
    p = Piece()
    dedans = [(6.5 * math.cos(t), 6.4 + 6.6 * math.sin(t)) for t in np.linspace(0, math.pi, 13)]
    dedans = [(6.5, 0)] + dedans + [(-6.5, 0)]
    dehors = [(9.3, 0)] + [(9.3 * max(-1, min(1, math.cos(t) * 1.15)), 7 + 9.6 * min(1, math.sin(t) * 1.12)) for t in np.linspace(0, math.pi, 13)] + [(-9.3, 0)]
    for i in range(len(dedans) - 1):
        p((T, C)[i % 2], prisme([dedans[i], dehors[i], dehors[i + 1], dedans[i + 1]], -1.6, 1.2, "y", .1))
    ext = [(x * 1.055, z * 1.03 + (.1 if z else 0)) for x, z in dedans]
    for i in range(len(dedans) - 1):
        p(H, prisme([dedans[i], ext[i], ext[i + 1], dedans[i + 1]], 1.1, 1.42, "y", .02))
    p(N, bloc(-4, 4, .8, 1.7, 14, 16, .12))
    p.luit(bloc(-3.4, 3.4, 1.6, 1.82, 14.4, 15.6, 0))
    return p


def feu():
    """Feu de voie : mât de 9, la lampe ronde vers l'avant ; elle s'allume quand le train arrive."""
    p = Piece()
    p(N, rond([(0, 1.1), (.5, 1.1), (.8, .4), (6.4, .32)], 10), bloc(-1.1, 1.1, -.5, .5, 5.6, 9.4, .2))
    p(H, rond([(1.4, .5), (2.6, .5)], 10))
    p(S, bloc(-1.3, 1.3, -.7, -.45, 5.3, 9.7, .05))
    p(N, *[couronne([(.4, .8), (1.5, .8), (1.5, .72), (.4, .72)], 14, "y", (0, 0, z)) for z in (6.6, 8.4)])
    p.luit(*[rond([(.4, .7), (.72, .6)], 14, "y", (0, 0, z)) for z in (6.6, 8.4)])
    return p


def portillons():
    """Ligne de trois portillons blindés, 12 de large, 4,8 de haut : de quoi se mettre à couvert."""
    p = Piece()
    p(N, bloc(-6, 6, -1.2, 1.2, 0, .5, .08))
    for x in (-5.2, -1.75, 1.75, 5.2):
        p(C, prisme([(-1.3, .4), (1.3, .4), (1.3, 3.6), (.8, 4.8), (-.8, 4.8), (-1.3, 3.6)], x - .75, x + .75, "x", .16))
        p(O, bloc(x - .5, x + .5, 1.26, 1.42, .9, 2.9, .04))
        p.luit(bloc(x - .4, x + .4, 1.05, 1.36, 3.55, 3.95, 0), bloc(x - .4, x + .4, -1.36, -1.05, 3.55, 3.95, 0))
    for x in (-3.5, 0, 3.5):
        p(S, bloc(x - 1.05, x + 1.05, -.16, .16, .5, 4.3, .06))
        p(H, bloc(x - .95, x + .95, -.22, .22, 2.6, 3.3, .02))
    return p


def distributeur():
    """Distributeur de billets, 5 de large, 7 de haut."""
    p = Piece()
    p(C, prisme([(-1.6, .3), (1.6, .3), (1.6, 5.6), (1.1, 7), (-1.6, 7)], -2.5, 2.5, "x", .2))
    p(N, bloc(-2.6, 2.6, -1.7, 1.7, 0, .5, .08), bloc(-2, 2, 1.45, 1.72, 1, 5.2, .08))
    p.luit(bloc(-1.6, 1.6, 1.6, 1.8, 3.2, 4.9, 0), prisme([(1.62, 5.75), (1.74, 5.8), (1.3, 6.8), (1.2, 6.7)], -2.1, 2.1, "x", 0))
    p(S, bloc(-1.6, .3, 1.6, 1.84, 1.3, 1.9, .03), bloc(.8, 1.7, 1.6, 1.84, 1.6, 2.8, .03))
    p(O, bloc(-2.56, 2.56, -1.2, 1.2, 5.3, 5.7, .04))
    return p


def banc():
    """Banc de quai, 9 de long, 2,4 de haut."""
    p = Piece()
    p(N, *[bloc(x - .3, x + .3, -1, .9, 0, 1.2, .08) for x in (-3.4, 0, 3.4)])
    p(O, *[bloc(-4.4, 4.4, y - .3, y + .3, 1.15, 1.4, .06) for y in (-.6, .1, .8)])
    p(C, prisme([(-1.1, 1.3), (-.85, 1.3), (-1.2, 2.4), (-1.45, 2.4)], -4.4, 4.4, "x", .06))
    return p


def horloge():
    """La grande horloge à quatre faces : 13 de haut, 12 de large, pendue par le haut (Z = 0 en bas)."""
    p = Piece()
    p(N, bloc(-4.7, 4.7, -4.7, 4.7, 1.2, 10.8, .5))
    p(O, bloc(-5, 5, -5, 5, 10.6, 11.4, .25), bloc(-5, 5, -5, 5, .8, 1.6, .25))
    p(C, prisme([(-4.2, 11.3), (4.2, 11.3), (1.4, 13.4), (-1.4, 13.4)], -4.2, 4.2, "x", .2))
    p(S, rond([(13.2, .8), (15, .8)], 10), rond([(-.6, .3), (.2, 1.4), (.9, 2.6)], 12))
    for k in range(4):
        a = k * TAU / 4
        p(C, tourne(couronne([(4.6, 3.7), (4.6, 4.4), (5.3, 4.4), (5.3, 3.9)], 32, "y", (0, 0, 6)), a))
        p.luit(tourne(rond([(4.7, 3.75), (4.95, 3.7)], 32, "y", (0, 0, 6)), a))
        for i in range(12):
            l = .9 if i % 3 == 0 else .5
            p(N, tourne(va(tourne(bloc(-.13, .13, 4.9, 5.08, 3.4 - l, 3.4, 0), i * TAU / 12, "y"), 0, 0, 6), a))
        for angle, l, e in ((-.9, 2.1, .2), (1.35, 3, .13)):
            p(N, tourne(va(tourne(bloc(-e, e, 5, 5.18, -.5, l, 0), angle, "y"), 0, 0, 6), a))
        p(S, tourne(rond([(4.9, .35), (5.3, .3)], 10, "y", (0, 0, 6)), a))
    return p


def kiosque():
    """Kiosque du chef de gare : octogone de 12 de large, 11,5 de haut, vitré."""
    p = Piece()
    p(N, rond([(0, 6.4), (.7, 6.4), (.9, 6)], 8))
    p(T, rond([(.8, 5.7), (4.4, 5.7)], 8))
    p(O, rond([(4.3, 5.95), (4.9, 5.95)], 8))
    p(N, rond([(4.8, 5.2), (9, 5.2)], 8))
    r = 5.7 * math.cos(math.pi / 8)
    for k in range(8):
        a = (k + .5) * TAU / 8
        p.luit(tourne(bloc(-1.6, 1.6, r - .75, r - .35, 5.2, 8.5, 0), a))
        p(C, tourne(bloc(-.4, .4, 5.0, 5.8, 4.8, 9.1, .1), k * TAU / 8))
    p(C, rond([(8.9, 5.6), (9.2, 7), (9.8, 7), (11, 4), (11.6, 1.4)], 8))
    p(H, rond([(9.25, 7.06), (9.7, 7.06)], 8))
    p(S, rond([(11.4, .5), (13, .4)], 8))
    p.luit(rond([(12.8, .6), (13.5, .5)], 10))
    return p


def tableau():
    """Panneau des départs suspendu, 14 de large, 5 de haut ; deux faces."""
    p = Piece()
    p(N, bloc(-7, 7, -.7, .7, 0, 4.6, .15))
    p(O, bloc(-7.1, 7.1, -.8, .8, 4.4, 5, .1))
    for s in (-1, 1):
        for i in range(4):
            z = .5 + i * .95
            p.luit(*[bloc(a, b, *sorted((s * .66, s * .78)), z, z + .5, 0) for a, b in ((-6.4, -4.9 + .5 * (i % 2)), (-3.8, 1.2 + .8 * ((i * 7) % 3 - 1)), (4.2, 6.3))])
    p(S, *[rond([(4.9, .12), (12, .12)], 6, "z", (x, 0, 0)) for x in (-5.4, 5.4)])
    return p


PIECES = (("Motrice", motrice), ("Voiture", voiture), ("Colonne", colonne), ("Arche", arche), ("Tunnel", tunnel), ("Feu", feu), ("Portillons", portillons),
          ("Distributeur", distributeur), ("Banc", banc), ("Horloge", horloge), ("Kiosque", kiosque), ("Tableau", tableau))

if __name__ == "__main__":
    main("Gare", PIECES, pas=68.0, plaque=1.3, suie=0.12, haut=10)
