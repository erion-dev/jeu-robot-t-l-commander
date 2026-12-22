"""Dessine les textures des effets (aucune image empruntée) : assets/effets/<Nom>.png.
  python3 tools/effets.py, puis python3 tools/envoyer_modele.py --effets [noms]
Blanches sur fond transparent : le jeu leur donne leur couleur. Seul le cratère est en couleur."""
import os
import numpy as np
from PIL import Image

DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "effets")
os.makedirs(DOSSIER, exist_ok=True)


def grille(n):
    y, x = np.mgrid[0:n, 0:n]
    x, y = (x + .5) / n * 2 - 1, (y + .5) / n * 2 - 1
    return x, y, np.hypot(x, y), np.arctan2(y, x)


def pas(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ecrire(nom, alpha, rvb=None):
    a = np.clip(alpha, 0, 1)
    c = np.ones((*a.shape, 3)) if rvb is None else np.clip(rvb, 0, 1)
    Image.fromarray((np.dstack([c, a]) * 255).round().astype(np.uint8), "RGBA").save(os.path.join(DOSSIER, nom + ".png"), optimize=True)


x, y, r, a = grille(256)
bord = pas(1, .8, r)
ecrire("Halo", np.exp(-(r / .36) ** 2) * bord)
# Éclat : cœur net et quatre branches fines, deux longues et deux courtes.
branche = lambda u, v, long, large: np.exp(-np.abs(v) / (large * np.clip(1 - np.abs(u) / long, 1e-3, 1))) * pas(long, 0, np.abs(u))
d1, d2 = (x + y) / 2 ** .5, (x - y) / 2 ** .5
ecrire("Eclat", (branche(x, y, .98, .05) + branche(y, x, .98, .05) + .6 * branche(d1, d2, .5, .04) + .6 * branche(d2, d1, .5, .04) + 1.2 * np.exp(-(r / .15) ** 2)))
# Trait : étincelle fine, pointue aux deux bouts, plus vive en tête (en haut).
ecrire("Trait", np.exp(-(x / (.13 * np.clip(1 - np.abs(y) ** 1.6, 1e-3, 1))) ** 2) * pas(1, .55, np.abs(y)) * (.45 + .55 * pas(1, -.6, y)))
# Anneau : bord extérieur net, lueur vers l'intérieur.
ecrire("Anneau", pas(.965, .94, r) * (np.exp(-((.94 - r) / .022).clip(0) ** 2) + .35 * np.exp(-(.94 - r).clip(0) / .11)))
# Volute : nuage rond et doux, quelques bosses larges, légèrement ombré en bas.
rng = np.random.default_rng(4)
nuage = np.zeros_like(r)
lumiere = np.zeros_like(r)
for i in range(9):
    t = i * 2 * np.pi / 8
    cx, cy, k = (0, 0, .56) if i == 8 else (np.cos(t) * .4, np.sin(t) * .4, .36 + .1 * rng.random())
    b = pas(k, k * .45, np.hypot(x - cx, y - cy))
    ombre = 1 - .22 * np.clip((y - cy) / k, -1, 1)
    lumiere = lumiere * (1 - b) + ombre * b
    nuage = np.maximum(nuage, b)
g = np.clip(lumiere / np.maximum(nuage, .05), .72, 1)
ecrire("Volute", nuage * .95, np.dstack([g] * 3))
# Soin : petite croix aux bords ronds.
def croix(l, e):
    d = lambda u, v: np.hypot(np.clip(np.abs(u) - l, 0, None), np.clip(np.abs(v) - .04, 0, None)) - e
    return np.minimum(d(x, y), d(y, x))
ecrire("Soin", pas(.02, -.02, croix(.42, .16)) + .35 * np.exp(-np.clip(croix(.42, .16), 0, None) / .1) * bord)
# Faisceau : profil d'un rayon, identique sur toute la longueur (en travers : de haut en bas).
ecrire("Faisceau", np.repeat((np.exp(-(y[:, :1] / .3) ** 2) * pas(1, .75, np.abs(y[:, :1]))), 64, 1))

# Cratère vu de dessus : sol brisé en plaques, enfoncées vers le centre, et fissures droites qui partent du bord.
n = 1024
x, y, r, a = grille(n)
rng = np.random.default_rng(5)
points = []
for rayon, nombre in ((.1, 4), (.25, 8), (.42, 12), (.6, 15), (.8, 17), (1.02, 19), (1.25, 22)):
    for i in range(nombre):
        t = (i + .5 * (nombre % 2) + rng.uniform(-.32, .32)) * 2 * np.pi / nombre
        d = rayon * rng.uniform(.88, 1.12)
        points.append((d * np.cos(t), d * np.sin(t)))
points = np.array(points)
d2 = ((x[..., None] - points[:, 0]) ** 2 + (y[..., None] - points[:, 1]) ** 2).astype(np.float32)
ordre = np.argpartition(d2, 1, axis=2)[..., :2]
v = np.take_along_axis(d2, ordre, 2)
inverse = v[..., 0] > v[..., 1]
un = np.where(inverse, ordre[..., 1], ordre[..., 0]); deux = np.where(inverse, ordre[..., 0], ordre[..., 1])
bord = np.abs(v[..., 1] - v[..., 0]) / (2 * np.hypot(*(points[un] - points[deux]).transpose(2, 0, 1)))  # distance à la fissure
loin = np.hypot(points[:, 0], points[:, 1])
angle = np.arctan2(points[:, 1], points[:, 0])
teinte = rng.uniform(-.035, .035, len(points))
lumiere = np.cos(angle - np.pi * .25)  # les plaques penchent vers le centre : le côté opposé à la lumière s'éclaire
c = loin[un]
gris = .07 + .30 * pas(.05, .72, c) + (.10 * lumiere + teinte)[un] * pas(.1, .5, c)
arete = pas(.016, .006, bord) * pas(.2, .5, c)
gris += .10 * arete * (lumiere[un] > 0) + .04 * arete
large = .012 * pas(1.0, .3, r) + .0015
fente = pas(large, large * .45, bord)
# Plaques cassées jusqu'à 0,7 ; plus loin, seules quelques fissures continuent.
dedans = (c < .7).astype(float)
garde = rng.random(len(points)) < .5
fissure = fente * pas(.98, .8, r) * np.where(dedans > 0, 1, garde[un] | garde[deux] & (c < .9))
grain = np.asarray(Image.fromarray((rng.random((300, 300)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)) / 255. - .5
gris = (gris + .035 * grain) * (1 - fissure) + .03 * fissure
ombre = .5 * pas(.95, .55, r) * (1 - dedans)
alpha = np.maximum(np.maximum(dedans, ombre), fissure * .95)
gris = np.where(dedans > 0, gris, gris * 0 + .05)
im = np.dstack([gris * 1.02, gris, gris * .98])
ecrire("Cratere", alpha, im)
