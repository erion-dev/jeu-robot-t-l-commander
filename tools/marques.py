"""Marques posées à plat sur le sol d'une carte (Plan.marque) : assets/effets/<Nom>.png, transparentes autour.
  python3 tools/marques.py, puis python3 tools/envoyer_modele.py --effets Rais Ornieres Empreintes Suie Tache
Rais : ce qu'un impact a projeté ; Ornieres : deux roues à chevrons ; Empreintes : des pas ; Suie : le souffle d'un moteur ; Tache : nappe aux
bords perdus. Rais et Tache sont blanches : la carte leur donne leur couleur."""
import os
import numpy as np
from PIL import Image

DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "effets")


def pas(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ecrire(nom, alpha, clair=None):
    a = np.clip(alpha, 0, 1)
    c = np.ones((*a.shape, 3)) if clair is None else np.repeat(np.clip(clair, 0, 1)[..., None], 3, 2)
    Image.fromarray((np.dstack([c, a]) * 255).round().astype(np.uint8), "RGBA").save(os.path.join(DOSSIER, nom + ".png"), optimize=True)
    print(nom)


def bruit(x, y, graine):
    """Bruit lissé, une valeur par case entière."""
    g = np.random.default_rng(graine).random((256, 256))
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    f, h = x - i, y - j
    f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
    v = lambda a, b: g[(j + b) % 256, (i + a) % 256]
    return (v(0, 0) * (1 - f) + v(1, 0) * f) * (1 - h) + (v(0, 1) * (1 - f) + v(1, 1) * f) * h


def nuage(x, y, graine):
    return sum(k * bruit(x * f, y * f, graine + n) for n, (f, k) in enumerate(((1, .5), (2.1, .27), (4.3, .15), (8.7, .08))))


def disque(n):
    y, x = np.mgrid[0:n, 0:n]
    x, y = (x + .5) / n * 2 - 1, (y + .5) / n * 2 - 1
    return x, y, np.hypot(x, y), np.arctan2(y, x)


x, y, r, a = disque(1024)
tour = lambda k, graine, loin: bruit(100 + np.cos(a) * k + 0 * r, 100 + np.sin(a) * k + r * loin, graine)
grain, gros = nuage(x * 22 + 40, y * 22 + 40, 5), nuage(x * 5 + 40, y * 5 + 40, 6)

# Rais : jets fins et inégaux, de plus en plus rares ; rien au milieu, où se trouve le cratère.
jets = pas(.50, .86, .6 * tour(9, 1, 1.2) + .4 * tour(26, 2, 2)) + .5 * pas(.62, .9, tour(40, 3, 4))
longueur = .45 + .55 * tour(6, 4, 0)
ecrire("Rais", (.30 * np.exp(-((r - .24) / .10) ** 2) + jets * pas(1.0, .15, r / longueur)) * pas(.14, .24, r) * pas(1, .8, r) * (.35 + .95 * pas(.3, .7, grain)) * .95)

# Suie : un cœur vitrifié sombre, des langues brûlées, la poussière balayée en traits clairs.
langue = pas(.35, .75, .55 * tour(7, 11, .8) + .45 * tour(22, 12, 1.5))
sombre = pas(.52 + .34 * tour(5, 13, 0), .10, r) * (.45 + .55 * langue)
trait = pas(.60, .85, tour(34, 14, 1.4)) * pas(.25, .45, r) * pas(1, .6, r) * .26
sombre = np.maximum(sombre, pas(.20, .06, r) * .75)
noir = sombre * .82 * (.65 + .5 * gros)
alpha = noir + trait * (1 - noir)
ecrire("Suie", alpha * pas(1, .88, r), ((.05 + .06 * grain) * noir + .82 * trait * (1 - noir)) / np.maximum(alpha, 1e-3))

# Tache : une nappe de poussière sans bord.
x, y, r, a = disque(512)
ecrire("Tache", pas(.98, .25, r + .55 * (nuage(x * 2.6 + 30, y * 2.6 + 30, 21) - .5)) * pas(1, .82, r) * (.55 + .6 * nuage(x * 9 + 30, y * 9 + 30, 22)))


def releve(haut, nom, masque, fort=1.0):
    """Creux dans la poussière, éclairé de côté : clair d'un bord, sombre de l'autre."""
    pente = (np.roll(haut, 1, 1) - np.roll(haut, -1, 1)) * .8 + (np.roll(haut, 1, 0) - np.roll(haut, -1, 0)) * .6
    ombre = np.clip(-haut, 0, 1) * .16 - pente * fort
    ecrire(nom, np.clip(np.abs(ombre), 0, 1) * masque, np.where(ombre > 0, .04, .97))


# Ornières : 23 studs de large, 84 de long, les roues de l'astromobile à 17,5 l'une de l'autre.
h, l = 1024, 512
yy, xx = np.mgrid[0:h, 0:l]
sx, sy = (xx + .5) / l * 23 - 11.5, (yy + .5) / h * 84
sx = sx + .35 * np.sin(sy * .13) + .12 * (nuage(sx * .8 + 50, sy * .8, 31) - .5)
t = np.abs(sx) - 8.75
dedans = pas(1.75, 1.45, np.abs(t))
chevron = pas(.30, .55, np.abs(((sy + np.abs(t) * .9) / 1.7) % 1 - .5) * 2)
bourrelet = np.exp(-((np.abs(t) - 1.95) / .24) ** 2)
usure = .45 + .85 * pas(.25, .6, nuage(sx * .5 + 60, sy * .3, 32))
fondu = pas(0, 9, sy) * pas(84, 75, sy)
releve((-dedans * (.55 + .45 * chevron) + .55 * bourrelet) * usure, "Ornieres", fondu * .8, 1.1)

# Empreintes : 5 studs de large, 26 de long ; semelles crantées, une fois à gauche, une fois à droite.
h, l = 1024, 256
yy, xx = np.mgrid[0:h, 0:l]
sx, sy = (xx + .5) / l * 5 - 2.5, (yy + .5) / h * 26
haut, tout = np.zeros((h, l)), np.zeros((h, l))
g = np.random.default_rng(41)
for i in range(8):
    cx, cy, w = (.85 if i % 2 else -.85) + g.uniform(-.12, .12), 1.7 + i * 3.2 + g.uniform(-.2, .2), g.uniform(-.14, .14)
    c, s = np.cos(w), np.sin(w)
    px, py = (sx - cx) * c + (sy - cy) * s, (sy - cy) * c - (sx - cx) * s
    large = .52 - .10 * pas(-.1, .35, py) + .06 * pas(.4, .9, py)
    loin = (np.abs(px / large) ** 2.6 + np.abs(py / 1.08) ** 3.2) ** (1 / 2.9)
    pied = pas(1.0, .88, loin)
    cran = pas(.3, .6, np.abs((py / .27) % 1 - .5) * 2)
    bord = np.exp(-((loin - 1.14) / .12) ** 2)
    haut += (-pied * (.55 + .6 * cran) + .7 * bord) * (.9 + .5 * g.random())
releve(haut, "Empreintes", .85 * (.6 + .6 * nuage(sx * 3 + 50, sy * 3, 42)), .9)
