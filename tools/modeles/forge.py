"""Les grandes pièces de la fonderie, modélisées par calcul comme le reste du décor (decor.py) : haut fourneau, poche de coulée,
engrenages, moule géant, marteau-pilon...

  python3 tools/modeles/forge.py                      écrit assets/models/Forge.glb, sa fiche src/shared/Cartes/ForgeFiche.luau
                                                      et assets/textures/Forge_Tout_*
  python3 tools/modeles/forge.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Forge.
"""
import math
import numpy as np

from armes import cable
from decor import C, H, K, N, O, S, Piece, bloc, boulons, couronne, main, miroir, prisme, rond, tourne, va

TAU = 2 * math.pi


def tour_de(m, n, debut=0.0):
    return [tourne(m, debut + i * TAU / n) for i in range(n)]


def anneau(z, r, e, haut, n=32):
    """Cercle de renfort autour d'un corps rond, à la hauteur z."""
    return rond([(z, r), (z + 0.08, r + e), (z + haut - 0.08, r + e), (z + haut, r)], n)


def tore(r, e, n=32, k=10, z=0.0):
    return couronne([(z + e * math.sin(TAU * i / k), r + e * math.cos(TAU * i / k)) for i in range(k)], n, "z")


def fourneau():
    """Le haut fourneau : 82 de haut, rayon 15 au sol, la bouche ouverte vers l'avant."""
    p = Piece()
    p(N, rond([(0, 15.4), (1.6, 15.4), (2.4, 14.4), (3, 13)], 36))
    p(H, anneau(0.5, 15.35, 0.12, 0.9, 36))
    # Creuset du bas, plaques de fonte, puis le ventre et la cuve.
    p(C, rond([(2.6, 12.2), (3.2, 12.8), (15.5, 12.2), (16.2, 11.4)], 32))
    p(N, rond([(16, 11.2), (22, 11.6)], 32))
    p(C, rond([(21.4, 11.4), (22, 12.2), (29, 14.2), (34, 14.2), (34.8, 13.4)], 32), rond([(35.6, 13.2), (36, 13.9), (47, 12.2), (47.6, 11.4)], 32),
      rond([(48.4, 11.3), (48.8, 12), (59, 10.2), (59.6, 9.5)], 32))
    p(N, rond([(34.6, 13.2), (48.6, 11.2), (60, 9.3), (62, 8.6)], 32))
    p(O, anneau(34.75, 13.2, 1.2, 0.9), anneau(59.6, 9.2, 1.0, 0.8))
    p(S, anneau(47.7, 11.2, 0.9, 0.7), anneau(28.6, 13.9, 0.6, 0.6), anneau(9, 12.4, 0.6, 0.7))
    p.luit(rond([(20.4, 11.6), (20.5, 11.95), (21.1, 11.95), (21.2, 11.6)], 32))
    # Ceinture de vent chaud et ses tuyères.
    p(N, tore(17.4, 1.9, 36, 12, 24.5))
    p(S, *tour_de(rond([(-0.5, 2.15), (-0.45, 2.4), (0.45, 2.4), (0.5, 2.15)], 12, "x", (0, 17.4, 24.5)), 9, 0.35))
    for i in range(12):
        a = (i + 0.5) * TAU / 12
        p(S, tourne(cable([(0, 17.2, 22.9), (0, 17.0, 20.2), (0, 14.6, 17.6), (0, 11.6, 16.8)], 0.62, 8, 5), a))
        p(N, tourne(rond([(-0.5, 1.0), (0.5, 1.0)], 10, "y", (0, 13.6, 17.3)), a))
    # Six jambes de charpente.
    for i in range(6):
        a = (i + 0.5) * TAU / 6
        p(C, tourne(prisme([(13.2, 0), (17.4, 0), (17.4, 1.6), (16, 4), (15.9, 33), (14.4, 35), (13.6, 35)], -1.25, 1.25, bis=0.2), a))
        p(N, tourne(bloc(-1.6, 1.6, 13.4, 16.6, 12, 13.2, 0.1), a), tourne(bloc(-1.6, 1.6, 13.4, 16.6, 27, 28.2, 0.1), a))
        p(H, tourne(bloc(-1.0, 1.0, 16.6, 17.5, 1.8, 3.6, 0.05), a))
        p(S, *[tourne(m, a) for m in boulons([(x, 16.1, z) for x in (-0.8, 0.8) for z in (8, 10, 18, 20)], 0.26)])
    # La bouche : une arche de blindage, l'intérieur en feu, une rigole.
    arche = [(-6.4, 0), (-6.4, 7.5), (-4.4, 11), (-1.8, 12.6), (1.8, 12.6), (4.4, 11), (6.4, 7.5), (6.4, 0), (4.4, 0), (4.4, 6.9), (3.1, 9.2), (1.2, 10.4), (-1.2, 10.4), (-3.1, 9.2), (-4.4, 6.9), (-4.4, 0)]
    for i in range(len(arche) // 2 - 1):
        j = len(arche) - 1 - i
        p(C if i % 2 == 0 else N, prisme([arche[i], arche[i + 1], arche[j - 1], arche[j]], 10.5, 17.2 if i % 2 == 0 else 16.6, "y", 0.12))
    p.luit(prisme([(-4.6, 0.2), (4.6, 0.2), (4.6, 7), (3.2, 9.4), (1.2, 10.6), (-1.2, 10.6), (-3.2, 9.4), (-4.6, 7)], 11.5, 13.4, "y", 0))
    for s in (-1, 1):
        p(N, bloc(*sorted((s * 3.4, s * 4.6)), 13, 22, 0, 1.7, 0.15))
        p(O, bloc(*sorted((s * 6.3, s * 6.9)), 14.4, 16.4, 1.6, 6.8, 0.08))
    p(K, *[bloc(x - 0.22, x + 0.22, 14.3, 14.8, 1.2, 9.6, 0.05) for x in (-2.7, 0, 2.7)])
    p(N, bloc(-4.4, 4.4, 14.2, 14.9, 6.2, 6.8, 0.05))
    # Fentes de chaleur dans la cuve.
    for i in range(8):
        a = (i + 0.5) * TAU / 8
        p.luit(tourne(bloc(-0.35, 0.35, 12.4, 13.35, 38.6, 44.2, 0), a))
        p(N, *[tourne(bloc(*sorted((s * 0.4, s * 0.95)), 12, 13.75, 38, 44.8, 0.08), a) for s in (-1, 1)])
    # Passerelles.
    for z, r in ((36.6, 13.8), (60.6, 9.6)):
        p(N, rond([(z, r - 0.4), (z, r + 3.4), (z + 0.5, r + 3.4), (z + 0.5, r - 0.4)], 32))
        p(S, tore(r + 3.2, 0.14, 24, 4, z + 2.2), tore(r + 3.2, 0.14, 24, 4, z + 3.5), *tour_de(bloc(-0.14, 0.14, r + 3.06, r + 3.34, z + 0.4, z + 3.6, 0), 16))
        p(O, *tour_de(prisme([(r - 0.6, z - 3.2), (r + 0.2, z - 3.2), (r + 3.0, z), (r - 0.6, z)], -0.25, 0.25, bis=0.05), 8, 0.2))
    # Gueulard : quatre conduites montent et se rejoignent.
    p(C, rond([(61.6, 8.4), (62, 8.9), (66, 6), (66.6, 5.2)], 28))
    for i in range(4):
        a = (i + 0.5) * TAU / 4
        p(S, tourne(cable([(0, 6.4, 63.6), (0, 8.6, 67), (0, 8.4, 73), (0, 4.4, 78), (0, 0.4, 79.5)], 1.35, 10, 6), a))
        p(N, tourne(va(rond([(-0.35, 1.7), (0.35, 1.7)], 12, "z"), 0, 8.55, 70), a))
    p(N, rond([(66, 4.4), (74, 3.4), (74.6, 2.6)], 20))
    p(C, rond([(77.4, 1.6), (77.8, 2.6), (81, 2.4), (82, 1.2)], 16))
    p(O, anneau(78.6, 2.5, 0.35, 0.7, 16))
    return p


def poche():
    """Poche de coulée au bout de son palonnier : cuve de rayon 7, 28 de haut, le bec de coulée dessous."""
    p = Piece()
    p(C, rond([(2.2, 5.4), (2.6, 6.1), (7.2, 6.55), (7.6, 6.3)], 32), rond([(8.4, 6.3), (8.8, 6.8), (13.8, 7.3), (14.2, 7)], 32))
    p(N, rond([(1.6, 4.4), (2.4, 5.8)], 28), rond([(7.4, 6.2), (8.6, 6.3)], 32), rond([(14, 7.1), (14.2, 7.7), (15.6, 7.9), (15.8, 7.4), (15.8, 6.5), (13.6, 6.3)], 32))
    p(O, anneau(10.9, 6.95, 0.35, 0.8), anneau(3.6, 6.15, 0.35, 0.7))
    p.luit(rond([(14.4, 6.45), (14.5, 0.1)], 28), rond([(7.75, 6.3), (7.8, 6.55), (8.25, 6.58), (8.3, 6.3)], 32))
    # Busette.
    p(N, rond([(0, 1.5), (0.3, 1.9), (1.4, 2.1), (1.8, 2.8)], 16), bloc(-3.4, 3.4, -1.6, 1.6, 1.1, 1.8, 0.1))
    p.luit(rond([(-0.05, 1.1), (0.2, 1.1)], 14))
    p(S, *tour_de(rond([(1.2, 0.32), (4.4, 0.32)], 8, "x", (0, 0, 1.4)), 2))
    p(C, *tour_de(prisme([(6.0, 3.0), (7.4, 4.6), (7.9, 13.6), (6.6, 13.6)], -0.5, 0.5, bis=0.08), 8, math.pi / 8))
    # Tourillons, crochets et palonnier.
    for s in (-1, 1):
        p(N, bloc(*sorted((s * 6.4, s * 8.0)), -2, 2, 8.6, 12.8, 0.2))
        p(S, rond([(s * 7.6, 1.15), (s * 10.6, 1.15)][::s], 16, "x", (0, 0, 10.8)), rond([(s * 10.4, 1.6), (s * 10.9, 1.6)][::s], 16, "x", (0, 0, 10.8)))
        p(C, prisme([(-0.95, 13), (0.95, 13), (1.1, 25), (-1.1, 25)], *sorted((s * 8.6, s * 9.8)), bis=0.12))
        p(O, prisme([(0.9, 13.4), (2.3, 12), (2.4, 9.6), (1.3, 9.2), (1.15, 11.2), (-0.9, 13.4)], *sorted((s * 8.5, s * 9.9)), bis=0.1),
          prisme([(1.6, 9.5), (0.8, 8.4), (-1.2, 8.4), (-2.5, 9.8), (-2.7, 11.8), (-1.3, 10.4), (-0.6, 9.65), (0.7, 9.65)], *sorted((s * 8.5, s * 9.9)), bis=0.0))
        p(H, bloc(*sorted((s * 8.45, s * 9.95)), -1.2, 1.2, 20.6, 22.6, 0.06))
    p(C, prisme([(-11.4, 24.6), (11.4, 24.6), (11.4, 26.4), (7, 28.2), (-7, 28.2), (-11.4, 26.4)], -1.6, 1.6, "y", 0.2))
    p(N, bloc(-6, 6, -1.9, 1.9, 25.2, 27.2, 0.15), *[rond([(-1.3, 2.1), (1.3, 2.1)], 18, "y", (x, 0, 29)) for x in (-3.6, 3.6)])
    p(S, *[rond([(-1.5, 1.2), (1.5, 1.2)], 12, "y", (x, 0, 29)) for x in (-3.6, 3.6)])
    p(H, bloc(-3, 3, 1.55, 1.95, 25.6, 26.8, 0.04), bloc(-3, 3, -1.95, -1.55, 25.6, 26.8, 0.04))
    return p


def rouage():
    """Engrenage géant, debout, centré : rayon 10 au bout des seize dents, 3 d'épaisseur."""
    p = Piece()
    p(S, couronne([(-1.2, 7.0), (-1.4, 7.3), (-1.4, 8.5), (-1.2, 8.8), (1.2, 8.8), (1.4, 8.5), (1.4, 7.3), (1.2, 7.0)], 48, "y"))
    dent = [(-1.15, 8.6), (1.15, 8.6), (0.62, 10), (-0.62, 10)]
    p(S, *[tourne(prisme(dent, -1.2, 1.2, "y", 0.1), i * TAU / 16, "y") for i in range(16)])
    p(C, *[tourne(prisme([(-1.35, 2.2), (1.35, 2.2), (0.85, 7.3), (-0.85, 7.3)], -0.8, 0.8, "y", 0.15), i * TAU / 6, "y") for i in range(6)])
    p(N, *[tourne(prisme([(-0.7, 3.2), (0.7, 3.2), (0.4, 6.4), (-0.4, 6.4)], -1.0, 1.0, "y", 0.08), i * TAU / 6, "y") for i in range(6)])
    p(N, rond([(-1.7, 1.9), (-1.6, 2.7), (1.6, 2.7), (1.7, 1.9)], 24, "y"))
    p(O, couronne([(-1.5, 7.55), (-1.5, 8.2), (1.5, 8.2), (1.5, 7.55)], 48, "y"))
    p(S, rond([(-2.1, 1.1), (-2.0, 1.4), (2.0, 1.4), (2.1, 1.1)], 16, "y"))
    p.luit(couronne([(-1.78, 1.95), (-1.78, 2.25), (1.78, 2.25), (1.78, 1.95)], 24, "y"))
    return p


def lingots():
    """Pile de lingots géants : 12 de large, 11 de profondeur, 7,2 de haut ; celui du dessus sort du moule."""
    p = Piece()
    def lingot(y, z, l=10.6):
        return va(prisme([(-1.75, 0), (1.75, 0), (1.35, 3.1), (-1.35, 3.1)], -l / 2, l / 2, bis=0.28), 0, y, z)

    for i in (-1, 0, 1):
        p((S, N, S)[i + 1], lingot(i * 3.7, 0.5))
        p(N, bloc(-5.6, 5.6, i * 3.7 - 0.5, i * 3.7 + 0.5, 0, 0.5, 0.05))
    p(N, bloc(-4.6, -3.4, -5.5, 5.5, 3.6, 4.1, 0.08), bloc(3.4, 4.6, -5.5, 5.5, 3.6, 4.1, 0.08))
    p(S, lingot(-3.6, 4.1, 10.2), lingot(3.6, 4.1, 10.2))
    p.luit(lingot(0, 4.1, 9.8))
    p(N, *[prisme([(-2.0, 4.0), (2.0, 4.0), (1.62, 7.3), (-1.62, 7.3)], *sorted((s * 4.7, s * 5.3)), bis=0.1) for s in (-1, 1)])
    p(H, *[bloc(*sorted((s * 5.28, s * 5.42)), -1.1, 1.1, 4.7, 6.2, 0.02) for s in (-1, 1)])
    return p


def cowper():
    """Réchauffeur d'air : tour de rayon 6, 54 de haut, coiffée d'un dôme."""
    p = Piece()
    p(N, rond([(0, 6.7), (1, 6.7), (1.6, 6)], 28))
    p(C, rond([(1.4, 5.4), (1.8, 5.8), (14.6, 5.8), (15, 5.4)], 28), rond([(16, 5.4), (16.4, 5.8), (29.6, 5.8), (30, 5.4)], 28), rond([(31, 5.4), (31.4, 5.8), (42.6, 5.8), (43, 5.4)], 28))
    p(N, rond([(14.8, 5.3), (45, 5.3)], 28))
    p(C, rond([(43.8, 5.6), (44.2, 6.6), (47, 6.6), (50, 5.4), (52.2, 3.4), (53, 1.6)], 28))
    p(S, anneau(43.2, 5.4, 1.0, 0.8, 28), anneau(15.1, 5.3, 0.9, 0.7, 28))
    p(O, anneau(30.1, 5.3, 0.9, 0.7, 28), anneau(8, 5.75, 0.25, 0.9, 28))
    p(N, rond([(52.6, 1.8), (54, 1.8), (54.2, 1.2)], 14))
    p.luit(rond([(15.85, 5.35), (15.9, 5.6), (16.15, 5.6), (16.2, 5.35)], 28))
    p(H, anneau(2, 5.75, 0.12, 1.2, 28))
    # Porte de visite, échelle, conduite.
    p(N, rond([(5.2, 2.3), (6.4, 2.3), (6.6, 1.9)], 18, "y", (0, 0, 5.4)))
    p.luit(rond([(6.5, 1.2), (6.7, 1.2)], 14, "y", (0, 0, 5.4)))
    p(S, *[tourne(m, 0.4, "y", (0, 0, 5.4)) for m in boulons([(2.05 * math.cos(k * TAU / 8), 6.45, 5.4 + 2.05 * math.sin(k * TAU / 8)) for k in range(8)], 0.24)])
    e = [bloc(*sorted((s * 0.75, s * 0.95)), 6.3, 6.6, 9.5, 44, 0) for s in (-1, 1)] + [bloc(-0.8, 0.8, 6.38, 6.54, z, z + 0.2, 0) for z in np.arange(10.4, 43.5, 1.5)]
    p(S, *[tourne(m, math.pi / 2) for m in e])
    p(S, tourne(cable([(0, 5.4, 3.4), (0, 8.2, 4.4), (0, 8.4, 9), (0, 8.4, 36), (0, 8, 40), (0, 5, 41.4)], 1.1, 10, 5), -math.pi / 2))
    p(N, *[tourne(rond([(z, 1.5), (z + 0.7, 1.5)], 12, "z", (0, 8.4, 0)), -math.pi / 2) for z in (11, 22, 33)])
    return p


def pilon():
    """Marteau-pilon : portique de 34 de haut, 20 de large ; la masse est à part (Masse)."""
    p = Piece()
    p(N, bloc(-10.4, 10.4, -5, 5, 0, 1.4, 0.2))
    p(H, bloc(-10.5, 10.5, 4.7, 5.1, 0.35, 1.05, 0.03), bloc(-10.5, 10.5, -5.1, -4.7, 0.35, 1.05, 0.03))
    for s in (-1, 1):
        jambe = [(s * 10, 1.2), (s * 5.6, 1.2), (s * 5.4, 7), (s * 4.7, 13), (s * 4.5, 24), (s * 7.6, 25.5), (s * 8.8, 14), (s * 10, 5)]
        p(C, prisme(jambe[::s], -2.6, 2.6, "y", 0.3))
        p(N, prisme([(s * 8.6, 3), (s * 6.8, 3), (s * 6.2, 12), (s * 5.9, 21), (s * 7, 21), (s * 7.8, 12)][::s], -3, 3, "y", 0.12))
        p(S, bloc(*sorted((s * 3.9, s * 4.7)), -1.4, 1.4, 8.4, 25, 0.12))
        p(O, bloc(*sorted((s * 9.2, s * 10.2)), -2.9, 2.9, 5.6, 7, 0.12))
        p(S, *boulons([(s * 9.1, 2.6, 2.4), (s * 6.6, 2.6, 2.4), (s * 8.2, 2.6, 13), (s * 6, 2.6, 23)], 0.34))
    # Enclume et chabotte.
    p(N, prisme([(-4.4, 1.2), (4.4, 1.2), (3.2, 3.4), (3.2, 5), (-3.2, 5), (-3.2, 3.4)], -3.6, 3.6, "y", 0.2))
    p(S, bloc(-3.6, 3.6, -3.2, 3.2, 5, 6.2, 0.2))
    # Tête : chapeau, vérin et conduites de vapeur.
    p(C, prisme([(-9, 24), (9, 24), (9.4, 26), (7.4, 29.4), (-7.4, 29.4), (-9.4, 26)], -3.4, 3.4, "y", 0.3))
    p(N, bloc(-6.4, 6.4, -3.8, 3.8, 25.2, 27.4, 0.15))
    p.luit(*[bloc(-4.6, 4.6, *sorted((s * 3.75, s * 3.92)), 26, 26.6, 0) for s in (-1, 1)])
    p(C, rond([(28.8, 3), (29.2, 3.5), (33, 3.5), (33.6, 2.9)], 24))
    p(O, anneau(30.6, 3.45, 0.3, 0.8, 24))
    p(N, rond([(33.4, 2.4), (34.4, 2.4), (34.6, 1.8)], 18))
    for s in (-1, 1):
        q = [(1.6 * s, 0, 33.6), (5.4 * s, 0, 34), (8.4 * s, 0, 31), (9.6 * s, 0, 27), (10.4 * s, 0, 18), (10.2 * s, 0, 6)]
        p(S, cable(q, 0.55, 8, 6))
    return p


def masse():
    """La masse du marteau-pilon : 6 de haut, sa tige de 14 au-dessus. Posée en 0 quand elle touche l'enclume."""
    p = Piece()
    p(S, bloc(-3.3, 3.3, -2.9, 2.9, 0, 1.6, 0.2))
    p(N, bloc(-3.8, 3.8, -2.4, 2.4, 1.5, 6, 0.25))
    p(H, bloc(-2.4, 2.4, 2.3, 2.55, 2.4, 4.8, 0.04), bloc(-2.4, 2.4, -2.55, -2.3, 2.4, 4.8, 0.04))
    p(S, rond([(5.8, 1.7), (6.4, 1.3), (20, 1.3)], 18))
    return p


def moule():
    """Le moule d'un robot : disque de rayon 24, 2,4 de haut, huit pattes creusées pleines de métal ; au centre, la cuve (rayon 6, 7,4 de haut)."""
    p = Piece()
    p(N, rond([(0, 24), (1.4, 24), (2.1, 23.2), (2.1, 0.5)], 64))
    p(C, couronne([(0.2, 22.2), (0.2, 24.2), (1.5, 24.2), (2.4, 23.0), (2.4, 21.4), (1.9, 21.2)], 64, "z"))
    p(H, *tour_de(prisme([(23.05, 2.3), (24.25, 1.4), (24.34, 1.5), (23.1, 2.42)], -2.2, 2.2, bis=0), 8, TAU / 16))
    # Secteurs entre les pattes.
    pattes = [math.radians(a) for a in (28, 62, 98, 138)]
    angles = sorted(pattes + [-a for a in pattes])
    bords = angles + [angles[0] + TAU]
    for i, a in enumerate(angles):
        b = bords[i + 1]
        w = 1.75
        pts = []
        for r, sens in ((7.6, 0), (20.6, 0)):
            d0, d1 = math.asin(w / r), math.asin(w / r)
            n = 2 if r < 10 else 4
            arc = [(r, a + d0 + (b - a - d0 - d1) * k / n) for k in range(n + 1)]
            pts += arc if r < 10 else arc[::-1]
        contour = [(r * math.sin(t), r * math.cos(t)) for r, t in pts]
        p(C if i % 2 else N, prisme(contour, 1.9, 2.4, "z", 0.1))
    # Le métal : le corps du robot et ses huit pattes, genoux compris.
    p.luit(rond([(2.0, 7.8), (2.22, 7.7), (2.22, 6)], 32))
    for a in angles:
        p.luit(tourne(prisme([(-1.5, 7), (1.5, 7), (1.6, 13), (1.1, 13.6), (1.5, 14.4), (1.0, 19.4), (0, 21.2), (-1.0, 19.4), (-1.5, 14.4), (-1.1, 13.6), (-1.6, 13)], 2.0, 2.24, "z", 0), -a))
        p(S, tourne(bloc(-2.2, 2.2, 13.2, 14, 2.1, 2.5, 0.06), -a))
    # La cuve qui reçoit la coulée.
    p(C, rond([(1.8, 6.4), (2.4, 6.7), (4.8, 6), (6.4, 6)], 28), *tour_de(prisme([(5.4, 2.2), (7.6, 2.2), (7.2, 3.4), (6.5, 6.6), (5.4, 6.6)], -0.8, 0.8, bis=0.1), 8, TAU / 16))
    p(N, rond([(6.2, 5.9), (6.4, 6.5), (7.2, 6.6), (7.4, 6.2), (7.4, 5.1), (6.0, 4.9)], 28))
    p(O, anneau(4.6, 5.95, 0.3, 0.6, 28))
    p.luit(rond([(6.5, 5.2), (6.6, 0.1)], 24), *tour_de(bloc(-0.5, 0.5, 6.0, 6.5, 2.6, 4.2, 0), 8))
    return p


def conduit():
    """Grosse conduite, rayon 2,4, 32 de long, ses brides et ses colliers. Centrée."""
    p = Piece()
    p(C, rond([(-15.6, 2.3), (-15.4, 2.4), (-0.6, 2.4), (-0.4, 2.3)], 20, "x"), rond([(0.4, 2.3), (0.6, 2.4), (15.4, 2.4), (15.6, 2.3)], 20, "x"))
    p(N, rond([(-16, 2.2), (16, 2.2)], 20, "x"))
    for x in (-15.7, 0, 15.7):
        p(S, rond([(x - 0.6, 2.4), (x - 0.55, 3.0), (x + 0.55, 3.0), (x + 0.6, 2.4)], 20, "x"))
    for x in (-8, 8):
        p(N, rond([(x - 0.4, 2.3), (x - 0.35, 2.6), (x + 0.35, 2.6), (x + 0.4, 2.3)], 20, "x"), bloc(x - 0.6, x + 0.6, -4, -2, -0.6, 0.6, 0.08))
        p(O, rond([(x + 1.6, 2.38), (x + 1.65, 2.5), (x + 2.9, 2.5), (x + 2.95, 2.38)], 20, "x"))
    p(O, rond([(2.2, 0.5), (3.8, 0.5)], 8, "z", (4, 0, 0)), couronne([(3.7, 1.0), (3.7, 1.35), (4.0, 1.35), (4.0, 1.0)], 16, "z", (4, 0, 0)), bloc(2.8, 5.2, -0.12, 0.12, 3.75, 3.95, 0), bloc(3.88, 4.12, -1.2, 1.2, 3.75, 3.95, 0))
    return p


def arcade():
    """Travée de mur, 32 de large, 24 de haut : deux gros piliers, une verrière rougeoyante, un soubassement blindé."""
    p = Piece()
    p(N, bloc(-16, 16, -1.6, 0.2, 0, 23.4, 0.05))
    # Soubassement.
    pied = [(-0.4, 0), (2.2, 0), (2.2, 1.8), (1.7, 4.6), (0.8, 5.6), (-0.4, 5.6)]
    for x in (-6.35, 0, 6.35):
        p(C, prisme(pied, x - 3.0, x + 3.0, bis=0.18))
        p(H if x == 0 else O, prisme([(2.05, 2.1), (2.35, 2.1), (1.98, 4.1), (1.66, 4.1)], x - 2.3, x + 2.3, bis=0.03))
    # Verrière : vitres en feu derrière des montants.
    arc = [(-8.8, 7), (8.8, 7), (8.8, 14.2), (7.4, 17.4), (4.4, 19.6), (0, 20.4), (-4.4, 19.6), (-7.4, 17.4), (-8.8, 14.2)]
    p.luit(prisme(arc, 0.15, 0.32, "y", 0))
    p(N, *[bloc(x - 0.24, x + 0.24, 0.2, 0.85, 6.8, h, 0.05) for x, h in ((-6.6, 18.2), (-3.3, 20), (0, 20.6), (3.3, 20), (6.6, 18.2))],
      *[bloc(-8.8, 8.8, 0.2, 0.75, z - 0.2, z + 0.2, 0.05) for z in (10, 13.2, 16.4)])
    tour_ = [(9.9, 6.6), (9.9, 14.6), (8.2, 18.3), (4.9, 20.7), (0, 21.7), (-4.9, 20.7), (-8.2, 18.3), (-9.9, 14.6), (-9.9, 6.6)]
    dedans = [(8.7, 6.6), (8.7, 14.1), (7.3, 17.3), (4.3, 19.5), (0, 20.3), (-4.3, 19.5), (-7.3, 17.3), (-8.7, 14.1), (-8.7, 6.6)]
    for i in range(8):
        p(C if i % 2 == 0 else S, prisme([tour_[i], tour_[i + 1], dedans[i + 1], dedans[i]], -0.2, 1.35 if i % 2 == 0 else 1.2, "y", 0.1))
    p(C, prisme([(-0.4, 5.8), (1.5, 5.8), (1.5, 6.5), (1.1, 6.9), (-0.4, 6.9)], -9.9, 9.9, bis=0.1))
    # Piliers à cheval sur deux travées voisines.
    for s in (-1, 1):
        x0, x1 = sorted((s * 11.2, s * 15.95))
        p(C, prisme([(-0.4, 0), (3.2, 0), (3.2, 2.6), (2.5, 6.2), (2.2, 6.6), (-0.4, 6.6)], x0, x1, bis=0.2),
          prisme([(-0.4, 7.4), (2.1, 7.4), (2.1, 19), (3.3, 21.6), (3.3, 23.2), (-0.4, 23.2)], x0 + 0.4, x1 - 0.0, bis=0.2))
        p(N, bloc(x0 + 0.6, x1 - 0.2, -0.4, 1.7, 6.4, 7.6, 0.08), bloc(x0 + 1.4, x1 - 1.4, 1.9, 2.4, 9, 18.4, 0.1))
        p.luit(bloc(x0 + 2.05, x1 - 2.05, 2.3, 2.5, 9.6, 17.8, 0))
        p(O, prisme([(3.05, 3.0), (3.35, 3.0), (2.75, 5.8), (2.42, 5.8)], x0 + 1, x1 - 1, bis=0.03))
        p(S, *boulons([(x, 2.1, z) for x in (x0 + 0.95, x1 - 0.95) for z in (8.4, 13.4, 18.4)], 0.28))
    p(C, prisme([(-1.6, 21.9), (1.2, 21.9), (1.7, 22.6), (1.7, 23.6), (1.2, 24), (-1.6, 24)], -11.3, 11.3, bis=0.15))
    p(N, bloc(-16, 16, -1.6, 0.6, 23.2, 24, 0.05))
    return p


def poutre():
    """Poutre treillis, 32 de long, 6 de haut, 3 de large. Centrée, le long de X."""
    p = Piece()
    for y in (-1.2, 1.2):
        p(N, bloc(-16, 16, y - 0.45, y + 0.45, 2.2, 3, 0.05), bloc(-16, 16, y - 0.45, y + 0.45, -3, -2.2, 0.05))
        for i in range(4):
            x = -16 + i * 8
            for a, b in ((-2.6, 2.6), (2.6, -2.6)):
                m = bloc(-0.28, 0.28, y - 0.2, y + 0.2, 0, math.hypot(4, 5.2), 0)
                x0 = x if a < 0 else x + 4
                p(S, va(tourne(m, math.atan2(4, b - a) if b > a else math.pi - math.atan2(4, 5.2), "y"), x0, 0, a))
            p(C, bloc(x + 3.3, x + 4.7, y - 0.5, y + 0.5, 1.8, 3.2, 0.06), bloc(x - 0.0, x + 0.8, y - 0.5, y + 0.5, -3.2, -1.8, 0.06))
    p(N, *[bloc(x - 0.3, x + 0.3, -1.2, 1.2, z - 0.25, z + 0.25, 0) for x in (-15.7, -8, 0, 8, 15.7) for z in (-2.6, 2.6)])
    p(H, bloc(-1.8, 1.8, 1.62, 1.72, -3.0, -2.2, 0), bloc(-1.8, 1.8, -1.72, -1.62, -3.0, -2.2, 0))
    return p


def chaine():
    """Chaîne et son crochet, 26 de haut, pendue : le haut en 26."""
    p = Piece()
    for i in range(12):
        m = couronne([(0.26 * math.sin(TAU * k / 6), 0.72 + 0.26 * math.cos(TAU * k / 6)) for k in range(6)], 10, "y")
        m = (np.asarray(m[0]) * (1, 1, 1.55), m[1])
        p(S if i % 2 else N, va(tourne(m, (i % 2) * math.pi / 2), 0, 0, 6.4 + i * 1.72))
    p(O, bloc(-0.9, 0.9, -0.7, 0.7, 3.6, 5.6, 0.15))
    p(S, cable([(0, 0, 3.8), (0, 0, 2.7), (0.9, 0, 2.0), (1.1, 0, 0.9), (0.2, 0, 0.1), (-1.0, 0, 0.5), (-1.3, 0, 1.5)], 0.36, 8, 5))
    return p


PIECES = (("Fourneau", fourneau), ("Poche", poche), ("Rouage", rouage), ("Lingots", lingots), ("Cowper", cowper), ("Pilon", pilon), ("Masse", masse),
          ("Moule", moule), ("Conduit", conduit), ("Arcade", arcade), ("Poutre", poutre), ("Chaine", chaine))

if __name__ == "__main__":
    main("Forge", PIECES, pas=60.0, plaque=2.0, suie=0.55, haut=24)
