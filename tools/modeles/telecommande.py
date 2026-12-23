"""La télécommande, modélisée par calcul dans le style du robot : blindage gris acier, mécanique noire, orange, lumières.

  python3 tools/modeles/telecommande.py                      écrit assets/models/Telecommande.glb, sa fiche
                                                             src/shared/Film/TelecommandeFiche.luau et assets/textures/Telecommande_Tout_*
  python3 tools/modeles/telecommande.py --formes image.png   image des formes seules, sans rien écrire (rapide)
Puis python3 tools/envoyer_modele.py Telecommande.

Modélisée dix fois trop grande (mêmes outils que decor.py), réduite à la fin. Repère Blender : X à droite, Y vers l'antenne, Z vers
les yeux. Dans Roblox (x, y, z) = Blender (x, z, -y) : l'antenne part vers -Z et la face regarde vers le haut.
Pièces mobiles, chacune dans son propre repère : Manche (pied du manche), Bouton (sa base), Antenne (sa base, sortie).
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

import arachnide as A
import decor as D
import peinture as P
from armes import cable
from decor import C, H, K, N, O, S, Piece, bloc, boulons, miroir, prisme, rond, va

ROOT = A.ROOT
GLB = os.path.join(ROOT, "assets", "models", "Telecommande.glb")
FICHE = os.path.join(ROOT, "src", "shared", "Film", "TelecommandeFiche.luau")
ECHELLE = 0.1
MANCHE, BOUTON, ANTENNE, ECRAN = (7.3, 0.4, 2.0), (0, -2.75, 1.75), (0, 5.6, -0.1), (0, 2.15, 2.12)  # places sur le boîtier


def deux(p, classe, *formes):
    """La forme et son reflet."""
    p(classe, *formes, *[miroir(f) for f in formes])


def boitier():
    p = Piece()
    contour = [(-6.4, 6.0), (6.4, 6.0), (9.9, 4.2), (11.2, -0.6), (9.6, -3.8), (4.6, -4.9), (-4.6, -4.9), (-9.6, -3.8), (-11.2, -0.6), (-9.9, 4.2)]
    petit = [(x * 0.94, y * 0.92) for x, y in contour]
    p(N, prisme(petit[::-1], -2.3, 1.45, "z", 0.2))
    p(C, prisme(contour[::-1], -1.55, 0.95, "z", 0.38))
    # Dessus : trois plaques de blindage séparées par des rainures noires.
    p(C, prisme([(-5.6, 5.6), (-5.6, -4.3), (5.6, -4.3), (5.6, 5.6)], 0.9, 1.75, "z", 0.22))
    aile = [(6.1, 5.45), (6.1, -3.95), (9.0, -3.3), (10.45, -0.5), (9.35, 3.9), (6.6, 5.45)]
    deux(p, C, prisme(aile, 0.9, 1.6, "z", 0.2))
    deux(p, O, prisme([(8.7, 4.25), (10.0, -0.1), (10.3, 0.1), (9.2, 4.0)], 1.45, 1.72, "z", 0.04))
    # Poignées : caoutchouc nervuré sous une coque vissée.
    poignee = [(7.4, -1.2), (11.3, 0.2), (12.9, -4.2), (12.7, -9.4), (11.3, -11.0), (9.4, -10.4), (8.3, -7.2)]
    deux(p, K, prisme(poignee, -2.9, 0.35, "z", 0.65))
    deux(p, C, prisme([(8.6, -2.4), (11.0, -1.7), (12.0, -4.6), (11.9, -8.6), (11.0, -9.8), (9.9, -9.3), (9.0, -6.6)], 0.2, 0.85, "z", 0.22))
    deux(p, N, *[bloc(8.4 + 0.16 * k, 13.05 - 0.05 * k, -4.6 - k, -4.2 - k, -3.05, -0.3, 0.12) for k in range(5)])
    deux(p, O, prisme([(9.75, -8.2), (11.35, -8.2), (11.25, -9.0), (10.05, -9.0)], 0.8, 0.98, "z", 0.03))
    deux(p, S, *boulons([(10.3, -3.0, 0.8), (10.6, -7.3, 0.8)], 0.24, "z"))
    # Écran encastré : cadre épais, coins orange.
    x, y = 4.5, 2.35
    p(N, bloc(-x - 0.35, x + 0.35, ECRAN[1] - y - 0.35, ECRAN[1] + y + 0.35, 1.5, 2.02, 0.05))
    for s in (-1, 1):
        p(C, bloc(*sorted((s * (x - 0.1), s * (x + 0.6))), ECRAN[1] - y - 0.55, ECRAN[1] + y + 0.55, 1.6, 2.6, 0.16),
          bloc(-x - 0.55, x + 0.55, *sorted((ECRAN[1] + s * (y - 0.1), ECRAN[1] + s * (y + 0.55))), 1.6, 2.6, 0.16))
        for t in (-1, 1):
            p(O, bloc(*sorted((s * (x - 0.55), s * (x + 0.66))), *sorted((ECRAN[1] + t * (y + 0.02), ECRAN[1] + t * (y + 0.6))), 2.3, 2.7, 0.08))
            p(S, *boulons([(s * (x + 0.25), ECRAN[1] + t * 1.3, 2.55)], 0.15, "z"))
    # Berceau des manches : cuvette, anneau orange, vis.
    for s in (-1, 1):
        o = (s * MANCHE[0], MANCHE[1], 0)
        p(N, rond([(1.4, 2.7), (1.9, 2.7), (2.15, 2.45), (2.15, 2.0), (1.75, 1.7)], 28, "z", o))
        p(K, rond([(1.5, 1.9), (1.85, 1.75), (2.15, 1.15), (2.25, 0.5)], 24, "z", o))
        p.luit(D.couronne([(2.05, 2.1), (2.24, 2.14), (2.24, 2.3), (2.05, 2.36)], 28, "z", o))
        p(S, *boulons([(o[0] + 2.45 * math.cos(a), o[1] + 2.45 * math.sin(a), 1.85) for a in np.arange(4) * math.pi / 2 + math.pi / 4], 0.14, "z"))
    # Socle du gros bouton : plaque rayée, collerette et arceau de garde.
    p(H, prisme([(-3.0, -1.0), (-3.0, -4.15), (3.0, -4.15), (3.0, -1.0)], 1.6, 1.86, "z", 0.05))
    p(N, rond([(1.7, 1.75), (2.2, 1.75), (2.4, 1.6), (2.4, 1.3), (1.9, 1.25)], 28, "z", (BOUTON[0], BOUTON[1], 0)))
    for s in (-1, 1):
        p(S, cable([(s * 2.15, -3.9, 1.7), (s * 2.15, -3.7, 2.5), (s * 2.1, -2.75, 2.85), (s * 2.15, -1.8, 2.5), (s * 2.15, -1.6, 1.7)], 0.15, 8, 4))
    p(S, *boulons([(s * 2.7, y0, 1.82) for s in (-1, 1) for y0 in (-1.35, -3.8)], 0.15, "z"))
    # Interrupteurs à bascule et molettes, le long du bord avant.
    for i, x0 in enumerate((-3.3, -1.1, 1.1, 3.3)):
        p(N, bloc(x0 - 0.62, x0 + 0.62, 4.98, 5.72, 1.6, 2.12, 0.08))
        p(S, D.tourne(rond([(1.9, 0.1), (2.75, 0.16), (2.95, 0.12)], 10, "z", (x0, 5.35, 0)), 0.4 if i % 2 else -0.4, "x", (x0, 5.35, 2.0)))
    for s in (-1, 1):
        p(S, rond([(1.5, 0.78), (2.2, 0.78), (2.35, 0.66), (2.35, 0.2)], 14, "z", (s * 7.6, 4.15, 0)))
        p(O, bloc(s * 7.6 - 0.07, s * 7.6 + 0.07, 4.2, 4.85, 2.3, 2.42, 0))
    # Nez : bloc d'antenne, ailettes de refroidissement, pare-chocs rayé.
    p(N, bloc(-2.3, 2.3, 5.2, 7.3, -1.3, 1.2, 0.2))
    p(C, prisme([(-1.6, 5.4), (1.6, 5.4), (1.2, 7.9), (-1.2, 7.9)][::-1], 0.6, 1.5, "z", 0.16))
    p(S, rond([(7.0, 0.95), (8.1, 0.95), (8.3, 0.75), (8.3, 0.42)], 18, "y", (0, 0, ANTENNE[2])))
    p(O, rond([(7.45, 0.98), (7.5, 1.06), (7.75, 1.06), (7.8, 0.98)], 18, "y", (0, 0, ANTENNE[2])))
    deux(p, H, prisme([(3.0, 5.7), (6.3, 5.7), (9.4, 4.2), (9.7, 4.75), (6.5, 6.35), (3.0, 6.35)][::-1], -1.2, 0.55, "z", 0.08))
    deux(p, N, *[bloc(2.55, 2.85, 5.4, 6.9, -1.1 + 0.55 * k, -0.85 + 0.55 * k, 0.04) for k in range(4)])
    # Dos : batterie, évents ; flancs : filets de lumière et anneaux de sangle.
    p(N, bloc(-5.2, 5.2, -3.6, 4.2, -3.3, -2.0, 0.25), *[bloc(-4.2, 4.2, -2.6 + 1.1 * k, -2.05 + 1.1 * k, -3.5, -3.2, 0.05) for k in range(5)])
    p(O, bloc(-5.35, 5.35, -0.2, 0.5, -3.1, -2.3, 0.06))
    for s in (-1, 1):
        p.luit(cable([(s * 6.9, 6.02, -0.35), (s * 10.02, 4.3, -0.35), (s * 11.28, -0.5, -0.35)], 0.13, 6, 1))
        p(S, D.couronne([(-0.12, 0.35), (0.12, 0.35), (0.12, 0.62), (-0.12, 0.62)], 14, "z", (s * 11.6, 1.5, -0.4)))
        p.luit(*[bloc(*sorted((s * 5.75, s * 5.98)), 0.4 + 0.62 * k, 0.78 + 0.62 * k, 1.3, 1.58, 0) for k in range(4)])
    return p


def manche():
    """Manche à balai : tige d'acier, tête crantée."""
    p = Piece()
    p(K, rond([(-0.3, 0.95), (0.0, 0.95), (0.35, 0.62), (0.6, 0.62), (0.85, 0.4)], 18))
    p(S, rond([(0.5, 0.3), (2.6, 0.3)], 12))
    p(N, rond([(2.3, 0.5), (2.6, 1.1), (3.15, 1.25), (3.45, 1.2), (3.5, 0.9), (3.38, 0.6)], 22))
    p(N, *[D.tourne(bloc(1.12, 1.34, -0.1, 0.1, 2.7, 3.35, 0.02), a) for a in np.arange(12) * math.pi / 6])
    p.luit(rond([(3.36, 0.62), (3.5, 0.55), (3.55, 0.3)], 18))
    return p


def bouton():
    p = Piece()
    p.luit(rond([(0, 1.12), (0.75, 1.12), (0.98, 0.98), (1.1, 0.7), (1.14, 0.3)], 28))
    return p


def antenne():
    """Tige télescopique, base en Y = 0."""
    p = Piece()
    p(S, rond([(0, 0.4), (4.2, 0.4), (4.3, 0.3), (8.2, 0.3), (8.3, 0.2), (12.2, 0.2)], 12, "y"))
    p(O, rond([(4.0, 0.42), (4.05, 0.5), (4.35, 0.5), (4.4, 0.42)], 12, "y"), rond([(8.05, 0.32), (8.1, 0.4), (8.35, 0.4), (8.4, 0.32)], 12, "y"))
    p(N, rond([(12.0, 0.2), (12.1, 0.46), (12.5, 0.46), (12.6, 0.3)], 14, "y"))
    p.luit(rond([(12.55, 0.28), (12.7, 0.42), (13.1, 0.46), (13.45, 0.34), (13.6, 0.1)], 16, "y"))
    return p


PIECES = (("Boitier", boitier), ("Manche", manche), ("Bouton", bouton), ("Antenne", antenne))
RANG = {"Boitier": (0, 0), "Manche": (30, 0), "Bouton": (45, 0), "Antenne": (60, 0)}  # place de chaque pièce dans le fichier


def construire():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pieces = []
    for nom, faire in PIECES:
        p = faire()
        if p.corps:
            pieces.append((f"{nom}_Corps", nom, D.maille(f"{nom}_Corps", [m for _, m in p.corps], [c for c, _ in p.corps])))
        if p.lumiere:
            pieces.append((f"{nom}_Lumiere", nom, D.maille(f"{nom}_Lumiere", p.lumiere)))
    return pieces


def exporter(pieces):
    rbx = lambda a: ", ".join(f"{q:.4f}" for q in (a[0], a[2], -a[1]))
    lignes = []
    for nom, segment, ob in pieces:
        ob.data.transform(Matrix.Scale(ECHELLE, 4))
        o = np.array((*RANG[segment], 0.0)) * ECHELLE
        v = np.array([x.co[:] for x in ob.data.vertices])
        c, t = A.milieu(v), np.ptp(v, 0)
        ob.location = Vector(c + o)
        ob.data.transform(Matrix.Translation(-Vector(c)))
        lignes.append(f'\t\t{{ Nom = "{nom}", Segment = "{segment}", Triangles = {len(ob.data.polygons)}, Centre = Vector3.new({rbx(c)}), '
                      f'Taille = Vector3.new({rbx((t[0], -t[1], t[2]))}), Envoi = Vector3.new({rbx(c + o)}) }},')
    os.makedirs(os.path.dirname(FICHE), exist_ok=True)
    place = lambda p: f"Vector3.new({rbx(np.array(p) * ECHELLE)})"
    with open(FICHE, "w", encoding="utf-8") as f:
        f.write("--!strict\n-- Écrit par tools/modeles/telecommande.py : ne pas modifier à la main.\n"
                "-- Centre et Taille : dans le repère de la pièce. Envoi : place dans le fichier GLB. Manche (à droite), Bouton, Antenne (sortie)\n"
                "-- et Ecran : places sur le boîtier. Course : ce que l'antenne rentre.\nreturn {\n"
                f"\tManche = {place(MANCHE)},\n\tBouton = {place(BOUTON)},\n\tAntenne = {place(ANTENNE)},\n"
                f"\tEcran = {{ Place = {place(ECRAN)}, Taille = Vector2.new(0.9, 0.47) }},\n\tCourse = 0.95,\n\tPieces = {{\n"
                + "\n".join(lignes) + "\n\t},\n}\n")
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_apply=True, export_materials="NONE", export_animations=False)


def texturer(pieces):
    obs = [o for n, _, o in pieces if n.endswith("Corps")]
    P.deplier(obs)
    r = P.releves(obs, 0.9, 0.08, True)
    P.enregistrer(D.peindre(r, [o.name for o in obs]), "Telecommande_Tout", os.path.join(ROOT, "assets", "textures"))


def image(pieces, chemin, textures):
    """Télécommande montée, vue de dessus en biais."""
    k = ECHELLE if textures else 1
    def mat(c, rough=.5, met=0., emit=0.):
        m = bpy.data.materials.new("m"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = met
        b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = emit
        return m
    mats = [mat(tuple(P.BLANC)), mat((.05, .055, .07), .4, .5), mat(tuple(P.ORANGE)), mat((.35, .09, .01)), mat((.3, .3, .32), .35, .9), mat((.02, .02, .02))]
    if textures:
        nt = mats[0].node_tree; b = nt.nodes["Principled BSDF"]
        for genre, prise in (("Couleur", "Base Color"), ("Rugosite", "Roughness"), ("Metal", "Metallic"), ("Relief", None)):
            q = nt.nodes.new("ShaderNodeTexImage"); q.image = bpy.data.images.load(os.path.join(ROOT, "assets", "textures", f"Telecommande_Tout_{genre}.png"))
            if genre != "Couleur": q.image.colorspace_settings.name = "Non-Color"
            if prise: nt.links.new(q.outputs[0], b.inputs[prise])
            else:
                nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(q.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    lum = mat((1, .25, .03), emit=2.5)
    s = bpy.context.scene
    places = {"Boitier": [(0, 0, 0)], "Manche": [MANCHE, (-MANCHE[0], *MANCHE[1:])], "Bouton": [BOUTON], "Antenne": [ANTENNE]}
    for nom, segment, ob in pieces:
        dec = Vector(ob.location) - Vector((*RANG[segment], 0)) * k if textures else Vector()
        ob.data.materials.clear()
        for m in ([lum] if nom.endswith("Lumiere") else mats[:1] if textures else mats): ob.data.materials.append(m)
        if not textures and not nom.endswith("Lumiere"):
            cl = np.empty(len(ob.data.polygons), np.float32); ob.data.attributes["classe"].data.foreach_get("value", cl)
            ob.data.polygons.foreach_set("material_index", np.round(cl).astype(np.int32))
        for i, pl in enumerate(places[segment]):
            q = ob if i == 0 else ob.copy()
            if i: s.collection.objects.link(q)
            q.location = Vector(pl) * k + dec
    me = bpy.data.meshes.new("e"); x, y = 4.5 * k, 2.35 * k
    me.from_pydata([(-x, -y, 0), (x, -y, 0), (x, y, 0), (-x, y, 0)], [], [[0, 1, 2, 3]]); me.materials.append(mat((.05, .012, .002), .2, 0, 1.5))
    e = bpy.data.objects.new("e", me); e.location = Vector(ECRAN) * k; s.collection.objects.link(e)
    s.render.engine = "CYCLES"; s.cycles.samples = 20; s.cycles.use_denoising = True; s.cycles.max_bounces = 3
    s.render.resolution_x, s.render.resolution_y = 1100, 800
    s.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.3, .34, .42, 1)
    for en, rot in ((3.0, (.75, .1, .5)), (1.4, (1.1, 0, -1.6))):
        q = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); q.data.energy = en; q.rotation_euler = rot; s.collection.objects.link(q)
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c")); s.collection.objects.link(c); s.camera = c; c.data.angle = math.radians(32); c.data.clip_start = 0.01
    c.location = Vector((14, -40, 38)) * k; c.rotation_euler = (Vector((0, 1.5, 0)) * k - c.location).to_track_quat("-Z", "Y").to_euler()
    s.render.filepath = os.path.abspath(chemin)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    pieces = construire()
    for nom, _, ob in pieces:
        print(f"  {nom} : {len(ob.data.polygons)} triangles, taille {np.ptp(np.array([v.co[:] for v in ob.data.vertices]), 0).round(2)}")
    if "--formes" in sys.argv:
        image(pieces, sys.argv[sys.argv.index("--formes") + 1], False)
    else:
        texturer(pieces)
        exporter(pieces)
        if "--apercu" in sys.argv:
            image(pieces, sys.argv[sys.argv.index("--apercu") + 1], True)
