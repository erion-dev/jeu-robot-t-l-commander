"""Le feu et la fumée des effets : une simulation de fluide en 64 images, rangées dans une planche de 8 x 8 (assets/effets/Feu.png, Fumee.png).
  python3 tools/fumees.py [Feu] [Fumee], puis python3 tools/envoyer_modele.py --effets Feu Fumee"""
import os
import sys
import numpy as np
from PIL import Image

DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "effets")
N, SOUS = 256, 3  # côté de la grille, pas de calcul par image
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
X, Y = (xx + .5) / N * 2 - 1, (yy + .5) / N * 2 - 1
kx, ky = np.meshgrid(np.fft.rfftfreq(N), np.fft.fftfreq(N))
K2 = np.maximum(kx ** 2 + ky ** 2, 1e-9)


def pas(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bruit(graine, bas, haut, pente=1.6):
    """Bruit doux, sans couture : que les détails entre `bas` et `haut` tours par image."""
    f = np.fft.rfft2(np.random.default_rng(graine).normal(size=(N, N)))
    k = np.sqrt(K2) * N
    b = np.fft.irfft2(f * np.where((k > bas * .5) & (k < haut * 2), 1 / np.maximum(k, bas) ** pente, 0) * np.exp(-(k / haut) ** 2), (N, N))
    return (b / b.std()).astype(np.float32)


def lire(champ, px, py):
    """Valeurs du champ entre les cases."""
    px, py = np.clip(px, 0, N - 1.001), np.clip(py, 0, N - 1.001)
    i, j = px.astype(np.int32), py.astype(np.int32)
    f, g = px - i, py - j
    a = j * N + i
    c = champ.ravel()
    return (c[a] * (1 - f) + c[a + 1] * f) * (1 - g) + (c[a + N] * (1 - f) + c[a + N + 1] * f) * g


def fermer(u, v):
    """Rend le courant incompressible : c'est ce qui fait les tourbillons."""
    fu, fv = np.fft.rfft2(u), np.fft.rfft2(v)
    d = (kx * fu + ky * fv) / K2
    return np.fft.irfft2(fu - d * kx, (N, N)).astype(np.float32), np.fft.irfft2(fv - d * ky, (N, N)).astype(np.float32)


def tourner(u, v, force):
    """Redonne aux petits tourbillons ce que le calcul leur fait perdre."""
    w = np.gradient(v, axis=1) - np.gradient(u, axis=0)
    gy, gx = np.gradient(np.abs(w))
    n = np.hypot(gx, gy) + 1e-4
    return u + force * gy / n * w, v - force * gx / n * w


def simuler(graine, remue, monte, refroidit, dissipe, rayon, grossit):
    """Une bouffée qui éclate, s'enroule et s'efface. Donne, à chaque image, la matière et la chaleur. `grossit` : de combien de fois."""
    bords = np.hypot(X, Y) * (1 + .10 * bruit(graine, 4, 12))
    grain = 1 + .40 * bruit(graine + 1, 6, 30)
    matiere = (pas(rayon, rayon * .5, bords) * np.clip(grain, .25, 2)).astype(np.float32)
    chaud = matiere.copy()
    ouvre = pas(rayon * 1.5, rayon * .5, np.hypot(X, Y))
    u, v = fermer(bruit(graine + 3, 5, 18) * remue * ouvre, bruit(graine + 4, 5, 18) * remue * ouvre)
    elan = np.exp(-np.arange(64) / 9)
    elan *= np.log(grossit) / elan.sum() / SOUS
    images = []
    for i in range(64):
        images.append((matiere.copy(), chaud.copy()))
        for _ in range(SOUS):
            u, v = fermer(u, v - monte * chaud)
            u, v = tourner(u, v, .30)
            # Le souffle écarte tout depuis le centre ; le reste n'est que tourbillons.
            px, py = xx - u - elan[i] * X * N / 2, yy - v - elan[i] * Y * N / 2
            u, v = lire(u, px, py) * .988, lire(v, px, py) * .988
            matiere, chaud = lire(matiere, px, py) * dissipe, lire(chaud, px, py) * refroidit
    return images


def epaissir(graines, *reste):
    """Trois bouffées l'une derrière l'autre : une seule, à plat, serait pleine de trous."""
    couches = [simuler(g, *reste) for g in graines]
    return [tuple(sum(c[i][j] * k for c, k in zip(couches, (1, .62, .62))) for j in (0, 1)) for i in range(64)]


def flou(a, k):
    f = np.fft.rfft2(a)
    return np.fft.irfft2(f * np.exp(-K2 * (k * 2 * np.pi) ** 2 / 2), (N, N))


def eclairer(d):
    """Lumière d'une fumée : ce qui est au-dessus fait de l'ombre, les bosses prennent le jour en haut à gauche."""
    ombre = np.exp(-np.cumsum(flou(d, 1.5), axis=0) / N * 2.6)
    h = flou(np.sqrt(np.clip(d, 0, 4)), 1.6)
    gy, gx = np.gradient(h * N * .042)
    n = np.sqrt(gx ** 2 + gy ** 2 + 1)
    jour = np.clip((.40 * gx + .74 * gy + .54) / n, 0, 1)
    return np.clip(.34 + .34 * ombre + .60 * jour, .3, 1)


RAMPE = np.array([(0, .05, .035, .03), (.10, .16, .05, .03), (.24, .46, .10, .02), (.42, .95, .36, .06), (.62, 1, .68, .20), (.82, 1, .93, .62), (1, 1, 1, .95)])
cadre = pas(1, .80, np.hypot(X, Y))


def planche(nom, images):
    n = 128
    tout = np.zeros((n * 8, n * 8, 4), np.uint8)
    for i, (a, c) in enumerate(images):
        # Réduit en couleurs prémultipliées : pas de liseré sombre.
        q = np.dstack([c * a[..., None], a]).reshape(n, N // n, n, N // n, 4).mean((1, 3))
        q[..., :3] /= np.maximum(q[..., 3:], 1e-3)
        l, k = divmod(i, 8)
        tout[l * n:(l + 1) * n, k * n:(k + 1) * n] = (np.clip(q, 0, 1) * 255).round()
    Image.fromarray(tout, "RGBA").save(os.path.join(DOSSIER, nom + ".png"), optimize=True)
    print(nom)


def feu():
    images = []
    for i, (m, c) in enumerate(epaissir((47, 141, 230), 1.5, .016, .9845, .991, .36, 2.0)):
        t = i / 63
        h = np.clip(c * (.92 - .12 * t), 0, 1.3)
        suie = np.clip(m * .75 - c * .9, 0, 1) * pas(1, .55, t)
        a = np.clip(1 - np.exp(-(h * 5.2 + suie * 1.5)), 0, 1) * cadre * pas(.96, .50, t)
        k = np.clip(h ** .85, 0, 1)
        rgb = np.dstack([np.interp(k, RAMPE[:, 0], RAMPE[:, j]) for j in (1, 2, 3)])
        rgb += (.10 * eclairer(m) * np.clip(1 - k * 5, 0, 1))[..., None]
        images.append((a, rgb))
    planche("Feu", images)


def fumee():
    images = []
    for i, (m, _) in enumerate(epaissir((75, 171, 260), 1.15, .007, .985, .9950, .34, 2.05)):
        t = i / 63
        a = np.clip(1 - np.exp(-m * 2.6 * (1 - .5 * t)), 0, 1) * cadre * pas(1, .45, t)
        images.append((a, np.dstack([eclairer(m)] * 3)))
    planche("Fumee", images)


if __name__ == "__main__":
    for nom in sys.argv[1:] or ("Feu", "Fumee"):
        {"Feu": feu, "Fumee": fumee}[nom]()
