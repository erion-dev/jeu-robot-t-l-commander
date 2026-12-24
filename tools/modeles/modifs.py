"""Ce qu'on monte sur le robot : outils au bout des pattes de devant, canons, turbos, blindages, le poste de pilotage et sa vitre.

  python3 tools/modeles/modifs.py                      écrit assets/models/Modifs.glb, sa fiche src/shared/Robots/ModifsFiche.luau
                                                       et assets/textures/Modifs_Tout_*
  python3 tools/modeles/modifs.py --formes image.png   image des formes seules, sans rien écrire (rapide ; suivi de noms : ceux-là seulement)
Puis python3 tools/envoyer_modele.py Modifs.

Modélisé quatre fois trop grand (mêmes outils que decor.py), réduit à la fin. Repère Blender ; dans Roblox (x, y, z) = Blender (x, z, -y).
Chaque pièce est dans le repère du segment du robot qui la porte (table SUR de src/shared/Robots/Modifs.luau) :
  outils     la cheville : X vers l'extérieur, Z en haut, le sol en Z = -5
  canons     le tourillon : Y vers la bouche, en Y = 12,8
  turbos, plastron, poste, vitre   le corps du robot, au sol sous lui : Y devant
  verins     le tibia, du genou (origine) à la cheville (12,5, 0, -9,3)
  épaules    la cuisse, de la hanche (origine) au genou (1,4, 0, -8,4)
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

import arachnide as A
import decor as D
import peinture as P
from armes import cable
from decor import C, H, K, N, O, S, Piece, bloc, boulons, couronne, miroir, prisme, rond, tourne, va

ROOT = A.ROOT
ECHELLE = 0.25
TAU = 2 * math.pi
RECULE = 3.6  # le poste est aussi loin derrière la tête : il faut la place de la vitre entre les deux
LAME, FORET, BARILLET, MANCHE = (2.3, 0, -1.2), (0.4, 0, -1.0), (0, 0, 0), (5.4, -10.2 - RECULE, 26.0)  # pièces mobiles : place de leur axe


def deux(p, classe, *formes, axe=0):
    """La forme et son reflet."""
    p(classe, *formes, *[miroir(f, axe) for f in formes])


def tour_de(m, n, axe="z", debut=0.0, autour=(0, 0, 0)):
    return [tourne(m, debut + i * TAU / n, axe, autour) for i in range(n)]


def loft(sections):
    """Peau tendue entre des contours de même nombre de points, fermée aux deux bouts."""
    n = len(sections[0])
    v = [q for s in sections for q in s]
    f = [list(range(n))[::-1], list(range(len(v) - n, len(v)))]
    f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for j in range(len(sections) - 1) for i in range(n)]
    return np.array(v, float), f


def tuyere(z0, r, axe="z", place=(0, 0, 0), sens=1, n=20):
    """Tuyère ouverte vers `axe` et son fond de lumière."""
    corps = [(z0, r * 0.7), (z0 + 0.5 * sens, r * 0.75), (z0 + 0.8 * sens, r * 0.62), (z0 + 1.7 * sens, r), (z0 + 1.85 * sens, r * 0.97), (z0 + 1.7 * sens, r * 0.84), (z0 + 0.9 * sens, r * 0.45)]
    feu = [(z0 + 0.75 * sens, r * 0.3), (z0 + 1.05 * sens, r * 0.5), (z0 + 1.2 * sens, r * 0.42), (z0 + 1.3 * sens, r * 0.12)]
    return rond(corps[::sens], n, axe, place), rond(feu[::sens], n, axe, place)


# ---- Outils

def collier(p, x=0.4, r=2.3):
    """Manchon commun, sous le poignet du robot."""
    p(N, rond([(-1.7, r * 0.82), (-1.5, r), (0.7, r), (1.0, r * 0.8)], 20, "z", (x, 0, 0)))
    p(O, rond([(-0.55, r + 0.02), (-0.45, r + 0.18), (0.05, r + 0.18), (0.15, r + 0.02)], 20, "z", (x, 0, 0)))


def marteau():
    p = Piece()
    x = 0.8
    a = lambda *prof, n=8: tourne(rond(prof, n, "z"), math.pi / 8)
    a = lambda prof, n=8: va(tourne(rond(prof, n, "z"), math.pi / n), x)
    # Masse : enclume d'acier à pointes, collier blindé, cœur chauffé, bloc du dessus.
    p(S, a([(-5.0, 2.95), (-4.85, 3.2), (-3.95, 3.2), (-3.75, 2.9)]))
    p(N, a([(-3.8, 2.6), (-1.0, 2.6)]))
    p(C, a([(-3.45, 2.7), (-3.25, 3.05), (-2.55, 3.05), (-2.35, 2.75)]))
    for z in (-1.95, -1.4):
        p.luit(va(rond([(z - 0.16, 2.35), (z - 0.1, 2.78), (z + 0.1, 2.78), (z + 0.16, 2.35)], 24), x))
    p(C, a([(-1.0, 2.7), (-0.8, 3.1), (1.6, 3.1), (2.1, 2.5)]))
    p(H, a([(0.1, 3.08), (0.16, 3.16), (0.86, 3.16), (0.92, 3.08)]))
    p(S, *[va(m, x) for m in tour_de(rond([(2.95, 0.42), (3.3, 0.42), (3.38, 0.26)], 6, "x", (0, 0, -0.35)), 8)])
    for i in range(-2, 3):  # pointes de la face de frappe
        for j in range(-2, 3):
            if abs(i) + abs(j) < 4:
                cx, cy, d = x + i * 0.95, j * 0.95, 0.4
                p(S, (np.array([(cx - d, cy - d, -4.98), (cx + d, cy - d, -4.98), (cx + d, cy + d, -4.98), (cx - d, cy + d, -4.98), (cx, cy, -5.4)]), [[0, 1, 2, 3], [1, 0, 4], [2, 1, 4], [3, 2, 4], [0, 3, 4]]))
    # Trois tuyères sur le dessus : elles poussent le coup.
    for dx, r in ((0, 1.35), (1.75, 0.75), (-1.75, 0.75)):
        corps, feu = tuyere(1.9, r, "z", (x + dx * 0.0, dx, 0))
        p(N, corps)
        p.luit(feu)
    return p


def scie():
    """Carter et bras qui tiennent la lame (pièce à part, elle tourne)."""
    p = Piece()
    collier(p)
    x, _, z = LAME
    for y in (-1, 1):
        flanc = [(-1.4, 0.6), (0.6, 1.5), (x + 0.9, z + 1.0), (x + 1.0, z - 0.5), (x - 0.2, z - 1.0), (-1.2, -1.5)]
        p(N, prisme(flanc, *sorted((y * 0.62, y * 1.25)), "y", 0.12))
        p(C, prisme([(-0.9, 0.5), (0.7, 1.25), (x + 0.4, z + 0.75), (x + 0.3, z - 0.3), (-0.6, -1.0)], *sorted((y * 1.2, y * 1.55)), "y", 0.12))
        p(O, rond([(1.45, 0.95), (1.75, 0.9), (1.85, 0.6)] if y > 0 else [(-1.85, 0.6), (-1.75, 0.9), (-1.45, 0.95)], 16, "y", (x, 0, z)))
        p(S, rond([(1.7, 0.42), (2.05, 0.4), (2.1, 0.25)] if y > 0 else [(-2.1, 0.25), (-2.05, 0.4), (-1.7, 0.42)], 6, "y", (x, 0, z)))
    # Garde au-dessus de la lame.
    arc = [(x + 4.25 * math.cos(t), z + 4.25 * math.sin(t)) for t in np.linspace(0.35, 2.3, 10)]
    dedans = [(x + 3.95 * math.cos(t), z + 3.95 * math.sin(t)) for t in np.linspace(2.3, 0.35, 10)]
    p(C, prisme(arc + dedans, -0.95, 0.95, "y", 0.08))
    fin = [(x + 4.32 * math.cos(t), z + 4.32 * math.sin(t)) for t in np.linspace(0.35, 0.75, 4)] + [(x + 3.88 * math.cos(t), z + 3.88 * math.sin(t)) for t in np.linspace(0.75, 0.35, 4)]
    p(O, prisme(fin, -1.0, 1.0, "y", 0.05))
    for t in (1.0, 1.75):
        p(N, prisme([(x + r * math.cos(t + d), z + r * math.sin(t + d)) for r, d in ((1.0, -0.2), (4.0, -0.05), (4.0, 0.05), (1.0, 0.2))], 0.66, 1.0, "y", 0.04),
          prisme([(x + r * math.cos(t + d), z + r * math.sin(t + d)) for r, d in ((1.0, -0.2), (4.0, -0.05), (4.0, 0.05), (1.0, 0.2))], -1.0, -0.66, "y", 0.04))
    p.luit(bloc(-1.35, -1.05, -0.7, 0.7, -0.9, 0.2, 0.05))
    return p


def lame():
    p = Piece()
    n, r0, r1 = 16, 3.25, 3.85
    dents = []
    for i in range(n):
        t = i * TAU / n
        dents += [(r0 * math.cos(t), r0 * math.sin(t)), (r1 * math.cos(t + 0.06), r1 * math.sin(t + 0.06)), (r1 * math.cos(t + 0.16), r1 * math.sin(t + 0.16))]
    p(S, prisme(dents, -0.16, 0.16, "y", 0.0))
    p(N, rond([(-0.3, 1.3), (-0.24, 1.7), (0.24, 1.7), (0.3, 1.3)], 20, "y"))
    p(O, rond([(-0.22, 2.5), (-0.2, 2.7), (0.2, 2.7), (0.22, 2.5)], 28, "y"))
    p(S, rond([(-0.24, 1.75), (-0.21, 2.45), (0.21, 2.45), (0.24, 1.75)], 28, "y"))
    p.luit(*tour_de(rond([(-0.34, 0.12), (-0.3, 0.2), (0.3, 0.2), (0.34, 0.12)], 8, "y", (1.02, 0, 0)), 6, "y"))
    return p


def foreuse():
    p = Piece()
    x = FORET[0]
    collier(p, x, 2.45)
    p(C, *[va(m, x) for m in tour_de(prisme([(-0.75, -1.5), (0.75, -1.5), (0.95, 1.1), (-0.95, 1.1)], 2.2, 2.85, "y", 0.1), 6)])
    p(N, va(rond([(0.7, 1.9), (1.0, 2.2), (1.9, 2.0), (2.3, 1.3)], 20), x))
    p(O, va(rond([(1.2, 2.2), (1.26, 2.3), (1.6, 2.24), (1.66, 2.1)], 20), x))
    p(S, *[va(m, x) for m in tour_de(rond([(2.75, 0.3), (3.0, 0.3), (3.06, 0.18)], 6, "x"), 6, debut=math.pi / 2)])
    p.luit(*[va(m, x) for m in tour_de(bloc(-0.16, 0.16, 2.3, 2.62, -1.2, 0.9, 0.05), 6, debut=math.pi / 6)])
    return p


def foret():
    """Cône à trois lèvres torsadées, pointe vers le bas ; il tourne autour de son axe."""
    p = Piece()
    etapes = []
    for k in range(19):
        t = k / 18
        r = 2.15 * (1 - t) ** 0.8 + 0.06
        etapes.append([(r * (1 + 0.2 * math.cos(3 * a)) * math.cos(a + 3.6 * t), r * (1 + 0.2 * math.cos(3 * a)) * math.sin(a + 3.6 * t), -0.5 - 4.3 * t) for a in np.arange(21) * TAU / 21])
    p(S, loft(etapes[::-1]))
    p(N, rond([(-0.75, 2.0), (-0.65, 2.25), (0.0, 2.25), (0.1, 2.0)], 20))
    p(O, rond([(-0.95, 2.0), (-0.9, 2.12), (-0.72, 2.12)], 20))
    return p


def poing():
    p = Piece()
    collier(p, 0.2, 2.1)
    # Paume, quatre doigts repliés vers l'extérieur, pouce, plaque du dessus et réacteur derrière.
    p(N, bloc(-2.2, 2.6, -2.5, 2.5, -4.6, -1.1, 0.35))
    p(C, prisme([(-2.5, -3.6), (-2.5, -0.9), (-1.6, -0.4), (2.6, -0.4), (3.2, -1.2), (3.2, -2.0), (-1.4, -2.2)], -2.75, 2.75, "y", 0.25))
    for k in range(4):
        y = -2.05 + k * 1.37
        p(C, bloc(2.3, 4.35, y - 0.6, y + 0.6, -2.9, -1.2, 0.28))
        p(N, bloc(3.0, 4.1, y - 0.5, y + 0.5, -4.2, -2.7, 0.2))
        p(C, bloc(1.6, 4.0, y - 0.6, y + 0.6, -5.0, -3.9, 0.25))
        p(S, rond([(4.2, 0.42), (4.62, 0.34), (4.7, 0.16)], 10, "x", (0, y, -2.05)))
    for s in (-1, 1):
        p(O, bloc(-1.6, 1.8, *sorted((s * 2.45, s * 2.82)), -4.0, -3.2, 0.08))
    corps, feu = tuyere(1.7, 1.35, "x", (0, 0, -2.7))
    for m in (corps, feu):
        m[0][:, 0] = -m[0][:, 0] - 0.1
    p(N, (corps[0], [f[::-1] for f in corps[1]]))
    p.luit((feu[0], [f[::-1] for f in feu[1]]))
    for s in (-1, 1):
        corps, feu = tuyere(1.7, 0.7, "x", (0, s * 1.85, -2.1))
        for m in (corps, feu):
            m[0][:, 0] = -m[0][:, 0] - 0.1
        p(N, (corps[0], [f[::-1] for f in corps[1]]))
        p.luit((feu[0], [f[::-1] for f in feu[1]]))
    return p


def fourche():
    """Fourche électrique : deux électrodes et leurs bobines."""
    p = Piece()
    collier(p, 0.5, 2.2)
    p(C, prisme([(-1.6, -1.2), (2.7, -1.2), (2.4, -2.4), (-1.2, -2.4)], -2.6, 2.6, "y", 0.25))
    for s in (-1, 1):
        y = s * 1.75
        p(N, rond([(-3.3, 0.62), (-3.1, 0.82), (-2.2, 0.82)], 14, "z", (0.6, y, 0)))
        p(O, *[va(rond([(z - 0.13, 0.75), (z - 0.08, 0.98), (z + 0.08, 0.98), (z + 0.13, 0.75)], 14), 0.6, y) for z in (-2.95, -2.6)])
        pointe = [(0.0, -3.0), (0.62, -3.0), (0.95, -4.0), (0.55, -5.05), (0.25, -4.6), (0.38, -4.0)]
        p(S, prisme([(x * 1.0 + 0.3, z) for x, z in pointe], y - 0.28, y + 0.28, "y", 0.07))
        p.luit(rond([(-4.25, 0.1), (-4.1, 0.34), (-3.4, 0.34), (-3.25, 0.1)], 10, "z", (0.28, y - s * 0.55, 0)))
    p.luit(rond([(-3.5, 0.15), (-3.3, 0.5), (-2.9, 0.62), (-2.5, 0.62), (-2.3, 0.4)], 14, "z", (0.6, 0, 0)))
    p(N, couronne([(-2.95, 0.72), (-2.95, 0.9), (-2.6, 0.9), (-2.6, 0.72)], 16, "z", (0.6, 0, 0)))
    p(N, cable([(-1.4, 1.2, 0.4), (-2.2, 1.7, -0.6), (-1.6, 1.8, -1.6)], 0.2), cable([(-1.4, -1.2, 0.4), (-2.2, -1.7, -0.6), (-1.6, -1.8, -1.6)], 0.2))
    return p


# ---- Canons

def obusier():
    p = Piece()
    p(C, rond([(6.6, 0.8), (6.8, 1.15), (10.2, 1.3), (10.4, 1.1)], 20, "y"))
    p(O, rond([(7.5, 1.15), (7.55, 1.32), (8.1, 1.34), (8.15, 1.2)], 20, "y"))
    p(N, couronne([(10.3, 0.75), (10.3, 1.45), (10.6, 1.7), (12.9, 1.7), (13.1, 1.5), (13.1, 1.05), (12.0, 0.9)], 20, "y"))
    p(N, *[tourne(bloc(-0.22, 0.22, 11.0, 12.4, 1.55, 1.95, 0.06), a, "y") for a in np.arange(8) * TAU / 8])
    p.luit(couronne([(11.6, 0.55), (11.6, 0.98), (11.85, 0.98), (11.85, 0.55)], 20, "y"))
    # Freins de recul, dessus et dessous.
    for z in (-1.5, 1.5):
        p(S, rond([(2.4, 0.3), (6.9, 0.3)], 12, "y", (0, 0, z)))
        p(N, rond([(6.4, 0.3), (6.5, 0.5), (9.6, 0.5), (9.8, 0.3)], 14, "y", (0, 0, z)), rond([(1.4, 0.25), (1.6, 0.48), (3.0, 0.48), (3.2, 0.25)], 14, "y", (0, 0, z)))
    return p


def mitrailleur():
    """Moteur et chargeur ; le barillet, à part, tourne."""
    p = Piece()
    p(C, rond([(6.5, 0.9), (6.7, 1.45), (7.7, 1.45), (7.9, 1.2)], 20, "y"))
    p(O, rond([(6.95, 1.42), (7.0, 1.55), (7.35, 1.55), (7.4, 1.42)], 20, "y"))
    p(N, rond([(-0.6, 0.9), (-0.4, 1.35), (1.4, 1.35), (1.6, 1.0)], 16, "x", (0, 2.2, -1.5)))
    p(O, rond([(1.45, 1.05), (1.58, 1.0), (1.66, 0.7)], 16, "x", (0, 2.2, -1.5)))
    for k in range(7):  # bande de munitions
        t = k / 6
        p(S, va(bloc(-0.55, 0.55, -0.2, 0.2, -0.32, 0.32, 0.06), 0, 3.4 + 3.0 * t, -1.6 + 0.35 * math.sin(math.pi * t)))
    return p


def barillet():
    p = Piece()
    r = 0.92
    p(N, *tour_de(rond([(7.6, 0.24), (13.0, 0.24), (13.1, 0.34), (13.7, 0.34), (13.75, 0.2)], 10, "y", (r, 0, 0)), 6, "y"))
    for y in (8.6, 10.6, 12.5):
        p(C if y != 10.6 else O, rond([(y - 0.18, r * 0.8), (y - 0.12, r + 0.42), (y + 0.12, r + 0.42), (y + 0.18, r * 0.8)], 18, "y"))
    p.luit(*tour_de(rond([(13.6, 0.16), (13.8, 0.15), (13.86, 0.08)], 8, "y", (r, 0, 0)), 6, "y"))
    return p


def cryo():
    p = Piece()
    for s in (-1, 1):
        p(C, rond([(0.6, 0.5), (0.9, 0.85), (5.0, 0.85), (5.3, 0.5)], 16, "y", (s * 1.45, 0, 0.1)))
        p(N, rond([(5.2, 0.45), (5.35, 0.55), (5.7, 0.55), (5.8, 0.3)], 12, "y", (s * 1.45, 0, 0.1)), rond([(0.2, 0.3), (0.3, 0.55), (0.65, 0.55), (0.75, 0.4)], 12, "y", (s * 1.45, 0, 0.1)))
        p(N, cable([(s * 1.45, 5.7, 0.1), (s * 1.35, 6.6, 0.3), (s * 0.7, 7.1, 0.35)], 0.17))
        for y in (1.9, 3.0, 4.1):
            p.luit(rond([(y - 0.2, 0.7), (y - 0.14, 0.92), (y + 0.14, 0.92), (y + 0.2, 0.7)], 16, "y", (s * 1.45, 0, 0.1)))
    for k in range(5):
        y = 7.4 + k * 0.95
        p(N, rond([(y - 0.2, 0.55), (y - 0.14, 1.05 - k * 0.04), (y + 0.14, 1.05 - k * 0.04), (y + 0.2, 0.55)], 18, "y"))
        p.luit(rond([(y + 0.24, 0.5), (y + 0.3, 0.78), (y + 0.65, 0.78), (y + 0.71, 0.5)], 16, "y"))
    p(C, couronne([(12.0, 0.62), (12.0, 0.95), (13.0, 1.2), (13.1, 1.05), (12.4, 0.7)], 18, "y"))
    return p


def douille(x, y, z, long=1.5, r=0.24):
    """Une balle dans sa bande : la douille et l'ogive."""
    return [(O, rond([(-0.75, r * 0.9), (-0.7, r), (0.25, r), (0.45, r * 0.62)], 10, "x", (x, y, z))), (S, rond([(0.4, r * 0.55), (0.75, r * 0.5), (1.05, r * 0.12)], 10, "x", (x, y, z)))]


def autocanon():
    """Deux tubes jumelés dans un carter blindé, un tambour dessous et sa bande de balles."""
    p = Piece()
    p(C, prisme([(-1.75, -0.75), (-1.35, -1.25), (1.35, -1.25), (1.75, -0.75), (1.75, 0.75), (1.35, 1.25), (-1.35, 1.25), (-1.75, 0.75)], 6.2, 8.9, "y", 0.12))
    p(H, bloc(-1.2, 1.2, 6.7, 8.5, 1.2, 1.42, 0.06))
    p(O, prisme([(-1.82, -0.8), (-1.4, -1.32), (1.4, -1.32), (1.82, -0.8), (1.82, 0.8), (1.4, 1.32), (-1.4, 1.32), (-1.82, 0.8)], 8.15, 8.45, "y", 0.04))
    for s in (-1, 1):
        tube = [(8.6, 0.42), (12.2, 0.42), (12.3, 0.62), (13.7, 0.62), (13.85, 0.5), (13.85, 0.27), (13.2, 0.27)]
        p(N, rond(tube[:5] + [(13.85, 0.1)], 16, "y", (s * 0.86, 0, 0)))
        p(K, rond([(13.8, 0.2), (13.9, 0.27), (13.94, 0.1)], 12, "y", (s * 0.86, 0, 0)))
        for y in (9.4, 10.2, 11.0):  # manchon ajouré
            p(S, rond([(y - 0.18, 0.44), (y - 0.13, 0.6), (y + 0.13, 0.6), (y + 0.18, 0.44)], 14, "y", (s * 0.86, 0, 0)))
        for a in range(4):  # évents du frein de bouche
            p(K, va(tourne(bloc(-0.1, 0.1, 12.65, 13.35, 0.58, 0.66, 0.02), a * TAU / 4 + TAU / 8, "y"), s * 0.86))
    p(C, bloc(-1.5, 1.5, 10.55, 10.75, -0.75, 0.75, 0.06), bloc(-1.5, 1.5, 12.0, 12.2, -0.72, 0.72, 0.06))
    # Tambour, sous la culasse.
    p(N, rond([(-1.15, 1.25), (-1.0, 1.55), (1.0, 1.55), (1.15, 1.25)], 20, "x", (0, 4.2, -2.0)))
    for x in (-0.55, 0.55):
        p(C, rond([(x - 0.16, 1.5), (x - 0.12, 1.68), (x + 0.12, 1.68), (x + 0.16, 1.5)], 20, "x", (0, 4.2, -2.0)))
    p(O, rond([(1.12, 0.75), (1.28, 0.7), (1.34, 0.4)], 16, "x", (0, 4.2, -2.0)), rond([(-1.34, 0.4), (-1.28, 0.7), (-1.12, 0.75)], 16, "x", (0, 4.2, -2.0)))
    for k in range(6):
        t = k / 5
        for classe, m in douille(-0.15, 5.3 + 1.7 * t, -1.35 + 0.75 * t * t, r=0.25):
            p(classe, m)
    p.luit(bloc(-0.9, 0.9, 6.02, 6.24, -0.12, 0.12, 0.04), bloc(-0.35, 0.35, 7.0, 8.0, 1.4, 1.5, 0.04))
    return p


def pompe():
    """Gros tube court à bouche évasée, garde coulissante et cartouches sur le flanc."""
    p = Piece()
    p(C, rond([(5.4, 0.95), (5.6, 1.4), (7.8, 1.4), (8.0, 1.15)], 20, "y"))
    p(N, couronne([(7.8, 0.8), (7.8, 1.12), (11.6, 1.12), (12.0, 1.35), (13.3, 1.85), (13.5, 1.75), (13.3, 1.5), (12.3, 1.05), (11.6, 0.8)], 24, "y"))
    p(O, couronne([(12.9, 1.66), (12.95, 1.8), (13.25, 1.93), (13.3, 1.8)], 24, "y"))
    p(K, *[tourne(prisme([(-0.16, 11.9), (0.16, 11.9), (0.22, 12.9), (-0.22, 12.9)], 1.28, 1.72, "z", 0.03), a * TAU / 8, "y") for a in range(8)])
    # Tube à cartouches et garde striée, dessous.
    p(S, rond([(5.0, 0.4), (5.2, 0.55), (11.2, 0.55), (11.5, 0.35)], 14, "y", (0, 0, -1.75)))
    p(H, rond([(8.0, 0.7), (8.15, 0.95), (10.5, 0.95), (10.65, 0.7)], 14, "y", (0, 0, -1.75)))
    for y in np.arange(8.45, 10.4, 0.42):
        p(N, rond([(y - 0.08, 0.9), (y - 0.05, 1.03), (y + 0.05, 1.03), (y + 0.08, 0.9)], 14, "y", (0, 0, -1.75)))
    p(C, bloc(-0.42, 0.42, 10.9, 11.4, -2.0, -0.9, 0.08), bloc(-0.45, 0.45, 5.5, 6.3, -2.1, -0.9, 0.08))
    p(N, bloc(-0.28, 0.28, 5.9, 11.5, 1.08, 1.5, 0.06))  # rail
    for y in np.arange(6.3, 11.3, 0.6):
        p(S, bloc(-0.34, 0.34, y, y + 0.28, 1.46, 1.62, 0.03))
    for s in (-1, 1):  # cartouches en réserve
        p(N, bloc(*sorted((s * 1.35, s * 1.62)), 5.6, 7.9, -0.75, 0.75, 0.05))
        for k in range(4):
            q = (s * 1.86, 5.95 + k * 0.54, 0)
            p(O, rond([(-0.72, 0.2), (-0.68, 0.24), (-0.3, 0.24), (-0.26, 0.21)], 10, "z", q))
            p(C, rond([(-0.28, 0.215), (0.6, 0.215), (0.68, 0.14)], 10, "z", q))
    p.luit(couronne([(12.05, 0.55), (12.05, 0.98), (12.25, 0.98), (12.25, 0.55)], 20, "y"))
    return p


def precision():
    """Long rail : deux mâchoires qui guident une balle, des bobines, une lunette."""
    p = Piece()
    p(C, prisme([(-1.15, -0.5), (-0.7, -1.2), (0.7, -1.2), (1.15, -0.5), (1.15, 0.6), (0.7, 1.15), (-0.7, 1.15), (-1.15, 0.6)], 5.2, 8.2, "y", 0.12))
    for s in (-1, 1):
        rail = [(7.8, -0.55), (15.6, -0.42), (16.6, -0.1), (16.6, 0.2), (15.8, 0.62), (7.8, 0.75)]
        p(N, prisme(rail, *sorted((s * 0.42, s * 0.86)), "x", 0.06))
        p(C, prisme([(8.6, -0.3), (12.6, -0.22), (13.0, 0.1), (12.6, 0.45), (8.6, 0.5)], *sorted((s * 0.84, s * 1.02)), "x", 0.04))
        p(O, prisme([(14.4, -0.25), (15.0, -0.22), (15.25, 0.4), (14.65, 0.42)], *sorted((s * 0.84, s * 0.95)), "x", 0.02))
        p.luit(prisme([(8.4, 0.02), (15.4, 0.06), (15.4, 0.2), (8.4, 0.2)], *sorted((s * 0.34, s * 0.44)), "x", 0.0))
    for y in (8.7, 10.3, 11.9, 13.5):  # bobines
        p(N, couronne([(y - 0.3, 0.92), (y - 0.3, 1.15), (y - 0.2, 1.24), (y + 0.2, 1.24), (y + 0.3, 1.15), (y + 0.3, 0.92)], 8, "y"))
        p(S, *[tourne(bloc(-0.12, 0.12, y - 0.12, y + 0.12, 1.2, 1.34, 0.03), a * TAU / 4, "y") for a in range(4)])
    # Lunette.
    p(H, rond([(4.6, 0.45), (4.75, 0.62), (5.5, 0.62), (5.8, 0.42), (7.6, 0.42), (7.9, 0.66), (8.9, 0.66), (9.0, 0.5)], 16, "y", (0, 0, 2.15)))
    p(N, bloc(-0.22, 0.22, 5.9, 6.3, 1.05, 1.85, 0.05), bloc(-0.22, 0.22, 7.2, 7.6, 1.05, 1.85, 0.05))
    p.luit(rond([(8.92, 0.42), (9.02, 0.5), (9.06, 0.2)], 14, "y", (0, 0, 2.15)))
    # Chargeur et contrepoids.
    p(N, prisme([(5.6, -1.1), (7.4, -1.1), (7.1, -2.9), (5.3, -2.9)], -0.45, 0.45, "x", 0.08))
    p(O, prisme([(5.42, -2.4), (7.18, -2.4), (7.12, -2.7), (5.37, -2.7)], -0.5, 0.5, "x", 0.03))
    return p


# ---- Turbos

def reacteurs():
    """Gros réacteurs autour des turbos, un de chaque côté."""
    p = Piece()
    for s in (-1, 1):
        o = (s * 12.6, 0, 0)
        p(C, rond([(15.8, 2.3), (16.2, 2.75), (20.6, 3.0), (21.4, 2.6)], 22, "z", o))
        p(N, couronne([(21.2, 1.7), (21.2, 2.75), (22.6, 2.9), (23.3, 2.45), (23.0, 2.05), (22.0, 1.7)], 22, "z", o))
        p(N, *[va(tourne(bloc(-0.12, 0.12, 0.3, 2.2, 21.7, 22.5, 0.03), a), *o) for a in np.arange(8) * TAU / 8], rond([(21.4, 0.5), (22.9, 0.5), (23.3, 0.2)], 12, "z", o))
        p(O, rond([(17.4, 2.75), (17.5, 2.98), (18.2, 3.02), (18.3, 2.85)], 22, "z", o))
        p(N, *[va(tourne(prisme([(2.2, 16.0), (2.75, 16.0), (3.05, 13.6), (2.85, 13.5)], -0.75, 0.75, "y", 0.06), a), *o) for a in np.arange(9) * TAU / 9])
        p.luit(couronne([(15.4, 1.3), (15.4, 2.1), (15.8, 2.1), (15.8, 1.3)], 20, "z", o))
        # Aileron et support.
        p(C, prisme([(s * 15.3, 16.6), (s * 17.8, 19.2), (s * 17.8, 22.6), (s * 15.4, 20.6)][::s], -0.3, 0.3, "y", 0.12))
        p(O, prisme([(s * 17.1, 19.6), (s * 17.95, 20.4), (s * 17.95, 22.9), (s * 17.1, 22.0)][::s], -0.38, 0.38, "y", 0.06))
        p(N, bloc(*sorted((s * 8.4, s * 10.4)), -1.0, 1.0, 17.4, 19.6, 0.15))
    return p


def propulseurs():
    """Fusées couchées, pour les élans."""
    p = Piece()
    for s in (-1, 1):
        o = (s * 14.9, 0, 19.6)
        p(C, rond([(-3.6, 1.3), (-3.3, 1.7), (3.2, 1.75), (4.6, 1.2), (5.6, 0.4)], 20, "y", o))
        p(O, rond([(2.2, 1.7), (2.3, 1.86), (2.9, 1.86), (3.0, 1.7)], 20, "y", o), rond([(-2.6, 1.68), (-2.5, 1.82), (-2.1, 1.82), (-2.0, 1.68)], 20, "y", o))
        corps, feu = tuyere(3.5, 1.65, "y", o)
        for m in (corps, feu):
            m[0][:, 1] = -(m[0][:, 1])
        p(N, (corps[0], [f[::-1] for f in corps[1]]))
        p.luit((feu[0], [f[::-1] for f in feu[1]]))
        p(N, bloc(*sorted((s * 11.6, s * 13.6)), -1.6, 1.6, 18.8, 20.4, 0.15))
        for a in (0.6, -0.6):
            p(C, va(tourne(prisme([(-5.0, 1.4), (-1.0, 1.4), (-2.6, 3.3), (-5.0, 3.6)], -0.16, 0.16, "x", 0.05), a + (0 if s > 0 else 0), "y"), *o))
    return p


def verins():
    """Vérin et ressort de chaque côté du tibia."""
    p = Piece()
    g, c = np.array((1.6, 0, -0.6)), np.array((10.8, 0, -7.6))
    u = (c - g) / np.linalg.norm(c - g)
    w = np.array((-u[2], 0, u[0]))
    long = np.linalg.norm(c - g)
    for s in (-1, 1):
        y = np.array((0, s * 1.75, 0))
        au = lambda t: tuple(g + u * t * long + y)
        p(S, cable([au(0), au(0.5), au(1)], 0.24, 8, 2))
        p(N, cable([au(0.0), au(0.02), au(0.36)], 0.5, 10, 2))
        p(O, cable([au(0.36), au(0.38), au(0.41)], 0.62, 10, 2))
        p(N, cable([au(0.9), au(0.93), au(1.0)], 0.62, 10, 2))
        tours = 6
        helice = [tuple(g + u * (0.42 + 0.48 * k / (tours * 6)) * long + y + 0.66 * (w * math.cos(k * TAU / 6) + np.array((0, 1, 0)) * math.sin(k * TAU / 6))) for k in range(tours * 6 + 1)]
        p(O, cable(helice, 0.16, 5, 1))
        for t in (0.0, 1.0):
            p(N, rond([(0.6, 0.62), (2.3, 0.62), (2.4, 0.4)] if s > 0 else [(-2.4, 0.4), (-2.3, 0.62), (-0.6, 0.62)], 12, "y", tuple(g + u * t * long)))
    return p


# ---- Blindages

def epaule():
    """Plaque épaisse par-dessus la cuisse."""
    p = Piece()
    dehors = [(-1.6, 0.4), (0.4, 3.4), (4.4, 3.9), (6.9, 1.4), (6.7, -3.0), (4.8, -5.6), (2.6, -5.2), (1.2, -1.6)]
    petit = [(2.5 + (x - 2.5) * 0.72, -0.7 + (z + 0.7) * 0.72) for x, z in dehors]
    for s in (-1, 1):
        p(N, prisme(dehors, *sorted((s * 1.0, s * 1.7)), "y", 0.12))
        p(C, prisme(petit, *sorted((s * 1.6, s * 2.35)), "y", 0.25))
        p(S, *boulons([(-0.6, s * 1.6, 0.7), (4.1, s * 1.6, 3.2), (6.2, s * 1.6, 0.9), (5.0, s * 1.6, -4.6)], 0.26, "y", s))
    p(O, prisme([(0.2, 3.3), (0.5, 3.95), (4.6, 4.45), (7.4, 1.7), (7.2, -2.0), (6.6, -2.0), (6.8, 1.3), (4.3, 3.8)], -1.75, 1.75, "y", 0.1))
    return p


def plastron():
    """Pare-chocs blindé devant le corps."""
    p = Piece()
    def ecran(a, r0, r1, l, z0, z1, classe, b=0.25):
        m = prisme([(-l, z0 + 0.8), (-l * 0.8, z0), (l * 0.8, z0), (l, z0 + 0.8), (l, z1 - 0.8), (l * 0.8, z1), (-l * 0.8, z1), (-l, z1 - 0.8)], r0, r1, "y", b)
        p(classe, tourne(m, a))
    for k, a in enumerate((-0.62, 0.0, 0.62)):
        ecran(a, 10.6, 11.5, 3.3, 12.4, 20.4, N)
        ecran(a, 11.3, 12.3, 2.9, 13.0, 19.8, C)
        ecran(a, 12.1, 12.5, 2.4, 13.5, 14.7, H, 0.05)
        p(S, *[tourne(m, a) for m in boulons([(-2.2, 12.25, 18.9), (2.2, 12.25, 18.9)], 0.28, "y")])
        p.luit(tourne(bloc(-1.3, 1.3, 12.0, 12.45, 16.9, 17.3, 0.05), a))
    return p


def pointe(p, base, vers, long, r):
    vers = np.array(vers, float) / np.linalg.norm(vers)
    m = rond([(0, r * 1.35), (0.35, r * 1.35), (0.5, r), (long, 0.04)], 8, "z")
    n = rond([(-0.5, r * 1.5), (0.12, r * 1.6), (0.3, r * 1.2)], 8, "z")
    q = np.array(Vector((0, 0, 1)).rotation_difference(Vector(vers)).to_matrix())
    for classe, (v, f) in ((S, m), (N, n)):
        p(classe, (np.asarray(v) @ q.T + np.array(base), f))


def pointes():
    """Pointes d'acier sur la cuisse."""
    p = Piece()
    p(C, prisme([(4.2, 3.4), (4.7, 4.2), (7.3, 1.8), (7.4, -3.2), (5.4, -6.4), (4.6, -5.8), (6.4, -2.9), (6.4, 1.3)], -1.45, 1.45, "y", 0.15))
    for base, vers, long, r in (((6.1, 0, 3.0), (0.7, 0, 0.7), 3.6, 0.8), ((7.2, 0, 0.6), (1, 0, 0.25), 4.8, 0.9), ((7.2, 0, -2.4), (1, 0, -0.05), 4.2, 0.85), ((6.2, 0, -5.0), (0.9, 0, -0.4), 3.2, 0.75)):
        pointe(p, base, vers, long, r)
    return p


def herse():
    """Barre à pointes devant le corps."""
    p = Piece()
    for a in (-0.62, 0.0, 0.62):
        p(N, tourne(bloc(-4.2, 4.2, 10.9, 13.0, 15.0, 18.6, 0.3), a))
        p(O, tourne(bloc(-4.0, 4.0, 12.8, 13.25, 15.4, 16.2, 0.06), a))
        for x in (-2.8, 0, 2.8):
            c, s = math.cos(a), math.sin(a)
            pointe(p, (x * c - 13.0 * s, x * s + 13.0 * c, 17.3), (x * 0.08 * c - s, x * 0.08 * s + c, 0.16), 4.4, 0.75)
    return p


# ---- Poste de pilotage, derrière la tête

def poste():
    p = Piece()
    # Siège : baquet, coussins, appuie-tête.
    p(N, bloc(-4.0, 4.0, -16.2, -9.6, 21.2, 22.3, 0.2))
    p(C, prisme([(-4.4, 21.6), (-3.6, 20.4), (3.6, 20.4), (4.4, 21.6), (4.4, 23.0), (-4.4, 23.0)], -17.2, -10.4, "y", 0.25))
    p(K, bloc(-3.3, 3.3, -15.6, -9.4, 22.6, 23.5, 0.3))
    incline = lambda m: tourne(m, math.radians(9), "x", (0, -15.8, 23))
    p(C, incline(prisme([(-4.2, 22.6), (4.2, 22.6), (4.4, 29.0), (3.2, 34.2), (-3.2, 34.2), (-4.4, 29.0)], -17.4, -16.5, "y", 0.25)))
    p(K, incline(bloc(-2.7, 2.7, -16.7, -15.8, 23.6, 28.2, 0.3)), incline(bloc(-2.7, 2.7, -16.7, -15.8, 28.6, 33.2, 0.3)))
    deux(p, O, incline(prisme([(3.0, 23.4), (4.3, 23.4), (4.5, 29.0), (3.4, 33.6), (2.9, 33.4)], -16.9, -15.3, "y", 0.18)))
    p(K, incline(bloc(-1.7, 1.7, -17.1, -16.0, 34.8, 37.6, 0.35)))
    deux(p, S, incline(rond([(33.8, 0.2), (35.4, 0.2)], 8, "z", (0.9, -16.8, 0))))
    # Dos du siège : tôle, rayures, feux arrière, tuyaux.
    p(N, incline(bloc(-3.0, 3.0, -18.3, -17.2, 24.0, 32.6, 0.3)))
    p(H, incline(bloc(-2.7, 2.7, -18.5, -18.2, 24.6, 26.0, 0.05)))
    deux(p, N, incline(rond([(24.5, 0.5), (24.8, 0.85), (31.4, 0.85), (31.8, 0.5)], 14, "z", (3.4, -18.2, 0))))
    deux(p, O, incline(rond([(29.6, 0.86), (29.7, 0.98), (30.4, 0.98), (30.5, 0.86)], 14, "z", (3.4, -18.2, 0))))
    p.luit(incline(bloc(-2.2, 2.2, -18.55, -18.2, 30.6, 31.1, 0.04)), incline(bloc(-2.2, 2.2, -18.55, -18.2, 29.5, 30.0, 0.04)))
    # Repose-pieds.
    p(N, bloc(-3.4, 3.4, -9.2, -5.6, 19.0, 19.6, 0.12))
    p(H, bloc(-3.4, 3.4, -5.9, -5.3, 19.1, 19.9, 0.06))
    # Consoles de chaque côté : socle des manches, voyants.
    x, y, z = MANCHE[0], MANCHE[1] + RECULE, MANCHE[2]
    console = [(-14.6, 23.4), (-14.2, 25.0), (-11.6, 25.6), (-8.4, 25.6), (-7.4, 24.2), (-8.4, 22.6), (-12.0, 22.4)]
    deux(p, C, prisme(console, x - 1.15, x + 1.15, "x", 0.2))
    deux(p, N, rond([(z - 0.7, 0.85), (z - 0.25, 0.95), (z - 0.05, 0.7), (z + 0.1, 0.4)], 14, "z", (x, y, 0)), bloc(x - 0.85, x + 0.85, -14.0, -11.8, 25.2, 25.75, 0.08))
    deux(p, O, bloc(x + 1.05, x + 1.3, -13.6, -8.6, 24.0, 24.7, 0.05))
    deux(p, N, cable([(x, -12.5, 23.0), (x - 0.6, -13.6, 21.6), (3.4, -14.2, 21.2)], 0.45, 8, 3))
    for k in range(3):
        for s in (-1, 1):
            p.luit(bloc(s * x - 0.5, s * x + 0.5, -13.75 + k * 0.62, -13.4 + k * 0.62, 25.65, 25.85, 0.03))
    # Arceau de sécurité, feu au sommet.
    deux(p, N, cable([(4.6, -16.6, 21.8), (5.7, -18.0, 26.0), (5.6, -19.0, 33.5), (4.6, -18.6, 38.6), (2.4, -17.8, 41.4), (0, -17.6, 41.9)], 0.5, 10, 4))
    deux(p, O, cable([(5.62, -18.95, 32.6), (5.6, -19.0, 33.5), (5.52, -18.98, 34.4)], 0.6, 10, 2))
    p(N, cable([(-5.1, -18.8, 36.6), (0, -18.7, 36.4), (5.1, -18.8, 36.6)], 0.36, 8, 3))
    p(N, bloc(-2.2, 2.2, -18.3, -16.7, 41.9, 42.5, 0.12))
    p.luit(*[bloc(-1.9 + 1.35 * k, -0.8 + 1.35 * k, -17.2, -16.55, 42.0, 42.85, 0.08) for k in range(3)])
    p.corps[:] = [(c, va(m, 0, -RECULE)) for c, m in p.corps]
    p.lumiere[:] = [va(m, 0, -RECULE) for m in p.lumiere]
    # Bras qui portent le siège, posés sur le dôme du corps.
    r = RECULE
    deux(p, N, cable([(2.7, -8.0, 17.6), (2.8, -9.4, 19.6), (2.9, -11.5 - r, 21.2)], 0.6, 10, 4), cable([(2.9, -9.6, 16.6), (3.0, -11.8 - r / 2, 17.8), (3.0, -15.0 - r, 21.0)], 0.66, 10, 4))
    deux(p, S, cable([(1.2, -8.6, 17.2), (1.3, -10.6 - r / 2, 18.9), (1.3, -14.0 - r, 20.8)], 0.32, 8, 4))
    deux(p, O, rond([(17.0, 0.8), (17.1, 1.0), (17.7, 1.0), (17.8, 0.8)], 12, "z", (2.7, -7.9, 0)))
    return p


# ---- Vitre du poste : quatre arceaux de l'avant à l'arrière (le dernier est l'arceau de sécurité), six points chacun, du bas au sommet.
# En studs, repère de Roblox (x, y, z), côté droit ; l'autre est son reflet.
ARCS = np.array([
    [(1.55, 5.75, 2.20), (1.70, 7.2, 2.20), (1.65, 8.5, 2.50), (1.50, 9.60, 2.72), (1.00, 10.35, 2.95), (0, 10.50, 3.00)],
    [(2.55, 5.90, 3.10), (2.72, 7.2, 3.10), (2.68, 8.4, 3.30), (2.30, 9.70, 3.50), (1.35, 10.75, 3.70), (0, 11.00, 3.75)],
    [(2.50, 5.90, 4.70), (2.70, 7.2, 4.75), (2.65, 8.4, 4.80), (2.20, 9.75, 4.90), (1.25, 10.70, 5.00), (0, 10.95, 5.05)],
    [(1.35, 5.90, 5.20), (1.45, 7.2, 5.55), (1.42, 8.3, 5.68), (1.38, 9.20, 5.68), (0.95, 10.20, 5.55), (0, 10.55, 5.45)]])


def flanc(u, v):
    """Point du côté droit : `u` de 0 (avant) à 3 (arrière), `v` de 0 (bas) à 5 (sommet)."""
    i, j = min(int(u), 2), min(int(v), 4)
    a, b = u - i, v - j
    return (ARCS[i, j] * (1 - a) + ARCS[i + 1, j] * a) * (1 - b) + (ARCS[i, j + 1] * (1 - a) + ARCS[i + 1, j + 1] * a) * b


def gauche(u, v):
    return flanc(u, v) * (-1, 1, 1)


def face(u, v):
    """Pare-brise : `u` de -1 (gauche) à 1 (droite)."""
    q = flanc(0, v)
    return np.array([q[0] * u, q[1], q[2]])


def dos(u, v):
    """Vitre arrière, au-dessus du siège : `v` de 3 à 5."""
    q = flanc(3, v)
    return np.array([q[0] * u, q[1], q[2] + 0.02])


CARREAUX = ((flanc, (0, 3), (0.28, 5), 1), (gauche, (0, 3), (0.28, 5), -1), (face, (-1, 1), (0.28, 5), 1), (dos, (-1, 1), (3, 5), -1))  # sens : le dehors


def brute(nom, points, faces):
    """Maille telle quelle, points en studs (Roblox) : les faces restent tournées comme on les donne."""
    me = bpy.data.meshes.new(nom)
    me.from_pydata([(x / ECHELLE, -z / ECHELLE, y / ECHELLE) for x, y, z in points], [], faces)
    ob = bpy.data.objects.new(nom, me)
    bpy.context.collection.objects.link(ob)
    return ob


def dehors(f, u, v, sens):
    e = 1e-3
    n = np.cross(f(u + e, v) - f(u - e, v), f(u, v + e) - f(u, v - e))
    return n / np.linalg.norm(n) * sens


def triangle(points, faces, a, b, c, n, deux_faces=False):
    k = len(points)
    points += [a, b, c]
    t = (k, k + 1, k + 2)
    droit = np.dot(np.cross(np.subtract(b, a), np.subtract(c, a)), n) > 0
    faces.append(t if droit else t[::-1])
    if deux_faces:
        points += [a, b, c]
        faces.append(tuple(i + 3 for i in (t[::-1] if droit else t)))


def verre():
    points, faces = [], []
    for f, (u0, u1), (v0, v1), sens in CARREAUX:
        us = np.arange(u0, u1 + 1e-6, 0.25 if u1 - u0 > 2.5 else 0.5)
        vs = np.unique(np.r_[v0, np.arange(math.ceil(v0 * 4 + 0.5) / 4, v1 + 1e-6, 0.25)])
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                a, b, c, d = (f(us[i + x], vs[j + y]) for x, y in ((0, 0), (1, 0), (1, 1), (0, 1)))
                n = dehors(f, us[i] + 0.05, vs[j] + 0.03, sens)
                triangle(points, faces, a, b, c, n)
                triangle(points, faces, a, c, d, n)
    return brute("Vitre_Verre", points, faces)


def fissures(nom, impacts, graine):
    """Étoiles de fissures : (carreau, u, v, taille en studs) pour chaque impact."""
    g = np.random.default_rng(graine)
    points, faces = [], []

    def trait(f, sens, chemin, l0, l1):
        for k in range(len(chemin) - 1):
            (ua, va_), (ub, vb) = chemin[k], chemin[k + 1]
            a, b, n = f(ua, va_), f(ub, vb), dehors(f, (ua + ub) / 2, (va_ + vb) / 2, sens)
            w = np.cross(n, b - a)
            if np.linalg.norm(w) < 1e-6:
                continue
            w = w / np.linalg.norm(w)
            la, lb = l0 + (l1 - l0) * k / (len(chemin) - 1), l0 + (l1 - l0) * (k + 1) / (len(chemin) - 1)
            a, b = a + n * 0.025, b + n * 0.025
            triangle(points, faces, a - w * la, b - w * lb, b + w * lb, n)
            triangle(points, faces, a - w * la, b + w * lb, a + w * la, n)

    for quel, u0, v0, taille in impacts:
        f, (ua, ub), (va_, vb), sens = CARREAUX[quel]
        e = 1e-2
        du, dv = np.linalg.norm(f(u0 + e, v0) - f(u0 - e, v0)) / (2 * e), np.linalg.norm(f(u0, v0 + e) - f(u0, v0 - e)) / (2 * e)
        dedans = lambda q: ua + 0.03 < q[0] < ub - 0.03 and va_ + 0.03 < q[1] < vb - 0.03
        rayons, m = [], int(g.integers(8, 11))
        for r in range(m):
            angle, long = (r + g.uniform(-0.3, 0.3)) * TAU / m, taille * g.uniform(0.55, 1.15)
            q, chemin = np.array([u0, v0]), [np.array([u0, v0])]
            for _ in range(6):
                angle += g.uniform(-0.28, 0.28)
                q = q + np.array([math.cos(angle) / du, math.sin(angle) / dv]) * long / 6
                if not dedans(q):
                    break
                chemin.append(q)
            if len(chemin) > 2:
                trait(f, sens, chemin, 0.034, 0.008)
                if g.uniform() < 0.6 and len(chemin) > 4:  # une branche
                    q, b = chemin[3], angle + g.choice((-0.8, 0.8))
                    branche = [q, q + np.array([math.cos(b) / du, math.sin(b) / dv]) * long * 0.22, q + np.array([math.cos(b * 1.05) / du, math.sin(b * 1.05) / dv]) * long * 0.4]
                    if all(dedans(x) for x in branche):
                        trait(f, sens, branche, 0.018, 0.006)
            rayons.append(chemin)
        for tour_, epais in ((1, 0.024), (3, 0.014)):  # toile autour de l'impact
            for r in range(m):
                a, b = rayons[r], rayons[(r + 1) % m]
                if len(a) > tour_ and len(b) > tour_ and g.uniform() < 0.85:
                    trait(f, sens, [a[tour_], (a[tour_] + b[tour_]) / 2 * 0.94 + np.array([u0, v0]) * 0.06, b[tour_]], epais, epais)
        n = dehors(f, u0, v0, sens)
        centre, t1 = f(u0, v0) + n * 0.03, np.cross(n, (0.3, 1, 0.2))
        t1 = t1 / np.linalg.norm(t1)
        t2, bord = np.cross(n, t1), []
        for k in range(9):
            r = taille * g.uniform(0.05, 0.1)
            bord.append(centre + (t1 * math.cos(k * TAU / 9) + t2 * math.sin(k * TAU / 9)) * r)
        for k in range(9):
            triangle(points, faces, centre, bord[k], bord[(k + 1) % 9], n)
    return brute(nom, points, faces)


def eclats():
    """Ce qui reste accroché au cadre, une fois la vitre brisée."""
    g = np.random.default_rng(5)
    points, faces = [], []

    def bordure(f, bord, vers, long, sens):
        """`bord(t)` et `vers(t, r)` : place dans le carreau, sur le cadre et à la distance `r` du cadre."""
        t = 0.0
        while t < long - 0.05:
            pas = min(g.uniform(0.1, 0.3), long - t)
            if g.uniform() < 0.8:
                pointe_ = vers(t + pas * g.uniform(0.2, 0.8), g.uniform(0.12, 0.62) * (1.5 if g.uniform() < 0.2 else 1))
                a, b, c = f(*bord(t)), f(*bord(t + pas)), f(*pointe_)
                triangle(points, faces, a, b, c, dehors(f, *pointe_, sens), True)
            t += pas

    for f, sens in ((flanc, 1), (gauche, -1)):
        bordure(f, lambda t: (t, 0.28), lambda t, r: (t, 0.28 + r * 0.9), 3, sens)  # le rail du bas
        for u, s in ((1, 1), (1, -1), (3, -1), (0, 1)):  # les arceaux
            bordure(f, lambda t: (u, t + 0.28), lambda t, r: (u + s * r * 0.6, t + 0.28), 4.6, sens)
    bordure(face, lambda t: (t - 1, 0.28), lambda t, r: (t - 1, 0.28 + r), 2, 1)
    for s in (-1, 1):
        bordure(face, lambda t: (s, t + 0.28), lambda t, r: (s * (1 - r * 0.6), t + 0.28), 4.0, 1)
        bordure(dos, lambda t: (s, t + 3), lambda t, r: (s * (1 - r * 0.6), t + 3), 1.6, -1)
    return brute("Vitre_Eclats", points, faces)


def vitre():
    """Le cadre : arceaux, rail, pattes qui le tiennent au siège."""
    p = Piece()
    b = lambda q: (q[0] / ECHELLE, -q[2] / ECHELLE, q[1] / ECHELLE)
    ligne = lambda f, uv: [b(f(*q)) for q in uv]
    entier = lambda u: [(u, v) for v in (0, 1, 2, 3, 4, 5)]
    for f in (flanc, gauche):
        p(N, cable(ligne(f, entier(1)), 0.42, 8, 3))
        p(N, cable(ligne(f, entier(0)), 0.3, 8, 3))
        p(N, cable(ligne(f, [(0, 0), (1, 0), (2, 0), (3, 0)]), 0.44, 8, 3))
        p(O, cable(ligne(f, [(1, 1.55), (1, 2), (1, 2.35)]), 0.52, 8, 2))
        p(O, cable(ligne(f, [(1.35, 0), (1.65, 0)]), 0.54, 8, 2))
        # Tôle au-dessus du rail, jusqu'où commence la vitre.
        us = np.linspace(0, 3, 13)
        for i in range(12):
            coin = [f(us[i], 0), f(us[i + 1], 0), f(us[i + 1], 0.3), f(us[i], 0.3)]
            n = dehors(f, us[i] + 0.1, 0.15, 1 if f is flanc else -1) * 0.05
            p(C, (np.array([b(q + n) for q in coin] + [b(q - n) for q in coin]), [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]))
    p(N, cable(ligne(flanc, [(0, 5), (1, 5), (2, 5), (3, 5)]), 0.26, 8, 3))  # l'arête du toit
    bas = [b(face(u, v)) for u, v in ((-1, 0), (1, 0))]
    p(N, cable([bas[0], tuple((np.array(bas[0]) + bas[1]) / 2), bas[1]], 0.4, 8, 2))
    p(H, prisme([(bas[0][0], bas[0][2]), (bas[1][0], bas[1][2]), (bas[1][0], bas[1][2] + 1.7), (bas[0][0], bas[0][2] + 1.7)], bas[0][1] - 0.15, bas[0][1] + 0.15, "y", 0.05))
    # Pattes, du siège au rail.
    for z, large in ((3.55, 1.0), (4.75, 1.05)):
        deux(p, N, cable([(large / ECHELLE, -z / ECHELLE, 21.9), (1.8 / ECHELLE, -z / ECHELLE, 21.8), (2.5 / ECHELLE, -z / ECHELLE, 23.4)], 0.42, 8, 3))
    deux(p, O, *[boulon_ for boulon_ in (rond([(23.0, 0.3), (23.1, 0.62), (23.9, 0.62), (24.0, 0.3)], 10, "z", (2.52 / ECHELLE, -3.1 / ECHELLE, 0)),)])
    return p


def morceaux_vitre():
    """Ce qui n'a pas de peinture : le verre, deux étages de fissures, et les éclats qui restent."""
    return [verre(), fissures("Vitre_Fissures", ((0, 1.45, 2.3, 1.0), (1, 2.1, 3.3, 0.8), (2, 0.35, 2.6, 0.9)), 3),
            fissures("Vitre_Casse", ((0, 2.2, 1.5, 1.15), (0, 0.6, 3.4, 0.9), (0, 1.7, 4.2, 0.9), (1, 1.2, 1.6, 1.2), (1, 0.5, 3.0, 0.9), (1, 1.6, 4.3, 0.8), (2, -0.45, 3.3, 0.8), (2, -0.2, 1.5, 0.9), (3, 0.1, 4.0, 0.6)), 8), eclats()]


def manche():
    p = Piece()
    p(S, rond([(0, 0.2), (1.2, 0.2)], 10))
    p(N, rond([(0.0, 0.42), (0.3, 0.42), (0.6, 0.26)], 12))
    p(K, rond([(1.0, 0.3), (1.2, 0.42), (2.0, 0.36), (2.8, 0.44), (3.05, 0.3)], 12))
    p(O, rond([(1.02, 0.44), (1.1, 0.5), (1.26, 0.5), (1.32, 0.42)], 12))
    p(N, bloc(-0.4, 0.4, 0.2, 0.66, 2.4, 3.1, 0.08))
    p.luit(rond([(3.0, 0.24), (3.18, 0.24), (3.26, 0.14)], 10))
    return p


PIECES = (("Marteau", marteau), ("Scie", scie), ("ScieLame", lame), ("Foreuse", foreuse), ("ForeuseForet", foret), ("Poing", poing), ("Fourche", fourche),
          ("Obusier", obusier), ("Mitrailleur", mitrailleur), ("MitrailleurBarillet", barillet), ("Cryo", cryo),
          ("Reacteurs", reacteurs), ("Propulseurs", propulseurs), ("Verins", verins),
          ("Epaule", epaule), ("Plastron", plastron), ("Pointes", pointes), ("Herse", herse), ("Poste", poste), ("PosteManche", manche), ("Vitre", vitre),
          ("Autocanon", autocanon), ("Pompe", pompe), ("Precision", precision))
AXES = {"ScieLame": LAME, "ForeuseForet": FORET, "MitrailleurBarillet": BARILLET, "PosteManche": MANCHE}


def exporter(pieces, fichier="Modifs", liste=PIECES, mobiles=AXES):
    rbx = lambda a: ", ".join(f"{q:.4f}" for q in (a[0], a[2], -a[1]))
    lignes = []
    rang = {n: ((24 + (i % 5) * 52) * ECHELLE, (i // 5) * 60 * ECHELLE, 0) for i, (n, _) in enumerate(liste)}  # place de chaque pièce dans le fichier
    for nom, segment, ob in pieces:
        ob.data.transform(Matrix.Scale(ECHELLE, 4))
        v = np.array([x.co[:] for x in ob.data.vertices])
        c, t = A.milieu(v), np.ptp(v, 0)
        ob.data.transform(Matrix.Translation(-Vector(c)))
        o = np.array(rang[segment]) + c
        ob.location = Vector(o)
        lignes.append(f'\t\t{{ Nom = "{nom}", Segment = "{segment}", Triangles = {len(ob.data.polygons)}, Centre = Vector3.new({rbx(c)}), '
                      f'Taille = Vector3.new({rbx((t[0], -t[1], t[2]))}), Envoi = Vector3.new({rbx(o)}) }},')
    axes = "\n".join(f"\t\t{n} = Vector3.new({rbx(np.array(a) * ECHELLE)})," for n, a in mobiles.items())
    with open(os.path.join(ROOT, "src", "shared", "Robots", f"{fichier}Fiche.luau"), "w", encoding="utf-8") as f:
        f.write(f"--!strict\n-- Écrit par tools/modeles/{fichier.lower()}.py : ne pas modifier à la main.\n"
                "-- Centre et Taille : dans le repère du segment du robot qui porte la pièce. Envoi : place dans le fichier GLB. Axes : où se pose une\n"
                "-- pièce mobile, faite autour de son propre axe (le manche : à droite).\nreturn {\n\tAxes = {\n" + axes + "\n\t},\n\tPieces = {\n" + "\n".join(lignes) + "\n\t},\n}\n")
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "models", f"{fichier}.glb"), export_format="GLB", export_apply=True, export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    args = sys.argv[1:]
    choix = args[2:] if "--formes" in args else []
    pieces = D.construire([x for x in PIECES if not choix or x[0] in choix])
    if not choix or "Vitre" in choix:
        pieces += [(ob.name, "Vitre", ob) for ob in morceaux_vitre()]
    for nom, _, ob in pieces:
        v = np.array([x.co[:] for x in ob.data.vertices])
        print(f"  {nom} : {len(ob.data.polygons)} triangles, de {v.min(0).round(1)} à {v.max(0).round(1)}")
    if "--formes" in args:
        for nom, segment, ob in pieces:  # tout à la même hauteur, vu de près
            if segment in ("Reacteurs", "Propulseurs", "Plastron", "Herse", "Poste", "Vitre"):
                ob.data.transform(Matrix.Translation((0, 14 if segment in ("Poste", "Vitre") else 0, -19)))
            ob.data.transform(Matrix.Scale({"Poste": 1.0, "Vitre": 1.0, "Reacteurs": 0.7, "Propulseurs": 0.7}.get(segment, 1.8), 4))
        D.formes([x for x in pieces if x[0].endswith(("_Corps", "_Lumiere"))], args[args.index("--formes") + 1], 34, 2)
    else:
        obs = [o for n, _, o in pieces if n.endswith("Corps")]
        P.deplier(obs)
        r = P.releves(obs, 0.9, 0.08, True)
        P.enregistrer(D.peindre(r, [o.name for o in obs], 1.4), "Modifs_Tout", os.path.join(ROOT, "assets", "textures"))
        exporter(pieces)
