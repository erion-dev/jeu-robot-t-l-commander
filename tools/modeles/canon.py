"""Tourelle et canon du robot arachnide, modélisés par calcul.
Repère : X à droite, Y devant (axe du tube), Z en haut. Chaque fonction renvoie (sommets, faces)."""
import math
import numpy as np


def fusion(liste):
    vs, fs, n = [], [], 0
    for v, f in liste:
        vs.append(np.asarray(v, float))
        fs += [[i + n for i in face] for face in f]
        n += len(v)
    return np.vstack(vs), fs


def deplacer(m, d=(0, 0, 0), rx=0.0, ry=0.0):
    v = np.array(m[0], float)
    c, s = math.cos(rx), math.sin(rx)
    v = v @ np.array([[1, 0, 0], [0, c, -s], [0, s, c]]).T
    c, s = math.cos(ry), math.sin(ry)
    v = v @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]).T
    return v + d, m[1]


def tour(profil, n=20, axe="y"):
    """Solide de révolution : profil [(position sur l'axe, rayon)], fermé par des disques."""
    v, f = [], []
    for y, r in profil:
        for i in range(n):
            a = 2 * math.pi * i / n
            v.append((r * math.cos(a), y, r * math.sin(a)) if axe == "y" else (r * math.cos(a), r * math.sin(a), y))
    k = len(profil)
    for j in range(k - 1):
        for i in range(n):
            q = [j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n]
            f.append(q if axe == "y" else q[::-1])
    bouts = [list(range(n)), list(range((k - 1) * n, k * n))[::-1]]
    f += bouts if axe == "y" else [b[::-1] for b in bouts]
    return np.array(v), f


def caisse(contour, largeur, retrait=0.0, chanfrein=0.06):
    """Profil (y, z) extrudé en X ; `retrait` resserre les flancs vers le haut, bords chanfreinés."""
    p = np.array(contour, float)
    c = p.mean(0)
    bas, haut = p[:, 1].min(), p[:, 1].max()
    dedans = c + (p - c) * (1 - chanfrein / np.abs(p - c).max(0).min())
    v, n = [], len(p)
    for x, q in ((-1, dedans), (-1, p), (1, p), (1, dedans)):
        demi = largeur / 2
        for (y, z), (yo, zo) in zip(q, p):
            w = demi - retrait * (zo - bas) / (haut - bas) - (chanfrein if q is p else 0)
            v.append((x * w, y, z))
    f = [list(range(n)), list(range(3 * n, 4 * n))[::-1]]
    for j in range(3):
        for i in range(n):
            f.append([j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n])
    return np.array(v), f


# Taille finale : petite tourelle et tube fin, comme le canon du modèle d'origine.
ECHELLE_TOURELLE = np.array([0.46, 0.46, 0.42])
ECHELLE_CANON = np.array([0.36, 0.66, 0.36])
_TOURILLON = (0.0, 0.62, 0.78)  # axe de levée du canon dans le repère de la tourelle


TOURILLON = tuple(np.array(_TOURILLON) * ECHELLE_TOURELLE)


def reduire(morceaux, echelle):
    return {classe: (v * echelle, f) for classe, (v, f) in morceaux.items()}


def tourelle():
    """{classe: maillage}. Origine sur l'axe de rotation, posée sur le socle."""
    corps = [(-1.25, 0.28), (-1.42, 0.62), (-1.1, 1.22), (-0.1, 1.34), (0.45, 1.16), (0.45, 0.28)]
    joue = [(-0.3, 0.2), (-0.45, 0.6), (-0.1, 1.12), (0.75, 1.16), (1.12, 0.78), (0.95, 0.2)]
    coque = [caisse(corps, 1.3, 0.12)]
    coque += [deplacer(caisse(joue, 0.34, 0.05), (s * 0.72, 0, 0)) for s in (-1, 1)]
    noyau = [tour([(-0.05, 1.12), (0.0, 1.18), (0.2, 1.18), (0.28, 1.05)], 28, "z")]
    # tourillons, caisson arrière et ses ailettes, antennes
    for s in (-1, 1):
        t = tour([(0, 0.27), (0.07, 0.27), (0.1, 0.2)], 16, "z")
        noyau.append(deplacer(t, (s * 0.88, _TOURILLON[1], _TOURILLON[2]), 0, s * math.pi / 2))
        noyau.append(deplacer(tour([(0, 0.07), (0.25, 0.07), (0.28, 0.035), (1.5, 0.02), (1.55, 0.008)], 8, "z"),
                              (s * 0.42, -1.0, 1.2), 0.16, s * 0.1))
    for i in range(4):
        noyau.append(deplacer(caisse([(-0.16, -0.035), (-0.16, 0.035), (0.16, 0.035), (0.16, -0.035)], 0.95, 0, 0.012),
                              (0, -1.42, 0.45 + i * 0.13)))
    lumiere = [deplacer(tour([(0, 0.11), (0.06, 0.11), (0.09, 0.07)], 14), (0.72 * s, 1.0, 0.45)) for s in (-1, 1)]
    return reduire({"Coque": fusion(coque), "Noyau": fusion(noyau), "Lumiere": fusion(lumiere)}, ECHELLE_TOURELLE)


def canon():
    """{classe: maillage}. Origine sur le tourillon, tube vers +Y."""
    n = 24
    # Manchon blindé, puis fût, renflement et frein de bouche ouvert à son extrémité.
    coque = [tour([(-0.42, 0.3), (-0.34, 0.42), (0.5, 0.46), (0.62, 0.42), (1.5, 0.38), (1.6, 0.3)], n)]
    coque.append(tour([(3.78, 0.29), (3.86, 0.4), (4.12, 0.42), (4.18, 0.37)], n))
    coque.append(tour([(4.42, 0.37), (4.48, 0.42), (4.78, 0.42), (4.86, 0.38), (4.86, 0.2), (4.3, 0.19)], n))
    noyau = [tour([(1.4, 0.27), (2.35, 0.25), (2.45, 0.32), (3.0, 0.32), (3.1, 0.24), (4.45, 0.22)], n)]
    for y in (1.72, 1.9, 2.08, 2.26):
        noyau.append(tour([(y - 0.05, 0.25), (y - 0.04, 0.34), (y + 0.04, 0.34), (y + 0.05, 0.25)], n))
    for k in range(6):  # barreaux du frein de bouche
        a = math.pi * k / 3
        noyau.append(deplacer(tour([(4.1, 0.06), (4.5, 0.06)], 6), (0.33 * math.cos(a), 0, 0.33 * math.sin(a))))
    for s in (-1, 1):  # vérins de recul
        noyau.append(deplacer(tour([(0.35, 0.1), (0.4, 0.12), (1.75, 0.12), (1.8, 0.07), (2.4, 0.06)], 12), (s * 0.4, 0, 0.27)))
    lumiere = [tour([(4.5, 0.165), (4.56, 0.165), (4.6, 0.1)], 16), tour([(3.2, 0.262), (3.24, 0.275), (3.4, 0.275), (3.44, 0.262)], n)]
    return reduire({"Coque": fusion(coque), "Noyau": fusion(noyau), "Lumiere": fusion(lumiere)}, ECHELLE_CANON)
