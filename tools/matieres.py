"""Matières des sols et des murs, dessinées par calcul et qui se répètent sans raccord : assets/matieres/<Nom>_<Genre>.png.
  python3 tools/matieres.py [noms], puis python3 tools/envoyer_modele.py --matieres [noms]
Gris clair : le jeu leur donne leur teinte (couleur de la pièce)."""
import os, sys
import numpy as np
from PIL import Image

DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "matieres")
N = 1024
v, u = np.mgrid[0:N, 0:N].astype(np.float32) / N  # de 0 à 1 ; v vers le bas


def pas(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bruit(k, graine, ky=None):
    """Bruit lissé qui se répète : k cases par côté."""
    ky = ky or k
    g = np.random.default_rng(graine).random((ky, k), np.float32)
    x, y = u * k, v * ky
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    f, h = x - i, y - j
    f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
    a, b = g[j % ky, i % k], g[j % ky, (i + 1) % k]
    c, d = g[(j + 1) % ky, i % k], g[(j + 1) % ky, (i + 1) % k]
    return (a + (b - a) * f) * (1 - h) + (c + (d - c) * f) * h


def nuage(k, graine):
    return bruit(k, graine) * .5 + bruit(k * 2, graine + 1) * .27 + bruit(k * 4, graine + 2) * .15 + bruit(k * 8, graine + 3) * .08


def bord(x, large):
    """Distance au plus proche entier de x, ramenée à 1 sur la ligne et 0 au-delà de `large`."""
    return 1 - pas(large * .5, large, np.abs(x - np.round(x)))


def points(nx, ny, dx, dy, r):
    """Relief de têtes rondes placées aux coins de cases nx × ny, à (dx, dy) des bords (en part de case)."""
    x, y = (u * nx) % 1, (v * ny) % 1
    d = np.minimum.reduce([np.hypot((x - a) / nx, (y - b) / ny) for a in (dx, 1 - dx) for b in (dy, 1 - dy)])
    return np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1)), pas(r * 1.5, r, d) * pas(r * .8, r * 1.1, d)


def ecrire(nom, clair, haut, rugo, metal, force, rouille=None, teinte=None):
    """clair : 0 à 1 ; haut : relief en pixels ; rouille : part tachée ; teinte : couleur propre de la matière."""
    clair = clair * 1.3  # assez clair pour que la teinte du jeu décide
    c = np.repeat(np.clip(clair, 0, 1)[..., None], 3, 2) * np.array(teinte or (1, 1, 1.0), np.float32)
    if rouille is not None:
        r = np.clip(rouille, 0, 1)[..., None]
        c = c * (1 - r) + np.array([.46, .25, .13], np.float32) * (.6 + .6 * nuage(16, 77))[..., None] * r
    gx, gy = (np.roll(haut, -1, 1) - np.roll(haut, 1, 1)) / 2 * force, (np.roll(haut, -1, 0) - np.roll(haut, 1, 0)) / 2 * force
    n = np.dstack([-gx, gy, np.ones_like(gx)])  # vert vers le haut (OpenGL)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    os.makedirs(DOSSIER, exist_ok=True)
    def png(genre, a, taille):
        im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
        (im if taille == N else im.resize((taille, taille), Image.LANCZOS)).save(os.path.join(DOSSIER, f"{nom}_{genre}.png"), optimize=True)
    png("Couleur", c, N); png("Relief", n * .5 + .5, N); png("Rugosite", rugo, N // 2); png("Metal", metal, N // 2)


def pont():
    """Sol du hangar et de l'arène : grandes plaques de blindage boulonnées, usées par les pattes. 16 studs."""
    # Deux grandes plaques et quatre petites par motif, décalées : le quadrillage ne saute pas aux yeux.
    x, y = u * 2, v * 2
    rang = np.floor(y)
    x = x + (rang % 2) * .5
    petit = (np.floor(x) + rang) % 2 == 1
    j = np.maximum(bord(x, .014), bord(y, .014))
    j = np.maximum(j, np.where(petit, bord(x * 2, .02), 0))
    ton = np.random.default_rng(3).random((2, 8))
    case = ton[(rang % 2).astype(int), (np.floor(x * np.where(petit, 2, 1)) % 8).astype(int)]
    vis, tour = points(4, 4, .09, .09, .0062)
    n, f = nuage(4, 10), nuage(24, 20)
    raye = pas(.66, .74, bruit(3, 31, 90)) * pas(.55, .7, bruit(9, 33)) + pas(.7, .78, bruit(110, 35, 4)) * pas(.6, .72, bruit(8, 36))
    clair = .60 + .10 * (case - .5) + .13 * (n - .5) + .10 * (f - .5) + .10 * raye - .42 * j - .22 * tour - .16 * pas(.58, .8, nuage(6, 50))
    haut = -5 * j + 3.2 * vis + 1.0 * f - .8 * raye
    ecrire("Pont", clair, haut, .50 + .22 * (f - .5) - .16 * raye + .25 * j, .55 + .35 * raye - .3 * pas(.6, .8, nuage(6, 50)), .9, .35 * pas(.68, .85, nuage(5, 60)) + .25 * tour)


def blindage():
    """Murs : tôles horizontales nervurées. 12 studs."""
    y = v * 3
    b = y % 1
    j = bord(y, .03)
    jx = bord(u * 2 + (np.floor(y) % 2) * .5, .012)
    creux = pas(.30, .33, b) * pas(.70, .67, b)
    vis, tour = points(8, 3, .5, .1, .006)
    n, f = nuage(4, 110), nuage(28, 120)
    coule = pas(.52, .85, bruit(40, 130, 3)) * pas(0, .5, b) * (.5 + n)
    clair = .62 + .14 * (n - .5) + .09 * (f - .5) - .4 * np.maximum(j, jx * .8) - .08 * creux - .13 * coule - .2 * tour
    haut = -6 * j - 4 * jx - 5 * creux + 3 * vis + .8 * f
    ecrire("Blindage", clair, haut, .48 + .2 * (f - .5) + .2 * coule, .35 + .2 * n, .9, .28 * coule * pas(.5, .8, n) + .2 * tour)


def beton():
    """Béton industriel, dalles et fissures. 24 studs."""
    j = np.maximum(bord(u * 2, .008), bord(v * 2, .008))
    n, f, g = nuage(3, 210), nuage(20, 220), nuage(90, 230)
    fiss = np.maximum(1 - np.abs(nuage(5, 240) - .5) / .006, 0) * pas(.5, .66, bruit(4, 250))
    trous = pas(.80, .86, bruit(120, 260))
    huile = pas(.60, .78, nuage(4, 270))
    clair = .62 + .20 * (n - .5) + .14 * (f - .5) + .10 * (g - .5) - .32 * j - .25 * fiss - .16 * trous - .20 * huile
    haut = -4 * j - 3 * fiss - 2.2 * trous + 1.6 * f + 1.2 * g
    ecrire("Beton", clair, haut, .86 - .35 * huile + .1 * (f - .5), np.zeros_like(u), .8)


def grille():
    """Caillebotis de la fonderie. 8 studs."""
    a, b = u * 16, v * 32
    maille = np.maximum(pas(.36, .44, np.abs((a % 1) - .5) * 1), pas(.30, .40, np.abs((b % 1) - .5)))
    cadre = np.maximum(bord(u * 1, .035), bord(v * 1, .035))
    vis, _ = points(2, 2, .06, .06, .011)
    f = nuage(20, 320)
    plein = np.maximum(maille, cadre)
    clair = .10 + .52 * plein + .12 * (f - .5) * plein
    ecrire("Grille", clair, 9 * np.maximum(maille * .75, cadre) + 3 * vis * cadre, .75 - .3 * plein, .75 * plein, .8, .18 * pas(.6, .8, nuage(5, 330)) * plein)


def terre():
    """Sol de la casse : terre tassée, huile et bouts de métal. 28 studs."""
    n, f, g = nuage(4, 410), nuage(16, 420), nuage(70, 430)
    caillou = pas(.70, .80, bruit(60, 440)) * (.5 + .5 * bruit(90, 441))
    metal = pas(.80, .815, bruit(46, 450)) * pas(.45, .55, bruit(7, 451))
    huile = pas(.62, .76, nuage(5, 460))
    trace = pas(.55, .8, bruit(3, 470, 24)) * .5
    clair = .56 + .26 * (n - .5) + .2 * (f - .5) + .16 * (g - .5) + .12 * caillou - .22 * huile - .07 * trace + .22 * metal
    haut = 6 * n + 4 * f + 1.6 * g + 4 * caillou + 3 * metal
    ecrire("Terre", clair, haut, .95 - .4 * huile - .5 * metal, .9 * metal, .7, None, (1.0, .90, .78))


def tole():
    """Tôle ondulée rouillée, ondes verticales. 10 studs."""
    o = np.sin(2 * np.pi * u * 14)
    b = (v * 2) % 1
    j = bord(v * 2, .012)
    n, f = nuage(4, 510), nuage(24, 520)
    coule = pas(.45, .8, bruit(50, 530, 3)) * (.4 + .6 * b)
    vis, tour = points(7, 2, .5, .05, .006)
    clair = .60 + .10 * o + .14 * (n - .5) + .08 * (f - .5) - .35 * j - .2 * tour
    ecrire("Tole", clair, 7 * o - 5 * j + 3 * vis + f, .5 + .3 * coule, .5 - .4 * coule, .8, np.clip(.75 * coule * pas(.35, .7, n) + .5 * pas(.62, .8, nuage(6, 540)) + .4 * tour, 0, .9))


def sable():
    """Fond de l'océan : sable ridé par le courant, coquilles. 26 studs."""
    n, f, g = nuage(3, 610), nuage(14, 620), nuage(100, 630)
    # Les rides ondulent : un nombre entier de tours par motif, dévié par du bruit qui se répète.
    w = v * 13 + 1.1 * (nuage(3, 640) - .5) * 2 + .35 * np.sin(2 * np.pi * u * 2)
    ride = (.5 + .5 * np.sin(2 * np.pi * w)) ** 1.6
    coquille = pas(.86, .90, bruit(150, 650)) * pas(.5, .6, bruit(6, 651))
    clair = .56 + .16 * (n - .5) + .12 * (f - .5) + .14 * (g - .5) + .16 * (ride - .4) + .09 * coquille
    ecrire("Sable", clair, 9 * ride + 4 * f + 1.4 * g + 3 * coquille, .9 - .1 * ride, np.zeros_like(u), .7, None, (1.0, .94, .80))


def papier():
    """Papier peint jauni du niveau zéro : rayures fines, chevrons, traces d'humidité. 12 studs."""
    k = 6  # lés par motif
    x = (u * k) % 1
    raie = pas(.46, .47, np.abs(x - .5)) + .55 * pas(.03, .02, np.abs(np.abs(x - .5) - .36))
    # Petits chevrons dans chaque lé.
    y = (v * 24 + np.abs(((u * k * 2) % 1) - .5) * 1.6) % 1
    chevron = pas(.13, .08, np.abs(y - .5)) * pas(.33, .31, np.abs(x - .5))
    n, f, g = nuage(3, 710), nuage(18, 720), nuage(90, 730)
    humide = pas(.56, .74, nuage(3, 740)) * (.6 + .5 * nuage(10, 741))
    lisere = np.exp(-((nuage(3, 740) - .56) / .012) ** 2) * .5
    joint = bord(u * 3, .006)
    clair = .72 + .05 * (n - .5) + .05 * (f - .5) + .05 * (g - .5) - .13 * chevron - .09 * raie - .05 * humide - .03 * lisere - .16 * joint
    ecrire("Papier", clair, 1.4 * chevron + 1.2 * raie - 3 * joint + .8 * g, .82 - .2 * humide, np.zeros_like(u), .6)


def moquette():
    """Moquette humide : poils ras, grandes auréoles. 14 studs."""
    n, f = nuage(4, 810), nuage(24, 820)
    poil = np.random.default_rng(830).random((N, N), np.float32)
    poil = (poil + np.roll(poil, 1, 0) + np.roll(poil, 1, 1) + np.roll(poil, 2, 0)) / 4
    touffe = bruit(200, 840)
    humide = pas(.52, .70, nuage(3, 850))
    lisere = np.exp(-((nuage(3, 850) - .52) / .014) ** 2) * .4
    clair = .60 + .10 * (n - .5) + .10 * (f - .5) + .34 * (poil - .5) + .16 * (touffe - .5) - .05 * humide - .02 * lisere
    ecrire("Moquette", clair, 3.2 * poil + 2.4 * touffe + 1.5 * f, .97 - .28 * humide, np.zeros_like(u), .8)


def dalle():
    """Faux plafond : quatre dalles piquetées dans leurs rails. 16 studs."""
    x, y = (u * 4) % 1, (v * 2) % 1
    rail = np.maximum(bord(u * 4, .03), bord(v * 2, .015))
    creux = np.maximum(bord(u * 4, .055), bord(v * 2, .028)) - rail
    trou = pas(.70, .78, bruit(170, 910)) * (1 - rail)
    n, f = nuage(4, 920), nuage(30, 930)
    tache = pas(.66, .78, nuage(3, 940)) * (.5 + .6 * nuage(9, 941)) * (1 - rail)
    clair = .72 + .06 * (n - .5) + .06 * (f - .5) - .26 * trou - .30 * creux + .02 * rail - .07 * tache
    ecrire("Dalle", clair, 5 * rail - 3 * trou - 4 * creux + .6 * f, .92 - .3 * rail, np.zeros_like(u), .7, .1 * tache)


MATIERES = {"Sable": sable, "Papier": papier, "Moquette": moquette, "Dalle": dalle, "Pont": pont, "Blindage": blindage, "Beton": beton, "Grille": grille, "Terre": terre, "Tole": tole}
if __name__ == "__main__":
    for nom in sys.argv[1:] or MATIERES:
        MATIERES[nom]()
        print(nom)
