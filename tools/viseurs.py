"""Dessine les images de la galerie des viseurs (créations originales) : assets/viseurs/<Nom>.png.
  python3 tools/viseurs.py, puis python3 tools/envoyer_modele.py --viseurs [noms]
  python3 tools/viseurs.py --apercu viseurs.json image.png     planche des formes dessinées (json de viseur.test.luau) et de la galerie
Blanches avec un fin bord noir, sur fond transparent : lisibles sur tout, et le joueur peut leur donner sa couleur."""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "viseurs")
N, G = 256, 4  # taille finale, agrandissement pendant le dessin
C = N * G / 2


class Feuille:
    """Dessin en blanc, repère centré, unité : le bord est à 100."""
    def __init__(self):
        self.im = Image.new("L", (N * G, N * G), 0)
        self.d = ImageDraw.Draw(self.im)

    def p(self, x, y):
        return C + x * C / 100, C + y * C / 100

    def trait(self, points, large, plein=255):
        q, r = [self.p(*a) for a in points], large * C / 200
        self.d.line(q, fill=plein, width=round(2 * r), joint="curve")
        for x, y in (q[0], q[-1]):
            self.d.ellipse((x - r, y - r, x + r, y + r), fill=plein)

    def droit(self, a, b, large, plein=255):
        """Trait aux bouts carrés."""
        (x1, y1), (x2, y2) = self.p(*a), self.p(*b)
        n = math.hypot(x2 - x1, y2 - y1); u, v = -(y2 - y1) / n * large * C / 200, (x2 - x1) / n * large * C / 200
        self.d.polygon([(x1 + u, y1 + v), (x2 + u, y2 + v), (x2 - u, y2 - v), (x1 - u, y1 - v)], fill=plein)

    def rond(self, r, x=0, y=0, plein=255):
        (a, b), k = self.p(x, y), r * C / 100
        self.d.ellipse((a - k, b - k, a + k, b + k), fill=plein)

    def anneau(self, r, large, debut=0, fin=360, plein=255):
        (a, b), k = self.p(0, 0), (r + large / 2) * C / 100
        self.d.arc((a - k, b - k, a + k, b + k), debut, fin, fill=plein, width=round(large * C / 100))

    def poly(self, points, plein=255):
        self.d.polygon([self.p(*a) for a in points], fill=plein)


tour = lambda a, r: (math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r)


def araignee(f):  # le robot vu de dessus : huit pattes pliées autour du point visé
    for i in range(8):
        a = 22.5 + i * 45; plie = 13 if (i % 4) in (0, 3) else -13
        f.trait([tour(a, 30), tour(a + plie, 60), tour(a + plie * .2, 92)], 7)
    f.anneau(26, 6); f.rond(6)


def engrenage(f):
    for i in range(10):
        f.poly([tour(i * 36 + d, r) for d, r in ((-9.5, 60), (-6.5, 84), (6.5, 84), (9.5, 60))])
    f.rond(66); f.rond(49, plein=0); f.rond(6.5)
    for i in range(4): f.droit(tour(i * 90, 26), tour(i * 90, 50), 6)


def cible(f):
    f.anneau(80, 6); f.anneau(46, 5)
    for i in range(4): f.droit(tour(i * 90, 62), tour(i * 90, 97), 7)
    for i in range(12):
        if i % 3: f.droit(tour(i * 30, 71), tour(i * 30, 79), 5)
    f.rond(7)


def pilote(f):  # affichage tête haute
    for i in range(4):
        f.anneau(86, 7, i * 90 + 24, i * 90 + 66)
        f.anneau(62, 4, i * 90 - 16, i * 90 + 16)
    for x in (-1, 1):
        f.droit((x * 16, 0), (x * 44, 0), 6); f.droit((x * 44, -3), (x * 44, 13), 6)
        f.poly([(x * 98, -9), (x * 98, 9), (x * 82, 0)])
    f.droit((0, 16), (0, 40), 6); f.rond(5)


def precision(f):  # lunette graduée
    f.anneau(90, 6)
    for i in range(4): f.droit(tour(i * 90, 58), tour(i * 90, 92), 9)
    for i in range(4): f.droit(tour(i * 90, 12), tour(i * 90, 60), 3.6)
    for i in range(1, 4):
        for s in (-1, 1): f.droit((s * i * 15, -6), (s * i * 15, 6), 3.6)
        f.droit((-9 + i * 2, i * 15), (9 - i * 2, i * 15), 3.6)
    f.rond(3.6)


def griffes(f):  # trois pinces qui se referment
    for i in range(3):
        dos, ventre = [], []
        for j in range(25):
            t = j / 24; a, r, e = -130 + i * 120 + t * 105, 86 - 62 * t ** 1.5, 12 * (1 - t) ** .75 * min(1, .45 + 4 * t)
            dos.append(tour(a, r + e)); ventre.append(tour(a, r - e))
        f.poly(dos + ventre[::-1])
    f.rond(6)


def lames(f):  # étoile à quatre lames
    for i in range(4):
        a = i * 90
        f.poly([tour(a, 98), tour(a + 26, 38), tour(a + 8, 24), tour(a - 26, 32)])
    f.anneau(20, 5); f.rond(5)


def coeur(f):
    bord = []
    for i in range(121):
        t = i / 120 * 2 * math.pi
        bord.append((16 * math.sin(t) ** 3 * 5.2, -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * 5.2 - 8))
    f.trait(bord, 11); f.rond(7)


def noyau(f):  # réacteur : arcs décalés
    f.anneau(88, 9, 200, 340); f.anneau(88, 9, 20, 160)
    f.anneau(66, 7, 110, 250); f.anneau(66, 7, -70, 70)
    f.anneau(44, 6, 20, 160); f.anneau(44, 6, 200, 340)
    f.rond(8)


def crane(f):
    f.rond(64, 0, -28); f.poly([(-40, 14), (40, 14), (34, 66), (-34, 66)])
    for s in (-1, 1): f.rond(19, s * 27, -26, 0)
    f.poly([(0, -10), (11, 10), (-11, 10)], 0)  # le nez est au centre : c'est là que ça tire
    for x in (-17, 0, 17): f.droit((x, 38), (x, 68), 5, 0)


GALERIE = {"ViseurAraignee": araignee, "ViseurEngrenage": engrenage, "ViseurCible": cible, "ViseurPilote": pilote, "ViseurPrecision": precision,
           "ViseurGriffes": griffes, "ViseurLames": lames, "ViseurCoeur": coeur, "ViseurNoyau": noyau, "ViseurCrane": crane}


def image(dessin):
    f = Feuille(); dessin(f)
    dedans = np.asarray(f.im)
    # Bord : le dessin décalé tout autour de lui-même.
    large = dedans
    for i in range(24):
        large = np.maximum(large, np.roll(dedans, (round(math.sin(i * math.pi / 12) * 3.6 * G), round(math.cos(i * math.pi / 12) * 3.6 * G)), (0, 1)))
    blanc, bord = (np.asarray(Image.fromarray(x).resize((N, N), Image.LANCZOS)) / 255 for x in (dedans, large))
    alpha = np.maximum(blanc, bord * .72)
    # Partout la même couleur sous le transparent : pas de liseré quand Roblox réduit l'image.
    gris = np.where(alpha > .004, blanc / np.maximum(alpha, .004), 0)
    return Image.fromarray(np.uint8(np.dstack([np.clip(gris, 0, 1)] * 3 + [alpha]) * 255), "RGBA")


def apercu(source, sortie):
    """Chaque dessin en vrai (×4), sur le fond clair et sombre du menu."""
    formes = json.load(open(source)); k, case = 4, 200
    cases = len(formes) + len(GALERIE); col = 10; lignes = -(-cases // col)
    out = Image.new("RGB", (col * case, lignes * (case + 22)), (24, 27, 33)); d = ImageDraw.Draw(out)
    police = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 15)
    def fond(i, nom):
        x, y = i % col * case, i // col * (case + 22)
        for u in range(case):
            t = u / case; c = tuple(int(48 + (170 - 48) * max(t - .45, 0) / .55 + j * 6) for j in range(3))
            d.line((x + u, y, x + u, y + case - 6), fill=c)
        d.text((x + 6, y + case - 3), nom, font=police, fill=(210, 214, 222))
        return x + case / 2, y + case / 2 - 3
    for i, f in enumerate(formes):
        cx, cy = fond(i, f["Nom"]); couleur = tuple(int(c) for c in f.get("Couleur", (255, 122, 26)))
        for p in f["Trace"]["Pieces"]:
            x, y, l, h = cx + p["X"] * k, cy + p["Y"] * k, p["Large"] * k, p["Haut"] * k
            if p["Genre"] == "Barre":
                a = math.radians(p["Angle"]); u, v = (math.cos(a) * l / 2, math.sin(a) * l / 2), (-math.sin(a) * h / 2, math.cos(a) * h / 2)
                d.polygon([(x + s * u[0] + t * v[0], y + s * u[1] + t * v[1]) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))], fill=couleur)
            elif p["Genre"] == "Rond":
                d.ellipse((x - l / 2, y - l / 2, x + l / 2, y + l / 2), fill=couleur)
            else:
                t = 2 * k; d.ellipse((x - l / 2 - t, y - l / 2 - t, x + l / 2 + t, y + l / 2 + t), outline=couleur, width=t)
    for i, nom in enumerate(GALERIE):
        cx, cy = fond(len(formes) + i, nom)
        im = Image.open(os.path.join(DOSSIER, nom + ".png"))
        for taille, dx, dy in ((132, -28, -20), (48, 66, 60)):
            petit = im.resize((taille, taille), Image.LANCZOS); out.paste(petit, (int(cx + dx - taille / 2), int(cy + dy - taille / 2)), petit)
    out.save(sortie)


if "--apercu" in sys.argv:
    apercu(*sys.argv[sys.argv.index("--apercu") + 1:][:2])
else:
    os.makedirs(DOSSIER, exist_ok=True)
    for nom, dessin in GALERIE.items():
        image(dessin).save(os.path.join(DOSSIER, nom + ".png"), optimize=True)
