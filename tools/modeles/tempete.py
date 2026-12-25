"""Les pièces de la plateforme en mer, modélisées par calcul comme le reste du décor (decor.py) : tour de forage, grue et sa flèche, torchère,
quartier des équipages, collecteur, tête de puits, canot de sauvetage, paratonnerre, héliport.

  python3 tools/modeles/tempete.py                      écrit assets/models/Tempete.glb, sa fiche src/shared/Cartes/TempeteFiche.luau
                                                        et assets/textures/Tempete_Tout_*
  python3 tools/modeles/tempete.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Tempete.
"""
import math
import numpy as np

from abysse import tige
from armes import cable
from decor import C, H, K, N, O, S, Piece, bloc, boulons, couronne, main, prisme, rond, tourne, va
from forge import anneau, tour_de

TAU = 2 * math.pi


def treillis(p, z0, z1, l0, l1, baies, r=.3, montant=.7, matiere=S, coins=O):
    """Tour carrée en treillis, de demi-largeur l0 en bas et l1 en haut ; `baies` : hauteurs de 0 à 1 où passent les traverses."""
    large = lambda u: l0 + (l1 - l0) * u
    haut = lambda u: z0 + (z1 - z0) * u
    for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        p(coins, tige([(sx * l0, sy * l0, z0), (sx * l1, sy * l1, z1)], [montant, montant * .7], 6))
    for i, u in enumerate(baies):
        a, z = large(u), haut(u)
        for k in range(4):
            if i > 0 or u > 0:
                p(matiere, tourne(tige([(-a, a, z), (a, a, z)], [r, r], 5), k * TAU / 4))
            if i + 1 < len(baies):
                b, y = large(baies[i + 1]), haut(baies[i + 1])
                p(matiere, tourne(tige([(-a, a, z), (b, b, y)], [r * .8, r * .8], 5), k * TAU / 4), tourne(tige([(a, a, z), (-b, b, y)], [r * .8, r * .8], 5), k * TAU / 4))


def derrick():
    """Tour de forage, 62 de haut, 26 de large au sol ; on passe entre ses pieds. Au milieu, la table et le train de tiges."""
    p = Piece()
    treillis(p, 13, 58, 9.6, 3.6, (0, .26, .48, .67, .84, 1), .32, .75)
    for k in range(4):
        a = k * TAU / 4 + TAU / 8
        d = 12.6 * math.sqrt(2)
        p(C, tourne(prisme([(d - 2.4, 0), (d + 2, 0), (d + 1.4, 3), (9.6 * 1.414 + 1.1, 13.4), (9.6 * 1.414 - 1.1, 13.4), (d - 1.6, 3)], -1.5, 1.5, "x", .2), a))
        p(H, tourne(prisme([(d + 1.9, .6), (d + 2.15, .6), (d + 1.6, 2.9), (d + 1.35, 2.9)], -1.2, 1.2, "x", .02), a))
        p.luit(tourne(bloc(-.2, .2, d - .4, d + .25, 7, 10, 0), a))
    p(N, *[tourne(bloc(-10.4, 10.4, 9.4, 10.8, 12.6, 14, .15), k * TAU / 4) for k in range(4)])
    p(N, couronne([(13.4, 4.2), (13.4, 10), (13.9, 10), (13.9, 4.2)], 4 * 6, "z"))
    # La table de rotation, au sol.
    p(N, rond([(0, 4.6), (.6, 4.6), (1.1, 4)], 20), rond([(1, 3.2), (4.2, 3), (4.8, 2.4)], 20))
    p(O, anneau(1.6, 3.15, .25, .7, 20))
    p(S, rond([(4.6, 1.5), (7.4, 1.5), (7.7, 1)], 16), rond([(7, .42), (52, .42)], 10), *[tourne(bloc(-.4, .4, 1.4, 2.6, 5.2, 6.4, .08), k * TAU / 3) for k in range(3)])
    p.luit(anneau(4.9, 2.45, .1, .4, 20))
    # Le moufle et ses câbles, la tête de la tour.
    p(O, prisme([(-1.5, 33), (1.5, 33), (1.9, 35.4), (1.2, 38), (-1.2, 38), (-1.9, 35.4)], -.8, .8, "x", .15))
    p(S, *[tige([(x, y, 38), (x, y, 57.4)], [.12, .12], 4) for x in (-.5, .5) for y in (-.8, .8)])
    p(N, bloc(-4.4, 4.4, -4.4, 4.4, 57.6, 58.6, .15), bloc(-2.6, 2.6, -1.6, 1.6, 58.4, 60.6, .15))
    p(S, *[rond([(-.35, 1.2), (.35, 1.2)], 14, "x", (x, 0, 60.8)) for x in (-1.6, 0, 1.6)], tige([(3.6, 3.6, 58), (3.6, 3.6, 63.4)], [.16, .1], 5))
    p.luit(rond([(63, .3), (63.7, .24)], 8, "z", (3.6, 3.6, 0)), *[tourne(bloc(-2.6, 2.6, 4.3, 4.52, 57.8, 58.3, 0), k * TAU / 4) for k in range(4)])
    # La passerelle de l'accrocheur, à mi-hauteur, et ses tiges rangées.
    p(N, bloc(-6, 6, -6.6, -3.2, 34, 34.5, .05), bloc(-6, 6, -6.7, -6.5, 35.8, 36.1, 0))
    p(S, *[tige([(x, -4.2, 14), (x, -3.8, 34.4)], [.2, .2], 5) for x in np.arange(-4.4, 4.6, .8)])
    return p


def grue():
    """Fût de la grue, 21 de haut ; la flèche est à part."""
    p = Piece()
    p(N, rond([(0, 4.6), (.8, 4.6), (1.4, 3.6)], 20))
    p(S, *[tourne(m, k * TAU / 10) for k in range(10) for m in boulons([(0, 4.2, .85)], .26, "z")])
    p(C, rond([(1.2, 3.1), (2, 3.3), (16.6, 2.9), (17.6, 3.6)], 20))
    p(O, anneau(6, 3.15, .2, 1.2, 20), anneau(12.4, 3, .2, 1.2, 20))
    p(H, rond([(2.4, 3.4), (4.2, 3.34)], 20))
    p(N, rond([(17.4, 4), (18.2, 4.4), (19.6, 4.4), (20.4, 3.6), (21, 3.6)], 20))
    p(N, *[bloc(x - .1, x + .1, 3.4, 3.7, 1, 17, 0) for x in (-.9, .9)], *[bloc(-.9, .9, 3.44, 3.66, z, z + .16, 0) for z in np.arange(1.6, 17, 1.2)])
    p.luit(*[tourne(bloc(-.9, .9, 4.3, 4.52, 18.5, 19.2, 0), k * TAU / 5) for k in range(5)])
    return p


def fleche():
    """Tourelle et flèche de la grue, l'avant vers +Y : 46 de portée ; l'axe à l'origine, posé sur le fût."""
    p = Piece()
    p(N, rond([(0, 3.8), (.9, 3.8)], 20))
    p(C, prisme([(-6, .8), (3, .8), (3.6, 2.4), (3, 6.4), (-1, 7.4), (-6, 5.4)], -2.8, 2.8, "x", .25))
    p(O, bloc(-2.9, 2.9, -5.6, 2.8, 1.6, 2.4, .05))
    p(N, prisme([(-10.4, 1.4), (-5.8, 1.2), (-5.8, 5), (-9.8, 5.4)], -3.2, 3.2, "x", .3))
    p(H, prisme([(-10.5, 1.5), (-10.2, 1.5), (-9.7, 5.2), (-10, 5.2)], -2.9, 2.9, "x", .03))
    # Cabine vitrée, sur le côté.
    p(C, prisme([(0, 1.2), (5, 1.2), (5.8, 3), (4.6, 6.6), (0, 6.6)], 2.8, 5.8, "x", .18))
    p.luit(prisme([(4.4, 2.8), (5.9, 3), (4.72, 6.2), (4, 6.2)], 3.1, 5.5, "x", 0), bloc(5.6, 5.86, .6, 3.8, 3.2, 6, 0))
    # Le mât et la flèche en treillis.
    p(N, *[tige([(x, -3, 6), (x * .4, -1, 15)], [.5, .35], 6) for x in (-2, 2)], bloc(-1.2, 1.2, -1.6, -.4, 14.4, 15.4, .1))
    a, b = np.array((0, 2.6, 4)), np.array((0, 46, 25))
    d = (b - a) / np.linalg.norm(b - a)
    u = np.cross((1, 0, 0), d)
    def pt(t, x, h):
        l = 1.7 * (1 - t) ** .5 + .5
        return tuple(a + (b - a) * t + np.array((x * l, 0, 0)) + u * h * l * .9)
    for x, h in ((-1, -1), (1, -1), (0, 1)):
        p(O, tige([pt(0, x, h), pt(1, x, h)], [.4, .28], 6))
    n = 13
    for i in range(n):
        t, t2 = i / n, (i + 1) / n
        for q, r in (((-1, -1), (0, 1)), ((1, -1), (0, 1)), ((-1, -1), (1, -1))):
            p(S, tige([pt(t, *q), pt(t2, *r)], [.14, .14], 4))
            p(S, tige([pt(t2, *q), pt(t2, *r)], [.14, .14], 4))
    p(N, bloc(-1, 1, 44.6, 47, 24, 26, .12))
    p(S, cable([(0, -1, 15), (0, 20, 20.4), (0, 45, 26)], .16, 5, 4), cable([(0, -1, 15), (0, -9, 5.4)], .16, 5, 2), tige([(0, 46.4, 24.4), (0, 46.4, 7)], [.12, .12], 5))
    p(O, prisme([(-1, 5), (1, 5), (1.2, 6.4), (.6, 7.4), (-.6, 7.4), (-1.2, 6.4)], 45.8, 47, "y", .1))
    p(N, couronne([(46.2 + .35 * math.sin(k * TAU / 6), 1.2 + .35 * math.cos(k * TAU / 6)) for k in range(6)], 14, "y", (0, 0, 3.6)))
    p.luit(rond([(26, .3), (26.7, .24)], 8, "z", (0, 46, 0)))
    return p


def torchere():
    """Torchère : un treillis de 30 de haut, penché vers l'avant (+Y) ; la flamme sort à (0, 25.6, 33)."""
    p = Piece()
    a, b = np.array((0, 0, 0)), np.array((0, 24, 30))
    d = (b - a) / np.linalg.norm(b - a)
    u = np.cross((1, 0, 0), d)
    def pt(t, x, h):
        l = 3 * (1 - t) + .9
        return tuple(a + (b - a) * t + np.array((x * l, 0, 0)) + u * h * l)
    p(N, bloc(-4.6, 4.6, -3.4, 3.4, 0, .9, .15), *[bloc(x - .7, x + .7, -2.6, 2.4, .8, 3, .15) for x in (-3.4, 3.4)])
    for x, h in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        p(O, tige([pt(.02, x, h), pt(1, x, h)], [.42, .28], 6))
    n = 9
    for i in range(n):
        t, t2 = i / n, (i + 1) / n
        for q, r in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            p(S, tige([pt(max(t, .03), *q), pt(t2, *r)], [.14, .14], 4), tige([pt(t2, *q), pt(t2, *r)], [.14, .14], 4))
    p(S, cable([(0, -2.6, 1), (0, 1, 4), (0, 12, 17), (0, 24, 30.6), (0, 25.6, 32)], .5, 8, 4))
    p(N, rond([(31.4, .7), (32.4, .8), (33, 1.3), (33.4, 1.2)], 14, "z", (0, 25.6, 0)))
    p.luit(rond([(33.1, 1), (33.5, .9)], 14, "z", (0, 25.6, 0)))
    return p


def quartier():
    """Quartier des équipages : 32 de large, 13 de profondeur, 19 de haut, trois étages de hublots ; l'avant vers +Y."""
    p = Piece()
    p(N, bloc(-16, 16, -6.5, 6.5, 0, 1, .15))
    for k, (l, y, z) in enumerate(((15.6, 6.1, .8), (15.6, 5.4, 6.8), (12.4, 4.8, 12.6))):
        p(C, prisme([(-l, z), (l, z), (l, z + 4.9), (l - .7, z + 5.6), (-l + .7, z + 5.6), (-l, z + 4.9)], -6.1, y, "y", .22))
        p(N, bloc(-l - .3, l + .3, -6.2, y + .9, z + 5.5, z + 6, .1))
        n = 7 if k < 2 else 5
        for i in range(n):
            x = (i - (n - 1) / 2) * 4.2
            if k == 0 and i == n // 2:
                p(N, bloc(x - 1.6, x + 1.6, y - .1, y + .35, z, z + 4.8, .1))
                p(O, bloc(x - 1.2, x + 1.2, y + .2, y + .5, z + .3, z + 4.4, .08))
                p.luit(bloc(x - .6, x + .6, y + .4, y + .58, z + 3, z + 3.8, 0))
                continue
            p(N, bloc(x - 1.45, x + 1.45, y - .1, y + .25, z + 1.4, z + 4.2, .18))
            p.luit(bloc(x - 1.05, x + 1.05, y + .1, y + .34, z + 1.8, z + 3.8, 0))
        p(O, bloc(-l + .1, l - .1, y - .1, y + .12, z + .25, z + .9, .02))
        if k:
            p(S, *[bloc(x - .07, x + .07, y + .6, y + .74, z - .6, z + 1, 0) for x in np.linspace(-l, l, 11)], bloc(-l, l, y + .58, y + .76, z + .9, z + 1.06, 0))
    for s in (-1, 1):
        p(N, *[bloc(*sorted((s * 15.5, s * 15.9)), y - 1.2, y + 1.2, z + 1.4, z + 4, .15) for y in (-3, 1.6) for z in (.8, 6.8)])
        p.luit(*[bloc(*sorted((s * 15.7, s * 15.98)), y - .85, y + .85, z + 1.75, z + 3.65, 0) for y in (-3, 1.6) for z in (.8, 6.8)])
    p(H, bloc(-15.7, 15.7, -6.3, 6.3, 1, 1.5, .02))
    # Sur le toit : clim, radôme, antennes.
    p(N, bloc(-10, -5, -4, 2, 18.5, 20.6, .15), *[rond([(20.5, 1.1), (20.8, 1.1)], 14, "z", (x, -1, 0)) for x in (-8.6, -6.2)])
    p(C, rond([(18.5, 1.6), (19.6, 1.6)] + [(20.8 + 2.4 * math.sin(a), 2.4 * math.cos(a)) for a in np.linspace(-.5, 1.5, 7)], 18, "z", (7, -.6, 0)))
    p(S, tige([(1, -3, 18), (1, -3, 27)], [.22, .1], 6), *[bloc(-.6, 2.6, -3.1, -2.9, z, z + .16, 0) for z in (22, 23.6, 25.2)])
    p.luit(rond([(26.8, .28), (27.4, .22)], 8, "z", (1, -3, 0)))
    p(S, cable([(-14, -6.4, 0), (-14, -6.6, 12), (-13, -5, 13)], .45, 8, 4), cable([(12.6, -6.4, 0), (12.6, -6.6, 18), (11, -5, 18.8)], .35, 8, 4))
    return p


def volant(p, place, r, axe="y", m=O):
    """Volant de vanne."""
    k = {"x": 0, "y": 1, "z": 2}[axe]
    e = [(.16 * math.sin(i * TAU / 6), r + .16 * math.cos(i * TAU / 6)) for i in range(6)]
    x, y, z = place
    p(m, couronne([(t + place[k], q) for t, q in e], 16, axe, tuple(0 if i == k else place[i] for i in range(3))))
    for i in range(3):
        c, s = math.cos(i * TAU / 6) * r, math.sin(i * TAU / 6) * r
        a, b = [(c, s), (-c, -s)]
        f = {"x": lambda q: (x, y + q[0], z + q[1]), "y": lambda q: (x + q[0], y, z + q[1]), "z": lambda q: (x + q[0], y + q[1], z)}[axe]
        p(m, tige([f(a), f(b)], [.1, .1], 4))


def collecteur():
    """Collecteur : quatre gros tuyaux et leurs vannes sur un châssis, 15 de long, 5 de large, 5,4 de haut."""
    p = Piece()
    p(N, bloc(-7.4, 7.4, -2.4, 2.4, 0, .7, .12), *[bloc(x - .3, x + .3, *sorted((s * 1.9, s * 2.4)), .6, 4.8, .06) for x in (-7, 0, 7) for s in (-1, 1)], bloc(-7.3, 7.3, -2.4, 2.4, 4.6, 5, .08))
    p(H, *[bloc(-7.42, 7.42, *sorted((s * 2.32, s * 2.46)), .1, .6, .02) for s in (-1, 1)])
    for y, z, r, m in ((-1, 1.7, .75, C), (1, 1.7, .75, O), (-1, 3.5, .6, S), (1, 3.5, .6, C)):
        p(m, rond([(-7.8, r), (7.8, r)], 14, "x", (0, y, z)))
        p(S, *[rond([(x - .28, r), (x - .26, r * 1.4), (x + .26, r * 1.4), (x + .28, r)], 14, "x", (0, y, z)) for x in (-7.5, -3.6, 1, 7.5)])
    for x, y in ((-5.4, 1), (-1.4, 1), (3.4, 1), (5.6, -1), (-3.2, -1)):
        s = 1 if y > 0 else -1
        p(N, rond([(s * 1.4, .7), (s * 2.4, .5), (s * 2.6, .2), (s * 3, .2)][::s], 12, "y", (x, 0, 1.7)))
        volant(p, (x, s * 3, 1.7), .95)
    p(N, *[rond([(4.9, .55), (5.3, .55), (5.5, .3)], 10, "z", (x, 0, 0)) for x in (-5, -1.6, 2, 5.4)])
    p.luit(*[bloc(x - .5, x + .5, *sorted((s * 2.35, s * 2.5)), 3.9, 4.4, 0) for x in (-3.4, 3.4) for s in (-1, 1)])
    return p


def puits():
    """Tête de puits, 6 de large, 9 de haut : un empilement de brides et de vannes."""
    p = Piece()
    p(N, rond([(0, 2.9), (.5, 2.9), (.9, 2.2)], 18), *[tourne(bloc(-.3, .3, 1.8, 3, 0, 2.2, .08), k * TAU / 4) for k in range(4)])
    p(C, rond([(.8, 1.3), (8.2, 1.1)], 16))
    for z, r in ((1.6, 1.9), (3.4, 1.9), (5.4, 1.7), (7.2, 1.6), (8.3, 1.4)):
        p(S, rond([(z - .3, r * .9), (z - .22, r), (z + .22, r), (z + .3, r * .9)], 16), *[tourne(m, k * TAU / 8) for k in range(8) for m in boulons([(0, r * .82, z + .24)], .16, "z")])
    p(O, *[bloc(*sorted((s * .9, s * 2.4)), -.7, .7, 3.8, 5, .15) for s in (-1, 1)], bloc(-.7, .7, .9, 2.2, 5.8, 6.9, .15))
    p(C, *[rond([(s * 2.3, .5), (s * 3.2, .5)][::s], 12, "x", (0, 0, 4.4)) for s in (-1, 1)])
    volant(p, (3.4, 0, 4.4), 1, "x", H)
    volant(p, (-3.4, 0, 4.4), 1, "x", H)
    volant(p, (0, 2.6, 6.3), .9, "y")
    volant(p, (0, 0, 9), 1.1, "z")
    p(S, rond([(8.4, .3), (9, .3)], 8), cable([(0, -1, 2.4), (0, -2.6, 2.6), (.6, -3, .2)], .3, 7, 4))
    p.luit(rond([(2.3, 1.36), (2.7, 1.35)], 16))
    return p


def canot():
    """Canot de sauvetage fermé, 15 de long (Y), sur ses bossoirs : il pend du côté +X. Posé au bord du pont."""
    p = Piece()
    def coque(dz, e):
        prof = [(-7.4, .5), (-6.6, 1.5), (-4, 2.3), (0, 2.5), (4, 2.3), (6.4, 1.5), (7.4, .4)]
        v, f = rond([(t, r + e) for t, r in prof], 18, "y")
        return v * (1, 1, 1.05) + (4.6, 0, 3.4 + dz), f
    p(O, coque(0, 0))
    p(H, va(bloc(2.45, 2.62, -4.4, 4.4, 3.1, 3.6, .02), 4.6), va(bloc(-2.62, -2.45, -4.4, 4.4, 3.1, 3.6, .02), 4.6))
    p(N, bloc(3.2, 6, -3.6, 3.4, 5.6, 6.3, .2), va(rond([(5.8, 1.2), (7, 1.1), (7.3, .7)], 14), 4.6, 2, 0), va(bloc(-.25, .25, -7.6, -6.4, .8, 3, .08), 4.6))
    p.luit(*[bloc(*sorted((4.6 + s * 2.05, 4.6 + s * 2.3)), y - .6, y + .6, 4.3, 5, 0) for s in (-1, 1) for y in (-2.6, 0, 2.6)], va(rond([(6.2, 1.2), (6.7, 1.18)], 14), 4.6, 2, 0))
    for y in (-4.6, 4.6):
        p(N, bloc(-1.6, 1.6, y - .7, y + .7, 0, .8, .1))
        p(C, prisme([(-1, .6), (.8, .6), (1, 6.8), (5, 8.6), (5, 9.6), (.2, 8), (-1, 6)], y - .45, y + .45, "y", .12))
        p(S, tige([(4.7, y, 8.8), (4.7, y * .8, 5.6)], [.12, .12], 5))
    return p


def paratonnerre():
    """Paratonnerre, 30 de haut : un mât, ses bobines, une boule au sommet."""
    p = Piece()
    p(N, rond([(0, 2.6), (.7, 2.6), (1.2, 1.8)], 16), *[tourne(prisme([(1, .8), (2.9, .8), (1, 5)], -.25, .25, "x", .06), k * TAU / 4) for k in range(4)])
    p(C, rond([(1, 1.2), (12, .9), (13, .9)], 14))
    p(H, rond([(2, 1.3), (4, 1.26)], 14))
    p(O, *[anneau(z, .85, .7, .5, 16) for z in (13, 14.4, 15.8, 17.2)])
    p(S, rond([(12.6, .7), (27, .3)], 10), *[tourne(tige([(0, .3, 25), (0, 2.6, 28.6)], [.14, .05], 5), k * TAU / 5) for k in range(5)])
    p(S, rond([(27.6 + 1.1 * math.sin(a), 1.1 * math.cos(a)) for a in np.linspace(-1.4, 1.4, 8)], 14))
    p.luit(*[rond([(z + .55, 1.35), (z + .85, 1.35)], 16) for z in (13, 14.4, 15.8)], rond([(8, 1.06), (8.5, 1.05)], 14))
    p(K, cable([(1.1, 0, 12.6), (1.8, 0, 7), (2.4, 0, .4)], .16, 5, 4))
    return p


def heliport():
    """Héliport à huit côtés, 36 de large, 2,4 de haut : on monte dessus d'un pas."""
    p = Piece()
    r = 18 / math.cos(TAU / 16)
    def huit(k):
        return [(math.cos((i + .5) * TAU / 8) * r * k, math.sin((i + .5) * TAU / 8) * r * k) for i in range(8)]
    p(N, prisme(huit(.93), 0, 1.7, "z", .1))
    p(C, prisme(huit(1), 1.5, 2.36, "z", .15))
    p(N, prisme(huit(.9), 2.2, 2.41, "z", 0))
    for k in range(8):
        a = k * TAU / 8
        p(O, tourne(bloc(-7, 7, 17.4, 18.1, 1.7, 2.2, .04), a))
        p(H, tourne(bloc(-6.4, 6.4, 15.6, 16.2, 2.38, 2.44, 0), a))
        p(S, tourne(prisme([(16.4, 0), (17.2, 0), (17.6, 1.6), (16.4, 1.6)], -.3, .3, "x", .04), a))
        p.luit(tourne(bloc(-.5, .5, 16.7, 17.3, 2.3, 2.6, .02), a), tourne(bloc(-.5, .5, 16.7, 17.3, 2.3, 2.6, .02), a + TAU / 16 * .62), tourne(bloc(-.5, .5, 16.7, 17.3, 2.3, 2.6, .02), a - TAU / 16 * .62))
    return p


PIECES = (("Derrick", derrick), ("Grue", grue), ("Fleche", fleche), ("Torchere", torchere), ("Quartier", quartier), ("Collecteur", collecteur),
          ("Puits", puits), ("Canot", canot), ("Paratonnerre", paratonnerre), ("Heliport", heliport))

if __name__ == "__main__":
    main("Tempete", PIECES, pas=64.0, plaque=1.2, suie=0.1, haut=10)
