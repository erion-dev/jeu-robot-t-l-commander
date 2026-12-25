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


def aiguilles(graine, nombre, r, a, longues, epais, depart=(0, 0)):
    """Rayons fins et irréguliers autour du centre, pointus au bout."""
    g = np.random.default_rng(graine)
    tout = np.zeros_like(r)
    for i in range(nombre):
        t = (i + g.uniform(-.42, .42)) * 2 * np.pi / nombre
        long, debut, fort = g.uniform(*longues) * g.uniform(.7, 1), g.uniform(*depart), g.uniform(.45, 1)
        ecart = np.angle(np.exp(1j * (a - t)))
        k = np.clip((r - debut) / (long - debut), 0, 1)
        l = epais * g.uniform(.6, 1.4) * (.25 + .75 * np.sin(np.pi * np.clip(k, .02, 1) ** .6))
        d = np.where(np.abs(ecart) < 1.2, np.abs(np.sin(ecart)) * r, 9)
        tout = np.maximum(tout, fort * (np.exp(-(d / l) ** 2) + .22 * np.exp(-d / (l * 4))) * pas(long, long * .45, r) * pas(debut - .02, debut + .06, r))
    return tout


# Éclat : cœur net, quatre branches très fines et une couronne de rayons courts, tous différents.
x, y, r, a = grille(512)
branche = lambda u, v, long, large: np.exp(-np.abs(v) / (large * np.clip(1 - np.abs(u) / long, 1e-3, 1))) * pas(long, 0, np.abs(u))
d1, d2 = (x + y) / 2 ** .5, (x - y) / 2 ** .5
ecrire("Eclat", branche(x, y, .98, .026) + branche(y, x, .98, .026) + .5 * branche(d1, d2, .46, .018) + .5 * branche(d2, d1, .46, .018) + .7 * aiguilles(5, 34, r, a, (.2, .52), .007) + 1.2 * np.exp(-(r / .10) ** 2) + .34 * np.exp(-(r / .24) ** 2))
# Percée : la gerbe de traits d'un choc, vide au centre ; elle s'ouvre d'un coup.
ecrire("Percee", aiguilles(12, 46, r, a, (.45, 1), .0105, (.08, .34)) + .6 * aiguilles(31, 70, r, a, (.25, .62), .006, (.04, .16)) + 1.1 * np.exp(-(r / .11) ** 2) + .25 * np.exp(-(r / .3) ** 2))
x, y, r, a = grille(256)
# Étincelle : une aiguille, tête blanche en haut et longue queue qui s'éteint.
t = (y + .86) / 1.8  # 0 à la tête, 1 au bout de la queue
ecrire("Etincelle", (np.exp(-(x / (.030 * np.clip(1 - t, .12, 1))) ** 2) + .20 * np.exp(-np.abs(x) / (.07 * np.clip(1 - t, .1, 1)))) * pas(-.05, .04, t) * np.clip(1 - t, 0, 1) ** 1.25 + .9 * np.exp(-((x / .055) ** 2 + ((y + .80) / .085) ** 2)))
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


# Feu et fumée : tools/fumees.py.

# Arcs électriques : trois tracés, un cœur fin d'épaisseur inégale, sa lueur, et des brindilles qui s'éteignent. Le tracé part du milieu et y
# revient : mis bout à bout, ils font un éclair de n'importe quelle longueur (EffetsController.foudre).
AL, AH = 1024, 256
ayy, axx = np.mgrid[0:AH, 0:AL].astype(np.float32)


def casser(g, a, b, amp, fois, garde=.54):
    """Ligne brisée de a à b : chaque morceau est cassé en deux, de moins en moins fort."""
    p = np.array([a, b], float)
    for _ in range(fois):
        m = (p[1:] + p[:-1]) / 2
        d = p[1:] - p[:-1]
        n = np.stack([-d[:, 1], d[:, 0]], 1) / np.maximum(np.hypot(*d.T), 1e-6)[:, None]
        m = m + n * (g.uniform(.35, 1, len(m)) * g.choice([-1, 1], len(m)))[:, None] * amp + d * g.uniform(-.12, .12, len(m))[:, None]
        q = np.empty((len(p) + len(m), 2))
        q[::2], q[1::2] = p, m
        p, amp = q, amp * garde
    return p


def tracer(champ, lueur, p, larges, forces, xx, yy, loin, bouts=None):
    """Ajoute une ligne : `champ` reçoit son cœur, `lueur` ce qui rayonne autour."""
    for (x0, y0), (x1, y1), l0, l1, f0, f1 in zip(p[:-1], p[1:], larges[:-1], larges[1:], forces[:-1], forces[1:]):
        i0, i1 = int(max(min(x0, x1) - loin, 0)), int(min(max(x0, x1) + loin, xx.shape[1]))
        j0, j1 = int(max(min(y0, y1) - loin, 0)), int(min(max(y0, y1) + loin, xx.shape[0]))
        if i0 >= i1 or j0 >= j1:
            continue
        X, Y = xx[j0:j1, i0:i1] - x0, yy[j0:j1, i0:i1] - y0
        dx, dy = x1 - x0, y1 - y0
        k = np.clip((X * dx + Y * dy) / max(dx * dx + dy * dy, 1e-6), 0, 1)
        d = np.hypot(X - k * dx, Y - k * dy)
        l, f = l0 + (l1 - l0) * k, f0 + (f1 - f0) * k
        champ[j0:j1, i0:i1] = np.maximum(champ[j0:j1, i0:i1], f * pas(l + 1.1, l - .5, d))
        lueur[j0:j1, i0:i1] = np.maximum(lueur[j0:j1, i0:i1], f * np.minimum(l / 2.2, 1.2) * (.34 * np.exp(-d / 7) + .16 * np.exp(-d / 26) * (1 if bouts is None else bouts[j0:j1, i0:i1])) * pas(loin, loin * .5, d))


for nom, graine in (("Arc", 3), ("Arc2", 8), ("Arc3", 21)):
    g = np.random.default_rng(graine)
    coeur, lueur = np.zeros((AH, AL), np.float32), np.zeros((AH, AL), np.float32)
    p = casser(g, (0, AH / 2), (AL, AH / 2), 60, 7, .6)
    p[:, 1] = np.clip(p[:, 1], 52, AH - 52)
    n = len(p)
    epais = 3.1 * (1 + .45 * np.interp(np.arange(n), np.linspace(0, n - 1, 9), g.uniform(-1, 1, 9)))
    epais[[0, -1]] = 3.1
    # La grande lueur s'arrête avant les bouts : deux arcs qui se suivent en coude se raccordent sans marque.
    tracer(coeur, lueur, p, epais, np.ones(n), axx, ayy, 90, pas(0, 130, axx) * pas(AL, AL - 130, axx))
    for _ in range(7):
        i = int(g.uniform(.08, .82) * n)
        sens = g.choice([-1, 1])
        long = g.uniform(70, 190)
        bout = p[i] + np.array([long, sens * long * g.uniform(.3, .75)])
        bout[1] = np.clip(bout[1], 26, AH - 26)
        q = casser(g, p[i], bout, long * .13, 4)
        m = np.linspace(1, 0, len(q))
        tracer(coeur, lueur, q, .5 + 1.5 * m, .85 * m ** .7, axx, ayy, 60)
    tout = np.clip(np.maximum(coeur, lueur), 0, 1) * pas(0, 26, ayy) * pas(AH - 1, AH - 27, ayy)
    ecrire(nom, np.asarray(Image.fromarray((tout * 255).astype(np.uint8)).resize((AL // 2, AH // 2), Image.LANCZOS)) / 255)

# Ramure : ce que la foudre dessine au sol, des branches qui se divisent en s'éloignant.
n = 1024
ryy, rxx = np.mgrid[0:n, 0:n].astype(np.float32)
coeur, lueur = np.zeros((n, n), np.float32), np.zeros((n, n), np.float32)
g = np.random.default_rng(33)


def pousser(a, cap, long, large, force, rang):
    b = a + long * np.array([np.cos(cap), np.sin(cap)])
    if np.hypot(*(b - n / 2)) > n * .47:
        return
    q = casser(g, a, b, long * .16, 3)
    k = np.linspace(0, 1, len(q))
    tracer(coeur, lueur, q, large * (1 - .35 * k), force * (1 - .28 * k), rxx, ryy, 46)
    if rang == 0:
        return
    for i in range(2 if g.random() < .8 else 3):
        pousser(q[-1] if i == 0 else q[int(g.uniform(.35, .95) * (len(q) - 1))], cap + (g.uniform(-.28, .28) if i == 0 else g.choice([-1, 1]) * g.uniform(.4, .95)), long * g.uniform(.62, .92), large * (.74 if i == 0 else .55), force * (.8 if i == 0 else .66), rang - 1)


for i in range(9):
    pousser(np.array([n / 2, n / 2]) + g.uniform(-8, 8, 2), i * 2 * np.pi / 9 + g.uniform(-.25, .25), g.uniform(95, 150), 3.6, 1, 5)
r = np.hypot(rxx - n / 2, ryy - n / 2) / (n / 2)
ecrire("Ramure", np.clip(np.maximum(coeur, lueur) * pas(1, .55, r) + .8 * np.exp(-(r / .07) ** 2) + .16 * np.exp(-(r / .3) ** 2), 0, 1))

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

# Croissant : la trace d'un coup de pince, filée comme un mouvement trop rapide pour l'œil.
fils = np.interp(np.clip(r, 0, 1) * 220 + 6 * np.cos(a * 2), np.arange(256), np.random.default_rng(14).random(256))
t = np.clip(1 - np.abs(np.angle(np.exp(1j * (a - np.pi / 2)))) / 1.45, 0, 1)  # 1 au milieu, 0 aux pointes
large = .30 * t ** 1.3 + 1e-3
de = (.95 - r) / large  # 0 au tranchant, 1 au dos
ecrire("Croissant", pas(-.03, .02, .95 - r) * np.clip(1 - de, 0, 1) ** 1.8 * (.38 + .62 * fils) * pas(0, .25, t) * (de > -.2) + .9 * np.exp(-((.94 - r) / .012) ** 2) * pas(0, .4, t))

# Jet de turbo : filets qui défilent, sans couture dans la longueur (de gauche à droite).
L = np.zeros((128, 256))
g = np.random.default_rng(6)
v = np.mgrid[0:128][:, None] / 63.5 - 1
u = np.arange(256)[None] / 256 * 2 * np.pi
for _ in range(16):
    p, l = g.uniform(-.7, .7), g.uniform(.05, .14)
    L += np.exp(-((v - p) / l) ** 2) * (.5 + .5 * np.sin(u * g.integers(1, 4) + g.uniform(0, 6.3))) ** 3
ecrire("Jet", (np.exp(-(v / .42) ** 2) * (.45 + .8 * L / L.max())) * pas(1, .8, np.abs(v)))

# Tuyère : la flamme d'un turbo, de la gauche (la buse) à la pointe, avec ses losanges de choc.
v, u = np.mgrid[0:128, 0:512]
v, u = (v + .5) / 64 - 1, (u + .5) / 512
large = .62 * (1 - u) ** .55 * (1 + .16 * np.cos(u * 34) * (1 - u))
losange = sum(np.exp(-((np.abs(u - c) / .036 + np.abs(v) / (.40 * (1 - c))) ** 1.5)) * (1 - c) ** 1.1 for c in (.045, .165, .285, .405, .525, .645))
ecrire("Tuyere", (.50 * np.exp(-(v / large.clip(1e-3)) ** 2 * 2.2) * (1 - u) ** .8 + .55 * np.exp(-(np.abs(np.abs(v) - large * .72) / .055) ** 2) * (1 - u) ** 1.6 + .95 * losange) * pas(0, .05, u) * pas(1, .8, u) * pas(1, .82, np.abs(v)))

# Souffle : onde de choc. Un bord très fin, plus ou moins vif, que suivent des filaments déchirés.
tour = (a + np.pi) / (2 * np.pi)
def autour(graine, n, k=1):
    s = np.random.default_rng(graine).random(n) ** k
    return np.interp(tour * n, np.arange(n + 1), np.append(s, s[0]))
vif = .45 + .75 * autour(3, 22)
dedans = (.93 - r).clip(0)
stries = .5 * autour(9, 420, 2.2) + .5 * autour(10, 150, 2)
longs = .035 + .20 * autour(17, 64, 2)
second = np.exp(-((r - .83 - .035 * (autour(23, 14) - .5)) / .007) ** 2) * pas(.45, .8, autour(29, 26))
ecrire("Souffle", pas(.955, .932, r) * (vif * np.exp(-dedans / .009) + .75 * stries * np.exp(-dedans / longs) + .10 * np.exp(-dedans / .16)) + .32 * second)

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
