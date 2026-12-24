"""Dessine les images de l'interface (créations originales, dans le style du robot : acier, noir, orange) : assets/interface/<Nom>.png.
  python3 tools/interface.py, puis python3 tools/envoyer_modele.py --interface [noms]
  Schéma du robot : lune run dev/tests/demarche.test.luau poses.json
                    python3 tools/modeles/apercu.py poses.json dossier --images 0 --schema --res 512 --cadre 13.4
                    python3 tools/interface.py --schema dossier
  Photos des arènes : python3 tools/interface.py --photos dossier      (<Carte>.png, voir tools/modeles/apercu_carte.py)
Tout est dessiné deux fois plus grand qu'à l'écran. Les images grises prennent la couleur donnée dans le jeu ; `Habillage.luau` dit où les
couper pour les étirer : les coins et les boulons ne se déforment pas."""
import math, os, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "interface")
G = 4  # agrandissement pendant le dessin
ORANGE, ACIER, NOIR = (255, 122, 24), (118, 125, 136), (13, 14, 18)


# ---- Plaques

def coupe(l, h, c, r=0.0):
    """Contour d'une plaque aux coins coupés, rentré de r. c : coupes haut gauche, haut droite, bas droite, bas gauche."""
    a, b, d, e = [max(x - r * .586, .01) for x in c]  # une coupe à 45 degrés raccourcit quand on rentre
    return [(r + a, r), (l - r - b, r), (l - r, r + b), (l - r, h - r - d), (l - r - d, h - r), (r + e, h - r), (r, h - r - e), (r, r + a)]


class Plaque:
    def __init__(self, l, h, coupes):
        self.l, self.h, self.c = l, h, coupes
        self.im = Image.new("RGBA", (l * G, h * G), (0, 0, 0, 0))

    def masque(self, r=0.0, points=None):
        m = Image.new("L", self.im.size, 0)
        ImageDraw.Draw(m).polygon([(x * G, y * G) for x, y in (points or coupe(self.l, self.h, self.c, r))], fill=255)
        return m

    def peindre(self, masque, haut, bas=None, alpha=255):
        """Couleur unie, ou dégradé de haut en bas."""
        t = np.linspace(0, 1, self.im.height)[:, None, None]
        a = np.array(haut, float) * (1 - t) + np.array(bas or haut, float) * t
        rgb = np.broadcast_to(a, (self.im.height, self.im.width, 3)).astype(np.uint8)
        c = Image.fromarray(np.dstack([rgb, np.asarray(masque) * (alpha / 255)]).astype(np.uint8), "RGBA")
        self.im.alpha_composite(c)

    def remplacer(self, masque, couleur, alpha):
        """Comme peindre, mais la transparence remplace celle du dessous."""
        c = Image.new("RGBA", self.im.size, (*couleur, alpha)); self.im.paste(c, (0, 0), masque)

    def boulon(self, x, y, r):
        for k, c in ((r * 1.35, NOIR), (r, (150, 157, 168)), (r * .72, (92, 98, 108))):
            self.peindre(self.rond(x, y, k), c)
        d = Image.new("L", self.im.size, 0); u, v = math.cos(.7) * r * .62, math.sin(.7) * r * .62
        ImageDraw.Draw(d).line([((x - u) * G, (y - v) * G), ((x + u) * G, (y + v) * G)], fill=255, width=round(r * .3 * G)); self.peindre(d, NOIR)

    def rond(self, x, y, r):
        m = Image.new("L", self.im.size, 0); ImageDraw.Draw(m).ellipse(((x - r) * G, (y - r) * G, (x + r) * G, (y + r) * G), fill=255)
        return m

    def fin(self, nom):
        finir(self.im, (self.l, self.h), nom)


def finir(im, taille, nom):
    """Réduit sans liseré sombre (couleurs multipliées par la transparence), et étale la couleur sous les pixels vides."""
    a = np.asarray(im, float) / 255; a[..., :3] *= a[..., 3:]
    r = np.stack([np.asarray(Image.fromarray(a[..., i].astype(np.float32), "F").resize(taille, Image.BOX)) for i in range(4)], -1)
    t = r[..., 3:]; rgb = np.where(t > .002, r[..., :3] / np.maximum(t, .002), 0)
    vide = t[..., 0] <= .002
    for _ in range(4):  # Roblox mélange les pixels voisins : un bord vide noir ferait un liseré
        voisins = np.stack([np.roll(np.where(vide[..., None], 0, rgb), d, x) for d in (1, -1) for x in (0, 1)]); plein = np.stack([np.roll(~vide, d, x) for d in (1, -1) for x in (0, 1)])
        n = plein.sum(0); neuf = vide & (n > 0); rgb[neuf] = (voisins.sum(0) / np.maximum(n, 1)[..., None])[neuf]; vide = vide & ~neuf
    os.makedirs(DOSSIER, exist_ok=True)
    Image.fromarray((np.dstack([np.clip(rgb, 0, 1), t]) * 255 + .5).astype(np.uint8), "RGBA").save(os.path.join(DOSSIER, nom + ".png"), optimize=True)


def panneau():
    """Grand panneau des menus : cadre d'acier épais, boulons, coins orange. Coupé à 44 (22 à l'écran)."""
    p = Plaque(200, 200, (40, 14, 40, 14))
    p.peindre(p.masque(0), NOIR)
    p.peindre(p.masque(2.5), (150, 157, 168), (70, 75, 84))
    p.peindre(p.masque(5), (98, 104, 114), (58, 62, 70))
    p.peindre(p.masque(10), NOIR)
    p.remplacer(p.masque(12.5), (25, 28, 34), 247)
    p.peindre(ImageChops.subtract(p.masque(12.5), p.masque(14)), (52, 57, 66))
    for s in (1, -1):  # les deux grandes coupes sont peintes en orange
        a = [(3, 41), (41, 3), (52, 3), (3, 52)]
        q = [(x, y) if s > 0 else (200 - x, 200 - y) for x, y in a]
        p.peindre(ImageChops.multiply(p.masque(4, None), p.masque(points=q)), ORANGE)
        p.peindre(p.masque(points=[(x, y) if s > 0 else (200 - x, 200 - y) for x, y in ((45, 3), (48, 3), (3, 48), (3, 45))]), NOIR)
    for x, y in ((185, 15), (15, 185)):
        p.boulon(x, y, 5)
    p.fin("Panneau")


def plaque():
    """Fond des affichages en jeu : fin, à moitié transparent, pour ne pas cacher le combat. Coupé à 28 (14 à l'écran)."""
    p = Plaque(128, 128, (26, 6, 26, 6))
    p.remplacer(p.masque(0), NOIR, 170)
    p.remplacer(p.masque(1.5), (126, 133, 144), 235)
    p.remplacer(p.masque(4), (22, 25, 31), 196)
    for s in (1, -1):
        q = [(x, y) if s > 0 else (128 - x, 128 - y) for x, y in ((0, 27), (27, 0), (37, 0), (37, 5), (29, 5), (5, 29), (5, 37), (0, 37))]
        p.remplacer(ImageChops.multiply(p.masque(1), p.masque(points=q)), ORANGE, 255)
    p.fin("Plaque")


def bouton():
    """Touche d'acier : arête claire en haut, tranche sombre en bas. Prend une couleur. Coupé à 26 (13 à l'écran)."""
    p = Plaque(96, 96, (20, 5, 20, 5)); g = lambda x: (x, x, x)
    p.peindre(p.masque(0), g(26))
    p.peindre(p.masque(2), g(112))  # la tranche
    haut = Plaque(96, 90, (20, 5, 20, 5)); m = Image.new("L", p.im.size, 0); m.paste(haut.masque(2), (0, 0)); p.peindre(m, g(255))
    haut = Plaque(96, 90, (20, 5, 20, 5)); m = Image.new("L", p.im.size, 0); m.paste(haut.masque(4), (0, 0)); p.peindre(m, g(222), g(196))
    p.fin("Bouton")


def contour():
    """Trait autour d'un bouton choisi ou d'une case : même forme que Bouton."""
    p = Plaque(96, 96, (20, 5, 20, 5))
    p.peindre(ImageChops.subtract(p.masque(0), p.masque(5)), (255, 255, 255))
    p.fin("Contour")


def case():
    """Ligne plate d'un menu, avec un cran à gauche. Prend une couleur. Coupé à 20 (10 à l'écran)."""
    p = Plaque(80, 80, (4, 4, 16, 4)); g = lambda x: (x, x, x)
    p.peindre(p.masque(0), g(255)); p.peindre(p.masque(2), g(212))
    p.peindre(p.masque(points=[(0, 22), (6, 28), (6, 52), (0, 58)]), g(255))
    p.fin("Case")


def touche():
    """Touche de clavier. Prend une couleur. Coupé à 16 (8 à l'écran)."""
    p = Plaque(64, 64, (10, 10, 10, 10)); g = lambda x: (x, x, x)
    p.peindre(p.masque(0), g(20)); p.peindre(p.masque(2), g(120))
    haut = Plaque(64, 57, (10, 10, 10, 10))
    for r, c in ((2, g(255)), (3.5, g(205))):
        m = Image.new("L", p.im.size, 0); m.paste(haut.masque(r), (0, 0)); p.peindre(m, c)
    p.fin("Touche")


def rond():
    """Bouton tactile : écrou à huit pans. Prend une couleur."""
    n = 192; p = Plaque(n, n, (0,) * 4); g = lambda x: (x, x, x)
    pan = lambda r, tour=22.5: [(n / 2 + math.cos(math.radians(i * 45 + tour)) * r, n / 2 + math.sin(math.radians(i * 45 + tour)) * r) for i in range(8)]
    f = lambda r: p.masque(points=pan(r))
    p.remplacer(f(96), (10, 10, 10), 215); p.peindre(f(92), g(236), g(120)); p.peindre(f(87), g(120), g(72)); p.remplacer(f(74), g(18), 235)
    p.remplacer(f(70), g(255), 225); p.remplacer(f(67), g(196), 200)
    for i in range(8):  # crans aux huit angles
        a = math.radians(i * 45 + 22.5); x, y = n / 2 + math.cos(a) * 80, n / 2 + math.sin(a) * 80
        p.peindre(p.rond(x, y, 5.4), g(18)); p.peindre(p.rond(x, y, 3.6), g(230))
    p.fin("Rond")


def carreau(nom, n, f):
    """Motif qui se répète : f(x, y) entre 0 et 1 donne (gris, transparence)."""
    k = 8; y, x = np.mgrid[0:n * k, 0:n * k] / (n * k) + .5 / (n * k)
    c, a = f(x, y); a = np.broadcast_to(a, x.shape) * 1.0; c = np.broadcast_to(c, x.shape)
    r = lambda m: m.reshape(n, k, n, k).mean((1, 3)); ra = r(a)
    c = np.where(ra > 0, r(c * a) / np.maximum(ra, 1e-6), c.mean())
    Image.fromarray((np.dstack([c, c, c, ra]) * 255 + .5).astype(np.uint8), "RGBA").save(os.path.join(DOSSIER, nom + ".png"), optimize=True)


def motifs():
    carreau("Danger", 64, lambda x, y: (1.0, ((x + y) % 1 < .5)))  # bandes de chantier
    carreau("Jauge", 32, lambda x, y: (np.where(y < .16, 1.0, np.where(y > .84, .66, .86)), ((x + y * .42) % 1 < .8)))  # crans penchés

    def tole(x, y):  # tôle larmée : une larme sur deux est couchée
        a = np.zeros_like(x)
        for cx, cy, s in ((.25, .25, 1), (.75, .75, 1), (.75, .25, -1), (.25, .75, -1)):
            u, v = ((x - cx + .5) % 1 - .5), ((y - cy + .5) % 1 - .5)
            p, q = (u + s * v) * .7071, (u - s * v) * .7071
            a = np.maximum(a, (p / .2) ** 2 + (q / .055) ** 2 < 1)
        return 1.0, a
    carreau("Tole", 64, tole)


# ---- Icônes : blanches, une par case, repère centré, bord à 100

CASE, PAS, COLONNES = 96, 104, 9  # Roblox réduit ce qui dépasse 1024 points


class Feuille:
    def __init__(self):
        self.k = 8; self.im = Image.new("L", (CASE * self.k, CASE * self.k), 0); self.d = ImageDraw.Draw(self.im)

    def p(self, x, y):
        c = CASE * self.k / 2; return c + x * c / 100, c + y * c / 100

    def poly(self, *q, plein=255):
        self.d.polygon([self.p(*a) for a in q], fill=plein)

    def trait(self, *q, large=14, plein=255):
        """Ligne brisée aux bouts carrés et aux coudes nets."""
        r = large / 2
        for (x1, y1), (x2, y2) in zip(q, q[1:]):
            n = math.hypot(x2 - x1, y2 - y1); u, v = -(y2 - y1) / n * r, (x2 - x1) / n * r
            self.poly((x1 + u, y1 + v), (x2 + u, y2 + v), (x2 - u, y2 - v), (x1 - u, y1 - v), plein=plein)
        for x, y in q[1:-1]:
            self.poly(*[(x + math.cos(math.radians(i * 45 + 22.5)) * r * 1.06, y + math.sin(math.radians(i * 45 + 22.5)) * r * 1.06) for i in range(8)], plein=plein)

    def rond(self, r, x=0, y=0, plein=255):
        (a, b), k = self.p(x, y), r * CASE * self.k / 200; self.d.ellipse((a - k, b - k, a + k, b + k), fill=plein)

    def pans(self, r, n=8, x=0, y=0, tour=22.5, plein=255):
        self.poly(*[(x + math.cos(math.radians(i * 360 / n + tour)) * r, y + math.sin(math.radians(i * 360 / n + tour)) * r) for i in range(n)], plein=plein)

    def rect(self, x, y, l, h, plein=255):
        self.poly((x, y), (x + l, y), (x + l, y + h), (x, y + h), plein=plein)


ICONES = {}
def icone(f):
    ICONES[f.__name__] = f; return f


def griffe(f, ouverte, x=0, y=0, k=1.0):
    """Pince du robot, vers le haut."""
    for s in (1, -1):
        q = [(8, 40), (30, 34), (ouverte, 2), (ouverte - 8, -44), (ouverte - 30, -78), (ouverte - 24, -38), (ouverte - 26, -6), (8, 14)]
        f.poly(*[(x + s * a * k, y + b * k) for a, b in q])
    f.pans(21 * k, x=x, y=y + 34 * k); f.rect(x - 11 * k, y + 48 * k, 22 * k, 34 * k)
    f.pans(9 * k, x=x, y=y + 34 * k, plein=0)


@icone
def Coup(f):  # un coup de pince : la pince fermée et trois éclats
    griffe(f, 40, -14, 14, .86)
    for a in (-72, -38, -4):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); f.trait((8 + c * 52, -12 + s * 52), (8 + c * 84, -12 + s * 84), large=13)

@icone
def Arracher(f):
    griffe(f, 62, 0, 12)

@icone
def Ramasser(f):
    griffe(f, 56, 0, -14, -.8); f.rect(-70, 74, 140, 14)

@icone
def Lancer(f):
    f.poly((-84, 26), (-26, -10), (-26, 12), (24, -18), (10, -40), (86, -52), (54, 18), (40, -4), (-26, 52), (-26, 36), (-84, 62))

@icone
def Tir(f):  # le canon et son rayon
    f.poly((-88, -20), (-38, -20), (-28, -32), (-4, -32), (-4, 32), (-28, 32), (-38, 20), (-88, 20)); f.rect(4, -20, 12, 40)
    f.rect(24, -7, 66, 14)
    for s in (1, -1): f.trait((30, 24 * s), (62, 44 * s), large=11)

@icone
def Rafale(f):
    for y in (-46, 0, 46):
        for x in (-76, -20, 36): f.poly((x, y - 11), (x + 32, y - 11), (x + 44, y), (x + 32, y + 11), (x, y + 11), (x + 10, y))

@icone
def Rayon(f):
    f.poly((-88, -26), (-54, -26), (-40, -12), (92, -12), (92, 12), (-40, 12), (-54, 26), (-88, 26)); f.rect(-30, -40, 122, 9); f.rect(-30, 31, 122, 9)

@icone
def Bloquer(f):
    f.poly((0, -88), (72, -62), (72, 6), (44, 56), (0, 88), (-44, 56), (-72, 6), (-72, -62))
    f.poly((0, -66), (54, -47), (54, 2), (32, 42), (0, 66), plein=0); f.poly((0, -50), (40, -36), (40, -2), (22, 32), (0, 48))

@icone
def Saut(f):
    f.poly((0, -88), (62, -26), (62, 4), (0, -56), (-62, 4), (-62, -26)); f.poly((0, -40), (62, 22), (62, 52), (0, -8), (-62, 52), (-62, 22))
    for x in (-34, 0, 34): f.poly((x - 9, 48), (x + 9, 48), (x, 90))

@icone
def Dash(f):
    for x in (-62, -8, 46): f.poly((x - 24, -64), (x, -64), (x + 40, 0), (x, 64), (x - 24, 64), (x + 14, 0))

@icone
def Sprint(f):  # une patte du robot lancée, et le vent
    f.trait((14, -66), (62, -18), (24, 24), (58, 78), large=20); f.pans(17, x=14, y=-66); f.pans(15, x=62, y=-18)
    for x, y in ((-86, -46), (-62, -8), (-86, 30)): f.rect(x, y, 66, 13)

@icone
def Grenade(f):  # la grenade collante : un noyau et ses griffes
    f.pans(48, y=12); f.pans(33, y=12, plein=0); f.pans(22, y=12); f.rect(-14, -58, 28, 24); f.poly((-34, -74), (30, -74), (54, -40), (38, -34), (22, -56), (-34, -56))
    for a in (0, 180, 50, 130):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); f.trait((c * 44, 12 + s * 44), (c * 74, 12 + s * 74), large=13)

@icone
def Remettre(f):  # une patte et une croix
    f.trait((-78, 46), (-38, -46), (22, 8), (8, 80), large=20); f.pans(17, x=-38, y=-46); f.pans(15, x=22, y=8)
    f.rect(22, -56, 62, 20); f.rect(43, -77, 20, 62)

@icone
def Hangar(f):
    f.poly((-88, 78), (-88, -22), (0, -80), (88, -22), (88, 78), (56, 78), (56, 0), (-56, 0), (-56, 78))
    for y in (16, 38, 60): f.rect(-44, y, 88, 13)

@icone
def Reglages(f):
    for i in range(8): f.poly(*[(math.cos(math.radians(i * 45 + d)) * r, math.sin(math.radians(i * 45 + d)) * r) for d, r in ((-13, 60), (-9, 88), (9, 88), (13, 60))])
    f.rond(68); f.rond(30, plein=0)

@icone
def Araignee(f):  # le robot vu de dessus
    for a in (24, 58, 122, 156, 204, 238, 302, 336):
        c, s = math.sin(math.radians(a)), -math.cos(math.radians(a)); f.trait((c * 30, s * 30), (c * 92, s * 92), large=13); f.pans(11, x=c * 62, y=s * 62)
    f.rond(40); f.rond(28, plein=0); f.rond(20); f.rect(-6, -56, 12, 52)

@icone
def Libre(f):  # la télécommande
    f.poly((-88, -14), (-66, -34), (66, -34), (88, -14), (80, 62), (56, 74), (34, 38), (-34, 38), (-56, 74), (-80, 62)); f.rond(16, -46, 2, plein=0); f.rond(16, 46, 2, plein=0)
    f.rect(-16, -16, 32, 20, plein=0); f.rect(-6, -84, 12, 52); f.rond(12, 0, -80)

@icone
def Duel(f):  # deux pinces face à face
    for s in (1, -1):
        f.poly(*[(s * x, y) for x, y in ((88, -14), (52, -14), (40, -46), (4, -58), (22, -30), (30, -8), (30, 8), (22, 30), (4, 58), (40, 46), (52, 14), (88, 14))])

@icone
def Equipes(f):
    for x, y, k in ((-50, 8, .66), (50, 8, .66), (0, -10, 1)):
        if k == 1: f.poly(*[(x + a * 1.2, y + b * 1.2) for a, b in ((-46, 74), (-46, 20), (-24, -2), (-34, -20), (-34, -46), (-14, -66), (14, -66), (34, -46), (34, -20), (24, -2), (46, 20), (46, 74))], plein=0)
        f.poly(*[(x + a * k, y + b * k) for a, b in ((-28, -44), (-14, -60), (14, -60), (28, -44), (28, -18), (14, -4), (-14, -4), (-28, -18))])
        f.poly(*[(x + a * k, y + b * k) for a, b in ((-44, 72), (-44, 24), (-24, 6), (24, 6), (44, 24), (44, 72))])
        f.rect(x - 18 * k, y - 40 * k, 36 * k, 13 * k, plein=0)

@icone
def Royale(f):
    f.poly((-78, 44), (-88, -46), (-44, -8), (0, -76), (44, -8), (88, -46), (78, 44)); f.rect(-76, 56, 152, 20)

@icone
def Roi(f):  # le drapeau dans son cercle
    f.poly((-22, -88), (-6, -88), (-6, 46), (-22, 46)); f.poly((-6, -86), (70, -60), (-6, -30))
    for a in range(0, 360, 6):
        x, y = -14 + math.cos(math.radians(a)) * 72, 56 + math.sin(math.radians(a)) * 24
        if not (abs(x + 14) < 16 and y < 56): f.rond(7, x, y)

@icone
def Chacun(f):  # quatre flèches vers le centre
    for i in range(4):
        c, s = math.cos(math.radians(i * 90 + 45)), math.sin(math.radians(i * 90 + 45))
        f.poly(*[(a * c - b * s, a * s + b * c) for a, b in ((20, 0), (56, -34), (56, -13), (108, -13), (108, 13), (56, 13), (56, 34))])

@icone
def Survie(f):  # des vagues de robots contre un rempart
    f.poly((-88, 80), (-88, 30), (-60, 30), (-60, 48), (-30, 48), (-30, 30), (30, 30), (30, 48), (60, 48), (60, 30), (88, 30), (88, 80))
    for y in (-14, -50, -86): f.poly((-56, y - 2), (0, y + 24), (56, y - 2), (56, y + 14), (0, y + 40), (-56, y + 14))

@icone
def Touches(f):
    f.poly((-88, -50), (-78, -60), (78, -60), (88, -50), (88, 50), (78, 60), (-78, 60), (-88, 50))
    for y, x0, n in ((-42, -70, 5), (-10, -70, 5)):
        for i in range(n): f.rect(x0 + i * 30, y, 20, 20, plein=0)
    f.rect(-44, 24, 88, 18, plein=0)

@icone
def Camera(f):
    f.poly((-88, -40), (-46, -40), (-32, -62), (32, -62), (46, -40), (88, -40), (88, 58), (-88, 58)); f.rond(38, 0, 8, plein=0); f.rond(25, 0, 8)

@icone
def Viseur(f):
    f.rond(66); f.rond(51, plein=0); f.rond(10)
    for a, b, c, d in ((-7, -94, 14, 50), (-7, 44, 14, 50), (-94, -7, 50, 14), (44, -7, 50, 14)): f.rect(a, b, c, d)

@icone
def Son(f):
    f.poly((-88, -26), (-50, -26), (-6, -68), (-6, 68), (-50, 26), (-88, 26))
    for r, a in ((34, 40), (66, 46)):
        q = [(8 + math.cos(math.radians(t)) * r, math.sin(math.radians(t)) * r) for t in range(-a, a + 1, 8)]; f.trait(*q, large=14)

@icone
def Equilibre(f):
    f.rect(-7, -74, 14, 138); f.rect(-44, 64, 88, 14); f.rect(-76, -58, 152, 13); f.pans(14, y=-72)
    for s in (1, -1): f.poly((s * 38, 6), (s * 90, 6), (s * 78, 32), (s * 50, 32)); f.trait((s * 64, -50), (s * 42, 8), large=7); f.trait((s * 64, -50), (s * 86, 8), large=7)

@icone
def Turbo(f):
    f.poly((-44, -86), (44, -86), (56, -46), (-56, -46)); f.poly((-50, -36), (50, -36), (34, 12), (44, 20), (0, 92), (-44, 20), (-34, 12)); f.poly((-16, -22), (16, -22), (10, 14), (0, 42), (-10, 14), plein=0)

@icone
def Robot(f):  # la tête d'un robot IA
    f.poly((-66, -30), (-44, -56), (44, -56), (66, -30), (66, 34), (40, 66), (-40, 66), (-66, 34)); f.poly((-46, -18), (46, -18), (36, 14), (-36, 14), plein=0); f.rond(12, 0, -2)
    f.rect(-6, -88, 12, 34); f.rond(11, 0, -84); f.rect(-90, -16, 16, 40); f.rect(74, -16, 16, 40)
    for x in (-22, -4, 14): f.rect(x, 32, 8, 20, plein=0)

@icone
def Serie(f):  # flamme de la série
    f.poly((8, -92), (18, -46), (46, -62), (66, -8), (62, 40), (32, 80), (0, 90), (-34, 80), (-62, 40), (-60, -4), (-34, -34), (-26, -8), (-6, -40)); f.poly((4, -4), (26, 34), (16, 66), (-10, 70), (-28, 44), (-14, 18), (-6, 30), plein=0)

@icone
def Fermer(f):
    f.trait((-62, -62), (62, 62), large=26); f.trait((62, -62), (-62, 62), large=26)

@icone
def Aide(f):
    f.trait((-40, -34), (-40, -62), (-16, -80), (22, -80), (44, -58), (44, -24), (4, 6), (4, 34), large=25); f.pans(17, x=4, y=72)

@icone
def Choisi(f):
    f.trait((-66, 2), (-20, 50), (68, -46), large=26)

@icone
def Retour(f):
    f.poly((-88, 0), (-24, -62), (-24, -24), (52, -24), (78, 2), (78, 66), (46, 66), (46, 20), (-24, 20), (-24, 62))


@icone
def Emote(f):  # un robot content
    f.pans(84); f.pans(66, plein=0)
    for s in (1, -1): f.poly((s * 14, -22), (s * 42, -22), (s * 42, 0), (s * 34, -10), (s * 22, -10), (s * 14, 0))
    f.poly((-42, 14), (42, 14), (30, 40), (14, 50), (-14, 50), (-30, 40)); f.rect(-7, -98, 14, 18)

@icone
def Garage(f):  # une clé
    f.trait((-44, 52), (30, -30), large=26); f.pans(38, x=42, y=-42); f.poly((40, -44), (58, -98), (98, -58), plein=0); f.pans(24, x=-50, y=58); f.pans(10, x=-50, y=58, plein=0)

@icone
def Peinture(f):  # un bidon et sa coulée
    f.poly((-56, -30), (56, -30), (50, 78), (-50, 78)); f.poly((-40, -14), (-12, -14), (-12, 22), (-20, 32), (-28, 22), (-28, 4), (-40, 4), plein=0)
    f.poly((8, -14), (40, -14), (40, 40), (32, 50), (24, 40), (24, 10), (8, 10), plein=0)
    f.trait((-52, -40), (-34, -78), (34, -78), (52, -40), large=11)

@icone
def Pince(f):
    griffe(f, 46, 0, 8)

@icone
def Marteau(f):
    f.poly((-66, -78), (50, -78), (50, -20), (-66, -20)); f.poly((58, -66), (84, -58), (84, -40), (58, -32)); f.rect(-18, -14, 24, 100); f.rect(-58, -56, 100, 9, plein=0)

@icone
def Scie(f):
    for i in range(12): f.poly(*[(math.cos(math.radians(i * 30 + d)) * r, math.sin(math.radians(i * 30 + d)) * r) for d, r in ((-17, 62), (12, 92), (15, 62))])
    f.rond(66); f.rond(40, plein=0); f.rond(28); f.rond(11, plein=0)

@icone
def Foreuse(f):
    f.rect(-34, -88, 68, 30)
    for y, a, b in ((-50, 46, 38), (-20, 36, 28), (10, 26, 18)): f.poly((-a, y), (a, y - 8), (b, y + 16), (-b, y + 22))
    f.poly((-16, 40), (16, 36), (0, 90))

@icone
def Poing(f):  # trois doigts d'acier au bout d'un piston
    for x in (-58, -18, 22): f.poly((x, -70), (x + 32, -70), (x + 36, -62), (x + 36, -26), (x, -26))
    f.poly((-62, -18), (62, -18), (62, 22), (40, 38), (-40, 38), (-62, 22)); f.rect(-20, 44, 40, 46)

@icone
def Fourche(f):
    for s in (1, -1):
        f.poly((s * 28, -84), (s * 44, -60), (s * 44, 0), (s * 28, 16), (s * 14, 16), (s * 14, 0), (s * 26, -8)); f.trait((s * 60, 10), (s * 78, -14), (s * 58, -30), (s * 80, -54), large=9)
    f.rect(-22, 10, 44, 22); f.rect(-13, 38, 26, 52)


@icone
def Main(f):  # une main ouverte qui salue
    for x, h in ((-44, 52), (-18, 78), (8, 80), (34, 62)): f.poly((x, -2), (x, -h + 6), (x + 6, -h), (x + 14, -h), (x + 20, -h + 6), (x + 20, -2))
    f.poly((-44, 4), (54, 4), (54, 44), (28, 78), (-22, 78), (-44, 52)); f.poly((-50, 52), (-50, 26), (-78, -6), (-90, 6), (-66, 48), (-42, 72))

@icone
def Musique(f):
    f.poly((-34, -76), (70, -92), (70, -58), (-34, -42)); f.rect(-34, -60, 14, 112); f.rect(56, -76, 14, 112); f.pans(24, x=-42, y=54); f.pans(24, x=48, y=38)

@icone
def Coupe(f):
    f.poly((-48, -82), (48, -82), (44, -22), (20, 10), (-20, 10), (-44, -22)); f.rect(-9, 8, 18, 42); f.poly((-42, 50), (42, 50), (50, 82), (-50, 82))
    for s in (1, -1): f.trait((s * 46, -66), (s * 80, -66), (s * 74, -26), (s * 40, -8), large=13)

@icone
def Tour(f):  # une flèche qui fait le tour
    for a in range(-50, 220, 6):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); f.pans(11, x=c * 62, y=s * 62)
    f.poly((14, -100), (14, -22), (72, -56)) ; f.pans(20)

@icone
def Haltere(f):
    f.rect(-50, -9, 100, 18)
    for s in (1, -1): f.rect(s * 52 - 12, -52, 24, 104); f.rect(s * 80 - 10, -32, 20, 64)

@icone
def Colere(f):  # un robot fâché
    f.pans(84); f.pans(66, plein=0)
    for s in (1, -1): f.poly((s * 8, -14), (s * 46, -36), (s * 46, -4), (s * 12, 0))
    f.poly((-42, 50), (-30, 24), (-14, 16), (14, 16), (30, 24), (42, 50)); f.rect(-22, 32, 44, 9, plein=0); f.rect(-7, -98, 14, 18)

@icone
def Dodo(f):
    for x, y, k in ((-40, 34, 1), (24, -14, .74), (66, -62, .5)):
        f.poly(*[(x + a * k, y + b * k) for a, b in ((-44, -42), (44, -42), (44, -22), (-10, 24), (44, 24), (44, 44), (-44, 44), (-44, 24), (10, -22), (-44, -22))])

@icone
def Montrer(f):  # un doigt tendu
    f.poly((-20, -40), (80, -40), (88, -32), (88, -24), (80, -16), (-20, -16)); f.poly((-46, -48), (4, -48), (4, -10), (34, -10), (34, 10), (28, 10), (28, 30), (20, 30), (20, 48), (-46, 48), (-46, -48)); f.rect(-90, -44, 34, 88)

@icone
def Assis(f):
    f.pans(20, x=-22, y=-70); f.trait((-24, -40), (-24, 20), (34, 20), (34, 78), large=24); f.trait((-60, -28), (-60, 46), (4, 46), large=12); f.rect(-66, 46, 12, 42); f.trait((-20, -28), (20, -8), large=13)


@icone
def Flocon(f):
    for a in range(0, 180, 60):
        c, s = math.sin(math.radians(a)), -math.cos(math.radians(a)); f.trait((c * -88, s * -88), (c * 88, s * 88), large=12)
        for k in (1, -1):
            for t in (1, -1):
                b = math.radians(a + 45 * t); f.trait((k * c * 48, k * s * 48), (k * (c * 48 + math.sin(b) * 30), k * (s * 48 - math.cos(b) * 30)), large=11)
    f.pans(17)

@icone
def Plume(f):
    f.poly((78, -88), (84, -40), (62, 8), (22, 40), (-34, 46), (-46, 30), (-34, -18), (4, -62)); f.trait((-84, 86), (54, -58), large=9, plein=0); f.trait((-84, 86), (-30, 30), large=13)
    for x, y in ((8, 48), (52, 12)): f.trait((x - 30, y - 34), (x + 12, y - 2), large=7, plein=0)

@icone
def Pointes(f):
    for i in range(8): f.poly(*[(math.cos(math.radians(i * 45 + d)) * r, math.sin(math.radians(i * 45 + d)) * r) for d, r in ((-15, 50), (0, 94), (15, 50))])
    f.pans(54); f.pans(34, plein=0); f.pans(20)

@icone
def Verin(f):  # un ressort entre deux plaques
    f.rect(-52, -88, 104, 18); f.rect(-52, 70, 104, 18)
    f.trait((-34, -58), (34, -40), (-34, -14), (34, 10), (-34, 36), (34, 58), large=15)

@icone
def Boss(f):  # un robot géant, et un petit entre ses pattes
    for s in (1, -1):
        f.trait((s * 26, -20), (s * 74, -46), (s * 84, 86), large=17); f.trait((s * 22, -4), (s * 46, 2), (s * 52, 60), large=13)
        f.poly((s * 14, -62), (s * 52, -96), (s * 38, -46))
    f.poly((-44, -48), (-26, -68), (26, -68), (44, -48), (44, -12), (24, 12), (-24, 12), (-44, -12))
    for s in (1, -1): f.poly((s * 7, -30), (s * 32, -44), (s * 32, -24), (s * 9, -16), plein=0)
    f.pans(17, y=58); f.rect(-24, 72, 48, 16); f.rect(-3, 30, 6, 16); f.rect(-9, 53, 18, 7, plein=0)


@icone
def Filet(f):  # une toile tendue entre six poids
    for a in range(0, 360, 60):
        c, s = math.cos(math.radians(a - 90)), math.sin(math.radians(a - 90)); f.trait((0, 0), (c * 78, s * 78), large=9); f.pans(15, x=c * 80, y=s * 80)
    for r in (34, 66):
        q = [(math.cos(math.radians(a - 90)) * r, math.sin(math.radians(a - 90)) * r) for a in range(0, 420, 60)]; f.trait(*q, large=9)

@icone
def Harpon(f):  # une pointe barbelée et ses maillons
    f.poly((92, -92), (74, -22), (50, -34), (34, -18), (18, -34), (34, -50), (22, -74)); f.trait((34, -34), (4, -4), large=17)
    for i in range(3):
        x, y = -14 - i * 27, 14 + i * 27; f.pans(21, x=x, y=y); f.pans(9, x=x, y=y, plein=0)

@icone
def Carapace(f):  # des écailles refermées, et ce qui rebondit
    f.poly((-84, 34), (-66, -20), (-30, -54), (0, -62), (30, -54), (66, -20), (84, 34)); f.rect(-90, 44, 180, 22)
    for s in (1, -1): f.trait((s * 14, -60), (s * 34, 36), large=8, plein=0); f.trait((s * 46, -44), (s * 72, 30), large=8, plein=0)
    f.trait((0, -58), (0, 36), large=0.1, plein=0); f.poly((-18, -98), (18, -98), (0, -74)); f.trait((-62, -88), (-48, -62), large=11); f.trait((62, -88), (48, -62), large=11)

@icone
def Scorpion(f):  # vu de côté : la queue par-dessus
    f.poly((-52, 18), (-30, -4), (34, -4), (60, 16), (50, 42), (-40, 42))
    f.trait((48, 12), (76, -18), (66, -58), (26, -76), (-10, -64), large=17); f.poly((-4, -84), (-52, -40), (4, -48))
    for x in (-24, 6, 36): f.trait((x, 34), (x - 14, 62), (x - 8, 88), large=10)
    f.poly((-46, 14), (-92, 0), (-80, 18), (-94, 34), (-50, 32))

@icone
def Crabe(f):
    f.poly((-56, 8), (-40, -20), (40, -20), (56, 8), (40, 42), (-40, 42))
    for s in (1, -1):
        f.trait((s * 44, -8), (s * 68, -26), (s * 62, -46), large=14); f.poly((s * 40, -44), (s * 28, -84), (s * 54, -66), (s * 62, -96), (s * 90, -70), (s * 82, -38), (s * 58, -32))
        for y in (12, 34): f.trait((s * 44, y), (s * 78, y + 10), (s * 88, y + 44), large=10)
        f.pans(9, x=s * 16, y=-2, plein=0)

@icone
def Balles(f):  # trois balles debout
    for x in (-52, 0, 52): f.poly((x - 17, -22), (x - 12, -58), (x, -84), (x + 12, -58), (x + 17, -22)); f.rect(x - 18, -12, 36, 72); f.rect(x - 22, 68, 44, 14)

@icone
def Cartouche(f):  # une cartouche et sa gerbe de plombs
    f.rect(-88, -24, 62, 48); f.rect(-98, -30, 16, 60); f.poly((-18, -24), (4, -16), (4, 16), (-18, 24))
    for x, y in ((34, 0), (44, -34), (44, 34), (72, -58), (76, -18), (76, 20), (72, 60)): f.pans(11, x=x, y=y)

@icone
def Precision(f):  # une lunette
    f.rond(86); f.rond(70, plein=0)
    for a in range(4):
        c, s = math.cos(a * math.pi / 2), math.sin(a * math.pi / 2); f.trait((c * 94, s * 94), (c * 26, s * 26), large=11)
    f.pans(10)

@icone
def Eclair(f):  # la couleur des tirs
    f.poly((20, -96), (-56, 14), (-10, 14), (-24, 96), (56, -22), (8, -22))


def icones():
    lignes = -(-len(ICONES) // COLONNES); o = Image.new("L", (COLONNES * PAS, lignes * PAS), 0)
    for i, (nom, f) in enumerate(ICONES.items()):
        q = Feuille(); f(q); o.paste(q.im.resize((CASE, CASE), Image.BOX), (i % COLONNES * PAS + 4, i // COLONNES * PAS + 4))
    b = Image.new("L", o.size, 255); Image.merge("RGBA", (b, b, b, o)).save(os.path.join(DOSSIER, "Icones.png"), optimize=True)
    print("Habillage.luau, dans cet ordre :", ", ".join(f'"{n}"' for n in ICONES), o.size)


# ---- Schéma du robot : dix images détourées, rangées par quatre

def schema(source):
    noms = ["Corps", "Tete"] + [f"Patte{i}" for i in range(1, 9)]; l, h = 256, 288; o = Image.new("RGBA", (l * 4, h * 3))
    for i, nom in enumerate(noms):
        im = Image.open(os.path.join(source, nom + ".png")).convert("RGBA"); L, H = im.size
        if nom.startswith("Patte"):  # plus épaisse, pour se lire en petit : étirée en travers de sa longueur
            ys, xs = np.nonzero(np.asarray(im)[..., 3] > 60); cx, cy = xs.mean(), ys.mean(); w, v = np.linalg.eigh(np.cov(xs, ys)); u = v[:, 1]; k = 1 / 1.75
            m = np.eye(2) * k + (1 - k) * np.outer(u, u); t = np.array([cx, cy]) - m @ np.array([cx, cy])
            im = im.transform(im.size, Image.AFFINE, (m[0, 0], m[0, 1], t[0], m[1, 0], m[1, 1], t[1]), Image.BICUBIC)
        a = np.asarray(im, float) / 255; g = a[..., :3] @ [.35, .45, .2]
        g = np.clip(.30 + g * 1.15, 0, 1)  # il prendra la couleur de son état : assez clair pour la porter
        fin = Image.fromarray((np.dstack([g, g, g, a[..., 3]]) * 255).astype(np.uint8), "RGBA")
        bord = Image.fromarray((a[..., 3] * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9 if L > 400 else 5)).filter(ImageFilter.GaussianBlur(1.2))
        fond = Image.new("RGBA", im.size, (14, 15, 19, 0)); fond.putalpha(bord); fond.alpha_composite(fin)
        o.paste(fond.resize((l, h), Image.LANCZOS), (i % 4 * l, i // 4 * h))
    o.save(os.path.join(DOSSIER, "Schema.png"), optimize=True)


def photos(source):
    """Les photos des arènes dans une seule image, deux par ligne : coins coupés comme les boutons, bas assombri pour le nom."""
    l, h = 384, 216; noms = ("Arene", "Casse", "Fonderie", "Entrepot", "Abysses", "Niveau0", "Banquise", "Gare"); o = Image.new("RGBA", (l * 2, h * 4)); c = 34
    forme = Image.new("L", (l * G, h * G), 0); ImageDraw.Draw(forme).polygon([(x * G, y * G) for x, y in ((c, 0), (l, 0), (l, h - c), (l - c, h), (0, h), (0, c))], fill=255)
    forme = forme.resize((l, h), Image.LANCZOS); ombre = Image.new("L", (l, h), 0); ImageDraw.Draw(ombre).rectangle((0, h - 72, l, h), fill=205)
    for i, nom in enumerate(noms):
        im = Image.open(os.path.join(source, nom + ".png")).convert("RGB"); k = max(l / im.width, h / im.height)
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS); x, y = (im.width - l) // 2, (im.height - h) // 2
        im = im.crop((x, y, x + l, y + h)); im.paste(NOIR, (0, 0, l, h), ombre); im.putalpha(forme); o.paste(im, (i % 2 * l, i // 2 * h))
    o.save(os.path.join(DOSSIER, "Arenes.png"), optimize=True)


if __name__ == "__main__":
    os.makedirs(DOSSIER, exist_ok=True)
    if "--schema" in sys.argv: schema(sys.argv[sys.argv.index("--schema") + 1])
    elif "--photos" in sys.argv: photos(sys.argv[sys.argv.index("--photos") + 1])
    else:
        for f in (panneau, plaque, bouton, contour, case, touche, rond, motifs, icones): f()
