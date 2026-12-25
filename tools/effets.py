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
ecrire("Anneau", pas(.965, .94, r) * (np.exp(-((.94 - r) / .013).clip(0) ** 2) + .16 * np.exp(-(.94 - r).clip(0) / .06)))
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
# Faisceau : profil d'un rayon, identique sur toute la longueur (en travers : de haut en bas).
ecrire("Faisceau", np.repeat((np.exp(-(y[:, :1] / .3) ** 2) * pas(1, .75, np.abs(y[:, :1]))), 64, 1))

# Chaîne : un maillon de face et un de profil, qui se répètent dans la longueur (de gauche à droite).
l, h = 128, 64
yy, xx = np.mgrid[0:h, 0:l]
u, v = (xx + .5) / l, ((yy + .5) / h - .5) * 2
def maillon(centre, demi, large, epais):
    d = np.hypot(np.maximum(np.abs((u - centre + .5) % 1 - .5) * 4 - demi, 0), v * .98)
    return pas(large, large - .1, d) * pas(epais - .1, epais, d)
face, profil = maillon(.25, .62, .8, .42), pas(.3, .2, np.abs(v)) * pas(.36, .33, np.abs((u - .75 + .5) % 1 - .5))
relief = np.clip(.72 - .5 * v, .35, 1)
ecrire("Chaine", np.maximum(face, profil), np.dstack([np.where(profil > face, relief * 1.1, relief)] * 3))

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
# Fissures brûlantes : mêmes plaques que le cratère, à poser juste dessus.
coeur = pas(large * 1.6, 0, bord)
lueur = np.exp(-bord / .035)
force = pas(.95, .15, r) * np.where(dedans > 0, 1, .75 * (garde[un] | garde[deux] & (c < .9)))
chaud = np.clip((coeur + .45 * lueur) * force, 0, 1)
ecrire("Fissures", chaud, np.dstack([np.ones_like(r), .25 + .75 * coeur * force, .04 + .7 * coeur ** 2 * force]))


# Bruit doux en trois dimensions, sans couture.
def bruit3(taille, images, grain, graine):
    g = np.random.default_rng(graine).normal(size=(images, taille, taille))
    f = np.fft.fftn(g)
    kz, ky, kx = np.meshgrid(np.fft.fftfreq(images) * images * 1.6, np.fft.fftfreq(taille) * taille, np.fft.rfftfreq(taille) * taille, indexing="ij")
    f = np.fft.rfftn(g)
    k = np.sqrt(kx ** 2 + ky ** 2 + kz ** 2)
    f *= np.where(k > 0, 1 / np.maximum(k, grain) ** 2.3, 0) * np.exp(-(k / 40) ** 2)
    b = np.fft.irfftn(f, g.shape)
    return b / b.std()


def planche(nom, image):
    """64 images de 128 pixels (8 x 8), lues dans l'ordre par une particule."""
    n, N = 128, 8
    tout = np.zeros((n * N, n * N, 4))
    for i in range(N * N):
        a, c = image(i, i / (N * N - 1))
        l, k = divmod(i, N)
        tout[l * n:(l + 1) * n, k * n:(k + 1) * n] = np.dstack([c, a])
    ecrire(nom, tout[..., 3], tout[..., :3])


x, y, r, a = grille(128)
cadre = pas(.98, .84, r)
B1, B2 = bruit3(128, 96, 5, 1), bruit3(128, 96, 9, 2)
RAMPE = np.array([(0, .10, .04, .03), (.22, .42, .07, .02), (.45, .95, .30, .04), (.68, 1, .66, .18), (.86, 1, .93, .62), (1, 1, 1, .95)])


def rampe(h):
    return np.dstack([np.interp(h, RAMPE[:, 0], RAMPE[:, i]) for i in (1, 2, 3)])


def feu(i, t):
    R = .30 + .58 * (1 - (1 - t) ** 3)
    n = .62 * np.roll(B1[i], int(i * .5), 0) + .38 * B2[(i * 2) % 96]
    d = (1 - r / R) * 1.5 + n * (.10 + .38 * t) + .75 * (1 - t) ** 2 - 1.15 * t ** 1.5
    a = pas(-.02, .22, d) * cadre * pas(1, .8, t)
    h = np.clip(d * (.95 - .35 * t) + .30 * (1 - t) ** 2.5 + .02, 0, 1)
    return a, rampe(h)


g = np.random.default_rng(12)
# Bouffées rondes, de l'arrière vers l'avant : angle, distance au centre, rayon, retard, dérive.
BOUFFEES = sorted([(g.uniform(0, 6.28), g.uniform(.1, 1) ** .7, g.uniform(.22, .36), g.uniform(0, .25), g.uniform(-.5, .5)) for _ in range(20)], key=lambda b: -b[1])


def fumee(i, t):
    px = x + .022 * B2[(i // 2) % 96]; py = y + .022 * B2[(i // 2 + 40) % 96]
    A, L = np.zeros_like(r), np.zeros_like(r)
    ouvre = 1 - (1 - t) ** 2.4
    for ang, dist, ray, retard, tourne in BOUFFEES:
        ici = np.clip((t - retard * .5) / (1 - retard * .5), 0, 1)
        k = dist * (.14 + .40 * ouvre)
        cx, cy = k * np.cos(ang + tourne * t), k * np.sin(ang + tourne * t) - .10 * t
        R = ray * (.55 + .65 * ouvre)
        dx, dy = (px - cx) / R, (py - cy) / R
        q = np.hypot(dx, dy)
        al = pas(1, .45, q) * pas(1, .35 + .3 * retard, ici) * .85
        lum = np.clip(.78 - .30 * dy - .12 * dx - .10 * q, .4, 1)
        L = L * (1 - al) + lum * al
        A = 1 - (1 - A) * (1 - al)
    return A * cadre, np.dstack([np.clip(L / np.maximum(A, .02), .4, 1)] * 3)


planche("Feu", feu)
planche("Fumee", fumee)

# Arcs électriques : deux tracés différents, un cœur net et sa lueur.
yy, xx = np.mgrid[0:128, 0:512]
for nom, graine in (("Arc", 3), ("Arc2", 8)):
    g = np.random.default_rng(graine)
    def trace(amp, morceaux):
        p = np.zeros(2)
        for _ in range(morceaux):
            p = np.insert(p, np.arange(1, len(p)), (p[1:] + p[:-1]) / 2 + g.normal(size=len(p) - 1) * amp); amp *= .56
        return np.interp(np.arange(512), np.linspace(0, 511, len(p)), p)
    lum = np.zeros((128, 512))
    base = trace(17, 6)
    for k, (l, f) in enumerate(((1.5, 1), (.8, .55), (.8, .5))):
        ligne = 64 + np.clip(base if k == 0 else base + trace(12, 6), -44, 44)
        e = np.abs(yy - ligne)
        lum = np.maximum(lum, f * (pas(l + 1.4, l - .6, e) + .5 * np.exp(-e / 5)))
    ecrire(nom, lum * pas(0, 14, yy) * pas(127, 113, yy))

# Bouclier : alvéoles nettes, plus vives au bord, dans un disque.
x, y, r, a = grille(512)
q = np.stack([x * 6.2, y * 6.2])
def alveole(px, py):
    d = lambda u, v: np.maximum(np.abs(u), np.abs(u) * .5 + np.abs(v) * 3 ** .5 / 2)
    s = np.array([1, 3 ** .5])
    u1, v1 = (px + .5) % 1 - .5, (py + s[1] / 2) % s[1] - s[1] / 2
    u2, v2 = (px) % 1 - .5, (py) % s[1] - s[1] / 2
    m1, m2 = d(u1, v1), d(u2, v2)
    return .5 - np.minimum(m1, m2)
h = alveole(*q)
trait = pas(.055, .015, h) + .5 * np.exp(-h / .07)
ecrire("Bouclier", pas(.97, .93, r) * (.10 + trait * (.18 + .75 * r ** 3) + .9 * np.exp(-((.93 - r) / .018) ** 2) + .4 * np.exp(-(.93 - r).clip(0) / .09)))

# Croissant : la trace d'un coup de pince.
t = np.clip(1 - np.abs(np.angle(np.exp(1j * (a - np.pi / 2)))) / 1.45, 0, 1)  # 1 au milieu, 0 aux pointes
large = .30 * t ** 1.3 + 1e-3
de = (.95 - r) / large  # 0 au tranchant, 1 au dos
ecrire("Croissant", pas(-.03, .02, .95 - r) * np.clip(1 - de, 0, 1) ** 1.8 * pas(0, .25, t) * (de > -.2) + .9 * np.exp(-((.94 - r) / .012) ** 2) * pas(0, .4, t))

# Jet de turbo : filets qui défilent, sans couture dans la longueur (de gauche à droite).
L = np.zeros((128, 256))
g = np.random.default_rng(6)
v = np.mgrid[0:128][:, None] / 63.5 - 1
u = np.arange(256)[None] / 256 * 2 * np.pi
for _ in range(16):
    p, l = g.uniform(-.7, .7), g.uniform(.05, .14)
    L += np.exp(-((v - p) / l) ** 2) * (.5 + .5 * np.sin(u * g.integers(1, 4) + g.uniform(0, 6.3))) ** 3
ecrire("Jet", (np.exp(-(v / .42) ** 2) * (.45 + .8 * L / L.max())) * pas(1, .8, np.abs(v)))

# Souffle : onde de choc, bord franc et stries qui partent du centre.
stries = np.interp((a + np.pi) / (2 * np.pi) * 360, np.arange(361), np.append(s := np.random.default_rng(9).random(360) ** 2, s[0]))
ecrire("Souffle", pas(.97, .93, r) * (np.exp(-((.93 - r).clip(0) / .016)) + (.2 + .8 * stries) * .42 * np.exp(-(.93 - r).clip(0) / .09)))

# Cercle : anneaux techniques, graduations et arcs interrompus.
def cercle(rayon, e):
    return pas(e + .006, e, np.abs(r - rayon))
deg = np.degrees(a) % 360
c = cercle(.93, .006) + cercle(.80, .016) * ((deg % 120) < 84) + cercle(.62, .005) + cercle(.50, .022) * (((deg + 30) % 90) < 38)
c += (np.abs(r - .875) < .025) * ((deg % 6) < 1.1) + (np.abs(r - .71) < .05) * ((deg % 30) < 1.6)
dents = np.abs((deg % 60) - 30) * np.pi / 180 * r
c += (r > .30) * (r < .40) * (dents < (.40 - r) * .5)
c = np.clip(c, 0, 1)
ecrire("Cercle", c + .12 * pas(.95, .3, r) * (r > .3))

# Brûlure laissée par le rayon ; Reflet : longue lueur horizontale d'un éclat très vif.
B = bruit3(512, 4, 3, 5)[0]
ecrire("Brulure", pas(.85, .15, r + .10 * B) * .9, np.zeros((512, 512, 3)) + .03)
ecrire("Reflet", np.exp(-np.abs(y) / (.012 + .03 * (1 - np.abs(x)))) * pas(1, .0, np.abs(x)) ** 1.5 + .8 * np.exp(-(r / .07) ** 2))

# ---- Métal en fusion (fonderie), motifs qui se répètent dans les deux sens. Le néon orange brille dessous.
n = 512
gy, gx = np.mgrid[0:n, 0:n] / n
rng = np.random.default_rng(21)
points = rng.random((30, 2))
proches = np.sort(np.stack([np.min([np.hypot((gx - px + i) * 1.0, (gy - py + j) * .55) for i in (-1, 0, 1) for j in (-1, 0, 1)], 0) for px, py in points]), 0)
fente = proches[1] - proches[0]
ondes = sum(np.sin(2 * np.pi * (gx * fx + gy * fy) + p) for fx, fy, p in ((3, 1, .4), (-2, 4, 1.9), (5, -3, 4.1), (7, 5, .8), (-9, 4, 2.6))) / 5
plaque = pas(.012, .034, fente + ondes * .01)
froid = pas(.02, .062, fente + ondes * .014)[..., None]
ecrire("Croute", plaque * (.72 + .28 * froid[..., 0]), np.array([.78, .16, .02]) * (1 - froid) + np.array([.13, .05, .035]) * (.75 + .5 * (ondes[..., None] * .5 + .5)) * froid)
# Chute : filets verticaux, presque blancs, plus ou moins épais.
filets = sum(k * np.sin(2 * np.pi * (gx * fx + .035 * np.sin(2 * np.pi * (gy * fy + p)) * fx ** .5) + p * 7) for fx, fy, p, k in ((3, 1, .1, 1), (7, 2, .45, .8), (13, 1, .7, .6), (23, 3, .2, .45)))
paquets = .5 + .5 * np.sin(2 * np.pi * (gy * 2 + .3 * np.sin(2 * np.pi * gx * 2)))
ecrire("Coulee", pas(.25, 1.9, filets) * (.45 + .55 * paquets), np.dstack([np.ones_like(gx), .86 + .1 * paquets, .5 + .35 * paquets]))

# ---- Fond de l'océan : reflets de la surface sur le sable (se répètent dans les deux sens), et une bulle.
n = 512
gy, gx = np.mgrid[0:n, 0:n] / n * 2 * np.pi
px, py = gx - 250, gy - 250
ix, iy, c = px.copy(), py.copy(), np.ones_like(px)
for k in range(5):
    t = 23.7 * (1 - 3.5 / (k + 1))
    ix, iy = px + np.cos(t - ix) + np.sin(t + iy), py + np.sin(t - iy) + np.cos(t + ix)
    c += 1 / np.hypot(px * .005 / np.sin(ix + t), py * .005 / np.cos(iy + t))
ecrire("Caustique", np.clip(np.abs(1.17 - (c / 5) ** 1.4) ** 8, 0, 1))
x, y, r, a = grille(128)
ecrire("Bulle", pas(.94, .88, r) * (.04 + .75 * np.exp(-((.88 - r).clip(0) / .09) ** 2) * (.55 + .45 * (-x - y) / np.maximum(r, .1) / 1.42)) + np.exp(-(np.hypot(x + .36, y + .38) / .13) ** 2))

# ---- Le ciel de la Lune : trois images d'étoiles (le fond du ciel), et la Terre, éclairée de côté.
for k in range(3):
    n = 1024
    rng = np.random.default_rng(60 + k)
    ciel = np.zeros((n, n, 3)) + np.array([.008, .009, .016])
    gy, gx = np.mgrid[-7:8, -7:8]
    for i in range(1500):
        cx, cy = rng.integers(8, n - 8, 2)
        eclat = .16 + .84 * rng.random() ** 7
        rayon = .55 + 1.25 * eclat ** 2
        froid = rng.random()
        teinte = np.array([.72 + .28 * (1 - froid), .82 + .1 * froid, .78 + .22 * froid]) * eclat
        ciel[cy - 7:cy + 8, cx - 7:cx + 8] += np.exp(-(gx ** 2 + gy ** 2) / rayon ** 2)[..., None] * teinte
    ecrire(f"Etoiles{k + 1}", np.ones((n, n)), ciel)

n = 1024
x, y, r, a = grille(n)
R = .86
z = np.sqrt(np.clip(1 - (r / R) ** 2, 0, 1))
px, py, pz = x / R, -y / R, z
c, s = np.cos(-.41), np.sin(-.41) # l'axe des pôles penche
qx, qy = px * c - py * s, px * s + py * c


def fbm(u, v, w, graine, base, n_oct=7, chute=.55):
    """Bruit sur la sphère : des ondes de toutes les directions, de plus en plus fines."""
    h = np.random.default_rng(graine)
    t = np.zeros_like(u)
    for o in range(n_oct):
        for _ in range(9):
            d = h.normal(size=3)
            d *= base * 1.9 ** o * (.7 + .6 * h.random()) / np.linalg.norm(d)
            t += chute ** o * np.sin(d[0] * u + d[1] * v + d[2] * w + h.random() * 6.283)
    return t / 4


tord = fbm(qx, qy, pz, 5, 2.2, 3)
terres = fbm(qx + .22 * tord, qy, pz + .2 * tord, 13, 2.3) + .42
cote = pas(.02, .1, terres)
glace = pas(.90, .95, np.abs(qy) + .03 * tord + .02 * terres) * .8
sec = pas(-.2, .7, fbm(qx, qy, pz, 31, 3.2) + .9 - np.abs(np.abs(qy) - .38) * 5)
mer = np.array([.02, .085, .22]) + np.array([.02, .10, .14]) * pas(-.35, .05, terres)[..., None]
sol = (np.array([.09, .17, .07]) * (1 - sec[..., None]) + np.array([.42, .32, .18]) * sec[..., None]) * (.8 + .5 * np.clip(terres, 0, 1)[..., None])
rvb = mer * (1 - cote[..., None]) + sol * cote[..., None]
rvb = rvb * (1 - glace[..., None]) + np.array([.86, .9, .95]) * glace[..., None]
bandes = fbm(qx + .5 * tord, qy * 2.3 + .35 * tord, pz + .4 * tord, 47, 3.1, 7, .62)
nuages = pas(.05, 1.25, bandes + .2 * np.cos(qy * 9)) * .85
rvb = rvb * (1 - nuages[..., None] * .92) + .93 * nuages[..., None] * .92
soleil = np.array([-.62, .42, .66])
jour = pas(-.14, .42, px * soleil[0] + py * soleil[1] + pz * soleil[2])
rvb = rvb * (.015 + .92 * jour[..., None])
bord = (1 - z) ** 3
rvb += np.array([.25, .55, 1]) * (bord * (.1 + jour) * .75)[..., None]
dehors = np.exp(-((r - R).clip(0) / .028)) * pas(1, .93, r) * pas(-.35, .6, px * soleil[0] + py * soleil[1] + .25)
disque = pas(R + .0025, R - .0025, r)
ecrire("Terre", np.maximum(disque, dehors * .55), rvb * disque[..., None] + np.array([.36, .64, 1]) * (1 - disque[..., None]))
