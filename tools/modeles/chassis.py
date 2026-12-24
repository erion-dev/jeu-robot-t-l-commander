"""Les autres robots que l'arachnide, sur le même squelette : le scorpion (deux queues à dard) et le crabe (carapace en pétales, grosses pinces).

  python3 tools/modeles/chassis.py                      écrit assets/models/Chassis.glb, sa fiche src/shared/Robots/ChassisFiche.luau et assets/textures/Chassis_Tout_*
  python3 tools/modeles/chassis.py --nu                 pareil, sans la peinture (rapide : pour juger la forme avec apercu.py --chassis Scorpion)
  python3 tools/modeles/chassis.py --formes image.png   image des formes seules, sans rien écrire
Puis python3 tools/envoyer_modele.py Chassis.

Mêmes repères et même échelle que modifs.py. Ce que chaque robot remplace du premier, et où vont ses pièces : Modifs.PiecesChassis.
  têtes     le repère de la tête déjà réduite (Arachnide.EchelleTete)
  cuisses   de la hanche (origine) au genou (1,4, 0, -8,4) : au repos, X est en haut et -Z vers l'extérieur
  tibias    du genou (origine) à la cheville (12,5, 0, -9,3)
  pinces    la cheville : X vers l'extérieur, Z en haut, le sol en Z = -5 ; _Int et _Ext tournent sur la charnière (2,8, -1,1) du robot
  queue     son pied : Y devant ; posée deux fois, penchée vers l'extérieur
  volet     sa charnière : Y vers l'extérieur ; posé tout autour du corps
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix

import decor as D
import modifs as X
import peinture as P
from armes import cable
from boss import CORNE, LAME, OEIL, PLAQUE, corne, courbe, croc, fuseau
from decor import C, H, K, N, O, S, Piece, bloc, boulons, couronne, miroir, prisme, rond, tourne, va
from modifs import deux, tour_de

DOS = [(1, -0.5), (0.86, 0.45), (0.45, 1), (-0.45, 1), (-0.86, 0.45), (-1, -0.5)]  # coupe d'une écaille : bombée dessus, plate dessous
ROND = [(math.cos(a), math.sin(a)) for a in np.arange(10) * math.pi / 5]


def collerette(p, z=26.2, r=5.4):
    """Bague sous la tête, autour du cou."""
    p(N, rond([(z - 0.9, r * 0.8), (z - 0.6, r), (z + 0.5, r), (z + 0.9, r * 0.75)], 24, "z", (0, 0.6, 0)))
    p(O, rond([(z - 0.3, r + 0.02), (z - 0.2, r + 0.2), (z + 0.2, r + 0.2), (z + 0.3, r + 0.02)], 24, "z", (0, 0.6, 0)))


# ---- Le scorpion

def scorpion_tete():
    """Tête en fer de lance, basse et longue ; six yeux, deux chélicères."""
    p = Piece()
    collerette(p)
    # Fond noir, puis le bouclier du dessus en trois écailles qui se recouvrent.
    p(N, fuseau([(0, -6.6, 28.6, 9.0, 3.4), (0, -2.0, 28.6, 16.4, 4.0), (0, 5.0, 28.0, 14.4, 4.0), (0, 11.6, 27.0, 8.2, 3.2), (0, 15.6, 26.2, 3.0, 2.0)], (1, 0, 0), ROND, 4))
    p(C, fuseau([(0, -7.4, 30.0, 7.6, 1.8), (0, -4.0, 30.6, 16.0, 3.0), (0, 1.8, 30.6, 17.4, 3.2), (0, 2.6, 30.4, 16.6, 2.4)], (1, 0, 0), DOS, 4))
    p(C, fuseau([(0, 1.0, 30.0, 14.0, 2.4), (0, 4.0, 30.0, 15.0, 2.8), (0, 8.8, 28.9, 11.6, 2.6), (0, 9.5, 28.6, 10.8, 2.0)], (1, 0, 0), DOS, 4))
    p(C, fuseau([(0, 8.0, 28.4, 9.4, 2.0), (0, 11.2, 27.7, 8.4, 2.4), (0, 15.8, 26.2, 3.6, 1.8), (0, 18.2, 25.2, 0.6, 0.6)], (1, 0, 0), DOS, 4))
    p(O, fuseau([(0, 3.4, 31.7, 1.3, 0.6), (0, 6.6, 31.0, 1.2, 0.7), (0, 9.2, 30.2, 0.9, 0.6)], (1, 0, 0), PLAQUE, 3), fuseau([(0, 10.4, 29.2, 0.9, 0.6), (0, 14.0, 28.0, 0.8, 0.6), (0, 16.6, 26.8, 0.3, 0.4)], (1, 0, 0), PLAQUE, 3))
    # Ailes de chaque côté, qui filent vers l'arrière.
    deux(p, C, fuseau([(6.2, 6.4, 28.0, 2.6, 1.4), (9.0, 2.2, 28.6, 4.4, 1.6), (11.2, -2.6, 29.4, 3.8, 1.3), (12.6, -8.0, 30.8, 0.1, 0.1)], (1, 0.4, 0), PLAQUE, 4))
    deux(p, O, fuseau([(7.9, 5.0, 28.2, 0.5, 1.5), (10.6, 0.6, 29.0, 0.6, 1.7), (12.0, -4.0, 29.9, 0.4, 1.2)], (1, 0.4, 0), PLAQUE, 3))
    # Yeux : une paire au milieu, deux petits de chaque côté.
    for (a, b, w) in (((1.5, 13.4, 28.2), (3.4, 11.0, 29.0), 1.1), ((4.5, 9.9, 28.9), (5.9, 7.6, 29.3), 0.9), ((6.4, 6.6, 29.2), (7.3, 4.8, 29.5), 0.7)):
        a, b = np.array(a), np.array(b)
        m = fuseau([(*a, 0.1, 0.2), (*(a * 0.5 + b * 0.5), w, 0.8), (*b, 0.1, 0.2)], (0.6, 0.4, 0.6), OEIL, 4)
        p.luit(m, miroir(m))
        deux(p, K, fuseau([(*(a - (0, 0, 0.3)), 0.5, 0.4), (*(a * 0.5 + b * 0.5 - (0, 0, 0.35)), w * 1.7, 0.9), (*(b - (0, 0, 0.3)), 0.5, 0.4)], (0.6, 0.4, 0.6), OEIL, 3))
    # Chélicères : deux petites cisailles sous le museau.
    deux(p, N, fuseau([(2.0, 10.6, 25.4, 2.6, 2.4), (3.4, 14.4, 24.4, 2.8, 2.6), (3.2, 16.8, 23.8, 2.0, 2.0)], (1, 0, 0), ROND, 3))
    deux(p, S, fuseau([(3.9, 15.8, 23.9, 1.8, 1.4), (4.0, 18.8, 23.0, 1.5, 1.1), (2.4, 21.4, 22.4, 0.05, 0.05)], (1, 0.2, 0), LAME, 5), fuseau([(2.3, 16.0, 23.7, 1.5, 1.2), (1.7, 18.6, 23.0, 1.2, 0.9), (0.9, 20.6, 22.5, 0.05, 0.05)], (-1, 0.2, 0), LAME, 4))
    # Fiches et antennes à l'arrière.
    deux(p, N, *[rond([(0, 0.34), (2.2, 0.34), (2.3, 0.5), (2.8, 0.5)], 8, "y", (x, -9.4, 29.6)) for x in (1.4, 2.8)])
    return p


ANNEAUX = 8  # de la queue
QUEUE = [(0, -0.6, -0.4, 4.6), (0, -4.8, 3.6, 4.7), (0, -8.2, 9.6, 4.6), (0, -7.8, 16.4, 4.3), (0, -3.2, 21.4, 3.9), (0, 3.6, 23.2, 3.5), (0, 9.8, 21.0, 3.1), (0, 12.8, 17.2, 2.8)]


def scorpion_queue():
    """Une queue articulée : huit anneaux, puis l'ampoule lumineuse et son dard, d'où part le harpon."""
    p = Piece()
    # Pied : fourche boulonnée sur le corps.
    p(N, rond([(-2.6, 2.3), (-2.2, 2.9), (2.2, 2.9), (2.6, 2.3)], 18, "x", (0, 0, 0)), rond([(-3.1, 1.2), (-3.0, 1.6), (3.0, 1.6), (3.1, 1.2)], 12, "x", (0, 0, 0)))
    p(O, *[rond([(s * 2.25 - 0.25, 2.95), (s * 2.25 - 0.15, 3.1), (s * 2.25 + 0.15, 3.1), (s * 2.25 + 0.25, 2.95)], 18, "x", (0, 0, 0)) for s in (-1, 1)])
    c = courbe(QUEUE, 20)
    p(N, cable([tuple(q[:3]) for q in c[::12]] + [tuple(c[-1][:3])], 1.15, 10, 3))
    long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c[:, :3], axis=0), axis=1))])
    a = lambda s: np.array([np.interp(s, long, c[:, k]) for k in range(4)])
    bouts = np.linspace(1.2, long[-1], ANNEAUX + 1)
    for i in range(ANNEAUX):
        d0, d1 = bouts[i], bouts[i + 1]
        pas = d1 - d0
        t = [a(d0 + pas * k) for k in (0.02, 0.2, 0.62, 0.94)]
        # Écaille bombée au dehors de la courbe, évasée vers le bout : elle recouvre l'anneau suivant.
        coupe = [(1, -0.55), (1.0, 0.25), (0.6, 0.92), (0, 1.12), (-0.6, 0.92), (-1.0, 0.25), (-1, -0.55), (-0.5, -0.86), (0.5, -0.86)]
        p(C, fuseau([(*t[0][:3], t[0][3] * 0.8, t[0][3] * 0.8), (*t[1][:3], t[1][3] * 0.94, t[1][3] * 0.94), (*t[2][:3], t[2][3], t[2][3]), (*t[3][:3], t[3][3] * 1.1, t[3][3] * 1.08)], (1, 0, 0), coupe, 2))
        m = a(d1 - pas * 0.04)
        p(N, fuseau([(*a(d1 - pas * 0.1)[:3], m[3] * 0.98, m[3] * 0.96), (*a(min(d1 + pas * 0.06, long[-1]))[:3], m[3] * 0.98, m[3] * 0.96)], (1, 0, 0), ROND, 1))
        # Crête, et un liseré orange une fois sur deux.
        e, f = a(d0 + pas * 0.3), a(d0 + pas * 0.86)
        d = (f - e)[:3] / np.linalg.norm((f - e)[:3])
        haut = np.cross(d, (-1.0, 0, 0))
        q = lambda x, k: tuple(x[:3] + haut * x[3] * k)
        p(S if i % 2 else O, fuseau([(*q(e, 0.42), 0.7, 1.2), (*q((e + f) / 2, 0.6), 0.8, 1.5), (*(np.array(q(f, 0.72)) + d * 1.1), 0.1, 0.1)], (1, 0, 0), PLAQUE, 2))
        if i % 2 == 0:
            for s in (-1, 1):
                p.luit(fuseau([(s * (e[3] / 2 * 1.0), *e[1:3], 0.55, 0.5), (s * (f[3] / 2 * 1.06), *f[1:3], 0.55, 0.5)], np.cross(d, (1, 0, 0)), PLAQUE, 1))
    # Ampoule et dard.
    bout, avant = c[-1][:3], (c[-1] - c[-4])[:3]
    avant = avant / np.linalg.norm(avant)
    o = lambda k, y=0.0, z=0.0: tuple(bout + avant * k + np.array((0, y, z)))
    p(N, fuseau([(*o(-0.4), 2.7, 2.7), (*o(0.8), 3.3, 3.3), (*o(1.6), 3.0, 3.0)], (1, 0, 0), ROND, 2))
    p.luit(fuseau([(*o(1.2), 2.6, 2.6), (*o(2.4), 3.7, 3.7), (*o(4.2), 3.3, 3.3), (*o(5.0), 2.0, 2.0)], (1, 0, 0), ROND, 3))
    for k in range(4):
        ang = k * math.pi / 2 + math.pi / 4
        u = np.array((math.cos(ang), 0, 0)) + np.cross(avant, (1, 0, 0)) * math.sin(ang)
        p(C, fuseau([(*(np.array(o(0.9)) + u * 1.5), 1.5, 0.6), (*(np.array(o(2.6)) + u * 2.05), 1.7, 0.7), (*(np.array(o(5.2)) + u * 1.2), 0.9, 0.6)], np.cross(avant, u), PLAQUE, 3))
    p(N, fuseau([(*o(4.6), 2.7, 2.7), (*o(5.4), 2.6, 2.6), (*o(6.0), 1.8, 1.8)], (1, 0, 0), ROND, 1))
    p(S, fuseau([(*o(5.6), 1.7, 1.7), (*o(7.8, 0.7, 0.3), 1.3, 1.3), (*o(9.6, 2.0, 1.4), 0.7, 0.7), (*o(10.8, 3.4, 2.9), 0.03, 0.03)], (1, 0, 0), CORNE, 4))
    deux(p, S, fuseau([(*o(6.2), 0.5, 1.2), (0.9, *o(7.2, -0.2)[1:], 0.4, 1.0), (1.9, *o(6.2, -0.8, 0.2)[1:], 0.05, 0.05)], (0, 1, 0), PLAQUE, 3))  # barbillons
    return p


def scorpion_socle():
    """Bras qui portent les deux queues, et bavette sous la tête."""
    p = Piece()
    deux(p, N, cable([(6.4, -5.4, 17.6), (9.4, -7.2, 20.6), (13.0, -9.0, 23.6)], 1.25, 10, 4), cable([(4.4, -8.4, 17.6), (8.4, -10.6, 20.0), (12.6, -10.4, 23.0)], 0.7, 8, 4))
    deux(p, C, fuseau([(6.8, -4.2, 20.0, 2.0, 1.0), (9.8, -6.0, 22.8, 3.0, 1.3), (12.6, -7.6, 25.6, 2.4, 1.0)], (0.4, 1, 0), PLAQUE, 3))
    # Peignes, sous le ventre : deux rangées de lames.
    for k in range(5):
        a = 0.35 + k * 0.2
        q = np.array((math.sin(a) * 9.6, math.cos(a) * 9.6, 11.4))
        v = np.array((math.sin(a), math.cos(a), -0.9))
        deux(p, S, fuseau([(*(q - v), 1.5, 0.7), (*(q + v * 1.2), 1.2, 0.5), (*(q + v * 2.6 - (0, 0, 0.8)), 0.05, 0.05)], (math.cos(a), -math.sin(a), 0), LAME, 2))
    deux(p, C, fuseau([(1.2, 10.9, 14.6, 3.2, 1.1), (5.4, 9.6, 14.4, 3.4, 1.2), (8.8, 6.6, 14.4, 2.4, 0.9)], (0, 0, 1), PLAQUE, 4))
    deux(p, O, fuseau([(1.4, 11.4, 13.4, 0.5, 1.2), (5.6, 10.1, 13.2, 0.5, 1.3), (8.8, 7.1, 13.4, 0.4, 0.9)], (0, 0, 1), PLAQUE, 4))
    return p


def scorpion_cuisse():
    """Cuisse fine, éperon dressé vers l'arrière."""
    p = Piece()
    flanc = [(-1.4, 1.0), (1.6, 2.6), (4.2, 1.8), (5.4, -1.4), (4.8, -5.4), (3.0, -8.0), (0.8, -7.2), (0.2, -3.0)]
    petit = [(2.3 + (x - 2.3) * 0.7, -2.4 + (z + 2.4) * 0.72) for x, z in flanc]
    p(N, prisme(flanc, -1.0, 1.0, "y", 0.2))
    for s in (-1, 1):
        p(C, prisme(petit, *sorted((s * 0.9, s * 1.55)), "y", 0.28))
        p(S, *boulons([(0.2, s * 1.0, 0.8), (3.4, s * 1.0, -6.4)], 0.3, "y", s))
    p(C, fuseau([(3.4, 0, 2.0, 2.4, 2.2), (5.4, 0, -0.6, 2.6, 2.3), (5.6, 0, -4.0, 2.2, 2.0), (4.2, 0, -7.2, 1.0, 1.2)], (1, 0, 0), DOS, 4))
    p(S, fuseau([(5.0, 0, 0.8, 2.8, 1.4), (8.0, 0, 1.4, 2.0, 1.0), (11.0, 0, 3.4, 0.05, 0.05)], (0.2, 0, -1), LAME, 4))
    p(O, fuseau([(4.8, 0, -1.6, 0.9, 2.5), (5.9, 0, -2.0, 0.9, 2.5), (6.2, 0, -2.2, 0.4, 1.4)], (0, 0, 1), PLAQUE, 2))
    return p


def scorpion_tibia():
    """Faux : dos cambré, tranchant intérieur, ergot au talon."""
    p = Piece()
    dos = [(0.2, 0, 0.8, 2.6, 1.9), (4.0, 0, 2.6, 3.4, 2.1), (8.6, 0, 1.2, 3.3, 2.0), (11.8, 0, -3.0, 2.8, 1.9), (12.7, 0, -8.0, 1.9, 1.7)]
    p(C, fuseau(dos, (0.5, 0, 1), PLAQUE, 5))
    p(N, fuseau([(0.8, 0, -0.6, 1.8, 1.3), (4.4, 0, 0.6, 2.4, 1.3), (8.0, 0, -0.8, 2.4, 1.3), (10.4, 0, -4.2, 2.2, 1.3), (11.6, 0, -8.2, 1.4, 1.2)], (0.5, 0, 1), PLAQUE, 4))
    p(S, fuseau([(4.0, 0, 3.8, 1.6, 0.9), (8.4, 0, 3.4, 2.2, 0.9), (12.4, 0, 0.6, 2.4, 0.8), (15.0, 0, -4.4, 1.2, 0.5), (15.6, 0, -7.4, 0.05, 0.05)], (0.7, 0, 0.7), LAME, 4))
    for s in (-1, 1):
        p(O, fuseau([(9.6, s * 1.0, 0.8, 0.8, 0.4), (11.2, s * 1.0, -1.8, 0.8, 0.4), (11.9, s * 0.96, -4.4, 0.6, 0.4)], (0.7, 0, 0.5), PLAQUE, 3))
        p.luit(fuseau([(3.4, s * 1.05, 2.0, 0.5, 0.35), (6.0, s * 1.08, 2.2, 0.8, 0.4), (8.4, s * 1.05, 1.2, 0.5, 0.35)], (0, 0, 1), PLAQUE, 3))
    return p


def machoire(x0, gros, dents, pointu):
    """Une mâchoire du côté extérieur ; `gros` : bombée au dehors. La charnière est en (2,8, 0, -1,1), le sol en Z = -5."""
    p = Piece()
    e = 1.0 + 0.55 * gros
    p(N, rond([(-1.35 * e, 0.9), (-1.2 * e, 1.25), (1.2 * e, 1.25), (1.35 * e, 0.9)], 14, "y", (2.8, 0, -1.1)))
    dos = [(2.4, 0, 0.4, 2.0, 2.0 * e), (4.2 + 1.9 * gros, 0, -0.9, 2.4 + 1.0 * gros, 2.5 * e), (4.4 + 1.7 * gros, 0, -2.9, 2.2 + 0.9 * gros, 2.2 * e), (x0 + 1.1, 0, -4.4, 1.5 + 0.3 * gros, 1.5 * e), (x0, 0, -4.95, 0.5, 0.6)]
    p(C, fuseau(dos, (1, 0, 0.3), DOS, 5))
    p(S, fuseau([(3.0 + 0.8 * gros, 0, -1.6, 1.1, 1.0 * e), (3.1 + 0.8 * gros, 0, -3.2, 1.3, 1.0 * e), (x0 + 0.2, 0, -4.5, 0.9, 0.8 * e), (x0 - pointu, 0, -4.95, 0.05, 0.05)], (-1, 0, 0), LAME, 4))
    for z, l in dents:
        p(S, fuseau([(3.0 + 0.8 * gros, 0, z + 0.45, 0.4, 1.0 * e), (2.0 + 0.6 * gros - l, 0, z, 0.7, 0.8 * e), (3.0 + 0.8 * gros, 0, z - 0.45, 0.4, 1.0 * e)], (1, 0, 0), PLAQUE, 1))
    for s in (-1, 1):
        q = 4.3 + 1.8 * gros
        p(O, fuseau([(q - 0.2, s * 1.0 * e, -0.2, 0.9, 0.5), (q + 0.3, s * 1.1 * e, -1.5, 1.0, 0.6), (q, s * 1.0 * e, -2.8, 0.8, 0.5)], (1, 0, 0), PLAQUE, 3))
    return p


def reflets(pieces):
    """L'autre mâchoire (_Int) : le reflet de celle de dehors, avec la même peinture."""
    for nom, segment, ob in list(pieces):
        if segment.endswith("Ext"):
            autre = ob.copy()
            autre.data, autre.name = ob.data.copy(), nom.replace("Ext_", "Int_")
            autre.data.name = autre.name  # Roblox peut nommer la pièce d'après sa forme
            bpy.context.collection.objects.link(autre)
            autre.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
            autre.data.flip_normals()
            pieces.append((autre.name, segment.replace("Ext", "Int"), autre))


scorpion_ext = lambda: machoire(1.0, 0.0, ((-2.4, 0.1), (-3.5, 0.2)), 0.6)
crabe_ext = lambda: machoire(1.3, 1.0, ((-1.9, 0.0), (-2.9, 0.3), (-3.9, 0.2)), 0.5)


def scorpion_gant():
    """Paume effilée au-dessus de la cheville."""
    p = Piece()
    p(N, rond([(-0.9, 2.0), (-0.6, 2.5), (1.4, 2.5), (1.8, 1.9)], 16))
    p(C, fuseau([(0, 0, -0.6, 6.0, 4.4), (0, 0, 1.6, 6.6, 4.8), (0, 0, 4.4, 4.8, 3.8), (0, 0, 6.2, 2.8, 2.6)], (1, 0, 0), CORNE, 4))
    p(O, fuseau([(0, 0, 1.0, 6.8, 5.0), (0, 0, 1.7, 6.9, 5.1)], (1, 0, 0), CORNE, 1))
    deux(p, S, fuseau([(3.0, 0, 1.4, 2.0, 1.2), (4.8, 0, 3.2, 1.4, 0.9), (5.6, 0, 6.0, 0.05, 0.05)], (0.6, 0, -0.6), LAME, 3))
    return p


# ---- Le crabe

def crabe_tete():
    """Tête large et plate, deux yeux au bout de tiges, bouche en grille."""
    p = Piece()
    collerette(p, 26.0, 6.0)
    p(N, fuseau([(-12.4, 1.8, 28.0, 3.0, 2.0), (-8.0, 3.0, 28.2, 10.0, 3.8), (0, 3.0, 28.4, 15.0, 4.6), (8.0, 3.0, 28.2, 10.0, 3.8), (12.4, 1.8, 28.0, 3.0, 2.0)], (0, 1, 0), ROND, 4))
    # Dessus : trois écailles larges, bord dentelé devant.
    p(C, fuseau([(-13.6, 0.8, 28.8, 3.0, 1.4), (-9.0, 2.0, 30.0, 10.4, 2.8), (0, 2.2, 30.8, 14.6, 3.2), (9.0, 2.0, 30.0, 10.4, 2.8), (13.6, 0.8, 28.8, 3.0, 1.4)], (0, 1, 0), DOS, 5))
    p(O, fuseau([(-9.6, 7.0, 29.4, 0.8, 1.0), (-5.0, 8.7, 30.0, 0.9, 1.2), (0, 9.3, 30.2, 1.0, 1.3), (5.0, 8.7, 30.0, 0.9, 1.2), (9.6, 7.0, 29.4, 0.8, 1.0)], (0, 1, 0), PLAQUE, 4))
    for x, y, l in ((1.7, 9.2, 2.2), (5.0, 8.5, 2.4), (8.2, 7.4, 2.4), (11.0, 5.6, 2.6)):
        deux(p, C, fuseau([(x, y - 1.6, 29.3, 2.9, 1.8), (x * 1.03, y + 0.4, 29.0, 2.3, 1.4), (x * 1.08, y + l, 28.5, 0.1, 0.1)], (1, 0, 0), DOS, 2))
    # Bouche : deux volets et des barreaux.
    deux(p, C, fuseau([(0.5, 9.4, 26.2, 2.6, 1.2), (3.4, 9.2, 26.2, 3.4, 1.4), (6.6, 7.6, 26.6, 2.2, 1.0)], (0, 0, 1), PLAQUE, 3))
    deux(p, S, *[bloc(x - 0.22, x + 0.22, 8.6, 10.3, 24.7, 27.4, 0.06) for x in (1.2, 2.4, 3.6, 4.8)])
    p.luit(fuseau([(-5.6, 8.3, 26.1, 1.4, 0.8), (0, 9.2, 25.9, 1.6, 0.8), (5.6, 8.3, 26.1, 1.4, 0.8)], (0, 0, 1), PLAQUE, 3))
    # Yeux, au bout de leurs tiges.
    for s in (-1, 1):
        tige = [(s * 6.2, 6.0, 31.0), (s * 7.0, 7.0, 33.4), (s * 7.6, 7.8, 35.6)]
        p(N, cable(tige, 0.75, 10, 4), rond([(30.6, 1.5), (31.0, 1.8), (31.9, 1.8), (32.3, 1.2)], 14, "z", (s * 6.4, 6.2, 0)))
        p(C, rond([(-1.5, 1.2), (-0.9, 1.9), (0.5, 2.05), (0.9, 1.75), (1.0, 1.2)], 18, "y", (s * 7.8, 8.0, 36.8)))
        p(O, rond([(0.0, 2.05), (0.1, 2.2), (0.5, 2.2), (0.6, 2.05)], 18, "y", (s * 7.8, 8.0, 36.8)))
        p.luit(rond([(0.7, 1.7), (1.3, 1.45), (1.75, 0.9), (1.95, 0.2)], 18, "y", (s * 7.8, 8.0, 36.8)))
    deux(p, S, *boulons([(3.4, -2.4, 32.2), (6.6, -1.2, 31.7), (6.8, 4.2, 31.6)], 0.34, "z"))
    return p


VOLETS = tuple(math.radians(a) for a in (0, 47, -47, 94, -94, 137, -137))
CHARNIERES = tuple({0: (0, 10.4, 24.4), 47: (7.7, 7.6, 24.4), 94: (10.6, -0.7, 24.4), 137: (11.4, -9.8, 24.4)}[a] for a in (0, 47, 94, 137))


def crabe_volet():
    """Un pétale de la carapace : couché au-dessus des pattes ; il se dresse quand elle se ferme."""
    p = Piece()
    rang = [(0.0, 0.0, 6.6, 0.9), (2.4, 1.0, 9.6, 1.5), (6.0, 1.3, 13.2, 1.8), (9.2, 0.6, 14.6, 1.7), (11.4, -0.9, 13.4, 1.1)]
    arche = [(1, -0.9), (0.98, -0.2), (0.66, 0.75), (0, 1.25), (-0.66, 0.75), (-0.98, -0.2), (-1, -0.9), (0, -0.5)]
    p(N, fuseau([(0, y, z - 0.55, w * 0.97, e) for y, z, w, e in rang], (1, 0, 0), arche, 3))
    p(C, fuseau([(0, y, z + 0.1, w * 0.9, e * 0.95) for y, z, w, e in rang[:3]] + [(0, 7.6, 1.15, 12.4, 1.6)], (1, 0, 0), arche, 3))
    p(C, fuseau([(0, 7.9, 0.9, 12.6, 1.5), (0, 9.4, 0.65, 13.2, 1.6), (0, 11.6, -0.8, 12.2, 1.0), (0, 12.2, -1.5, 9.8, 0.5)], (1, 0, 0), arche, 3))
    p.luit(fuseau([(0, 7.55, 0.85, 12.3, 1.35), (0, 7.95, 0.8, 12.4, 1.35)], (1, 0, 0), arche, 1))
    for x in (-4.6, -1.6, 1.6, 4.6):  # dents du bord
        p(C, fuseau([(x, 10.8, -0.3 - abs(x) * 0.05, 2.2, 1.3), (x * 1.04, 12.6, -1.4, 1.7, 1.0), (x * 1.1, 14.2, -2.6, 0.1, 0.1)], (1, 0, 0), DOS, 2))
    for x, y, z, r in ((0, 3.6, 2.5, 0.8), (-2.6, 5.6, 2.45, 0.62), (2.6, 5.6, 2.45, 0.62), (0, 9.6, 2.35, 0.7), (-3.6, 9.4, 1.95, 0.55), (3.6, 9.4, 1.95, 0.55)):  # tubercules
        p(O if y == 3.6 else S, rond([(z - 0.7, r * 1.1), (z - 0.2, r), (z + 0.2, r * 0.6), (z + 0.32, r * 0.1)], 10, "z", (x, y, 0)))
    p(N, rond([(-3.0, 0.7), (-2.9, 0.95), (2.9, 0.95), (3.0, 0.7)], 12, "x", (0, 0, 0)))
    p(O, *[rond([(x - 0.4, 0.97), (x - 0.3, 1.12), (x + 0.3, 1.12), (x + 0.4, 0.97)], 12, "x", (0, 0, 0)) for x in (-2.2, 2.2)])
    return p


def crabe_socle():
    """Couronne qui porte les volets, tout autour du corps."""
    p = Piece()
    avant = [(x, y, z - 0.6) for x, y, z in CHARNIERES]
    fer = [(-x, y, z) for x, y, z in avant[:0:-1]] + avant
    p(N, cable(fer, 1.0, 10, 3))
    for x, y, z in avant:
        for s in (1, -1) if x else (1,):
            v = np.array((s * x, y, 0)) / math.hypot(x, y)
            p(N, cable([(*(v[:2] * 7.2), 17.6), (*(v[:2] * 9.4), 20.4), (s * x, y, z)], 0.8, 8, 3))
            p(S, rond([(z - 0.7, 1.3), (z - 0.5, 1.55), (z + 0.3, 1.55), (z + 0.6, 1.1)], 12, "z", (s * x, y, 0)))
    # Plastron arrondi, devant.
    p(C, fuseau([(-8.6, 7.6, 14.6, 4.0, 1.2), (-4.6, 11.0, 14.4, 5.6, 1.6), (0, 12.2, 14.2, 6.2, 1.8), (4.6, 11.0, 14.4, 5.6, 1.6), (8.6, 7.6, 14.6, 4.0, 1.2)], (0, 0, 1), PLAQUE, 4))
    p(H, fuseau([(-4.4, 12.0, 12.4, 1.2, 0.6), (0, 13.1, 12.2, 1.2, 0.6), (4.4, 12.0, 12.4, 1.2, 0.6)], (0, 0, 1), PLAQUE, 4))
    p.luit(fuseau([(-4.4, 12.0, 16.2, 0.6, 0.6), (0, 13.1, 16.2, 0.7, 0.6), (4.4, 12.0, 16.2, 0.6, 0.6)], (0, 0, 1), PLAQUE, 4))
    return p


def crabe_cuisse():
    """Cuisse trapue."""
    p = Piece()
    flanc = [(-1.6, 1.2), (0.8, 3.0), (4.0, 2.6), (6.0, -0.4), (5.8, -5.0), (3.4, -8.2), (0.6, -7.4), (-0.2, -3.0)]
    petit = [(2.4 + (x - 2.4) * 0.74, -2.5 + (z + 2.5) * 0.76) for x, z in flanc]
    p(N, prisme(flanc, -1.5, 1.5, "y", 0.3))
    for s in (-1, 1):
        p(C, prisme(petit, *sorted((s * 1.4, s * 2.3)), "y", 0.45))
        p(S, *boulons([(-0.4, s * 1.5, 0.9), (3.4, s * 1.5, -7.0), (4.9, s * 1.5, 0.4)], 0.34, "y", s))
    p(C, fuseau([(3.6, 0, 2.6, 2.6, 3.0), (6.0, 0, -0.2, 3.0, 3.6), (6.0, 0, -4.6, 2.6, 3.4), (4.0, 0, -8.0, 1.2, 2.2)], (1, 0, 0), DOS, 4))
    p(O, fuseau([(5.2, 0, -2.0, 1.0, 4.0), (7.0, 0, -2.4, 1.0, 3.8), (7.4, 0, -2.6, 0.4, 2.4)], (0, 0, 1), PLAQUE, 2))
    return p


def crabe_tibia():
    """Tibia épais et bosselé."""
    p = Piece()
    p(C, fuseau([(0.0, 0, 0.8, 3.4, 3.2), (3.8, 0, 2.2, 5.0, 3.9), (8.4, 0, 0.8, 5.2, 4.0), (11.6, 0, -3.2, 4.4, 3.6), (12.8, 0, -7.8, 2.8, 2.8)], (0.5, 0, 1), [(1, -0.35), (0.9, 0.5), (0.4, 1), (-0.5, 0.95), (-1, 0.5), (-1, -0.5), (-0.5, -0.95), (0.4, -1), (0.9, -0.5)], 5))
    p(N, fuseau([(0.6, 0, -1.2, 2.2, 2.4), (4.6, 0, -0.6, 3.0, 2.6), (8.2, 0, -2.4, 3.0, 2.6), (10.4, 0, -5.4, 2.4, 2.4), (11.6, 0, -8.6, 1.8, 2.2)], (0.5, 0, 1), PLAQUE, 4))
    for x, z, r in ((3.6, 4.6, 0.9), (7.2, 4.6, 1.05), (10.6, 2.6, 1.05), (13.2, -0.8, 0.9), (14.4, -4.4, 0.7)):
        v = np.array((x - 6.6, z + 4.0)) / math.hypot(x - 6.6, z + 4.0)
        p(S, fuseau([(x - v[0] * 0.8, 0, z - v[1] * 0.8, r * 2.4, r * 2.4), (x + v[0] * 0.5, 0, z + v[1] * 0.5, r * 1.8, r * 1.8), (x + v[0] * 1.6, 0, z + v[1] * 1.6, r * 0.3, r * 0.3)], (-v[1], 0, v[0]), CORNE, 2))
    for s in (-1, 1):
        p(O, fuseau([(10.4, s * 1.8, 0.2, 1.0, 0.6), (11.9, s * 1.75, -2.6, 1.0, 0.6), (12.6, s * 1.5, -5.4, 0.8, 0.5)], (0.7, 0, 0.5), PLAQUE, 3))
        p.luit(rond([(s * 1.75, 0.6), (s * 1.95, 1.0), (s * 2.12, 1.0), (s * 2.18, 0.7)][::s], 18, "y", (6.4, 0, 1.2)))
    return p


def crabe_gant():
    """Paume énorme, ronde, à bosses."""
    p = Piece()
    p(N, rond([(-0.8, 2.6), (-0.4, 3.3), (1.6, 3.3), (2.0, 2.4)], 18))
    p(C, fuseau([(0, 0, -0.4, 8.6, 6.2), (0, 0, 2.0, 11.0, 7.8), (0, 0, 5.4, 9.6, 7.0), (0, 0, 7.8, 5.4, 4.6), (0, 0, 8.6, 2.6, 2.6)], (1, 0, 0), ROND, 4))
    p(O, fuseau([(0, 0, 1.5, 11.0, 7.8), (0, 0, 2.4, 11.4, 8.1)], (1, 0, 0), ROND, 1))
    for x, z, r in ((5.2, 4.0, 0.9), (4.4, 6.6, 0.75), (-5.2, 4.0, 0.9), (-4.4, 6.6, 0.75)):
        s = 1 if x > 0 else -1
        p(S, fuseau([(x - s * 0.8, 0, z - 0.3, r * 2.4, r * 2.4), (x + s * 0.4, 0, z + 0.2, r * 1.8, r * 1.8), (x + s * 1.4, 0, z + 0.7, r * 0.3, r * 0.3)], (0, 1, 0), CORNE, 2))
    for s in (-1, 1):
        p(N, prisme([(-2.2, 2.9), (2.2, 2.9), (1.6, 6.2), (-1.6, 6.2)], *sorted((s * 3.2, s * 3.95)), "y", 0.2))
        p.luit(prisme([(-1.4, 3.7), (1.4, 3.7), (1.1, 5.3), (-1.1, 5.3)], *sorted((s * 3.8, s * 4.1)), "y", 0.05))
    return p


PIECES = (("ScorpionTete", scorpion_tete), ("ScorpionQueue", scorpion_queue), ("ScorpionSocle", scorpion_socle), ("ScorpionCuisse", scorpion_cuisse), ("ScorpionTibia", scorpion_tibia),
          ("ScorpionGant", scorpion_gant), ("ScorpionExt", scorpion_ext),
          ("CrabeTete", crabe_tete), ("CrabeVolet", crabe_volet), ("CrabeSocle", crabe_socle), ("CrabeCuisse", crabe_cuisse), ("CrabeTibia", crabe_tibia),
          ("CrabeGant", crabe_gant), ("CrabeExt", crabe_ext))
TOUTES = PIECES + (("ScorpionInt", None), ("CrabeInt", None))
_bout = courbe(QUEUE, 20)
AXES = {"Queue": (13.4, -9.2, 24.2), "Dard": tuple(_bout[-1][:3] + (_bout[-1] - _bout[-4])[:3] / np.linalg.norm((_bout[-1] - _bout[-4])[:3]) * 9.0),
        **{f"Volet{i}": q for i, q in enumerate(CHARNIERES)}}


if __name__ == "__main__":
    args = sys.argv[1:]
    choix = args[2:] if "--formes" in args else []
    pieces = D.construire([x for x in PIECES if not choix or x[0] in choix])
    for nom, _, ob in pieces:
        v = np.array([x.co[:] for x in ob.data.vertices])
        print(f"  {nom} : {len(ob.data.polygons)} triangles, de {v.min(0).round(1)} à {v.max(0).round(1)}")
    if "--formes" in args:
        D.formes(pieces, args[args.index("--formes") + 1], 38, 6)
        sys.exit()
    if "--nu" not in args:
        obs = [o for n, _, o in pieces if n.endswith("Corps")]
        P.deplier(obs)
        r = P.releves(obs, 0.9, 0.08, True)
        P.enregistrer(D.peindre(r, [o.name for o in obs], 1.4), "Chassis_Tout", os.path.join(X.ROOT, "assets", "textures"))
    reflets(pieces)
    X.exporter(pieces, "Chassis", TOUTES, AXES)
