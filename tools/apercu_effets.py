"""Images des effets filmés par dev/effets_film.luau : une ligne par effet, une case par instant. C'est une imitation de Roblox, pour juger
les formes, les tailles et le rythme ; les couleurs exactes se voient dans le jeu.
  lune run dev/effets_film.luau film.json foudre arc && python3 tools/apercu_effets.py film.json sortie.png [large d'une case]"""
import json
import os
import sys
import numpy as np
from PIL import Image, ImageFilter

IMAGES = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "effets")
AMBIANCE = np.array([.40, .42, .47], np.float32)
textures = {}


def texture(nom, anime=None):
    """Niveaux de plus en plus petits, en couleurs linéaires. `anime` : une des 64 images d'une planche."""
    cle = (nom, anime)
    if cle not in textures:
        im = Image.open(os.path.join(IMAGES, nom + ".png")).convert("RGBA")
        if anime is not None:
            n = im.width // 8
            im = im.crop((anime % 8 * n, anime // 8 * n, anime % 8 * n + n, anime // 8 * n + n))
        niveaux = []
        while True:
            a = np.asarray(im, np.float32) / 255
            niveaux.append(np.dstack([a[..., :3] ** 2.2, a[..., 3]]).astype(np.float32))
            if min(im.size) <= 4:
                break
            im = im.resize((im.width // 2, im.height // 2), Image.BOX)
        textures[cle] = niveaux
    return textures[cle]


def suite(points, t):
    p = np.array(points, np.float32)
    return np.stack([np.interp(t, p[:, 0], p[:, i]) for i in range(1, p.shape[1])], -1)


norme = lambda v: v / max(np.linalg.norm(v), 1e-6)


class Vue:
    def __init__(s, yeux, vers, large, haut):
        s.L, s.H, s.oeil = large, haut, np.array(yeux, float)
        s.av = norme(np.array(vers, float) - s.oeil)
        s.dr = norme(np.cross(s.av, [0, 1, 0]))
        s.hau = np.cross(s.dr, s.av)
        s.f = haut / 2 / np.tan(np.radians(35))
        yy, xx = np.mgrid[0:haut, 0:large]
        rayon = s.av + ((xx + .5 - large / 2) / s.f)[..., None] * s.dr - ((yy + .5 - haut / 2) / s.f)[..., None] * s.hau
        # Le fond : un sol quadrillé tous les 4 studs, un ciel sombre.
        k = np.where(rayon[..., 1] < -1e-4, -s.oeil[1] / np.minimum(rayon[..., 1], -1e-4), 0)
        s.sol = s.oeil + rayon * k[..., None]
        s.ausol = (k > 0) & (k < 600)
        x, z = s.sol[..., 0], s.sol[..., 2]
        fin = np.clip(k / s.f * 1.6, .03, 2)
        trait = np.maximum(*(np.clip(1 - np.abs((v / 4 + .5) % 1 - .5) * 4 / fin, 0, 1) * np.clip(1.4 - fin, 0, 1) for v in (x, z)))
        damier = .012 * (((np.floor(x / 4) + np.floor(z / 4)) % 2) - .5)
        s.teinte = (.115 + damier - .05 * trait)[..., None] * np.array([1, 1, 1.05]) * np.clip(1.15 - k / 500, .3, 1)[..., None]
        ciel = np.array([.035, .042, .06]) * (1 + 1.2 * np.exp(-np.abs(rayon[..., 1]) * 6))[..., None]
        s.fond = np.where(s.ausol[..., None], s.teinte, ciel).astype(np.float32)
        s.im = s.fond.copy()

    def ecran(s, p):
        d = np.asarray(p, float) - s.oeil
        w = d @ s.av
        return np.array([s.L / 2 + s.f * (d @ s.dr) / w, s.H / 2 - s.f * (d @ s.hau) / w, w])

    def lampe(s, l):
        d = np.linalg.norm(s.sol - np.array(l["Place"]), axis=-1)
        k = np.clip(1 - d / l["Portee"], 0, 1) ** 2 * l["Force"] * 1.5 * s.ausol
        s.im += (s.teinte * k[..., None] * np.array(l["Couleur"]) ** 2.2).astype(np.float32)

    def triangle(s, pts, uv, tex, couleur, voile, lumiere, eclaire, eclat=1):
        """`couleur`, `voile` : fonctions de u, ou valeurs."""
        e = np.array([s.ecran(p) for p in pts])
        if (e[:, 2] < .6).any():
            return
        x0, x1 = max(int(e[:, 0].min()), 0), min(int(e[:, 0].max()) + 2, s.L)
        y0, y1 = max(int(e[:, 1].min()), 0), min(int(e[:, 1].max()) + 2, s.H)
        aire = (e[1, 0] - e[0, 0]) * (e[2, 1] - e[0, 1]) - (e[2, 0] - e[0, 0]) * (e[1, 1] - e[0, 1])
        if x0 >= x1 or y0 >= y1 or abs(aire) < 1e-3:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1]
        xx, yy = xx + .5, yy + .5
        b = ((e[1, 0] - xx) * (e[2, 1] - yy) - (e[2, 0] - xx) * (e[1, 1] - yy)) / aire
        c = ((e[2, 0] - xx) * (e[0, 1] - yy) - (e[0, 0] - xx) * (e[2, 1] - yy)) / aire
        d = 1 - b - c
        dans = (b >= 0) & (c >= 0) & (d > 0)
        if not dans.any():
            return
        w = np.stack([b[dans], c[dans], d[dans]]) / e[:, 2][:, None]
        w /= w.sum(0)
        y = w.T @ np.array([p[1] for p in pts])
        u, v = w.T @ uv[:, 0], w.T @ uv[:, 1]
        if tex is None:
            t = np.ones((len(u), 4), np.float32)
        else:
            # Le niveau qui donne à peu près un point d'image par point d'écran.
            au = abs((uv[1, 0] - uv[0, 0]) * (uv[2, 1] - uv[0, 1]) - (uv[2, 0] - uv[0, 0]) * (uv[1, 1] - uv[0, 1]))
            h, l = tex[0].shape[:2]
            i = int(np.clip(round(.5 * np.log2(max(au * h * l / abs(aire), 1))), 0, len(tex) - 1))
            t0 = tex[i]
            h, l = t0.shape[:2]
            px, py = (u % 1) * l - .5, np.clip(v, 0, 1) * h - .5
            i0, j0 = np.floor(px).astype(int), np.floor(py).astype(int)
            fx, fy = (px - i0)[:, None], (py - j0)[:, None]
            g = lambda j, i: t0[np.clip(j, 0, h - 1), np.clip(i, 0, l - 1)]
            t = (g(j0, i0) * (1 - fx) + g(j0, i0 + 1) * fx) * (1 - fy) + (g(j0 + 1, i0) * (1 - fx) + g(j0 + 1, i0 + 1) * fx) * fy
        coul = couleur(u) if callable(couleur) else couleur
        a = t[:, 3] * (1 - (voile(u) if callable(voile) else voile)) * (y > -.02)
        src = t[:, :3] * np.asarray(coul) ** 2.2 * (AMBIANCE * eclaire + (1 - eclaire)) * a[:, None]
        zone = s.im[y0:y1, x0:x1]
        zone[dans] = zone[dans] * (1 - a * (1 - lumiere))[:, None] + src * (1 + .5 * lumiere) * eclat

    def quad(s, q, *reste, uv=((0, 1), (1, 1), (1, 0), (0, 0))):
        """Coins : bas gauche, bas droite, haut droite, haut gauche de l'image."""
        uv = np.array(uv, float)
        s.triangle([q[0], q[1], q[2]], uv[[0, 1, 2]], *reste)
        s.triangle([q[0], q[2], q[3]], uv[[0, 2, 3]], *reste)

    def finir(s):
        # Halo des zones très vives, puis courbe de film.
        fort = np.clip(s.im - .85, 0, 4)
        petit = [Image.fromarray(fort[..., i].astype(np.float32)).resize((s.L // 2, s.H // 2), Image.BOX) for i in range(3)]
        flou = np.zeros_like(s.im)
        for rayon, force in ((3, .5), (10, .4)):
            for i in range(3):
                a = np.clip(np.asarray(petit[i]) * 60, 0, 255).astype(np.uint8)
                flou[..., i] += np.asarray(Image.fromarray(a).filter(ImageFilter.GaussianBlur(rayon * s.H / 720)).resize((s.L, s.H), Image.BILINEAR), np.float32) / 60 * force
        x = s.im + flou
        x = np.where(x < .6, x, .6 + .4 * (1 - np.exp(-(x - .6) / .4)))
        return (np.clip(x, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)


def ruban(vue, points, cotes, larges, **k):
    """Bande continue : points du chemin, largeur à chacun ; u de 0 à 1 dans la longueur."""
    n = len(points)
    for i in range(n - 1):
        a, b = points[i], points[i + 1]
        ca, cb = cotes[i] * larges[i] / 2, cotes[i + 1] * larges[i + 1] / 2
        u0, u1 = k["u"][i], k["u"][i + 1]
        vue.quad((a - ca, b - cb, b + cb, a + ca), k["tex"], k["couleur"], k["voile"], k["lumiere"], 0, k["eclat"], uv=((u0, 1), (u1, 1), (u1, 0), (u0, 0)))


def faisceau(vue, f, t):
    a, b = np.array(f["A"]), np.array(f["B"])
    if np.linalg.norm(b - a) < 1e-3:
        return
    p1, p2 = a + f["Da"], b - np.array(f["Db"])
    n = max(int(f["Morceaux"]), 1) if np.any(f["Da"]) or np.any(f["Db"]) else 1
    n = max(n, 6)
    q = np.linspace(0, 1, n + 1)[:, None]
    pts = (1 - q) ** 3 * a + 3 * (1 - q) ** 2 * q * p1 + 3 * (1 - q) * q ** 2 * p2 + q ** 3 * b
    pts = list(pts)
    cotes = []
    for i, p in enumerate(pts):
        d = pts[min(i + 1, n)] - pts[max(i - 1, 0)]
        cotes.append(norme(np.cross(d, vue.oeil - p)) if f["Face"] else np.array(f["Cote"]))
    larges = f["La"] + (f["Lb"] - f["La"]) * q[:, 0]
    fois = 1 / f["Long"] if f["Mode"] == "Stretch" else np.linalg.norm(b - a) / (f["Long"] if f["Mode"] == "Wrap" else max(f["Long"] * f["La"], 1e-3))
    glisse = -t * f["Vitesse"] * (1 if f["Mode"] == "Stretch" else 1)
    ruban(vue, pts, cotes, larges, u=q[:, 0] * fois + glisse, tex=texture(f["Image"]) if f["Image"] else None, couleur=lambda u: suite(f["Couleur"], (u - glisse) / fois), voile=lambda u: suite(f["Voile"], (u - glisse) / fois)[..., 0], lumiere=f["Lumiere"], eclat=f["Eclat"])


def semer(film):
    """Toutes les particules du film, avec leur chemin."""
    g = np.random.default_rng(3)
    liste = []
    for b in film["Bouffees"]:
        pos, dr, ha, ar = (np.array(v) for v in b["Cadre"])
        axe = {"Top": ha, "Bottom": -ha, "Front": -ar, "Back": ar, "Right": dr, "Left": -dr}[b["Cote"]]
        autre = ar if abs(axe @ ha) > .5 else ha
        cote = np.cross(axe, autre)
        for _ in range(int(b["N"])):
            ang = np.radians(b["Angle"])
            t1, t2 = g.uniform(-ang, ang, 2)
            v = axe * np.cos(t1) * np.cos(t2) + autre * np.sin(t1) * np.cos(t2) + cote * np.sin(t2)
            place = pos + (g.uniform(-.5, .5) * b["Place"][0] * dr + g.uniform(-.5, .5) * b["Place"][1] * ha + g.uniform(-.5, .5) * b["Place"][2] * ar)
            liste.append(dict(b=b, p0=place, v0=norme(v) * g.uniform(*b["Vitesse"]), vie=g.uniform(*b["Vie"]), tour=g.uniform(b["Tour"][0], b["Tour"][1]) if b["Tour"][1] > b["Tour"][0] else b["Tour"][0], file=g.uniform(b["Tour"][2], b["Tour"][3]) if b["Tour"][3] > b["Tour"][2] else 0))
    return liste


def particule(vue, x, t):
    b, age = x["b"], t - x["b"]["T"]
    if age < 0 or age > x["vie"]:
        return
    k = age / x["vie"]
    p, v, n = x["p0"].copy(), x["v0"].copy(), max(int(age * 60), 1)
    for _ in range(n):
        v = v * 2 ** (-b["Freine"] * age / n) + np.array(b["Chute"]) * age / n
        p = p + v * age / n
    taille = float(suite(b["Taille"], k)[0]) / 2
    if taille < .01:
        return
    if b["Sens"] == "VelocityParallel":
        ha = norme(v)
        dr = norme(np.cross(ha, vue.oeil - p))
    elif b["Sens"] == "VelocityPerpendicular":
        n_ = norme(v)
        dr = norme(np.cross([0, 0, 1] if abs(n_[2]) < .9 else [1, 0, 0], n_))
        ha = np.cross(n_, dr)
    else:
        dr, ha = vue.dr, vue.hau
    a = np.radians(x["tour"] + x["file"] * age)
    dr, ha = (dr * np.cos(a) + ha * np.sin(a)) * taille, (ha * np.cos(a) - dr * np.sin(a)) * taille
    vue.quad((p - dr - ha, p + dr - ha, p + dr + ha, p - dr + ha), texture(b["Image"], min(int(k * 64), 63) if b["Anime"] else None), suite(b["Couleur"], k), float(suite(b["Voile"], k)[0]), b["Lumiere"], b["Influence"], b["Eclat"])


FACES = {"Top": (1, 1), "Bottom": (1, -1), "Right": (0, 1), "Left": (0, -1), "Back": (2, 1), "Front": (2, -1)}


def face(cadre, taille, nom):
    pos, axes = np.array(cadre[0]), [np.array(v) for v in cadre[1:]]
    i, s = FACES[nom]
    n = axes[i] * s * taille[i] / 2
    j, k = {1: (0, 2), 0: (2, 1), 2: (0, 1)}[i]
    a, b = axes[j] * taille[j] / 2, axes[k] * taille[k] / 2
    if i == 1:
        b = -b
    c = pos + n
    return axes[i] * s, (c - a - b, c + a - b, c + a + b, c - a + b)


def piece(vue, p):
    neon = p["Matiere"] == "Neon"
    if p["Forme"] == "Ball" or p["Matiere"] == "ForceField":
        r = p["Taille"][0] / 2
        c = np.array(p["Cadre"][0])
        q = (c - vue.dr * r - vue.hau * r, c + vue.dr * r - vue.hau * r, c + vue.dr * r + vue.hau * r, c - vue.dr * r + vue.hau * r)
        if "bulle" not in textures:
            y, x = np.mgrid[0:128, 0:128] / 63.5 - 1
            d = np.hypot(x, y)
            textures["bulle"] = [np.dstack([np.ones((128, 128, 3)), (d < 1) * (.05 + .75 * np.clip(d, 0, 1) ** 5)]).astype(np.float32)]
            textures["boule"] = [np.dstack([np.ones((128, 128, 3)), (d < 1) * 1.0]).astype(np.float32)]
        champ = p["Matiere"] == "ForceField"
        vue.quad(q, textures["bulle" if champ else "boule"], np.array(p["Couleur"]), p["Voile"], 1 if champ or neon else 0, 0)
        return
    for nom in FACES:
        n, q = face(p["Cadre"], p["Taille"], nom)
        if n @ (vue.oeil - q[0]) > 0:
            vue.quad(q, None, np.array(p["Couleur"]) * (1.25 if neon else .35 + .65 * max(n @ norme(np.array([.4, .8, .5])), 0)), p["Voile"], 0, 0)


def dessin(vue, d):
    _, q = face(d["Cadre"], d["Taille"], d["Face"])
    c = sum(q) / 4
    a = np.radians(d["Tour"])
    if a:
        u, v = (q[1] - q[0]) / 2, (q[3] - q[0]) / 2
        u, v = u * np.cos(a) + v * np.sin(a), v * np.cos(a) - u * np.sin(a)
        q = (c - u - v, c + u - v, c + u + v, c - u + v)
    vue.quad(q, texture(d["Image"]), np.array(d["Couleur"]), d["Voile"], .6 if d["Lumiere"] else 0, 1 - d["Lumiere"])


def filmer(film, large, haut):
    cases, chemins = [], {}
    grains = semer(film)
    for im in film["Images"]:
        t = im["T"]
        for r in im["Trainees"]:
            c = chemins.setdefault(r["Id"], [])
            if r["Oui"]:
                c.append((t, np.array(r["A"]), np.array(r["B"])))
        if not im.get("Vue"):
            continue
        vue = Vue(film["Yeux"], film["Vers"], large, haut)
        for l in im["Lampes"]:
            vue.lampe(l)
        for d in im["Dessins"]:
            dessin(vue, d)
        for p in sorted(im["Pieces"], key=lambda p: -np.linalg.norm(np.array(p["Cadre"][0]) - vue.oeil)):
            piece(vue, p)
        # Ce qui cache d'abord, ce qui éclaire ensuite.
        for g in sorted(grains, key=lambda g: (g["b"]["Lumiere"], -np.linalg.norm(g["p0"] - vue.oeil) + g["b"]["Avant"])):
            particule(vue, g, t)
        for r in im["Trainees"]:
            c = [x for x in chemins.get(r["Id"], []) if t - x[0] <= r["Vie"]][::-1]
            if len(c) > 1:
                k = np.array([(t - x[0]) / r["Vie"] for x in c])
                pts = [(x[1] + x[2]) / 2 for x in c]
                L = np.array([np.linalg.norm(x[1] - x[2]) for x in c]) * suite(r["Large"], k)[:, 0]
                cotes = [norme(np.cross(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)], vue.oeil - p)) if r["Face"] else norme(c[i][1] - c[i][2]) for i, p in enumerate(pts)]
                ruban(vue, pts, cotes, L, u=k, tex=texture(r["Image"]) if r["Image"] else None, couleur=lambda u: suite(r["Couleur"], u), voile=lambda u: suite(r["Voile"], u)[..., 0], lumiere=r["Lumiere"], eclat=r["Eclat"])
        for f in im["Faisceaux"]:
            faisceau(vue, f, t)
        cases.append(vue.finir())
    return cases


if __name__ == "__main__":
    films = json.load(open(sys.argv[1]))
    L = int(sys.argv[3]) if len(sys.argv) > 3 else 420
    H = L * 9 // 14
    lignes = [filmer(f, L, H) for f in films]
    n = max(map(len, lignes))
    tout = Image.new("RGB", (n * L + (n - 1) * 4, len(lignes) * (H + 4) - 4), (255, 255, 255))
    for j, l in enumerate(lignes):
        for i, c in enumerate(l):
            tout.paste(Image.fromarray(c), (i * (L + 4), j * (H + 4)))
    tout.save(sys.argv[2])
