"""L'armure du robot géant (combat de boss) : crâne à cornes et à crocs, couronne de lames autour de la vitre, cheminées, gueule de feu, lames des pattes.

  python3 tools/modeles/boss.py            écrit assets/models/Boss.glb, sa fiche src/shared/Robots/BossFiche.luau et assets/textures/Boss_Tout_*
  python3 tools/modeles/boss.py --nu       pareil, sans la peinture (rapide : pour juger la forme avec apercu.py --modifs BossCrane,BossCouronne...)
Puis python3 tools/envoyer_modele.py Boss.

Mêmes repères et même échelle que modifs.py. Le crâne est dans le repère de la tête déjà réduite (Arachnide.EchelleTete).
"""
import math, os, sys
import numpy as np

import decor as D
import modifs as X
import peinture as P
from armes import cable
from decor import C, H, K, N, O, S, Piece, bloc, boulons, miroir, prisme, rond, tourne, va
from modifs import deux, loft


def courbe(points, pas=5):
    """Passe par les points (toutes leurs colonnes : place, largeurs...)."""
    p = [np.array(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    c = []
    for i in range(1, len(p) - 2):
        for k in range(pas):
            t = k / pas
            c.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2 + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return np.array(c + [p[-2]])


def fuseau(points, cote, profil, pas=5):
    """Peau tendue le long d'une courbe : points (x, y, z, large, épais). `cote` : vers où va la largeur. `profil` : coupe, de -1 à 1."""
    c = courbe(points, pas)
    coupes = []
    for i, q in enumerate(c):
        d = c[min(i + 1, len(c) - 1), :3] - c[max(i - 1, 0), :3]
        d /= np.linalg.norm(d)
        u = np.array(cote, float)
        u -= d * (u @ d)
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        coupes.append([q[:3] + u * a * max(q[3], 0.03) / 2 + w * b * max(q[4], 0.03) / 2 for a, b in profil])
    return loft(coupes)


LAME = [(1, 0), (0.25, 0.8), (-0.8, 1), (-1, 0), (-0.8, -1), (0.25, -0.8)]  # tranchant du côté de `cote`, dos épais
PLAQUE = [(1, 0.35), (0.72, 1), (-0.72, 1), (-1, 0.35), (-1, -0.6), (1, -0.6)]
CORNE = [(math.cos(a), math.sin(a)) for a in np.arange(8) * math.pi / 4]
OEIL = [(1, 0), (0.4, 1), (-0.6, 1), (-1, 0), (0, -1)]


def corne(p, classe, points, cotes=0, pas=6, cote=(0, 1, 0.3)):
    """Corne : points (x, y, z, diamètre) ; `cotes` : bourrelets, de la racine aux deux tiers."""
    q = [(*x[:3], x[3], x[3]) for x in points]
    p(classe, fuseau(q, cote, CORNE, pas))
    c = courbe(q, 12)
    for k in range(cotes):
        i = int((0.05 + 0.62 * k / max(cotes, 1)) * (len(c) - 1))
        a, b = c[i], c[i + 1]
        d = (b - a)[:3] / np.linalg.norm((b - a)[:3])
        e = 0.5
        p(N, fuseau([(*(a[:3] - d * e), a[3] * 1.02, a[3] * 1.02), (*a[:3], a[3] * 1.2, a[3] * 1.2), (*(a[:3] + d * e), a[3] * 1.0, a[3] * 1.0)], cote, CORNE, 1))


def croc(p, base, vers, long, r):
    b, v = np.array(base, float), np.array(vers, float)
    v /= np.linalg.norm(v)
    p(S, fuseau([(*(b - v * 0.4), r * 2, r * 2), (*(b + v * long * 0.45), r * 1.5, r * 1.5), (*(b + v * long), 0.05, 0.05)], (0.3, 1, 0.2), CORNE[::2], 2))


# ---- Le crâne

def crane():
    p = Piece()
    haut = (0, 0.5, 1)
    # Arcades : un V de colère qui file en pointes derrière les tempes.
    deux(p, C, fuseau([(0.3, 19.0, 26.6, 3.6, 3.4), (5.0, 18.4, 28.6, 4.6, 3.6), (10.5, 14.6, 31.6, 4.8, 3.2), (15.6, 7.0, 35.6, 4.0, 2.4), (19.4, -2.0, 40.4, 0.2, 0.2)], haut, PLAQUE, 5))
    deux(p, N, fuseau([(1.0, 18.2, 25.8, 2.4, 3.6), (6.0, 17.2, 27.2, 2.4, 3.8), (11.0, 13.0, 30.0, 2.4, 3.4), (15.0, 6.0, 33.6, 1.6, 2.0)], haut, PLAQUE, 4))
    # Arête du front, jusqu'au bec.
    p(C, fuseau([(0, 6.0, 34.2, 5.0, 2.0), (0, 13.0, 32.0, 5.6, 3.0), (0, 19.0, 28.0, 4.6, 3.4), (0, 22.2, 22.6, 3.2, 3.0), (0, 22.0, 17.4, 0.4, 0.8)], (1, 0, 0), [(1, -0.4), (0.55, 0.5), (0, 1), (-0.55, 0.5), (-1, -0.4), (0, -0.8)], 5))
    p(O, fuseau([(0, 8.0, 34.4, 1.0, 1.0), (0, 13.6, 33.2, 1.1, 1.0), (0, 19.9, 29.2, 0.9, 1.0), (0, 23.4, 23.0, 0.2, 0.8)], (1, 0, 0), PLAQUE, 5))
    # Pommettes, sous les yeux.
    deux(p, C, fuseau([(1.4, 20.4, 22.8, 2.6, 2.2), (6.4, 18.6, 23.4, 3.4, 2.8), (11.6, 13.6, 25.6, 3.4, 2.6), (15.4, 6.0, 28.6, 2.4, 2.0), (17.4, -0.6, 31.2, 0.3, 0.3)], haut, PLAQUE, 5))
    # Le fond des orbites, noir.
    deux(p, K, fuseau([(0.8, 17.6, 25.2, 5.0, 2.6), (6.0, 16.0, 26.0, 5.0, 3.0), (11.0, 11.4, 28.6, 4.6, 2.6), (14.4, 5.0, 31.6, 3.0, 2.0)], haut, PLAQUE, 3))
    # Yeux : trois de chaque côté, de plus en plus petits.
    for a, b, w in (((2.5, 19.7, 24.6), (7.3, 18.0, 26.4), 2.0), ((8.4, 16.9, 26.3), (11.0, 14.3, 28.0), 1.5), ((11.9, 13.0, 28.4), (13.6, 10.0, 30.0), 1.1)):
        a, b = np.array(a), np.array(b)
        m = fuseau([(*a, 0.1, 0.3), (*(a * 0.55 + b * 0.45), w, 0.9), (*b, 0.2, 0.3)], haut, OEIL, 4)
        p.luit(m, miroir(m))
    # Mâchoire du haut et ses crocs.
    deux(p, N, fuseau([(0, 19.6, 20.4, 2.2, 3.0), (6.0, 17.4, 21.0, 2.4, 3.2), (11.0, 12.4, 23.0, 2.2, 3.0), (14.0, 6.0, 25.6, 1.0, 1.6)], haut, PLAQUE, 4))
    for x, y, z, long in ((2.3, 20.6, 20.6, 4.2), (4.5, 19.8, 20.8, 5.4), (6.7, 18.5, 21.4, 3.8), (8.8, 16.6, 22.2, 4.8), (10.7, 14.2, 23.0, 3.4), (12.4, 11.2, 24.2, 3.0)):
        for s in (-1, 1):
            croc(p, (s * x, y, z), (s * 0.1, 0.18, -1), long, 0.62)
    # Chélicères : deux crochets d'araignée.
    deux(p, N, rond([(-1.6, 1.0), (-1.2, 1.7), (1.2, 1.7), (1.6, 1.0)], 14, "x", (8.6, 17.4, 20.6)))
    deux(p, C, fuseau([(8.6, 16.8, 21.8, 4.0, 3.6), (11.4, 21.6, 20.4, 4.8, 3.8), (11.6, 25.6, 16.2, 3.6, 3.0)], (0, 0.5, 1), PLAQUE, 5))
    deux(p, S, fuseau([(11.6, 25.0, 17.0, 3.8, 2.6), (10.6, 27.6, 12.4, 3.0, 2.0), (4.4, 28.6, 7.6, 0.05, 0.05)], (-0.6, 0.6, 0.6), LAME, 6))
    # Cornes : deux grandes qui reviennent vers l'avant, deux petites derrière.
    for s in (1, -1):
        def m(points): return [(s * x, *r) for x, *r in points]
        corne(p, S, m([(11.5, 4.0, 31.5, 5.8), (18.5, -1.0, 35.0, 5.4), (25.5, -1.5, 42.0, 4.6), (28.6, 5.0, 50.5, 3.4), (25.6, 13.6, 57.5, 1.8), (21.0, 19.6, 60.5, 0.05)]), 6)
        corne(p, S, m([(8.6, -3.0, 32.4, 3.6), (13.0, -8.0, 38.0, 3.0), (15.6, -10.0, 45.0, 1.9), (15.0, -9.0, 51.0, 0.05)]), 4)
        p(N, *[rond([(-1.4, 3.6), (-0.6, 4.2), (0.8, 4.0), (1.6, 3.2)], 12, "x", (s * 11.6, 3.8, 31.4))])
    # Nuque : écailles.
    for k, (y, z, l) in enumerate(((3.0, 34.0, 7.0), (-1.5, 34.6, 6.4), (-6.0, 34.8, 5.4))):
        deux(p, C, fuseau([(5.4, y + 1.5, z - 0.8, 4.6, 1.4), (9.4, y - 0.6, z - 0.4, 4.0, 1.2), (l + 7.0, y - 4.0, z + 1.6, 0.2, 0.2)], (0, 1, 0.1), PLAQUE, 3))
    return p


# ---- Sur le corps

# Angle depuis la verticale, départ, longueur, largeur. Celle du milieu est courte et couchée en arrière : le viseur du pilote passe juste
# au-dessus (Regard.Crete ; sa pointe est dans la fiche, mesurée par reglages.test).
LAMES = ((0, 17.6, 7.4, 5.4), (25, 17.4, 15.5, 5.2), (48, 17.0, 22.0, 5.2), (71, 16.4, 19.0, 4.8), (94, 15.6, 15.0, 4.2))
CRETE = (0, -29.0, 52.6)

def couronne():
    """Lames dressées autour de la vitre, comme un soleil noir : on voit toujours le pilote entre elles."""
    p = Piece()
    arc = [(13.6, -15.0, 17.0), (15.0, -21.0, 24.0), (14.6, -24.0, 32.0), (11.6, -24.6, 40.0), (6.0, -24.4, 45.2), (0, -24.2, 46.8)]
    deux(p, N, cable(arc, 1.15, 10, 4))
    deux(p, C, fuseau([(x, y - 0.6, z, 3.2 - 0.2 * i, 2.0) for i, (x, y, z) in enumerate(arc[1:])], (0, 1, 0), PLAQUE, 4))
    for i, (deg, r0, long, large) in enumerate(LAMES):
        a = math.radians(deg)
        d = np.array((math.sin(a), 0, math.cos(a)))
        o = np.array((0, -24.4, 29.0))
        t = [(*(o + d * (r0 - 1.5)), large, 2.2), (*(o + d * (r0 + long * 0.35) + (0, -1.5, 0)), large * 0.95, 1.7), (*(o + d * (r0 + long * 0.75) + (0, -1.0, 0)), large * 0.5, 1.0), (*(CRETE if deg == 0 else o + d * (r0 + long) + (0, 2.6, 0)), 0.05, 0.05)]
        if deg == 0:
            t[2] = (0, -27.6, 50.0, large * 0.5, 1.0)
        lame = fuseau(t, (0, 1, 0), [(1, 0), (0, 1), (-1, 0), (0, -1)], 5)
        fil = fuseau([(*(np.array(q[:3]) + (0, 0.15, 0)), 0.34, q[4] + 0.5) for q in t[:3]], (0, 1, 0), [(1, 0), (0, 1), (-1, 0), (0, -1)], 4)
        for m in (lame,) if deg == 0 else (lame, miroir(lame)):
            p(S if i % 2 == 0 else C, m)
        p.luit(*((fil,) if deg == 0 else (fil, miroir(fil))))
    # Jambes de force, du dos du corps jusqu'à l'arceau.
    deux(p, N, cable([(8.0, -8.5, 17.0), (11.5, -12.5, 17.5), (13.8, -16.0, 18.5)], 1.3, 10, 4), cable([(5.0, -10.5, 15.5), (9.0, -17.0, 17.0), (14.6, -22.0, 25.0)], 0.7, 8, 4))
    # Cheminées.
    for x, y, z, r in ((16.4, -6.4, 33.0, 1.7), (17.4, -10.6, 37.5, 1.9), (17.0, -15.0, 41.0, 1.7)):
        deux(p, N, cable([(11.0, y * 0.7, 15.5), (x - 0.6, y, 18.0), (x, y, 24.0), (x, y - 0.6, z - 2.0)], r * 0.72, 12, 4))
        tuyau = tourne(rond([(z - 9, r * 0.8), (z - 8.6, r), (z - 0.4, r), (z, r * 0.94), (z, r * 0.72), (z - 1.6, r * 0.66)], 14, "z", (x, y - 0.5, 0)), 0.1, "x", (x, y, z - 9))
        deux(p, C, tuyau)
        for k in (-7.6, -4.6, -1.4):
            deux(p, O if k == -1.4 else N, tourne(rond([(z + k - 0.35, r * 0.98), (z + k - 0.2, r * 1.16), (z + k + 0.2, r * 1.16), (z + k + 0.35, r * 0.98)], 14, "z", (x, y - 0.5, 0)), 0.1, "x", (x, y, z - 9)))
        feu = tourne(rond([(z - 1.7, r * 0.3), (z - 1.5, r * 0.68), (z - 1.2, r * 0.6), (z - 1.1, r * 0.2)], 12, "z", (x, y - 0.5, 0)), 0.1, "x", (x, y, z - 9))
        p.luit(feu, miroir(feu))
    return p


def gueule():
    """Fournaise sous le crâne, entre les pattes de devant : une grille de crocs devant le feu."""
    p = Piece()
    p(K, fuseau([(-6.6, 10.4, 16.6, 6.4, 1.6), (0, 13.0, 16.6, 7.4, 1.6), (6.6, 10.4, 16.6, 6.4, 1.6)], (0, 0, 1), PLAQUE, 3))
    p.luit(fuseau([(-6.0, 11.8, 16.6, 3.6, 0.9), (0, 14.3, 16.4, 5.0, 0.9), (6.0, 11.8, 16.6, 3.6, 0.9)], (0, 0, 1), PLAQUE, 3))
    p(C, fuseau([(-8.4, 10.2, 20.6, 1.6, 2.6), (-4.5, 13.6, 20.8, 2.6, 3.4), (0, 15.2, 20.6, 3.2, 3.8), (4.5, 13.6, 20.8, 2.6, 3.4), (8.4, 10.2, 20.6, 1.6, 2.6)], (0, 0, 1), PLAQUE, 4))
    p(C, fuseau([(-8.0, 9.8, 13.0, 1.6, 2.6), (-4.0, 13.0, 12.0, 2.4, 3.4), (0, 15.0, 11.0, 3.2, 4.2), (4.0, 13.0, 12.0, 2.4, 3.4), (8.0, 9.8, 13.0, 1.6, 2.6)], (0, 0, 1), PLAQUE, 4))
    for k in range(-3, 4):
        y = 15.0 - abs(k) * 0.95
        croc(p, (k * 1.9, y, 19.6), (0, 0.06, -1), 4.6 - abs(k) * 0.4, 0.56)
        if abs(k) < 3:
            croc(p, (k * 1.9 + 0.95, y - 0.3, 12.2 + abs(k) * 0.3), (0, 0.06, 1), 4.0 - abs(k) * 0.4, 0.5)
    return p


# ---- Sur les pattes

def epaule():
    p = Piece()
    dehors = [(-2.4, 0.6), (-0.2, 4.2), (4.2, 5.2), (8.0, 2.2), (7.8, -3.2), (5.4, -6.6), (2.6, -5.8), (0.8, -1.6)]
    petit = [(3.0 + (x - 3.0) * 0.7, -0.6 + (z + 0.6) * 0.7) for x, z in dehors]
    for s in (-1, 1):
        p(N, prisme(dehors, *sorted((s * 1.0, s * 1.9)), "y", 0.15))
        p(C, prisme(petit, *sorted((s * 1.8, s * 2.7)), "y", 0.3))
        p(S, *boulons([(-0.8, s * 1.85, 1.2), (4.2, s * 1.85, 4.2), (7.1, s * 1.85, 1.2), (5.5, s * 1.85, -5.4)], 0.32, "y", s))
    x = (1, 0, 0.2)
    p(S, fuseau([(1.4, 0, 3.0, 5.0, 2.4), (4.6, 0, 7.8, 4.4, 1.9), (6.4, 0, 13.4, 2.8, 1.2), (5.4, 0, 19.0, 0.05, 0.05)], x, LAME, 5))
    p(S, fuseau([(5.6, 0, 1.6, 4.0, 2.0), (10.4, 0, 4.0, 3.2, 1.5), (13.6, 0, 8.8, 0.05, 0.05)], (0.4, 0, -1), LAME, 5))
    p(O, prisme([(-0.2, 4.1), (0.1, 4.8), (4.3, 5.8), (8.6, 2.6), (8.4, 1.8), (7.9, 2.0), (4.2, 5.0)], -1.95, 1.95, "y", 0.1))
    return p


def tibia():
    """Lame en dents de scie sur le tranchant extérieur, plaque et fente de feu."""
    p = Piece()
    bord = [(2.0, 0.6), (6.6, 1.9), (11.2, 0.6), (14.6, -3.4), (15.4, -8.0)]
    for i, ((x, z), long, vers) in enumerate(zip(bord[1:], (6.4, 6.0, 5.0, 3.6), ((0.25, 1), (0.75, 0.8), (1, 0.25), (1, -0.35)))):
        v = np.array(vers) / np.hypot(*vers)
        b, t = np.array((x, z)) - v * 1.6, np.array((x, z)) + v * long
        q = (b + t) / 2
        p(S, fuseau([(b[0], 0, b[1], 4.4, 1.5), (q[0], 0, q[1], 2.8, 1.0), (t[0] - v[1] * 1.4, 0, t[1] + v[0] * 1.4, 0.05, 0.05)], (v[1], 0, -v[0]), LAME, 3))
    p(C, fuseau([(1.6, 0, 0.2, 2.4, 2.6), (6.4, 0, 1.0, 3.0, 2.8), (10.8, 0, -0.2, 3.0, 2.8), (13.8, 0, -3.8, 2.6, 2.6), (14.4, 0, -8.0, 1.2, 2.0)], (0, 0, 1), PLAQUE, 4))
    for s in (-1, 1):
        fente = fuseau([(4.0, s * 1.5, 0.4, 0.5, 0.4), (7.4, s * 1.55, 0.7, 0.7, 0.4), (10.8, s * 1.5, -0.5, 0.5, 0.4)], (0, 0, 1), PLAQUE, 3)
        p.luit(fente)
    return p


def griffe():
    """Trois ergots autour de la cheville : les mâchoires, elles, s'ouvrent toujours."""
    p = Piece()
    p(N, rond([(0.4, 3.0), (0.9, 3.7), (2.4, 3.7), (2.9, 3.0)], 14))
    for a, k in ((0.0, 1.0), (2.0, 0.66), (-2.0, 0.66)):
        m = fuseau([(2.4, 0, 1.8, 3.4, 2.6), (6.6, 0, 2.4, 3.0, 2.2), (9.4, 0, -0.8, 2.0, 1.5), (9.8, 0, -4.8, 0.05, 0.05)], (0, 0, 1), LAME, 5)
        v = np.asarray(m[0]) * (k, k, 1) + ((1 - k) * 3.0, 0, 0)
        p(S, tourne((v, m[1]), a))
    return p


PIECES = (("BossCrane", crane), ("BossCouronne", couronne), ("BossGueule", gueule), ("BossEpaule", epaule), ("BossTibia", tibia), ("BossGriffe", griffe))


if __name__ == "__main__":
    pieces = D.construire(PIECES)
    for nom, _, ob in pieces:
        v = np.array([x.co[:] for x in ob.data.vertices])
        print(f"  {nom} : {len(ob.data.polygons)} triangles, de {v.min(0).round(1)} à {v.max(0).round(1)}")
    if "--nu" not in sys.argv:
        # Peinture à lui : blindage noir, sang à la place de l'orange, acier sombre des lames.
        P.BLANC, P.ORANGE = np.array([0.030, 0.030, 0.036]), np.array([0.30, 0.008, 0.008])
        obs = [o for n, _, o in pieces if n.endswith("Corps")]
        P.deplier(obs)
        r = P.releves(obs, 0.9, 0.08, True)
        P.enregistrer(D.peindre(r, [o.name for o in obs], 1.4), "Boss_Tout", os.path.join(X.ROOT, "assets", "textures"))
    X.exporter(pieces, "Boss", PIECES, {"Crete": CRETE})
