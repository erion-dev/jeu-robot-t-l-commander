"""Armes et grenade, modélisées par calcul dans le style du robot : blindage blanc, bandes orange, acier, plasma.

  python3 tools/modeles/armes.py                      écrit assets/models/Armes.glb, sa fiche
                                                      src/shared/Robots/ArmesFiche.luau et assets/textures/Armes_Tout_*
  python3 tools/modeles/armes.py --apercu image.png   ajoute une image des armes finies
  python3 tools/modeles/armes.py --formes image.png   image des formes seules, sans rien écrire (rapide)
Puis python3 tools/envoyer_modele.py Armes.

Repère Blender : X l'épaisseur, Y vers le bout, Z vers le dos (le tranchant est en -Z), la main en Y = -3.
Dans Roblox (x, y, z) = Blender (x, z, -y), comme pour le robot.
"""
import math, os, sys
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

import arachnide as A
import peinture as P
from canon import deplacer, fusion, tour

ROOT = A.ROOT
GLB = os.path.join(ROOT, "assets", "models", "Armes.glb")
FICHE = os.path.join(ROOT, "src", "shared", "Robots", "ArmesFiche.luau")
CLASSES = ("Coque", "Noyau", "Lumiere")


# ---- Formes de base : (sommets, faces)

def biseauter(m, largeur, segments=2, angle=32):
    me = bpy.data.meshes.new("b")
    me.from_pydata(np.asarray(m[0]).tolist(), [], [list(map(int, f)) for f in m[1]])
    ob = bpy.data.objects.new("b", me)
    bpy.context.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    if largeur:
        b = ob.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = largeur, segments, "ANGLE", math.radians(angle)
        A.appliquer(ob)
    r = np.array([v.co[:] for v in ob.data.vertices]), [list(f.vertices) for f in ob.data.polygons]
    bpy.data.objects.remove(ob)
    return r


def plaque(contour, epaisseur, biseau=0.05, x=0.0):
    """Contour (y, z), creux permis, d'épaisseur donnée le long de X."""
    n, d = len(contour), epaisseur / 2
    v = [(x - d, y, z) for y, z in contour] + [(x + d, y, z) for y, z in contour]
    f = [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return biseauter((v, f), biseau)


def boite(tx, ty, tz, place=(0, 0, 0), biseau=0.05):
    m = plaque([(-ty / 2, -tz / 2), (ty / 2, -tz / 2), (ty / 2, tz / 2), (-ty / 2, tz / 2)], tx, biseau)
    return m[0] + np.array(place), m[1]


def sections(liste):
    """Relie des sections de même nombre de points, fermées aux deux bouts."""
    n = len(liste[0])
    v = np.vstack(liste)
    f = [list(range(n))[::-1], list(range((len(liste) - 1) * n, len(liste) * n))]
    for j in range(len(liste) - 1):
        f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for i in range(n)]
    return biseauter((v, f), 0)


def cable(points, rayon, n=8, pas=6):
    """Tuyau lisse qui passe par les points."""
    p = [np.array(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    c = []
    for i in range(1, len(p) - 2):
        for k in range(pas):
            t = k / pas
            c.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2
                            + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    c.append(p[-2])
    anneaux, u = [], np.array([1.0, 0.13, 0.21])
    for i, q in enumerate(c):
        d = c[min(i + 1, len(c) - 1)] - c[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        u = u - d * (u @ d)
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        anneaux.append([q + rayon * (math.cos(a) * u + math.sin(a) * w) for a in np.arange(n) * 2 * math.pi / n])
    return sections(anneaux)


def boulon(place, rayon=0.1, sens=1):
    """Tête de vis à six pans sur un flanc (axe X)."""
    m = tour([(-0.04, rayon * 1.35), (0.02, rayon * 1.35), (0.03, rayon), (0.09, rayon), (0.11, rayon * 0.75)], 6, "z")
    v, f = deplacer(m, (0, 0, 0), 0, sens * math.pi / 2)
    return v + np.array(place), f


def disque(profil, place, sens=1, n=24):
    """Solide de révolution d'axe X : profil [(distance vers l'extérieur, rayon)]."""
    v, f = deplacer(tour(profil, n, "z"), (0, 0, 0), 0, sens * math.pi / 2)
    return v + np.array(place), f


def debout(profil, place, sens=1, n=24):
    """Solide de révolution d'axe Z."""
    v, f = tour([(z * sens, r) for z, r in profil], n, "z")
    return v + np.array(place), f


def ecaille(a0, a1, e0, e1, r0, r1, biseau=0.03, n=7, k=5):
    """Morceau de coquille sphérique entre deux longitudes (autour de Y) et deux latitudes."""
    v, f = [], []
    for r in (r0, r1):
        for j in range(k + 1):
            for i in range(n + 1):
                a, e = a0 + (a1 - a0) * i / n, e0 + (e1 - e0) * j / k
                v.append((r * math.cos(e) * math.cos(a), r * math.sin(e), r * math.cos(e) * math.sin(a)))
    g = lambda c, j, i: c * (k + 1) * (n + 1) + j * (n + 1) + i
    for j in range(k):
        for i in range(n):
            f += [[g(0, j, i), g(0, j, i + 1), g(0, j + 1, i + 1), g(0, j + 1, i)], [g(1, j, i), g(1, j + 1, i), g(1, j + 1, i + 1), g(1, j, i + 1)]]
    for i in range(n):
        f += [[g(0, 0, i), g(1, 0, i), g(1, 0, i + 1), g(0, 0, i + 1)], [g(0, k, i), g(0, k, i + 1), g(1, k, i + 1), g(1, k, i)]]
    for j in range(k):
        f += [[g(0, j, 0), g(0, j + 1, 0), g(1, j + 1, 0), g(1, j, 0)], [g(0, j, n), g(1, j, n), g(1, j + 1, n), g(0, j + 1, n)]]
    return biseauter((v, f), biseau, 2, 50)


def manche(debut, fin, rayon):
    """Poignée : fût d'acier, bagues de caoutchouc serrées là où la pince tient."""
    noyau = [tour([(debut, rayon * 0.8), (debut + 0.05, rayon), (fin - 0.05, rayon), (fin, rayon * 0.8)], 20)]
    return noyau


def bagues(y0, y1, rayon, pas=0.27):
    res = []
    for i in range(int((y1 - y0) / pas)):
        y = y0 + pas * (i + 0.5)
        res.append(tour([(y - 0.11, rayon), (y - 0.07, rayon + 0.075), (y + 0.07, rayon + 0.075), (y + 0.11, rayon)], 18))
    return res


# ---- Armes : {classe: [morceaux]}

def epee():
    c, n, l = [], [], []
    n += manche(-5.0, -1.2, 0.27) + bagues(-4.6, -1.75, 0.26)
    # Pommeau : contrepoids et veilleuse.
    c.append(tour([(-5.72, 0.3), (-5.62, 0.42), (-5.2, 0.46), (-5.0, 0.4), (-4.82, 0.3)], 8))
    l.append(tour([(-5.78, 0.17), (-5.7, 0.2), (-5.6, 0.2)], 16))
    n.append(tour([(-4.86, 0.34), (-4.82, 0.38), (-4.72, 0.38), (-4.66, 0.3)], 20))
    # Garde : deux ailes blindées qui partent vers l'avant, réacteur au milieu.
    for s in (-1, 1):
        aile = [(-1.55, 0.2), (-1.25, 0.95), (-0.75, 1.75), (0.55, 2.5), (0.95, 2.42), (0.35, 1.72), (0.3, 1.1), (0.62, 0.8), (0.62, 0.2)]
        c.append(plaque([(y, z * s) for y, z in aile], 0.86, 0.07))
        n.append(plaque([(y, z * s) for y, z in [(-1.0, 0.5), (-0.72, 1.35), (0.2, 2.0), (0.12, 1.5), (0.05, 0.95), (0.3, 0.6)]], 1.0, 0.04))
        n.append(cable([(0, -1.9, 0.22 * s), (0, -1.75, 0.6 * s), (0, -1.35, 0.95 * s), (0, -0.9, 1.2 * s)], 0.085))
        for f in (-1, 1):
            c.append(plaque([(y, z * s) for y, z in [(-0.62, 1.05), (-0.45, 1.42), (0.0, 1.74), (-0.02, 1.42), (-0.12, 1.05)]], 0.1, 0.03, f * 0.52))
            n += [boulon((f * 0.44, -1.05, 0.72 * s), 0.07, f), boulon((f * 0.44, 0.52, 2.24 * s), 0.07, f)]
    n.append(boite(0.98, 2.0, 1.1, (0, -0.45, 0), 0.1))
    for f in (-1, 1):
        n.append(disque([(0.4, 0.6), (0.56, 0.6), (0.62, 0.54), (0.62, 0.4), (0.5, 0.36)], (0, -0.35, 0), f, 28))
        l.append(disque([(0.4, 0.36), (0.54, 0.34), (0.6, 0.2), (0.62, 0.05)], (0, -0.35, 0), f, 24))
        for k in range(6):
            a = k * math.pi / 3
            n.append(boulon((f * 0.6, -0.35 + 0.48 * math.cos(a), 0.48 * math.sin(a)), 0.038, f))
    c.append(plaque([(0.3, -0.72), (1.35, -0.62), (1.6, -0.3), (1.6, 0.3), (1.35, 0.62), (0.3, 0.72)], 0.74, 0.07))
    # Lame : deux rails d'acier affûtés, un cœur de plasma entre eux.
    base, bout = 1.2, 8.1
    for s in (-1, 1):
        rail = []
        for y, dos, fil in ((base, 0.17, 0.78), (base + 0.35, 0.17, 0.9), (2.6, 0.2, 0.92), (5.6, 0.2, 0.84), (bout - 0.6, 0.18, 0.78), (bout + 0.35, 0.1, 0.4), (bout + 1.05, 0.0, 0.05)):
            e = 0.17 * (1 if y < bout - 0.5 else 0.8 if y < bout + 0.4 else 0.25)
            m = dos + (fil - dos) * 0.55
            rail.append([(x, y, z * s) for x, z in ((-e * 0.75, dos), (-e, dos + 0.06), (-e, m), (-0.045, fil - 0.05), (0.045, fil - 0.05), (e, m), (e, dos + 0.06), (e * 0.75, dos))])
        n.append(sections(rail))
        # Fil incandescent, au ras du tranchant.
        fil = [(base + 0.4, 0.84, 0.9), (2.6, 0.86, 0.985), (5.6, 0.78, 0.905), (bout - 0.6, 0.72, 0.84), (bout + 0.35, 0.34, 0.46), (bout + 1.1, 0.0, 0.05)]
        l.append(sections([[(-0.05, y, a * s), (0, y, b * s), (0.05, y, a * s), (0, y, (a - 0.05) * s)] for y, a, b in fil]))
        # Plaques de renfort vissées au pied de la lame.
        for f in (-1, 1):
            c.append(plaque([(y, z * s) for y, z in [(1.3, 0.24), (1.3, 0.66), (2.5, 0.66), (3.05, 0.44), (3.05, 0.24)]], 0.1, 0.03, f * 0.2))
            n += [boulon((f * 0.25, y, 0.46 * s), 0.055, f) for y in (1.72, 2.4)]
    l.append(sections([[(-e, y, 0), (0, y, z), (e, y, 0), (0, y, -z)] for y, e, z in ((base, 0.09, 0.14), (3, 0.09, 0.14), (bout, 0.08, 0.13), (bout + 0.5, 0.03, 0.08))]))
    for y in (3.55, 4.55, 5.55, 6.55, 7.45):  # entretoises entre les rails
        n.append(plaque([(y - 0.2, -0.26), (y + 0.02, -0.26), (y + 0.2, 0), (y + 0.02, 0.26), (y - 0.2, 0.26), (y - 0.02, 0)], 0.3, 0.03))
    return {"Coque": c, "Noyau": n, "Lumiere": l}


def marteau():
    c, n, l = [], [], []
    Y = 4.9  # centre de la tête
    n += manche(-5.2, 3.9, 0.3) + bagues(-4.6, -1.5, 0.29, 0.3)
    c.append(tour([(-5.75, 0.34), (-5.62, 0.48), (-5.25, 0.5), (-5.0, 0.36)], 8))
    for y in (-1.3, 3.1):
        c.append(tour([(y - 0.2, 0.32), (y - 0.14, 0.44), (y + 0.14, 0.44), (y + 0.2, 0.32)], 8))
    for y in (-0.7, 2.6):
        n.append(tour([(y - 0.1, 0.3), (y - 0.06, 0.39), (y + 0.06, 0.39), (y + 0.1, 0.3)], 20))
    # Batterie le long du manche, deux tubes de plasma sous des arceaux.
    for s in (-1, 1):
        l.append(tour([(-0.4, 0.05), (-0.36, 0.1), (2.26, 0.1), (2.3, 0.05)], 12))
        l[-1] = (l[-1][0] + np.array((s * 0.36, 0, 0)), l[-1][1])
        n.append(cable([(s * 0.36, 2.3, 0), (s * 0.5, 2.9, 0.1), (s * 0.62, 3.4, 0.35), (s * 0.6, 3.95, 0.7)], 0.09))
        n.append(cable([(s * 0.2, 2.8, -0.28), (s * 0.35, 3.3, -0.55), (s * 0.4, 3.9, -0.8)], 0.07))
    for y in (-0.3, 0.32, 0.94, 1.56, 2.18):
        n.append(boite(1.06, 0.13, 0.36, (0, y, 0), 0.04))
    # Tête : bloc blindé.
    corps = [(3.75, -0.85), (3.5, -0.4), (3.5, 0.4), (3.75, 0.95), (4.05, 1.25), (5.75, 1.25), (6.05, 0.95), (6.25, 0.4), (6.25, -0.4), (6.05, -0.85)]
    n.append(plaque(corps, 2.0, 0.12))
    for f in (-1, 1):
        c.append(plaque([(3.85, -0.72), (3.68, 0), (3.9, 0.8), (4.2, 1.05), (4.62, 1.05), (4.62, 0.62), (5.18, 0.62), (5.18, 1.05), (5.6, 1.05), (5.9, 0.8), (6.1, 0), (5.92, -0.72)], 0.3, 0.07, f * 1.06))
        n.append(disque([(1.1, 0.46), (1.32, 0.46), (1.36, 0.4), (1.36, 0.3), (1.26, 0.27)], (0, Y, -0.05), f, 24))
        l.append(disque([(1.1, 0.27), (1.29, 0.26), (1.35, 0.13), (1.36, 0.04)], (0, Y, -0.05), f, 20))
        n += [boulon((f * 1.22, Y + a, b), 0.085, f) for a, b in ((-0.9, -0.42), (0.9, -0.42), (-0.72, 0.62), (0.72, 0.62))]
        for k in range(3):  # ouïes
            n.append(boite(0.08, 0.07, 0.3, (f * 1.23, Y - 0.14 + k * 0.14, 0.82), 0.02))
    c.append(boite(1.5, 0.3, 1.5, (0, 6.28, 0.05), 0.08))
    n += [boite(0.9, 0.12, 0.09, (0, 6.42, -0.3 + k * 0.22), 0.02) for k in range(4)]
    # Masse : col, anneaux chauffés, enclume à pointes.
    n.append(debout([(0.7, 0.82), (1.95, 0.82)], (0, Y, 0), -1, 28))
    for z in (1.08, 1.32, 1.56):
        l.append(debout([(z - 0.05, 0.84), (z - 0.03, 0.93), (z + 0.03, 0.93), (z + 0.05, 0.84)], (0, Y, 0), -1, 28))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        n.append(debout([(0.8, 0.13), (1.0, 0.16), (1.75, 0.16), (1.85, 0.1), (2.1, 0.1)], (0.82 * math.cos(a) * 1.15, Y + 0.82 * math.sin(a) * 1.15, 0), -1, 12))
    r8 = lambda r: [(r * math.cos(a), Y + r * math.sin(a)) for a in np.arange(8) * math.pi / 4 + math.pi / 8]
    masse = lambda prof: biseauter(sections([[(x, y, -z) for x, y in r8(r)] for z, r in prof]), 0.06, 2, 25)
    c.append(masse([(1.8, 1.25), (1.95, 1.48), (2.35, 1.48), (2.45, 1.4)]))
    n.append(masse([(2.4, 1.36), (2.52, 1.5), (3.02, 1.5), (3.14, 1.34)]))
    for i in range(-2, 3):  # pointes de diamant de la face de frappe
        for j in range(-2, 3):
            if abs(i) + abs(j) < 4:
                x, y, d = i * 0.44, Y + j * 0.44, 0.19
                n.append((np.array([(x - d, y - d, -3.12), (x + d, y - d, -3.12), (x + d, y + d, -3.12), (x - d, y + d, -3.12), (x, y, -3.34)]),
                          [[0, 1, 2, 3], [1, 0, 4], [2, 1, 4], [3, 2, 4], [0, 3, 4]]))
    # Dos : trois tuyères qui poussent le coup.
    for y, r in ((Y, 0.62), (Y - 0.98, 0.34), (Y + 0.98, 0.34)):
        n.append(debout([(1.1, r * 0.75), (1.3, r * 0.8), (1.42, r * 0.62), (1.62, r * 0.66), (2.0 + r * 0.7, r), (2.06 + r * 0.7, r * 0.97), (2.0 + r * 0.7, r * 0.86), (1.66, r * 0.5)], (0, y, 0), 1, 24))
        l.append(debout([(1.6, r * 0.5), (1.72, r * 0.52), (1.82, r * 0.3)], (0, y, 0), 1, 20))
        c.append(debout([(1.7 + r * 0.3, r * 0.88), (1.74 + r * 0.3, r * 1.04), (1.86 + r * 0.3, r * 1.08), (1.92 + r * 0.3, r * 0.95)], (0, y, 0), 1, 24))
    return {"Coque": c, "Noyau": n, "Lumiere": l}


def hache():
    c, n, l = [], [], []
    n += manche(-5.4, 6.0, 0.27) + bagues(-4.9, -1.7, 0.26)
    c.append(tour([(-6.0, 0.12), (-5.8, 0.4), (-5.4, 0.44), (-5.15, 0.32)], 8))
    for y in (-1.45, 0.4, 2.1):
        c.append(tour([(y - 0.18, 0.28), (y - 0.12, 0.4), (y + 0.12, 0.4), (y + 0.18, 0.28)], 8))
    n.append(tour([(-0.9, 0.27), (-0.86, 0.35), (-0.1, 0.35), (-0.06, 0.27)], 8))
    n.append(cable([(0, -1.2, 0.36), (0, 0.4, 0.5), (0, 2.0, 0.42), (0, 3.0, 0.62)], 0.085))
    n.append(cable([(0.16, -1.2, 0.3), (0.2, 0.5, 0.44), (0.16, 2.1, 0.36), (0.12, 3.0, 0.5)], 0.06))
    # Lame en croissant : acier affûté, jours, fil incandescent.
    Y, Z, R = 4.35, 0.55, 3.55
    arc = lambda r, a0, a1, k: [(Y + r * math.sin(a), Z - r * math.cos(a)) for a in np.linspace(a0, a1, k)]
    A0, A1 = -0.98, 0.92
    dos = [(5.7, -0.35), (5.55, -0.95), (5.95, -1.45)], [(2.75, -1.5), (3.2, -1.0), (3.1, -0.35)]
    n.append(plaque(dos[0][::1] + arc(R - 0.42, A1, A0, 18) + dos[1], 0.4, 0.05))
    ext, moy = arc(R, A0, A1, 25), arc(R - 0.5, A0 * 0.985, A1 * 0.985, 25)
    n.append(sections([[(-0.2, y0, z0), (-0.035, y1, z1), (0.035, y1, z1), (0.2, y0, z0)] for (y1, z1), (y0, z0) in zip(ext, moy)]))
    f0, f1 = arc(R - 0.035, A0 * 0.99, A1 * 0.99, 25), arc(R + 0.075, A0, A1, 25)
    l.append(sections([[(-0.045, a, b), (0, p, q), (0.045, a, b)] for (a, b), (p, q) in zip(f0, f1)]))
    for f in (-1, 1):
        # Blindage en trois écailles qui suivent le croissant.
        for a, b in ((A0 * 0.86, -0.36), (-0.3, 0.3), (0.36, A1 * 0.86)):
            haut = arc(R - 0.78, a, b, 8)
            bas = arc(R - 1.55, b * 0.9, a * 0.9, 6)
            c.append(plaque(haut + bas, 0.13, 0.035, f * 0.25))
            y, z = arc(R - 1.02, (a + b) / 2, (a + b) / 2, 1)[0]
            n.append(boulon((f * 0.32, y, z), 0.075, f))
        l.append(plaque(arc(R - 0.7, A0 * 0.8, A1 * 0.8, 16) + arc(R - 0.62, A1 * 0.8, A0 * 0.8, 16), 0.05, 0, f * 0.2))
    # Moyeu : réacteur et brides.
    c.append(plaque([(3.0, -0.5), (3.3, -0.95), (5.4, -0.95), (5.75, -0.5), (5.85, 0.45), (5.45, 0.85), (3.3, 0.85), (2.9, 0.45)], 0.84, 0.09))
    n.append(plaque([(3.3, -1.22), (5.4, -1.22), (5.4, 0.5), (3.3, 0.5)], 0.64, 0.06))
    n.append(tour([(5.8, 0.3), (5.9, 0.42), (6.15, 0.42), (6.3, 0.26), (6.9, 0.05)], 8))
    for f in (-1, 1):
        n.append(disque([(0.36, 0.56), (0.52, 0.56), (0.58, 0.5), (0.58, 0.38), (0.46, 0.34)], (0, Y, -0.05), f, 28))
        l.append(disque([(0.36, 0.34), (0.5, 0.33), (0.56, 0.18), (0.57, 0.05)], (0, Y, -0.05), f, 24))
        n += [boulon((f * 0.43, Y + a, b), 0.08, f) for a, b in ((-0.98, -0.55), (0.98, -0.55), (-0.98, 0.5), (0.98, 0.5))]
    # Contrepoids : pic perforant sur son vérin.
    n.append(debout([(0.7, 0.36), (1.05, 0.4), (1.15, 0.28), (1.35, 0.28)], (0, Y, 0), 1, 16))
    c.append(debout([(1.3, 0.34), (1.4, 0.48), (1.72, 0.48), (1.8, 0.36)], (0, Y, 0), 1, 8))
    n.append(biseauter(sections([[(x * r * 0.75, Y + y * r + (z - 1.7) ** 2 * 0.12, z) for x, y in ((-1, 0), (0, -1), (1, 0), (0, 1))] for z, r in ((1.7, 0.4), (2.4, 0.33), (3.1, 0.17), (3.6, 0.02))]), 0.02))
    for s in (-1, 1):
        n.append(debout([(0.8, 0.1), (1.0, 0.13), (1.3, 0.13), (1.34, 0.07), (1.6, 0.07)], (0, Y + s * 0.62, 0), 1, 10))
        l.append(debout([(1.02, 0.135), (1.05, 0.15), (1.15, 0.15), (1.18, 0.135)], (0, Y + s * 0.62, 0), 1, 14))
    return {"Coque": c, "Noyau": n, "Lumiere": l}


def grenade():
    c, n, l = [], [], []
    rond = [(math.sin(a), math.cos(a)) for a in np.linspace(-math.pi / 2, math.pi / 2, 19)]
    n.append(tour([(y * 1.02, max(r * 1.02, 0.01)) for y, r in rond], 32))
    # Cœur en fusion visible dans les fentes.
    l.append(tour([(y * 1.07, r * 1.07) for y, r in [(math.sin(a), math.cos(a)) for a in np.linspace(-0.95, 0.95, 13)]], 32))
    for s in (-1, 1):
        for k in range(4):  # écailles blindées
            a = k * math.pi / 2 + 0.11
            c.append(ecaille(a, a + math.pi / 2 - 0.22, s * 0.16, s * 0.92, 1.0, 1.26))
            m = a + math.pi / 4 - 0.11
            e = s * 0.55
            d = np.array((math.cos(e) * math.cos(m), math.sin(e), math.cos(e) * math.sin(m)))
            rep = np.array(Vector((0, 0, 1)).rotation_difference(Vector(d)).to_matrix())
            # Griffes : une patte à ressort et sa pointe, de quoi s'accrocher partout.
            for prof, ou in (([(1.18, 0.27), (1.34, 0.27), (1.4, 0.21)], n), ([(1.36, 0.13), (1.56, 0.12), (1.58, 0.17), (1.66, 0.17), (1.95, 0.012)], n),
                             ([(1.42, 0.135), (1.44, 0.16), (1.5, 0.16), (1.52, 0.13)], l)):
                v, f = tour(prof, 14, "z")
                ou.append((v @ rep.T, f))
        n.append(tour([(s * 0.86, 0.72), (s * 1.12, 0.7), (s * 1.24, 0.6), (s * 1.24, 0.42), (s * 1.12, 0.36)][::s], 24))
        l.append(tour([(s * 1.08, 0.36), (s * 1.18, 0.34), (s * 1.22, 0.1)][::s], 20))
        for k in range(8):
            a = k * math.pi / 4
            v, f = tour([(1.22, 0.06), (1.29, 0.06), (1.31, 0.035)][::1], 6)
            n.append((v * (1, s, 1) + np.array((0.52 * math.cos(a), 0, 0.52 * math.sin(a))), f if s > 0 else [g[::-1] for g in f]))
    # Ceinture : deux cerclages et quatre verrous.
    for y in (-0.12, 0.12):
        n.append(tour([(y - 0.05, 1.06), (y - 0.04, 1.22), (y + 0.04, 1.22), (y + 0.05, 1.06)], 40))
    for k in range(4):
        v, f = boite(0.26, 0.5, 0.36, (1.2, 0, 0), 0.05)
        a = k * math.pi / 2
        r = np.array([[math.cos(a), 0, -math.sin(a)], [0, 1, 0], [math.sin(a), 0, math.cos(a)]])
        c.append((v @ r.T, f))
    return {"Coque": c, "Noyau": n, "Lumiere": l}


ARMES = (("Epee", epee), ("Marteau", marteau), ("Hache", hache), ("Grenade", grenade))


def construire():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pieces = []
    for arme, faire in ARMES:
        morceaux = faire()
        for classe in CLASSES:
            v, f = fusion(morceaux[classe])
            me = bpy.data.meshes.new(f"{arme}_{classe}")
            me.from_pydata(v.tolist(), [], [list(map(int, g)) for g in f])
            ob = bpy.data.objects.new(me.name, me)
            bpy.context.collection.objects.link(ob)
            bm = bmesh.new()
            bm.from_mesh(me)
            bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-4)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bmesh.ops.triangulate(bm, faces=bm.faces)
            bm.to_mesh(me)
            bm.free()
            A.ombrage(ob)
            pieces.append((ob.name, arme, ob))
    return pieces


# ---- Peinture

def peindre(r, noms):
    p, numero = r["pos"], np.round(r["id"][..., 0]).astype(int)
    forme = p.shape[:2]
    couleur = np.zeros(forme + (3,), np.float32) + P.GRIS.astype(np.float32)
    metal, rugo = np.full(forme, 0.8, np.float32), np.full(forme, 0.42, np.float32)
    joint, coque = np.zeros(forme, np.float32), np.zeros(forme, bool)
    haut = np.zeros(forme, np.float32)
    for i, nom in enumerate(noms):
        m = numero == i + 1
        x, y, z = p[m].T
        arme, classe = nom.split("_")
        if classe == "Coque":
            coque |= m
            if arme == "Epee":
                j = np.maximum(P.joints((y + np.abs(z) * 0.55) / 0.85 + 0.1, 0.03), P.joints(z / 0.62 + 0.5, 0.03) * (y < 1.3))
                o = ((np.abs(z) > 1.95) & (y < 0.75)) | ((y > 2.62) & (y < 2.86)) | (y < -5.3)
                noir = (y > 1.32) & (y < 1.56) & (((y + np.abs(z) + x) / 0.17) % 2 < 1)
            elif arme == "Marteau":
                j = np.maximum(P.joints((y - 4.9) / 0.95 + 0.5, 0.025), P.joints(z / 0.7 + 0.2, 0.03))
                bande = (z < -1.85)
                raies = ((np.arctan2(y - 4.9, x) * 12 / math.pi + z * 0.9) % 2) < 1
                o = (bande & raies) | ((z > 0.62) & (z < 1.1) & (np.abs(y - 4.9) > 0.45)) | (y < -5.3) | (z > 1.6)
                noir = bande & ~raies
            elif arme == "Hache":
                ray = np.hypot(y - 4.35, z - 0.55)
                ang = np.arctan2(y - 4.35, 0.55 - z)
                j = np.maximum(P.joints(ray / 0.42 + 0.2, 0.03) * (z < -1.0), P.joints(y / 0.8 + 0.2, 0.025) * (z >= -1.0))
                o = ((z < -1.0) & (ray > 2.5) & (ray < 2.68)) | ((z > 0.52) & (z < 0.72) & (y > 2.8)) | (y < -5.3) | (z > 1.2)
                noir = (z < -1.0) & (ray < 2.2) & (((ang * 2.2 + ray) / 0.16) % 2 < 1)
            else:
                lat = np.arcsin(np.clip(y / np.maximum(np.linalg.norm(p[m], axis=1), 1e-3), -1, 1))
                j = P.joints(np.abs(lat) / 0.38 + 0.28, 0.05)
                o = (np.abs(lat) > 0.68)
                noir = (np.abs(lat) < 0.2) & (((np.arctan2(z, x) * 9 + y * 4) % 2) < 1)
            blanc = P.BLANC * (0.93 + 0.1 * P.bruit(np.floor(p[m] / 0.8).astype(np.float32) + 0.5, 1.0, i))[:, None]
            blanc[o] = P.ORANGE
            blanc[noir] = P.NOIR
            couleur[m], metal[m], rugo[m], joint[m] = blanc, 0, 0.36, j
        else:
            # Caoutchouc sous la pince, acier brossé sur ce qui coupe ou écrase, fonte ailleurs.
            grip = (arme != "Grenade") & (y < -1.4) & (y > -4.95)
            if arme == "Epee":
                acier = (y > 1.62) & (np.abs(z) > 0.16)
            elif arme == "Marteau":
                acier = z < -2.38
            elif arme == "Hache":
                acier = (np.hypot(y - 4.35, z - 0.55) > 2.2) & (z < -0.9) | (z > 1.82)
            else:
                acier = np.linalg.norm(p[m], axis=1) > 1.56
            brosse = P.bruit(p[m] * np.array([14, 1.2, 14], np.float32), 2.0, 9)
            t = couleur[m]
            t[acier] = (np.array([0.36, 0.37, 0.4]) * (0.75 + 0.5 * brosse[acier])[:, None])
            t[grip] = np.array([0.022, 0.022, 0.025])
            couleur[m] = t
            t = rugo[m]; t[acier] = 0.2 + 0.18 * brosse[acier]; t[grip] = 0.82; rugo[m] = t
            t = metal[m]; t[acier] = 1.0; t[grip] = 0; metal[m] = t
            t = haut[m]; t[grip] += 0.012 * (np.sin(np.arctan2(z[grip], x[grip]) * 16) * np.sin(y[grip] * 40)); haut[m] = t
    return P.finir(r, couleur, metal, rugo, haut, joint, coque, usure=0.75)


def texturer(pieces):
    obs = [o for n, _, o in pieces if not n.endswith("Lumiere")]
    P.deplier(obs, ("Grenade",))
    cartes = peindre(P.releves(obs), [o.name for o in obs])
    P.enregistrer(cartes, "Armes_Tout", os.path.join(ROOT, "assets", "textures"))


def exporter(pieces):
    lignes = []
    for nom, segment, ob in pieces:
        o = np.array([a for a, _ in ARMES].index(segment) * np.array((14.0, 0, 0)))
        v = np.array([x.co[:] for x in ob.data.vertices])
        c, t = A.milieu(v), np.ptp(v, 0)
        ob.location = Vector(c + o)
        ob.data.transform(Matrix.Translation(-Vector(c)))
        n = len(ob.data.polygons)
        rbx = lambda a: ", ".join(f"{q:.4f}" for q in (a[0], a[2], -a[1]))
        lignes.append(f'\t\t{{ Nom = "{nom}", Segment = "{segment}", Triangles = {n}, Centre = Vector3.new({rbx(c)}), '
                      f'Taille = Vector3.new({rbx((t[0], -t[1], t[2]))}), Envoi = Vector3.new({rbx(c + o)}) }},')
    with open(FICHE, "w", encoding="utf-8") as f:
        f.write("--!strict\n-- Écrit par tools/modeles/armes.py : ne pas modifier à la main.\n"
                "-- Centre et Taille : dans le repère de l'arme (voir Armes). Envoi : place dans le fichier GLB.\nreturn {\n\tPieces = {\n"
                + "\n".join(lignes) + "\n\t},\n}\n")
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_apply=True, export_materials="NONE", export_animations=False)


# ---- Image de contrôle

def image(pieces, chemin, textures):
    def mat(c, rough=.45, met=0., emit=0.):
        m = bpy.data.materials.new("m"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = met
        b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = emit
        return m
    lueurs = {"Epee": (.06, .5, 1), "Marteau": (1, .19, .01), "Hache": (1, .05, .02), "Grenade": (1, .05, .02)}
    tex = mat((1, 1, 1))
    if textures:
        nt = tex.node_tree; b = nt.nodes["Principled BSDF"]
        for genre, prise in (("Couleur", "Base Color"), ("Rugosite", "Roughness"), ("Metal", "Metallic"), ("Relief", None)):
            q = nt.nodes.new("ShaderNodeTexImage"); q.image = bpy.data.images.load(os.path.join(ROOT, "assets", "textures", f"Armes_Tout_{genre}.png"))
            if genre != "Couleur": q.image.colorspace_settings.name = "Non-Color"
            if prise: nt.links.new(q.outputs[0], b.inputs[prise])
            else:
                nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(q.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    clair, sombre = mat((.72, .74, .77)), mat((.06, .065, .08), .4, .6)
    for nom, arme, ob in pieces:
        i = [a for a, _ in ARMES].index(arme)
        ob.data.materials.clear()
        ob.data.materials.append(mat(lueurs[arme], emit=2.2) if nom.endswith("Lumiere") else tex if textures else clair if nom.endswith("Coque") else sombre)
        g = 2.0 if arme == "Grenade" else 1.0
        centre = Vector(ob.location) - Vector((14.0 * i, 0, 0)) if textures else Vector()
        # debout, tranchant à droite, un peu de trois quarts
        ob.matrix_world = Matrix.Translation((i * 7.6 - (1.2 if i == 3 else 0), 0, 0)) @ Matrix.Rotation(math.radians(-32), 4, "Z") @ Matrix(((0, 0, -1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))) @ Matrix.Scale(g, 4) @ Matrix.Translation(centre)
    s = bpy.context.scene
    s.render.engine = "CYCLES"; s.cycles.samples = 32; s.cycles.use_denoising = True
    s.render.resolution_x, s.render.resolution_y = 1800, 1050
    s.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.36, .42, .52, 1)
    for e, rot in ((3.2, (.75, .1, .5)), (1.2, (1.2, 0, -1.2))):
        q = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); q.data.energy = e; q.rotation_euler = rot; s.collection.objects.link(q)
    q = bpy.data.objects.new("c", bpy.data.cameras.new("c")); s.collection.objects.link(q); s.camera = q
    q.data.type = "ORTHO"; q.data.ortho_scale = 29; q.location = (11, -60, 13.5); q.rotation_euler = (math.radians(79), 0, 0)
    s.render.filepath = os.path.abspath(chemin)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    pieces = construire()
    for nom, _, ob in pieces:
        print(f"{nom:16} {len(ob.data.polygons):6} triangles  taille {np.ptp(np.array([v.co[:] for v in ob.data.vertices]), 0).round(2)}")
    if "--formes" in sys.argv:
        image(pieces, sys.argv[sys.argv.index("--formes") + 1], False)
    else:
        texturer(pieces)
        exporter(pieces)
        if "--apercu" in sys.argv:
            image(pieces, sys.argv[sys.argv.index("--apercu") + 1], True)
