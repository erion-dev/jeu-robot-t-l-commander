"""Décor des cartes, modélisé par calcul dans le style du robot : blindage gris acier, mécanique noire, orange, lumières.

  python3 tools/modeles/decor.py                      écrit assets/models/Decor.glb, sa fiche src/shared/Cartes/DecorFiche.luau
                                                      et assets/textures/Decor_Tout_*
  python3 tools/modeles/decor.py --formes image.png   image des formes seules, sans rien écrire (rapide ; suivi de noms : ceux-là seulement)
Puis python3 tools/envoyer_modele.py Decor.

Chaque pièce : un corps texturé et une lumière. Repère Blender : Z en haut, posé en Z = 0, l'avant vers +Y.
Dans Roblox (x, y, z) = Blender (x, z, -y) : l'avant regarde donc vers -Z, comme un LookVector.
"""
import math, os, sys
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

import arachnide as A
import peinture as P
from armes import biseauter, cable
from canon import tour

ROOT = A.ROOT
# Matière de chaque face : coque peinte, mécanique noire, orange, rayures de danger, acier nu, caoutchouc, roche, vivant (corail, algue).
C, N, O, H, S, K, R, V = range(8)
G, W, T = 8, 9, 10  # glace, neige, carrelage
F, L = 11, 12  # feuille d'or froissée, cellules solaires (peintes par lune.py)


# ---- Formes : (sommets, faces)

def bloc(x0, x1, y0, y1, z0, z1, b=0.12):
    v = [(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    return biseauter((v, [[3, 2, 1, 0], [4, 5, 6, 7]] + [[i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4] for i in range(4)]), b, 1)


def prisme(contour, a, b, axe="x", bis=0.12):
    """Contour extrudé de a à b : (y, z) le long de X, (x, z) le long de Y, (x, y) le long de Z."""
    place = {"x": lambda p, t: (t, p[0], p[1]), "y": lambda p, t: (p[0], t, p[1]), "z": lambda p, t: (p[0], p[1], t)}[axe]
    n = len(contour)
    v = [place(p, t) for t in (a, b) for p in contour]
    return biseauter((v, [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, (i + 1) % n + n, i + n] for i in range(n)]), bis, 1)


def rond(profil, n=20, axe="z", place=(0, 0, 0)):
    """Révolution : profil [(position sur l'axe, rayon)]."""
    v, f = tour(profil, n, "z")
    if axe == "x":
        v = v[:, [2, 0, 1]]
    elif axe == "y":
        v = v[:, [1, 2, 0]]
    return v + np.array(place), f


def couronne(profil, n=28, axe="y", place=(0, 0, 0)):
    """Anneau creux : profil fermé [(position sur l'axe, rayon)]."""
    k = len(profil)
    v = np.array([(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), t) for t, r in profil for i in range(n)])
    f = [[j * n + i, j * n + (i + 1) % n, (j + 1) % k * n + (i + 1) % n, (j + 1) % k * n + i] for j in range(k) for i in range(n)]
    if axe == "y":
        v = v[:, [1, 2, 0]]
    return v + np.array(place), f


def tourne(m, angle, axe="z", autour=(0, 0, 0)):
    c, s = math.cos(angle), math.sin(angle)
    r = {"z": [[c, -s, 0], [s, c, 0], [0, 0, 1]], "x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]]}[axe]
    o = np.array(autour, float)
    return (np.asarray(m[0]) - o) @ np.array(r).T + o, m[1]


def va(m, x=0, y=0, z=0):
    return np.asarray(m[0]) + (x, y, z), m[1]


def miroir(m, axe=0):
    v = np.array(m[0], float)
    v[:, axe] *= -1
    return v, [list(f)[::-1] for f in m[1]]


def boulons(places, r=0.16, axe="y", sens=1):
    """Têtes de vis à six pans, sorties vers `axe`."""
    return [rond([(-0.05 * sens, r * 1.4), (0.05 * sens, r * 1.4), (0.07 * sens, r), (0.16 * sens, r * 0.8)][::sens], 6, axe, p) for p in places]


class Piece:
    def __init__(self):
        self.corps, self.lumiere = [], []

    def __call__(self, classe, *formes):
        self.corps += [(classe, m) for m in formes]

    def luit(self, *formes):
        self.lumiere += formes


# ---- Pièces

def mur():
    """Module de mur d'enceinte, 16 de large, 12 de haut."""
    p = Piece()
    p(N, bloc(-8, 8, -1.2, 0.2, 0, 11.6, 0.05))
    pied = [(-0.4, 0), (1.5, 0), (1.5, 1.2), (1.2, 3.0), (0.55, 3.7), (-0.4, 3.7)]
    haut = [(-0.4, 4.1), (0.55, 4.1), (0.75, 4.6), (0.75, 8.4), (0.5, 8.9), (-0.4, 8.9)]
    tete = [(-1.3, 9.9), (0.5, 9.9), (1.15, 10.5), (1.15, 11.5), (0.8, 12), (-1.3, 12)]
    for i in (-1, 0, 1):
        x = i * 5.3
        p(C, prisme(pied, x - 2.35, x + 2.35), prisme(haut, x - 2.35, x + 2.35))
        p(H if i == 0 else O, prisme([(1.42, 1.5), (1.62, 1.5), (1.38, 2.6), (1.16, 2.6)], x - 1.7, x + 1.7, bis=0.03))
        p(N, bloc(x - 1.5, x + 1.5, 0.6, 0.95, 5.3, 6.4, 0.08), *[bloc(x - 1.2, x + 1.2, 0.8, 1.02, 5.5 + 0.28 * k, 5.64 + 0.28 * k, 0) for k in range(3)])
        p(S, *boulons([(x + s * 1.95, 0.72, z) for s in (-1, 1) for z in (4.9, 8.1)]))
    for x in (-7.95, -2.65, 2.65, 7.95):
        p(N, bloc(x - 0.28, x + 0.28, -0.4, 1.0, 0, 10, 0.08))
    p(C, prisme(tete, -7.95, 7.95))
    p(N, bloc(-7.9, 7.9, -0.3, 0.3, 8.9, 9.95, 0))
    p.luit(bloc(-7.7, 7.7, 0.25, 0.42, 9.2, 9.6, 0))
    return p


def pilier():
    """Pylône blindé, 20 de haut."""
    p = Piece()
    p(N, rond([(0, 2.6), (0.5, 2.6), (0.9, 1.5), (17.6, 1.15), (18.4, 1.7), (19.4, 1.7), (20, 1.1)], 8))
    p(S, rond([(6.9, 1.6), (7.0, 1.75), (7.5, 1.75), (7.6, 1.6)], 16), rond([(13.2, 1.45), (13.3, 1.6), (13.8, 1.6), (13.9, 1.45)], 16))
    pied = [(1.2, 0), (3.1, 0), (3.1, 1.0), (2.4, 3.2), (2.0, 6.4), (1.3, 6.4)]
    milieu = [(1.25, 7.9), (1.95, 7.9), (1.85, 12.9), (1.2, 12.9)]
    haut = [(1.15, 14.2), (1.75, 14.2), (2.3, 16.6), (2.3, 18.6), (1.6, 19.4), (1.15, 19.4)]
    for k in range(4):
        a = k * math.pi / 2
        p(C, *[tourne(prisme(c, -l, l), a) for c, l in ((pied, 1.25), (milieu, 0.95), (haut, 1.0))])
        p(H if k % 2 == 0 else O, tourne(prisme([(3.0, 1.1), (3.2, 1.0), (2.72, 2.7), (2.48, 2.8)], -0.9, 0.9, bis=0.03), a))
        p.luit(tourne(prisme([(1.9, 8.6), (2.0, 8.6), (1.92, 12.2), (1.8, 12.2)], -0.16, 0.16, bis=0), a),
               tourne(bloc(-0.55, 0.55, 2.2, 2.4, 17.2, 18.1, 0), a))
        p(N, tourne(cable([(1.35, 1.35, 0.6), (1.25, 1.25, 7), (1.3, 1.3, 13), (1.2, 1.2, 18)], 0.16, 6, 3), a))
    return p


def porte():
    """Portail du hangar : passage de 14 de large et 15 de haut."""
    p = Piece()
    cote = [(7.6, 0), (13.5, 0), (13.5, 2.2), (12.3, 5), (12.0, 10.5), (13.6, 14.2), (12.8, 19.6), (11.4, 21.6), (10.9, 17.4), (8.6, 15.8), (7.6, 13.2)]
    noyau = [(7.1, 0), (12.6, 0), (11.4, 6), (11.4, 14.6), (9.4, 18.2), (-9.4, 18.2), (-11.4, 14.6), (-11.4, 6), (-12.6, 0), (-7.1, 0),
             (-7.1, 13.4), (-5.4, 15.1), (5.4, 15.1), (7.1, 13.4)]
    p(N, prisme(noyau, -1.5, 1.5, "y", 0.08))
    for s in (-1, 1):
        q = [(x * s, z) for x, z in cote]
        q = q if s > 0 else q[::-1]
        p(C, prisme(q, -2.2, 2.2, "y", 0.22))
        p(H, bloc(*sorted((s * 8.2, s * 12.7)), -2.42, 2.42, 0.6, 2.0, 0.05))
        p(O, bloc(*sorted((s * 8.4, s * 11.6)), -2.38, 2.38, 11.2, 11.9, 0.05))
        p(N, *[bloc(*sorted((s * 8.8, s * 11.3)), -2.4, 2.4, 5.6 + 0.8 * k, 6.05 + 0.8 * k, 0.04) for k in range(5)])
        for y in (-1, 1):
            p(S, *boulons([(s * x, y * 2.2, z) for x, z in ((8.2, 3), (12.2, 3), (8.2, 12.8), (12.3, 13.2))], 0.24, "y", y))
            p(N, cable([(s * 13.2, y * 1.3, 0.6), (s * 13.4, y * 1.5, 6), (s * 12.9, y * 1.4, 11), (s * 12.6, y * 1.2, 14)], 0.3, 7, 4))
    # Linteau : la tête du robot, un disque blindé et son œil.
    p(C, prisme([(-8.2, 16.0), (8.2, 16.0), (9.8, 17.8), (8.4, 19.4), (-8.4, 19.4), (-9.8, 17.8)], -1.95, 1.95, "y", 0.2))
    for y in (-1, 1):
        p(C, rond([(1.6 * y, 3.7), (2.3 * y, 3.7), (2.9 * y, 3.1), (2.9 * y, 2.3)][::y], 24, "y", (0, 0, 18.6)))
        p(N, rond([(2.3 * y, 2.4), (2.75 * y, 2.4), (2.6 * y, 1.8)][::y], 24, "y", (0, 0, 18.6)))
        p(O, rond([(2.86 * y, 2.95), (2.98 * y, 2.9), (2.98 * y, 2.55), (2.86 * y, 2.5)][::y], 24, "y", (0, 0, 18.6)))
        p(S, *boulons([(3.4 * math.cos(a), y * 2.3, 18.6 + 3.4 * math.sin(a)) for a in np.arange(12) * math.pi / 6], 0.16, "y", y))
        p.luit(rond([(2.5 * y, 1.55), (3.05 * y, 1.3), (3.15 * y, 0.7)][::y], 20, "y", (0, 0, 18.6)))
        cadre = [(6.95, 0), (7.3, 0), (7.3, 13.3), (5.5, 15.3), (-5.5, 15.3), (-7.3, 13.3), (-7.3, 0), (-6.95, 0), (-6.95, 13.2), (-5.35, 14.95), (5.35, 14.95), (6.95, 13.2)]
        p.luit(prisme(cadre, *sorted((y * 1.5, y * 1.72)), "y", 0))
    p(N, rond([(-1.6, 3.6), (1.6, 3.6)], 24, "y", (0, 0, 18.6)))
    return p


def caisse():
    """Caisse blindée, 5 de côté."""
    p = Piece()
    p(N, bloc(-2.3, 2.3, -2.3, 2.3, 0.15, 4.85, 0.1))
    for x in (-1, 1):
        for y in (-1, 1):
            for z0, z1 in ((0, 1.5), (3.5, 5)):
                p(C, bloc(*sorted((x * 1.2, x * 2.5)), *sorted((y * 1.2, y * 2.5)), z0, z1, 0.16))
    for k in range(4):
        a = k * math.pi / 2
        p(C, tourne(bloc(-1.7, 1.7, 2.2, 2.42, 1.0, 4.0, 0.12), a))
        p(O if k % 2 else H, tourne(bloc(-1.25, 1.25, 2.38, 2.5, 2.2, 2.8, 0.03), a))
        p(S, *[tourne(m, a) for m in boulons([(sx * 2.0, 2.45, z) for sx in (-1, 1) for z in (0.5, 4.5)], 0.17)])
        p.luit(tourne(bloc(-0.5, 0.5, 2.36, 2.48, 3.35, 3.55, 0), a))
    p(C, bloc(-1.1, 1.1, -1.1, 1.1, 4.8, 5.0, 0.08))
    return p


def conteneur():
    """Conteneur, 8 de large, 20 de long, 8,6 de haut."""
    p = Piece()
    p(C, bloc(-3.75, 3.75, -9.6, 9.6, 0.45, 8.2, 0.05))
    for x in (-1, 1):
        for y in (-1, 1):
            p(N, bloc(*sorted((x * 3.35, x * 4)), *sorted((y * 9.2, y * 10)), 0, 8.6, 0.1))
            p(S, *[bloc(*sorted((x * 3.2, x * 4.08)), *sorted((y * 9.0, y * 10.08)), z, z + 0.8, 0.08) for z in (0, 7.8)])
        p(N, bloc(*sorted((x * 3.4, x * 3.96)), -9.3, 9.3, 0.05, 0.75, 0.06), bloc(*sorted((x * 3.4, x * 3.96)), -9.3, 9.3, 7.95, 8.5, 0.06))
        # Tôle ondulée.
        p(C, *[prisme([(y - 0.36, 0), (y - 0.2, 0.2), (y + 0.2, 0.2), (y + 0.36, 0)], 0.75, 7.95, "z", 0) for y in ()])
        for k in range(15):
            y = -8.4 + 1.2 * k
            c = [(x * 3.7, y - 0.42), (x * 3.96, y - 0.26), (x * 3.96, y + 0.26), (x * 3.7, y + 0.42)]
            p(O if k in (3, 4) else C, prisme(c if x > 0 else c[::-1], 0.8, 7.95, "z", 0))
        p(N, bloc(-3.4, 3.4, *sorted((x * 9.5, x * 9.95)), 0.05, 0.75, 0.05), bloc(-3.4, 3.4, *sorted((x * 9.5, x * 9.95)), 7.95, 8.5, 0.05))
    p(C, *[bloc(-3.3, 3.3, y - 0.3, y + 0.3, 8.15, 8.36, 0) for y in np.arange(-8.4, 8.5, 1.68)])
    # Portes à l'avant, dos nervuré.
    for x in (-1, 1):
        p(C, bloc(*sorted((x * 0.08, x * 3.3)), 9.55, 9.8, 0.85, 7.85, 0.08))
        p(S, *[rond([(0.9, 0.12), (7.8, 0.12)], 6, "z", (x * u, 9.92, 0)) for u in (0.6, 2.4)], *[bloc(x * u - 0.35, x * u + 0.35, 9.8, 10.05, z, z + 0.25, 0.04) for u in (0.6, 2.4) for z in (2.6, 6.2)])
        p(H, bloc(*sorted((x * 0.5, x * 2.9)), 9.76, 9.86, 1.2, 2.1, 0))
    p(C, *[bloc(x - 0.3, x + 0.3, -9.85, -9.5, 0.8, 7.9, 0.04) for x in (-2.7, -1.35, 0, 1.35, 2.7)])
    p.luit(*[bloc(x - 0.35, x + 0.35, *sorted((y * 9.97, y * 10.08)), 8.1, 8.35, 0) for x in (-2.6, 2.6) for y in (-1, 1)])
    return p


def citerne():
    """Cuve verticale, rayon 4, 12 de haut."""
    p = Piece()
    p(N, rond([(0, 4.3), (0.5, 4.3), (0.9, 3.7), (1.4, 3.7)], 20))
    p(C, rond([(1.2, 3.5), (1.5, 3.85), (4.6, 3.85), (4.7, 3.7)], 20), rond([(5.3, 3.7), (5.4, 3.85), (8.4, 3.85), (8.5, 3.7)], 20),
      rond([(9.1, 3.7), (9.2, 3.85), (10.2, 3.7), (11.2, 2.9), (11.8, 1.6)], 20))
    p(N, rond([(4.5, 3.6), (9.3, 3.6)], 20), rond([(11.5, 1.5), (12.2, 1.5), (12.4, 1.2)], 12))
    p(O, rond([(9.0, 3.75), (9.05, 3.98), (9.5, 3.98), (9.55, 3.75)], 20))
    p(S, rond([(1.3, 3.8), (1.35, 4.05), (1.75, 4.05), (1.8, 3.8)], 20))
    p.luit(rond([(4.75, 3.72), (4.8, 3.78), (5.2, 3.78), (5.25, 3.72)], 20))
    for a in (0.6, 2.7, 4.8):
        p(N, tourne(cable([(0, 4.25, 0.4), (0, 4.35, 4), (0, 4.3, 9), (0, 3.4, 11.4), (0, 1.2, 12)], 0.26, 8, 4), a))
        p(S, *[tourne(rond([(z, 0.45), (z + 0.4, 0.45)], 8, "z", (0, 4.3, 0)), a) for z in (2.6, 7.2)])
    for x in (-0.7, 0.7):  # échelle
        p(S, bloc(x - 0.09, x + 0.09, 4.0, 4.3, 1, 11, 0))
    p(S, *[bloc(-0.7, 0.7, 4.08, 4.22, z, z + 0.16, 0) for z in np.arange(1.6, 10.8, 0.9)])
    p(H, bloc(-1.7, -0.95, 3.6, 4.02, 2.2, 3.9, 0.05), bloc(0.95, 1.7, 3.6, 4.02, 2.2, 3.9, 0.05))
    return p


def projecteur():
    """Mât d'éclairage, 24 de haut ; ses lampes regardent vers l'avant et vers le bas."""
    p = Piece()
    p(N, rond([(0, 1.7), (0.6, 1.7), (1.0, 0.8), (21, 0.5)], 8))
    p(C, *[tourne(prisme([(0.6, 0), (1.9, 0), (1.9, 0.6), (0.95, 3.6), (0.6, 3.6)], -0.5, 0.5), k * math.pi / 2) for k in range(4)])
    p(O, rond([(6, 0.78), (6.05, 0.9), (6.7, 0.9), (6.75, 0.78)], 8), rond([(14, 0.7), (14.05, 0.82), (14.7, 0.82), (14.75, 0.7)], 8))
    b = -0.5
    tete = []
    tete += [(C, bloc(-4.2, 4.2, -0.7, 0.1, 19.6, 20.3, 0.1)), (C, bloc(-4.2, 4.2, -0.7, 0.1, 22.9, 23.6, 0.1)), (N, bloc(-0.5, 0.5, -0.9, -0.2, 19, 24, 0.08))]
    lum = []
    for x in (-3.1, -1.05, 1.05, 3.1):
        for z in (20.75, 22.45):
            tete.append((N, rond([(-0.9, 0.5), (-0.3, 0.8), (0.55, 0.85), (0.55, 0.7), (0.3, 0.65)], 12, "y", (x, 0, z))))
            lum.append(rond([(0.3, 0.64), (0.42, 0.5)], 12, "y", (x, 0, z)))
    for c, m in tete:
        p(c, tourne(m, b, "x", (0, 0, 21)))
    p.luit(*[tourne(m, b, "x", (0, 0, 21)) for m in lum])
    return p


def rambarde():
    """Garde-corps, 8 de long, 3,4 de haut."""
    p = Piece()
    for x in (-3.9, 0, 3.9):
        p(N, prisme([(-0.35, 0), (0.35, 0), (0.18, 0.5), (0.12, 3.3), (-0.12, 3.3), (-0.18, 0.5)], x - 0.14, x + 0.14, bis=0.03))
    p(O, rond([(-4, 0.17), (4, 0.17)], 8, "x", (0, 0, 3.3)))
    p(S, rond([(-4, 0.1), (4, 0.1)], 6, "x", (0, 0, 2.3)))
    p(C, bloc(-3.7, -0.2, -0.07, 0.07, 0.45, 1.75, 0.04), bloc(0.2, 3.7, -0.07, 0.07, 0.45, 1.75, 0.04))
    return p


def turbine():
    """Couronne d'un ventilateur mural, rayon 7, centre en Z = 7,5 ; l'hélice est à part."""
    p = Piece()
    c = (0, 0, 7.5)
    p(C, couronne([(-1.4, 5.9), (-1.4, 7.0), (0.6, 7.3), (1.3, 6.9), (1.3, 6.2), (0.6, 5.9)], 28, "y", c))
    p(N, couronne([(-1.3, 6.2), (-1.3, 5.6), (1.0, 5.6), (1.0, 6.2)], 28, "y", c), rond([(-1.6, 6.4), (-1.2, 6.4)], 28, "y", c))
    p(N, *[tourne(bloc(-6, 6, -1.15, -0.85, 7.3, 7.7, 0.05), a, "y", c) for a in (0.4, 0.4 + math.pi / 2)])
    p(O, couronne([(1.25, 6.75), (1.36, 6.72), (1.36, 6.4), (1.25, 6.35)], 28, "y", c))
    p(S, *boulons([(6.55 * math.cos(a), 1.35, 7.5 + 6.55 * math.sin(a)) for a in np.arange(14) * math.pi / 7], 0.2))
    p.luit(couronne([(-1.1, 5.62), (-1.1, 5.2), (-0.95, 5.2), (-0.95, 5.62)], 28, "y", c))
    p(C, prisme([(-6, 0), (6, 0), (4.6, 1.8), (-4.6, 1.8)], -1.2, 0.9, "y"))
    return p


def helice():
    """Hélice de la turbine, centrée sur l'origine."""
    p = Piece()
    p(N, rond([(-0.7, 1.1), (0.4, 1.35), (0.9, 1.1), (1.15, 0.4)], 16, "y"))
    for k in range(7):
        a = 2 * math.pi * k / 7
        pale = biseauter(([(-0.5, -0.35, 0.8), (0.5, 0.25, 0.8), (1.25, 0.42, 5.2), (-0.9, -0.52, 5.2), (-0.5, -0.2, 0.8), (0.5, 0.4, 0.8), (1.25, 0.56, 5.2), (-0.9, -0.38, 5.2)],
                          [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]), 0)
        p(O if k == 0 else S, tourne(pale, a, "y"))
    p.luit(rond([(1.0, 0.55), (1.2, 0.3)], 12, "y"))
    return p


def bras():
    """Bras de maintenance, 13 de haut, plié vers l'avant."""
    p = Piece()
    p(N, rond([(0, 2.4), (0.5, 2.4), (0.8, 1.9), (1.6, 1.7)], 16))
    p(C, *[tourne(bloc(-0.9, 0.9, 1.5, 2.5, 0, 1.0, 0.12), math.pi / 4 + k * math.pi / 2) for k in range(4)])
    p(S, rond([(1.5, 1.75), (1.6, 1.9), (2.1, 1.9), (2.2, 1.75)], 16))
    def segment(a, b, l0, l1, e, m=C):
        a, b = np.array(a, float), np.array(b, float)
        d = b - a
        n = np.array((-d[1], d[0])) / np.linalg.norm(d)
        q = [a + n * l0, a - n * l0, b - n * l1, b + n * l1]
        return m, prisme([tuple(x) for x in q], -e, e)
    epaule, coude, poignet = (0, 3.0), (-2.6, 9.6), (4.2, 11.6)
    for x in (-1, 1):
        for m, forme in (segment(epaule, coude, 0.95, 0.7, 0.28), segment(coude, poignet, 0.7, 0.45, 0.22)):
            p(m, va(forme, x * 0.72))
    p(*segment(epaule, coude, 0.55, 0.45, 0.45, N))
    p(*segment(coude, poignet, 0.4, 0.3, 0.45, N))
    for (y, z), r in ((epaule, 1.15), (coude, 0.95), (poignet, 0.65)):
        p(N, rond([(-1.15, r * 0.8), (-1.05, r), (1.05, r), (1.15, r * 0.8)], 14, "x", (0, y, z)))
        p(O, *[rond([(s * 1.1, r * 0.72), (s * 1.24, r * 0.66), (s * 1.24, r * 0.3)][::s], 14, "x", (0, y, z)) for s in (-1, 1)])
    p(S, rond([(2.4, 0.2), (7.2, 0.2)], 8, "z", (0, 0.4, 0)))
    p(C, prisme([(-0.8, 1.8), (0.9, 1.8), (0.9, 3.4), (0.3, 4.2), (-0.5, 4.2)], -1.3, -1.05), prisme([(-0.8, 1.8), (0.9, 1.8), (0.9, 3.4), (0.3, 4.2), (-0.5, 4.2)], 1.05, 1.3))
    # Pince
    p(N, rond([(8.9, 0.35), (11.2, 0.45)], 10, "z", (0, 4.2, 0)))
    for x in (-1, 1):
        q = [(x * 0.25, 9.2), (x * 1.1, 8.6), (x * 1.0, 7.6), (x * 0.3, 6.9), (x * 0.62, 7.8), (x * 0.6, 8.4)]
        p(C, prisme(q if x > 0 else q[::-1], 3.85, 4.55, "y", 0.05))
    p.luit(rond([(8.55, 0.2), (8.95, 0.42)], 10, "z", (0, 4.2, 0)), bloc(-0.12, 0.12, *(-0.6, -0.42), 3.4, 3.8, 0))
    p(N, cable([(0.95, -0.9, 1.5), (1.25, -1.9, 5), (1.1, -3.4, 9), (0.95, -1.4, 10.8), (0.8, 3.4, 11.9)], 0.17, 7, 5))
    return p


def tuyaux():
    """Trois tuyaux sur consoles, 16 de long."""
    p = Piece()
    for z, r, m in ((1.0, 0.75, C), (2.6, 0.5, N), (3.75, 0.38, O)):
        p(m, rond([(-8, r), (8, r)], 14, "x", (0, 0, z)))
        for x in (-7.8, -2.6, 2.6, 7.8):
            p(S, rond([(x - 0.2, r * 1.02), (x - 0.18, r * 1.28), (x + 0.18, r * 1.28), (x + 0.2, r * 1.02)], 14, "x", (0, 0, z)))
    for x in (-5.2, 0, 5.2):
        p(N, bloc(x - 0.25, x + 0.25, -1.1, -0.7, 0, 4.4, 0.06), *[bloc(x - 0.2, x + 0.2, -0.9, 0.3, z - 0.12, z + 0.12, 0.03) for z in (0.15, 1.95, 3.25)])
    p(O, rond([(0.75, 0.75), (0.8, 0.9), (1.0, 0.9), (1.05, 0.75)], 12, "y", (-5.2, 0.35, 1.0)), *[tourne(bloc(-5.95, -4.45, 1.2, 1.32, 0.94, 1.06, 0), a, "y", (-5.2, 0, 1.0)) for a in (0, math.pi / 2)])
    return p


def barriere():
    """Muret blindé, 12 de large, 4,8 de haut : de quoi se mettre à couvert."""
    p = Piece()
    p(N, bloc(-5.8, 5.8, -0.7, 0.7, 0, 4.5, 0.08))
    for i in (-1, 1):
        flanc = [(0.4, 0), (1.9, 0), (1.9, 0.7), (1.15, 2.2), (1.0, 4.0), (0.6, 4.5), (0.4, 4.5)]
        q = [(y * i, z) for y, z in flanc]
        q = q if i > 0 else q[::-1]
        p(C, *[prisme(q, x - 1.8, x + 1.8, bis=0.14) for x in (-3.95, 0, 3.95)])
        r = [(i * 1.86, 0.75), (i * 2.0, 0.8), (i * 1.32, 2.12), (i * 1.18, 2.05)]
        p(H, prisme(r if i > 0 else r[::-1], -5.4, 5.4, bis=0))
        p.luit(bloc(-5.4, 5.4, *sorted((i * 0.96, i * 1.12)), 3.1, 3.3, 0))
        p(S, *boulons([(x + s * 1.4, i * 1.03, 3.65) for x in (-3.95, 0, 3.95) for s in (-1, 1)], 0.15, "y", i))
    p(C, prisme([(-1.0, 4.4), (1.0, 4.4), (0.7, 4.8), (-0.7, 4.8)], -5.9, 5.9))
    p(O, *[bloc(*sorted((s * 5.6, s * 6.0)), -1.0, 1.0, 0, 4.6, 0.1) for s in (-1, 1)])
    return p


def creuset():
    """Cuve de métal en fusion, rayon 5, 10 de haut, entre deux supports."""
    p = Piece()
    p(C, rond([(2.4, 2.2), (2.6, 3.3), (4.0, 4.2), (8.8, 4.9), (9.4, 5.3), (10, 5.3), (10, 4.5), (9.1, 4.4)], 24))
    p(N, rond([(1.9, 1.8), (2.5, 2.6)], 16), rond([(4.6, 4.45), (4.7, 4.65), (5.3, 4.75), (5.4, 4.5)], 24))
    p(O, rond([(8.0, 4.8), (8.1, 5.0), (8.6, 5.05), (8.7, 4.85)], 24))
    p.luit(rond([(8.6, 4.45), (9.2, 4.42)], 24), rond([(6.3, 4.6), (6.35, 4.78), (6.75, 4.84), (6.8, 4.6)], 24))
    for s in (-1, 1):
        c = [(-2.6, 0), (2.6, 0), (2.6, 0.9), (1.4, 5.8), (1.4, 7.4), (0.7, 8.2), (-0.7, 8.2), (-1.4, 7.4), (-1.4, 5.8), (-2.6, 0.9)]
        p(C, prisme(c, *sorted((s * 5.2, s * 6.4)), bis=0.18))
        p(N, rond([(s * 4.5, 0.9), (s * 7.0, 0.9)][::s], 14, "x", (0, 0, 6.6)))
        p(S, rond([(s * 6.4, 1.25), (s * 6.7, 1.25), (s * 6.75, 1.0)][::s], 14, "x", (0, 0, 6.6)))
        p(H, bloc(*sorted((s * 5.1, s * 6.5)), -2.3, 2.3, 1.0, 1.9, 0.05))
    p(N, bloc(-6.4, 6.4, -2.8, 2.8, 0, 0.5, 0.1), *[bloc(-6.2, 6.2, y - 0.4, y + 0.4, 0.4, 1.1, 0.08) for y in (-2, 2)])
    return p


def plateforme():
    """Plateau hexagonal, rayon 12, 2,4 de haut : un robot monte dessus sans rampe."""
    p = Piece()
    hexa = lambda r: [(r * math.cos(a), r * math.sin(a)) for a in np.arange(6) * math.pi / 3]
    p(N, prisme(hexa(11.6), 0, 2.0, "z", 0.05))
    p(C, prisme(hexa(7.7), 1.9, 2.4, "z", 0.12))
    for k in range(6):
        a = math.pi / 6 + k * math.pi / 3
        r = 12 * math.cos(math.pi / 6)
        flanc = [(r - 2.9, 1.6), (r - 0.55, 0), (r, 0), (r, 0.9), (r - 0.9, 2.4), (r - 2.9, 2.4)]
        p(C, tourne(prisme(flanc, -5.0, 5.0, bis=0.12), a - math.pi / 2))
        p(H if k % 2 == 0 else O, tourne(prisme([(r - 0.12, 0.95), (r + 0.02, 1.1), (r - 0.62, 2.12), (r - 0.78, 2.0)], -3.2, 3.2, bis=0), a - math.pi / 2))
        p(S, *[tourne(m, k * math.pi / 3) for m in [prisme([(10.9, -0.65), (12.1, -0.5), (12.1, 0.5), (10.9, 0.65)], 0, 2.42, "z", 0.1)]])
    p(O, rond([(2.36, 3.3), (2.46, 3.25), (2.46, 2.9), (2.36, 2.85)], 6))
    anneau = [(2.02, 9.3), (2.1, 9.3)]
    p.luit(prisme(hexa(8.9), 2.0, 2.12, "z", 0), rond([(2.38, 2.6), (2.44, 2.5)], 6))
    return p


def console():
    """Pupitre de commande."""
    p = Piece()
    p(N, prisme([(-0.9, 0), (0.9, 0), (0.6, 2.6), (-0.6, 2.6)], -1.7, 1.7))
    p(C, prisme([(-1.2, 0), (1.2, 0), (1.2, 0.5), (0.7, 0.9), (-0.7, 0.9), (-1.2, 0.5)], -2.1, 2.1), prisme([(-1.3, 3.6), (-1.0, 2.5), (0.9, 2.2), (1.3, 2.6), (1.1, 2.9)], -2.4, 2.4))
    p(O, bloc(-2.2, 2.2, 1.0, 1.3, 2.35, 2.6, 0.04))
    p(S, *[rond([(z, 0.12), (z + 0.35, 0.12), (z + 0.45, 0.2), (z + 0.6, 0.1)], 8, "z", (x, 0.2, 0)) for x, z in ((-1.6, 3.0), (1.6, 3.0))])
    p.luit(prisme([(-1.05, 3.62), (0.75, 3.08), (0.75, 3.14), (-1.05, 3.68)], -1.2, 1.2, bis=0))
    return p


def socle():
    """Socle rond de présentation, rayon 7, 1 de haut."""
    p = Piece()
    p(N, rond([(0, 6.9), (0.5, 6.9), (0.7, 6.0)], 32))
    p(C, rond([(0, 7.0), (0.35, 7.0), (0.75, 6.6), (0.75, 6.2), (0.5, 6.1)], 32), rond([(0.5, 5.6), (1.0, 5.5)], 32))
    p.luit(rond([(0.6, 6.05), (0.72, 6.0), (0.72, 5.72), (0.6, 5.7)], 32))
    p(H, *[tourne(prisme([(6.2, 0.7), (6.7, 0.66), (6.7, 0.8), (6.2, 0.86)], -1.6, 1.6, bis=0), k * math.pi / 2) for k in range(4)])
    p(O, rond([(0.96, 1.7), (1.04, 1.65), (1.04, 1.45), (0.96, 1.4)], 24))
    return p


def ferraille():
    """Tas de ferraille, rayon 6, 4,8 de haut."""
    p = Piece()
    g = np.random.default_rng(12)
    p(N, rond([(0, 5.4), (0.8, 5.0), (2.4, 3.4), (3.9, 1.9), (4.4, 0.7)], 9))
    for k in range(46):
        a, h = g.uniform(0, 2 * math.pi), g.uniform(0, 1) ** 1.2
        r = 5.3 * (1 - h) + 0.5
        t = g.uniform(0.5, 1.5, 3) * (1.5, 1.1, 0.16)
        if k % 9 == 4:  # roue dentée
            m = rond([(-0.18, 0.7), (-0.18, 1.0), (0.18, 1.0), (0.18, 0.7)], 12, "z")
            dents = [tourne(bloc(0.95, 1.25, -0.16, 0.16, -0.15, 0.15, 0), i * math.pi / 5) for i in range(10)]
            formes, c = [m] + dents, S
        elif k % 9 == 7:  # bout de tuyau
            formes, c = [rond([(-1.6, 0.28), (1.6, 0.28)], 8, "x")], N
        else:
            formes, c = [bloc(-t[0], t[0], -t[1], t[1], -t[2], t[2], 0.05)], (C, C, S, O, C, N, H)[k % 7]
        rx, ry = g.uniform(-0.5, 0.5), g.uniform(0.2, 0.9)
        for m in formes:
            p(c, tourne(va(tourne(tourne(m, rx, "x"), ry, "y"), r, 0, 0.25 + 4.0 * h), a))
    return p


PIECES = (("Mur", mur), ("Pilier", pilier), ("Porte", porte), ("Caisse", caisse), ("Conteneur", conteneur), ("Citerne", citerne),
          ("Projecteur", projecteur), ("Rambarde", rambarde), ("Turbine", turbine), ("Helice", helice), ("Bras", bras), ("Tuyaux", tuyaux),
          ("Barriere", barriere), ("Creuset", creuset), ("Plateforme", plateforme), ("Console", console), ("Socle", socle), ("Ferraille", ferraille))


def maille(nom, formes, classes=None):
    vs, fs, n = [], [], 0
    for v, f in formes:
        vs.append(np.asarray(v, float))
        fs += [[int(i) + n for i in g] for g in f]
        n += len(v)
    me = bpy.data.meshes.new(nom)
    me.from_pydata(np.vstack(vs).tolist(), [], fs)
    ob = bpy.data.objects.new(nom, me)
    bpy.context.collection.objects.link(ob)
    if classes is not None:
        a = me.attributes.new("classe", "FLOAT", "FACE")
        a.data.foreach_set("value", np.repeat(classes, [len(f) for _, f in formes]).astype(np.float32))
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    A.ombrage(ob)
    return ob


def elaguer(ob, autres=()):
    """Retire les faces que personne ne verra jamais : dans une autre forme, ou contre le sol. La place gagnée dans les textures va au reste."""
    from mathutils.bvhtree import BVHTree
    v, f = [], []
    for o in (ob, *autres):
        n = len(v)
        v += [x.co.copy() for x in o.data.vertices]
        f += [[i + n for i in q.vertices] for q in o.data.polygons]
    arbre = BVHTree.FromPolygons(v, f)
    h = np.random.default_rng(1)
    vers = h.normal(size=(40, 3))
    vers = [Vector(d / np.linalg.norm(d)) for d in vers]
    bm = bmesh.new()
    bm.from_mesh(ob.data)

    def vue(q):
        n, m = q.normal, q.calc_center_median()
        for p in [m] + [m.lerp(s.co, .82) for s in q.verts] + [m.lerp((a.co + b.co) / 2, .8) for a, b in zip(q.verts, [*q.verts[1:], q.verts[0]])]:
            p = p + n * .012
            for d in vers:
                d = d if d.dot(n) > 0 else -d
                if d.dot(n) < .06 or (d.z < 0 and p.z < -d.z * 1.2):
                    continue
                if arbre.ray_cast(p, d, 300)[0] is None:
                    return True
        return False
    caches = [q for q in bm.faces if not vue(q)]
    avant = len(bm.faces)
    bmesh.ops.delete(bm, geom=caches, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    print(f"  {ob.name} : {len(caches)} faces cachées retirées sur {avant}")


def construire(liste, cachees=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pieces = []
    for nom, faire in liste:
        p = faire()
        pieces.append((f"{nom}_Corps", nom, maille(f"{nom}_Corps", [m for _, m in p.corps], [c for c, _ in p.corps])))
        if p.lumiere:
            pieces.append((f"{nom}_Lumiere", nom, maille(f"{nom}_Lumiere", p.lumiere)))
        if not cachees:
            elaguer(*[o for n, s, o in pieces if s == nom][:1], [o for n, s, o in pieces if s == nom][1:])
    return pieces


# ---- Peinture

ECHELLE = 0.42  # le décor est plus grand que le robot : saleté et rayures à l'échelle du décor


def peindre(r, noms, plaque=1.0, suie=0.0):
    """`plaque` : taille des tôles ; `suie` : noircit le haut des grandes pièces."""
    p, nor = r["pos"], np.abs(r["nor"])
    classe = np.round(r["classe"][..., 0]).astype(int)
    numero = np.round(r["id"][..., 0]).astype(int)
    forme = p.shape[:2]
    # Les deux axes couchés sur la face : lignes de tôle et rayures suivent la surface, où qu'elle regarde.
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    dessus = nor[..., 2] > 0.75
    cote = ~dessus & (nor[..., 0] > nor[..., 1])
    u = np.where(cote, y, x)
    v = np.where(dessus, y, z)
    couleur = np.zeros(forme + (3,), np.float32) + P.GRIS.astype(np.float32)
    metal, rugo = np.full(forme, 0.75, np.float32), np.full(forme, 0.5, np.float32)
    coque, joint, haut = classe == C, np.zeros(forme, np.float32), np.zeros(forme, np.float32)
    lu, lv = 3.1 * plaque, 2.7 * plaque
    cellule = np.stack([np.floor(u / lu + 0.37), np.floor(v / lv + 0.21), numero.astype(np.float32)], -1)
    teinte = P.bruit(cellule + 0.5, 1.0, 3)
    couleur[coque] = (P.BLANC * (0.84 + 0.22 * teinte)[..., None])[coque]
    j = np.maximum(P.joints(u / lu + 0.37, 0.022), P.joints(v / lv + 0.21, 0.025))
    joint = np.where(coque, j, 0).astype(np.float32)
    metal[coque], rugo[coque] = 0, 0.44
    m = classe == O
    couleur[m], metal[m], rugo[m] = P.ORANGE * 0.95, 0, 0.42
    m = classe == H
    raies = ((u + v) / (1.15 * plaque)) % 1 < 0.5
    couleur[m & raies], couleur[m & ~raies] = P.ORANGE, P.NOIR
    metal[m], rugo[m] = 0, 0.45
    m = classe == S
    brosse = P.bruit(p * np.array([6, 6, 0.9], np.float32), 2.0, 9)
    couleur[m] = (np.array([0.27, 0.275, 0.29]) * (0.75 + 0.5 * brosse)[..., None])[m]
    metal[m], rugo[m] = 1, (0.28 + 0.2 * brosse)[m]
    m = classe == K
    couleur[m], metal[m], rugo[m] = (0.02, 0.02, 0.023), 0, 0.85
    m = classe == R
    if m.any():
        strate = 0.5 + 0.5 * np.sin(z * 2.1 + 5 * P.nuage(p, 0.25, 51))
        couleur[m] = (np.array([0.115, 0.125, 0.135]) * (0.55 + 0.75 * P.nuage(p, 0.8, 52) + 0.25 * strate)[..., None])[m]
        metal[m], rugo[m] = 0, 0.92
    m = classe == V
    if m.any():
        # Clair et sans couleur propre : chaque carte lui donne sa teinte. Plus vif vers le haut, moucheté.
        vif = 0.5 + 0.35 * P.pas(-1, 1, r["nor"][..., 2]) + 0.35 * (P.nuage(p, 1.6, 53) - 0.5) + 0.25 * P.pas(0.68, 0.76, P.bruit(p, 3.2, 54))
        couleur[m] = (np.array([0.62, 0.6, 0.58]) * vif[..., None])[m]
        metal[m], rugo[m] = 0, 0.6
    glace, neige, carreau = classe == G, classe == W, classe == T
    if glace.any():
        # Bleu profond dans les creux, presque blanc sur les arêtes et le haut ; veines claires.
        veine = 1 - P.pas(0.0, 0.05, np.abs(P.nuage(p * np.array([1, 1, 0.5], np.float32), 0.42, 61) - 0.5))
        clair = np.clip(0.25 + 0.5 * P.nuage(p, 0.5, 62) + 0.3 * veine + 0.35 * P.pas(0, 1, r["nor"][..., 2]) + 0.8 * np.clip(r["arete"][..., 0] * 4, 0, 1), 0, 1)[..., None]
        couleur[glace] = (np.array([0.10, 0.27, 0.40]) * (1 - clair) + np.array([0.62, 0.80, 0.90]) * clair)[glace]
        metal[glace], rugo[glace] = 0, (0.14 + 0.2 * P.nuage(p, 1.3, 63))[glace]
    if neige.any():
        doux = (0.86 + 0.2 * (P.nuage(p, 0.7, 64) - 0.5) + 0.08 * (P.bruit(p, 9.0, 65) - 0.5))[..., None]
        couleur[neige] = (np.array([0.70, 0.76, 0.84]) * doux)[neige]
        metal[neige], rugo[neige] = 0, 0.94
    if carreau.any():
        # Petits carreaux de métro, posés en décalé ; quelques-uns ternis.
        rang = np.floor(v / 0.62)
        cu, cv = u / 1.24 + 0.5 * (rang % 2), v / 0.62
        ton = P.bruit(np.stack([np.floor(cu), rang, numero.astype(np.float32)], -1) + 0.5, 1.0, 66)
        jo = np.maximum(P.joints(cu - 0.5, 0.05), P.joints(cv, 0.1))
        couleur[carreau] = ((np.array([0.60, 0.61, 0.57]) * (0.78 + 0.3 * ton)[..., None]) * (1 - 0.75 * jo[..., None]))[carreau]
        joint = np.where(carreau, jo, joint).astype(np.float32)
        metal[carreau], rugo[carreau] = 0, (0.16 + 0.55 * jo)[carreau]
    ombre = (0.5 + 0.5 * np.clip(r["ao"][..., 0], 0, 1)) * (1 - 0.3 * P.pas(0.15, -0.75, r["nor"][..., 2]))
    # Le bas des pièces est plus sale : poussière et éclaboussures.
    sale = P.pas(2.6, 0, z)[..., None] * 0.4 * (0.4 + 0.9 * P.nuage(p, 0.9, 41))[..., None]
    couleur = couleur * ombre[..., None]
    sale[glace | neige] = 0
    couleur = couleur * (1 - sale) + np.array([0.13, 0.11, 0.09]) * sale
    if suie:
        noir = suie * P.pas(0.42, 0.72, P.nuage(p * np.array([1, 1, 0.22], np.float32), 0.5, 77))[..., None]
        couleur = couleur * (1 - noir) + np.array([0.02, 0.018, 0.018]) * noir
        rugo = rugo + 0.25 * noir[..., 0]
    s = dict(r, pos=p * ECHELLE / plaque ** 0.5)
    return P.finir(s, couleur, metal, rugo, haut, joint, coque | (classe == O) | (classe == H), usure=np.where(glace | neige | carreau, 0.0, 0.8), propre=glace | neige)


def texturer(pieces, nom, plaque=1.0, suie=0.0):
    obs = [o for n, _, o in pieces if n.endswith("Corps")]
    P.deplier(obs)
    r = P.releves(obs, 1.4, 0.11, True)
    P.enregistrer(peindre(r, [o.name for o in obs], plaque, suie), f"{nom}_Tout", os.path.join(ROOT, "assets", "textures"))


def exporter(pieces, fichier, liste, pas=34.0, jeux=None):
    """`jeux` : {pièce : jeu de textures}, si elles n'ont pas toutes le même (« Tout »)."""
    lignes = []
    rangs = {n: (24 + (i % 5) * pas, (i // 5) * pas * 1.18) for i, (n, _) in enumerate(liste)}  # place de chaque pièce dans le fichier
    for nom, segment, ob in pieces:
        o = np.array((*rangs[segment], 0.0))
        v = np.array([x.co[:] for x in ob.data.vertices])
        c, t = A.milieu(v), np.ptp(v, 0)
        ob.location = Vector(c + o)
        ob.data.transform(Matrix.Translation(-Vector(c)))
        rbx = lambda a: ", ".join(f"{q:.4f}" for q in (a[0], a[2], -a[1]))
        lignes.append(f'\t\t{{ Nom = "{nom}", Segment = "{segment}", {f'Jeu = "{jeux[segment]}", ' if jeux else ''}Triangles = {len(ob.data.polygons)}, Centre = Vector3.new({rbx(c)}), '
                      f'Taille = Vector3.new({rbx((t[0], -t[1], t[2]))}), Envoi = Vector3.new({rbx(c + o)}) }},')
    with open(os.path.join(ROOT, "src", "shared", "Cartes", f"{fichier}Fiche.luau"), "w", encoding="utf-8") as f:
        f.write(f"--!strict\n-- Écrit par tools/modeles/{fichier.lower()}.py : ne pas modifier à la main.\n"
                "-- Centre et Taille : dans le repère de la pièce, posée en Y = 0. Envoi : place dans le fichier GLB.\nreturn {\n\tPieces = {\n"
                + "\n".join(lignes) + "\n\t},\n}\n")
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "models", f"{fichier}.glb"), export_format="GLB", export_apply=True, export_materials="NONE", export_animations=False)


def formes(pieces, chemin, pas=32, haut=6):
    """Planche des pièces, une couleur par matière, sans textures."""
    def mat(c, rough=.5, met=0., emit=0.):
        m = bpy.data.materials.new("m"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = met
        b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = emit
        return m
    mats = [mat(tuple(P.BLANC)), mat((.05, .055, .07), .4, .5), mat(tuple(P.ORANGE)), mat((.35, .09, .01)), mat((.3, .3, .32), .35, .9), mat((.02, .02, .02)), mat((.2, .21, .22), .9), mat((.8, .3, .35)), mat((.3, .55, .7), .2), mat((.8, .85, .92), .95), mat((.6, .62, .58), .2), mat((.8, .4, .05), .3, .8), mat((.02, .04, .2), .2)]
    lum = mat((1, .25, .03), emit=2.5)
    noms = []
    for nom, segment, ob in pieces:
        if segment not in noms:
            noms.append(segment)
        i = noms.index(segment)
        ob.location = ((i % 6) * pas, -(i // 6) * pas * 1.25, 0)
        ob.rotation_euler = (0, 0, math.radians(180 - 28))
        ob.data.materials.clear()
        if nom.endswith("Lumiere"):
            ob.data.materials.append(lum)
            continue
        for m in mats:
            ob.data.materials.append(m)
        cl = np.empty(len(ob.data.polygons), np.float32)
        ob.data.attributes["classe"].data.foreach_get("value", cl)
        ob.data.polygons.foreach_set("material_index", np.round(cl).astype(np.int32))
    s = bpy.context.scene
    s.render.engine = "CYCLES"; s.cycles.samples = 16; s.cycles.use_denoising = True; s.cycles.max_bounces = 3
    l = (len(noms) - 1) // 6 + 1
    s.render.resolution_x, s.render.resolution_y = 1900, 430 * l
    s.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.36, .42, .52, 1)
    for e, rot in ((3.0, (.75, .1, .5)), (1.0, (1.2, 0, -1.2))):
        q = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); q.data.energy = e; q.rotation_euler = rot; s.collection.objects.link(q)
    q = bpy.data.objects.new("c", bpy.data.cameras.new("c")); s.collection.objects.link(q); s.camera = q
    q.data.type = "ORTHO"; q.data.ortho_scale = pas * 6; q.data.clip_end = 3000
    a = math.radians(66)
    cible = Vector((pas * 2.5, -(l - 1) * pas * 0.62, haut))
    q.rotation_euler = (a, 0, 0); q.location = cible + Vector((0, -math.sin(a), math.cos(a))) * 900
    s.render.filepath = os.path.abspath(chemin)
    bpy.ops.render.render(write_still=True)


def main(fichier, liste, pas=34.0, plaque=1.0, suie=0.0, haut=6, peintres=None):
    """`peintres` : {jeu : (pièces, fonction(relevés, noms))}, pour des textures à part ; sinon, tout est peint par `peindre`."""
    args = sys.argv[1:]
    choix = args[2:] if "--formes" in args else []
    pieces = construire([x for x in liste if not choix or x[0] in choix], not peintres)
    total = 0
    for nom, _, ob in pieces:
        total += len(ob.data.polygons)
        print(f"  {nom} : {len(ob.data.polygons)} triangles")
    print(f"total : {total}")
    if "--formes" in args:
        return formes(pieces, args[args.index("--formes") + 1], pas, haut)
    if peintres:
        for jeu, (noms, faire) in peintres.items():
            obs = [o for n, s, o in pieces if n.endswith("Corps") and s in noms]
            P.deplier(obs, serre=True)
            P.enregistrer(faire(P.releves(obs, 1.4, 0.11, True), [o.name for o in obs]), f"{fichier}_{jeu}", os.path.join(ROOT, "assets", "textures"))
    else:
        texturer(pieces, fichier, plaque, suie)
    exporter(pieces, fichier, liste, pas, {s: j for j, (noms, _) in peintres.items() for s in noms} if peintres else None)


if __name__ == "__main__":
    main("Decor", PIECES)
