"""Les pièces de l'usine de robots, modélisées par calcul comme le reste du décor (decor.py) : presse et son bélier, bras soudeur, tambour de
tapis roulant, cuve de peinture, étagère de pattes, armoire électrique, poste de contrôle, palette, ferme du toit, berceau suspendu.

  python3 tools/modeles/usine.py                      écrit assets/models/Usine.glb, sa fiche src/shared/Cartes/UsineFiche.luau
                                                      et assets/textures/Usine_Tout_*
  python3 tools/modeles/usine.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Usine.
"""
import math
import numpy as np

from abysse import tige
from armes import cable
from decor import C, H, K, N, O, S, Piece, bloc, boulons, couronne, main, prisme, rond, tourne, va
from forge import anneau, tour_de

TAU = 2 * math.pi


def presse():
    """Presse à cheval sur un tapis (le tapis passe le long de Y) : 24 de large, 26 de haut ; le passage fait 15 sur 15. Son bélier est à part."""
    p = Piece()
    for s in (-1, 1):
        x = s * 9.6
        p(N, bloc(x - 2.2, x + 2.2, -5, 5, 0, 1.4, .25))
        p(C, prisme([(-4.4, 1.2), (4.4, 1.2), (3.6, 6), (3.2, 15.6), (-3.2, 15.6), (-3.6, 6)], x - 1.7, x + 1.7, "x", .25))
        p(H, *[prisme([(4.36 * d, 1.6), (4.6 * d, 1.6), (3.98 * d, 5.2), (3.74 * d, 5.2)][::d], x - 1.4, x + 1.4, "x", .03) for d in (-1, 1)])
        p(S, *[rond([(1.4, .5), (15.6, .5)], 12, "z", (s * 7.6, y, 0)) for y in (-2.4, 2.4)])
        p(O, *[bloc(*sorted((x + s * 1.6, x + s * 2)), -2.4, 2.4, z, z + .7, .08) for z in (7.4, 9.2)])
        p(N, bloc(*sorted((x + s * 1.6, x + s * 2.3)), -1.6, 1.6, 10.6, 14, .15), cable([(x + s * 2.2, .8, 13), (x + s * 3.2, .8, 15.4), (x + s * 1, .8, 18.4)], .28, 7, 5))
        p.luit(bloc(*sorted((x + s * 2.2, x + s * 2.42)), -.9, .9, 11.2, 13.2, 0), *[bloc(*sorted((s * 7.82, s * 8)), -1.1, 1.1, z, z + .5, 0) for z in (4, 6, 8)])
    p(C, prisme([(-12.2, 15.4), (12.2, 15.4), (12.2, 20.6), (9.8, 23.2), (-9.8, 23.2), (-12.2, 20.6)], -4.6, 4.6, "y", .35))
    p(O, *[bloc(-11, 11, *sorted((d * 4.55, d * 4.85)), 15.9, 16.7, .05) for d in (-1, 1)])
    p(H, *[bloc(-9, 9, *sorted((d * 4.55, d * 4.8)), 17.4, 18.6, .03) for d in (-1, 1)])
    p(N, *[bloc(-6.4, 6.4, *sorted((d * 4.5, d * 4.9)), 19.4, 22, .1) for d in (-1, 1)])
    for d in (-1, 1):
        p.luit(*[bloc(x - .9, x + .9, *sorted((d * 4.86, d * 5)), 20, 21.4, 0) for x in (-4.6, 0, 4.6)])
        p(S, *boulons([(x, d * 4.6, z) for x in (-11.2, 11.2) for z in (17.6, 20)], .3, "y", d))
    # Les trois vérins, sur la tête.
    p(N, rond([(23, 3.4), (24, 3.4), (24.4, 2.6), (26, 2.6)], 20), *[rond([(23, 1.6), (25, 1.6), (25.3, 1.1)], 14, "z", (x, 0, 0)) for x in (-6.4, 6.4)])
    p(O, anneau(24.5, 2.6, .25, .6, 20))
    return p


def belier():
    """Tête de la presse : 14 de côté, 5 de haut, sa tige jusqu'à 16. Le dessous en Z = 0."""
    p = Piece()
    p(S, bloc(-7, 7, -4.2, 4.2, 0, 1.1, .2))
    p(H, *[bloc(-7.1, 7.1, *sorted((d * 4.1, d * 4.4)), 1.2, 2.3, .03) for d in (-1, 1)], *[bloc(*sorted((s * 6.9, s * 7.2)), -4.2, 4.2, 1.2, 2.3, .03) for s in (-1, 1)])
    p(N, bloc(-6.8, 6.8, -4, 4, 1, 2.5, .1))
    p(C, prisme([(-6.8, 2.4), (6.8, 2.4), (6.2, 4), (3.4, 5.2), (-3.4, 5.2), (-6.2, 4)], -3.8, 3.8, "y", .2))
    p(S, rond([(5, 1.5), (16, 1.5)], 18), *[rond([(3.8, .7), (16, .7)], 12, "z", (x, 0, 0)) for x in (-5, 5)])
    p(N, rond([(5, 2.3), (5.8, 2.3), (6.2, 1.8)], 18))
    p.luit(*[bloc(-4, 4, *sorted((d * 3.76, d * 3.94)), 3, 3.5, 0) for d in (-1, 1)])
    return p


def segment(a, b, l0, l1, e, x=0):
    """Tronçon de bras entre deux points du plan (y, z), large de l0 puis l1, épais de 2e."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    n = np.array((-d[1], d[0])) / np.linalg.norm(d)
    return va(prisme([tuple(q) for q in (a + n * l0, a - n * l0, b - n * l1, b + n * l1)], -e, e, "x", .14), x)


def soudeur():
    """Bras soudeur : 17 de haut, penché vers l'avant ; la torche brille."""
    p = Piece()
    p(N, rond([(0, 3.6), (.8, 3.6), (1.2, 3), (2.4, 2.8)], 20))
    p(H, rond([(.15, 3.68), (.65, 3.68)], 20))
    p(S, *[tourne(m, k * TAU / 8) for k in range(8) for m in boulons([(0, 3.3, .85)], .28, "z")])
    p(C, rond([(2.3, 2.5), (2.6, 2.7), (4.6, 2.5), (5, 2)], 16))
    epaule, coude, poignet, torche = (0, 5.2), (-4.2, 12.6), (4.2, 16.2), (7.6, 9.6)
    for s in (-1, 1):
        p(O, segment(epaule, coude, 1.7, 1.15, .42, s * 1.25))
        p(O, segment(coude, poignet, 1.15, .75, .36, s * 1.05))
    p(N, segment(epaule, coude, .9, .7, .8), segment(coude, poignet, .6, .5, .75))
    p(C, segment(poignet, (7, 11.6), .75, .45, .6))
    for (y, z), r in ((epaule, 2), (coude, 1.6), (poignet, 1.1)):
        p(N, rond([(-1.9, r * .8), (-1.75, r), (1.75, r), (1.9, r * .8)], 18, "x", (0, y, z)))
        p(S, *[rond([(s * 1.85, r * .6), (s * 2.05, r * .5)][::s], 12, "x", (0, y, z)) for s in (-1, 1)])
    p(S, tige([(0, .6, 6), (0, -2.4, 11.4)], [.32, .32], 8), tige([(0, 7, 11.6), torche_ := (0, *torche)], [.4, .22], 8))
    p(N, tige([(0, 6.7, 12.3), (0, 7.3, 10.7)], [.75, .55], 10))
    p.luit(tige([torche_, (0, 7.85, 9.1)], [.3, .08], 8), *[bloc(*sorted((s * 1.66, s * 1.78)), -2.9, -2.1, 8.6, 10.4, 0) for s in (-1, 1)])
    p(K, cable([(1.5, -1.6, 4), (2, -3.4, 8), (1.7, -5.6, 12.4), (1.5, -1.4, 15.6), (1, 3.4, 17.4), (.5, 6.6, 12.8)], .3, 7, 5))
    return p


def tambour():
    """Bout d'un tapis roulant : le rouleau et ses joues, 11 de large (X), 1,5 de haut ; on l'enjambe."""
    p = Piece()
    p(K, rond([(-4.7, .62), (4.7, .62)], 14, "x", (0, 0, .62)))
    p(S, rond([(-5.1, .3), (5.1, .3)], 10, "x", (0, 0, .62)))
    for s in (-1, 1):
        p(N, prisme([(-1.6, 0), (1.3, 0), (1.3, .8), (.7, 1.4), (-1.6, 1.4)], *sorted((s * 4.8, s * 5.5)), "x", .1))
        p(H, bloc(*sorted((s * 5.4, s * 5.6)), -1.4, 1, .35, .95, .02))
    p.luit(*[bloc(*sorted((s * 4.95, s * 5.35)), -.5, .4, 1.3, 1.52, 0) for s in (-1, 1)])
    return p


def cuve():
    """Cuve de peinture : 12 de large, 15 de haut, un bandeau vitré lumineux."""
    p = Piece()
    for k in range(6):
        p(N, tourne(bloc(-.6, .6, 4.4, 5.8, 0, 2.6, .12), k * TAU / 6))
    p(C, rond([(1.6, 2.4), (2.4, 5), (3, 5.6), (6.6, 5.6)], 24), rond([(10.2, 5.6), (13, 5.6), (14, 4.6), (14.5, 2.4)], 24))
    p(N, anneau(2.9, 5.55, .3, .7, 24), anneau(6.2, 5.55, .35, .7, 24), anneau(9.9, 5.55, .35, .7, 24), rond([(14.3, 2.2), (15, 2.2), (15.3, 1.6)], 16))
    p(S, *[tourne(bloc(-.28, .28, 5.3, 5.85, 6.4, 10.3, .06), k * TAU / 8) for k in range(8)])
    p.luit(rond([(6.7, 5.3), (10.1, 5.3)], 24))
    p(O, anneau(12, 5.55, .1, .6, 24))
    p(S, cable([(3, 4.8, 12.6), (4.4, 6.6, 12), (4.4, 6.8, 4), (4.4, 6.6, 0)], .5, 9, 5), cable([(-3, -4.8, 13), (-4.6, -6.8, 12.4), (-4.6, -6.8, 0)], .4, 8, 5))
    p(H, rond([(3.2, 5.68), (4, 5.68)], 24))
    # Échelle.
    p(N, *[bloc(x - .12, x + .12, -6.5, -6.2, .2, 14.4, 0) for x in (-1, 1)], *[bloc(-1, 1, -6.46, -6.24, z, z + .2, 0) for z in np.arange(1, 14, 1.3)])
    return p


def etagere():
    """Étagère de pièces, 14 de large, 9 de haut, 4 d'épaisseur : pattes, plaques et moteurs qui attendent leur robot."""
    p = Piece()
    for x in (-6.8, 0, 6.8):
        p(N, *[bloc(x - .3, x + .3, y - .3, y + .3, 0, 9, .06) for y in (-1.8, 1.8)])
        p(S, cable([(x, -1.8, .4), (x, 1.8, 4.4)], .12, 5, 1), cable([(x, 1.8, 4.6), (x, -1.8, 8.8)], .12, 5, 1))
    for z in (.7, 4.6, 8.5):
        p(O, *[bloc(-7.1, 7.1, *sorted((s * 1.75, s * 2.1)), z, z + .55, .05) for s in (-1, 1)])
        p(N, bloc(-7, 7, -1.8, 1.8, z + .15, z + .4, 0))
    h = np.random.default_rng(5)
    for z in (1.1, 5):
        def pose(classe, *formes):
            p(classe, *[va(m, 0, 0, z) for m in formes])
        for i, x in enumerate((-5.6, -3.4, -1.2, 1.2, 3.4, 5.6)):
            genre = (i + (z > 3)) % 3
            if genre == 0:  # une patte repliée
                pose(C, prisme([(-1.4, 0), (-.6, 0), (1.5, 2), (1.2, 2.9), (-1.5, .9)], x - .5, x + .5, "x", .12))
                pose(S, rond([(-.7, .42), (.7, .42)], 10, "x", (x, -1, .55)), rond([(-.65, .3), (.65, .3)], 10, "x", (x, 1.2, 2.45)))
            elif genre == 1:  # un moteur
                pose(N, rond([(0, .9), (.3, 1), (1.9, 1), (2.2, .8)], 14, "z", (x, 0, 0)))
                pose(S, rond([(2.1, .5), (2.7, .4)], 10, "z", (x, 0, 0)))
                p.luit(rond([(z + .95, 1.03), (z + 1.2, 1.03)], 14, "z", (x, 0, 0)))
            else:  # des plaques
                pose(C, *[tourne(bloc(x - .9, x + .9, -1.2 + .1 * k, 1.2 - .1 * k, .02 + .5 * k, .42 + .5 * k, .08), h.uniform(-.1, .1), "z", (x, 0, 0)) for k in range(4)])
    return p


def armoire():
    """Armoire électrique, 9 de large, 9 de haut."""
    p = Piece()
    p(N, bloc(-4.6, 4.6, -1.7, 1.6, 0, .6, .08), bloc(-4.5, 4.5, -1.6, 1.4, 8.4, 9, .1))
    p(C, bloc(-4.4, 4.4, -1.6, 1.3, .5, 8.5, .14))
    for x in (-2.9, 0, 2.9):
        p(C, bloc(x - 1.35, x + 1.35, 1.2, 1.56, .9, 8.1, .1))
        p(N, *[bloc(x - .9, x + .9, 1.5, 1.64, 1.4 + .4 * k, 1.6 + .4 * k, 0) for k in range(4)])
        p(S, bloc(x + .85, x + 1.05, 1.5, 1.85, 4, 5, .04))
        p.luit(bloc(x - .9, x + .5, 1.5, 1.66, 6.2, 7.4, 0))
    p(H, bloc(-4.2, 4.2, 1.5, 1.62, 5.35, 5.8, .02))
    p(O, bloc(-4.55, 4.55, -1.2, .9, 7.7, 8.1, .05))
    p(K, *[cable([(x, -.4, 8.9), (x + .4, -.6, 10.4), (x + .2, -1.4, 12)], .24, 6, 4) for x in (-3, -1.8, 2.6)])
    return p


def poste():
    """Poste de contrôle vitré, 15 de large, 11 de haut, 11 de profondeur."""
    p = Piece()
    p(N, bloc(-7.6, 7.6, -5.6, 5.6, 0, .8, .15))
    p(C, bloc(-7.3, 7.3, -5.3, 5.3, .7, 4.8, .2))
    p(O, *[bloc(-7.4, 7.4, *sorted((d * 5.25, d * 5.5)), 3.6, 4.3, .04) for d in (-1, 1)])
    p(H, *[bloc(-7.4, 7.4, *sorted((d * 5.25, d * 5.48)), 1, 1.8, .03) for d in (-1, 1)])
    p.luit(bloc(-6.9, 6.9, -4.9, 4.9, 4.9, 8.6, 0))
    for x in (-7, -3.5, 0, 3.5, 7):
        p(N, *[bloc(x - .25, x + .25, *sorted((d * 4.8, d * 5.3)), 4.7, 8.8, .05) for d in (-1, 1)])
    for y in (-1.7, 1.7):
        p(N, *[bloc(*sorted((s * 6.8, s * 7.25)), y - .25, y + .25, 4.7, 8.8, .05) for s in (-1, 1)])
    p(C, prisme([(-8, 8.7), (8, 8.7), (7.4, 10.2), (-7.4, 10.2)], -6, 6, "y", .2))
    p(N, bloc(-5, -1, -3, 3, 10.1, 11, .15), rond([(10.1, 1.3), (11.2, 1.3), (11.4, 1)], 16, "z", (3.6, 0, 0)))
    p(S, rond([(11.2, .16), (15, .1)], 6, "z", (6.4, -4, -1)))
    p.luit(rond([(13.9, .3), (14.4, .25)], 8, "z", (6.4, -4, 0)))
    return p


def palette():
    """Palette chargée de caisses et d'une tête de robot emballée, 9 de côté, 7 de haut."""
    p = Piece()
    p(N, *[bloc(x - .5, x + .5, -4.4, 4.4, 0, .7, .06) for x in (-3.8, 0, 3.8)], bloc(-4.5, 4.5, -4.5, 4.5, .65, 1, .05))
    for x, y, l, z0, z1 in ((-2.2, -2.2, 2.1, 1, 5), (2.2, -2.2, 2.1, 1, 4.6), (-2.2, 2.2, 2.1, 1, 4.6), (2.3, 2.2, 2, 1, 5.2)):
        p(C, bloc(x - l, x + l, y - l, y + l, z0, z1, .16))
        p(N, *[bloc(x - l - .06, x + l + .06, y + d - .22, y + d + .22, z0 + .1, z1 + .08, .03) for d in (-1.1, 1.1)])
        p.luit(bloc(x - .7, x + .7, *sorted((y + (l - .1) * (1 if y > 0 else -1), y + (l + .08) * (1 if y > 0 else -1))), z1 - 1.5, z1 - .8, 0))
    p(O, bloc(-1.9, 1.9, -1.9, 1.9, 5, 5.5, .1))
    p(S, rond([(5.4, 1.7), (5.8, 1.9), (6.6, 1.5), (7, .7)], 16))
    p(H, *[bloc(-4.56, 4.56, *sorted((d * 4.4, d * 4.6)), .15, .6, .02) for d in (-1, 1)])
    return p


def ferme():
    """Ferme du toit : 60 de large (X), 9 de haut ; elle pend des lampes."""
    p = Piece()
    p(N, bloc(-30, 30, -.7, .7, 0, 1.1, .12))
    haut = lambda x: 9 - abs(x) * .17
    for s in (-1, 1):
        p(N, prisme([(0, 8), (s * 30, 2.9), (s * 30, 3.9), (0, 9)][::s], -.7, .7, "y", .12))
    for i in range(-5, 6):
        x = i * 5.4
        p(S, bloc(x - .28, x + .28, -.35, .35, 1, haut(x) - .5, .05))
        if i < 5:
            a, b = ((x, 1), (x + 5.4, haut(x + 5.4) - .7)) if i % 2 == 0 else ((x, haut(x) - .7), (x + 5.4, 1))
            p(S, tige([(a[0], 0, a[1]), (b[0], 0, b[1])], [.24, .24], 6))
    p(O, *[bloc(x - 1, x + 1, -.9, .9, -.1, 1.3, .08) for x in (-27, 0, 27)])
    for x in (-18, 18):
        p(C, prisme([(-2.4, -1.6), (2.4, -1.6), (1.4, 0), (-1.4, 0)], x - 3.4, x + 3.4, "x", .12))
        p.luit(bloc(x - 3.1, x + 3.1, -2, 2, -1.82, -1.55, 0))
    return p


def berceau():
    """Berceau suspendu à son rail : il porte un robot en construction. L'origine est au bas des crochets, le rail à 14 de haut."""
    p = Piece()
    p(N, bloc(-1.4, 1.4, -2.6, 2.6, 12.4, 14, .15))
    p(S, *[rond([(s * 1.3, .8), (s * 1.75, .8), (s * 1.9, .5)][::s], 12, "x", (0, y, 13.6)) for s in (-1, 1) for y in (-1.7, 1.7)])
    p(C, rond([(9.2, 1.7), (10, 2.2), (12.4, 1.6)], 16))
    p(O, anneau(10.4, 2, .15, .6, 16))
    p.luit(anneau(9.4, 1.75, .12, .4, 16))
    for k in range(4):
        a = k * TAU / 4 + TAU / 8
        p(N, tourne(tige([(0, 1.6, 9.6), (0, 4.4, 7.4), (0, 4.6, 2.4), (0, 3.2, .3), (0, 2.2, .2)], [.6, .55, .5, .4, .3], 7), a))
        p(H, tourne(bloc(-.62, .62, 4, 5.1, 4.4, 5.6, .05), a))
    return p


def ebauche():
    """Robot à peine commencé, sur son traîneau : 7 de long (Y), 5 de large, 3,4 de haut ; il voyage sur les tapis."""
    p = Piece()
    p(N, *[bloc(*sorted((s * 1.5, s * 2.2)), -3.3, 3.3, 0, .5, .1) for s in (-1, 1)], bloc(-2, 2, -2.6, -2, .1, .6, .05), bloc(-2, 2, 2, 2.6, .1, .6, .05))
    p(C, prisme([(-2.7, .7), (2.5, .7), (3.2, 1.5), (2.1, 2.6), (-1.6, 2.9), (-3, 1.9)], -1.6, 1.6, "x", .18))
    p(N, rond([(2.5, 1), (3, 1), (3.3, .7)], 14, "z", (0, -.3, 0)))
    p(O, bloc(-1.68, 1.68, -.8, .5, 1.2, 1.9, .05))
    p.luit(rond([(3.1, .62), (3.4, .5)], 12, "z", (0, -.3, 0)))
    for s in (-1, 1):
        p(S, *[rond([(s * 1.5, .5), (s * 2.1, .5), (s * 2.3, .3)][::s], 12, "x", (0, y, 1.6)) for y in (-1.6, 1.4)])
        p(K, cable([(s * .8, -2.4, 2.4), (s * 1.3, -3.3, 1.9), (s * .7, -3.8, .9)], .14, 5, 4))
    return p


def latte():
    """Latte de tapis roulant, 9 de large, à plat : une nervure, et un chevron qui montre le sens (vers +Y)."""
    p = Piece()
    p(K, prisme([(-.26, 0), (.26, 0), (.18, .16), (-.18, .16)], -4.5, 4.5, "x", 0))
    for s in (-1, 1):
        q = [(0, 1.7), (0, 2.5), (s * 2.6, 1.1), (s * 2.6, .3)]
        p(H, prisme(q if s < 0 else q[::-1], 0, .07, "z", 0))
    return p


PIECES = (("Presse", presse), ("Belier", belier), ("Soudeur", soudeur), ("Tambour", tambour), ("Cuve", cuve), ("Etagere", etagere), ("Armoire", armoire),
          ("Poste", poste), ("Palette", palette), ("Ferme", ferme), ("Berceau", berceau), ("Ebauche", ebauche), ("Latte", latte))

if __name__ == "__main__":
    main("Usine", PIECES, pas=66.0, plaque=1.2, suie=0.08, haut=10)
