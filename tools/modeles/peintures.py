"""Peintures claires et sans couleur du robot et de ses modifications : le jeu les teinte avec la couleur choisie au garage
(SurfaceAppearance.Color multiplie l'image, donc une peinture sombre ou orange donnerait une couleur sale).

  python3 tools/modeles/peintures.py            écrit assets/textures/*_Nue_Couleur.png et les versions polies *_Chrome_*.png
  python3 tools/envoyer_modele.py --nues        les envoie sur Roblox
  python3 tools/envoyer_modele.py --chromes     celles des couleurs métallisées
"""
import json, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TEXTURES = os.path.join(ROOT, "assets", "textures")


def triangles(nom, normales=False):
    """Triangles dépliés de chaque pièce du modèle : [(nom de la pièce, uv (n, 3, 2))] ; avec leurs normales (n, 3, 3), Y en haut."""
    with open(os.path.join(ROOT, "assets", "models", f"{nom}.glb"), "rb") as f:
        f.read(12)
        n, _ = struct.unpack("<II", f.read(8))
        g = json.loads(f.read(n))
        n, _ = struct.unpack("<II", f.read(8))
        donnees = f.read(n)
    types = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}

    def lire(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        large = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        debut = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        t = np.frombuffer(donnees, types[a["componentType"]], a["count"] * large, debut)
        return t.reshape(-1, large)

    sortie = []
    for noeud in g["nodes"]:
        if "mesh" in noeud:
            for p in g["meshes"][noeud["mesh"]]["primitives"]:
                if "TEXCOORD_0" in p["attributes"]:
                    rang = lire(p["indices"])[:, 0]
                    uv = lire(p["attributes"]["TEXCOORD_0"])[rang].reshape(-1, 3, 2)
                    sortie.append((noeud["name"], uv, lire(p["attributes"]["NORMAL"])[rang].reshape(-1, 3, 3)) if normales else (noeud["name"], uv))
    return sortie


def nue(nom, jeu, garde, clair, mecaniques):
    """`garde` : ces pièces sont-elles dans cette image ? `clair` : gain des coques. `mecaniques` : éclaircir aussi les pièces sombres."""
    image = Image.open(os.path.join(TEXTURES, f"{nom}_{jeu}_Couleur.png")).convert("RGB")
    large = image.size[0]
    x = np.asarray(image, np.float32)
    # Les accents orange deviennent du gris clair, comme le métal autour.
    gris = x.max(axis=2) * 0.5 + x.mean(axis=2) * 0.5
    mecanique = Image.new("L", image.size, 0)
    dessin = ImageDraw.Draw(mecanique)
    if mecaniques:
        for piece, uv in triangles(nom):
            if garde(piece) and not piece.endswith(("_Coque", "_Lumiere")):
                for t in uv * large:
                    dessin.polygon([tuple(p) for p in t], fill=255, outline=255)
        mecanique = mecanique.filter(ImageFilter.MaxFilter(9))
    m = np.asarray(mecanique, np.float32) / 255
    # Sur une coque, ce qui est sombre (joints, creux) le reste ; entre les deux, le gain monte doucement.
    flou = np.asarray(Image.fromarray(np.clip(gris, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)), np.float32)
    part = np.clip((flou - 62) / 45, 0, 1)
    gain = 1.1 + (clair - 1.1) * part
    coque = gris * gain
    coque = np.where(coque > 180, 180 + 60 * (1 - np.exp(-(coque - 180) / 60)), coque)  # jamais tout blanc : les rayures restent
    sortie = (coque * (1 - m) + 225 * (gris / 200) ** 0.55 * m).clip(0, 245).astype(np.uint8)
    Image.fromarray(np.stack([sortie] * 3, axis=2)).save(os.path.join(TEXTURES, f"{nom}_{jeu}_Nue_Couleur.png"))
    print(f"{nom}_{jeu} : coques {np.median(sortie[(part > 0.9) & (m < 0.5)]):.0f}", f"mécanique {np.median(sortie[m > 0.5]):.0f}" if mecaniques else "")


# Reflet peint d'un métal poli, selon l'inclinaison de la surface (-1 : dessous, 1 : dessus) : ciel clair, ligne d'horizon sombre et nette,
# puis la lumière renvoyée par le sol. Dans une carte fermée ou sur un téléphone, Roblox n'a presque rien à refléter : sans lui, l'or est mat.
REFLET = ((-1, .62), (-.62, .82), (-.3, 1.0), (-.12, .84), (-.03, .54), (.08, .6), (.22, .98), (.45, 1.0), (.72, 1.0), (1, .95))


def reflets(nom, large, garde):
    fond = Image.new("L", (large, large), 215)
    dessin = ImageDraw.Draw(fond)
    for piece, uv, n in triangles(nom, True):
        if garde(piece):
            m = n.mean(1)
            m /= np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-6)
            v = np.interp(m[:, 1] + .07 * m[:, 0], *zip(*REFLET))
            for t, gris in zip(uv * large, (v * 255).astype(int)):
                dessin.polygon([tuple(p) for p in t], fill=int(gris), outline=int(gris))
    return np.asarray(fond.filter(ImageFilter.GaussianBlur(large / 900)), np.float32) / 255


def chrome(nom, jeu, garde=lambda p: True):
    """Version polie, pour l'or et les autres couleurs métallisées : claire, en métal, très lisse. Joints et rayures restent un peu."""
    def lire(genre):
        return np.asarray(Image.open(os.path.join(TEXTURES, f"{nom}_{jeu}_{genre}.png")).convert("L"), np.float32) / 255

    def ecrire(genre, x):
        Image.fromarray(np.stack([(x * 255).clip(0, 255).astype(np.uint8)] * 3, axis=2)).save(os.path.join(TEXTURES, f"{nom}_{jeu}_Chrome_{genre}.png"))
    x = lire("Nue_Couleur") / .96
    ecrire("Couleur", 1.06 * x ** .28 * reflets(nom, x.shape[0], garde))
    ecrire("Metal", np.full_like(lire("Metal"), .82))  # un peu de sa propre couleur reste, même sans rien autour à refléter
    ecrire("Rugosite", .05 + .16 * lire("Rugosite"))
    print(f"{nom}_{jeu} : version polie")


if __name__ == "__main__":
    def patte(p):
        return p.startswith(("D_", "G_"))
    if "--chromes" not in sys.argv:  # seulement les versions polies
        nue("Arachnide", "Tronc", lambda p: not patte(p), 1.45, True)
        nue("Arachnide", "Pattes", patte, 1.45, True)
        nue("Modifs", "Tout", lambda p: True, 1.6, False)
        nue("Chassis", "Tout", lambda p: True, 1.6, False)
    chrome("Arachnide", "Tronc", lambda p: not patte(p))
    chrome("Arachnide", "Pattes", patte)
    chrome("Modifs", "Tout")
    chrome("Chassis", "Tout")
