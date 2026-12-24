"""Aperçu du robot animé par le vrai code Luau, sans Roblox.
  lune run dev/tests/demarche.test.luau poses.json
  python3 tools/modeles/apercu.py poses.json dossier [--images 20,80] [--vue persp|cote|dessus|face] [--res 700]
  python3 tools/modeles/apercu.py poses.json dossier --images 0 --schema     vu de dessus, une image détourée par partie (tools/interface.py)
Écrit dossier/<vue>_<image>.png (toutes les images sans --images). Une image peut porter une arme
(Arme = {Nom, Place}) ou un second robot, comme une épave tenue (Autre = {Corps, Tete...})."""
import argparse, json, math, os, re
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox -> Blender
VUES = {"persp": (0.9, 1.1, 0.55), "cote": (1, 0, 0.08), "dessus": (0, -0.01, 1), "dos": (0.25, -1, 0.35), "face": (0, 1, 0.1), "arriere": (-0.8, -1.2, 0.6)}

a = argparse.ArgumentParser()
for x in ("poses", "dossier"): a.add_argument(x)
a.add_argument("--images"); a.add_argument("--vue", default="persp"); a.add_argument("--res", type=int, default=700)
a.add_argument("--qualite", type=int, default=16); a.add_argument("--cadre", type=float, default=17); a.add_argument("--part", default="0/1"); a.add_argument("--schema", action="store_true")
a.add_argument("--modifs", default="", help="pièces de Modifs.glb à monter : Marteau:1,Scie:2,Obusier,Epaule,Poste")
a.add_argument("--chassis", default="", help="Scorpion ou Crabe, au lieu de l'arachnide ; Crabe:1 : carapace fermée")
a.add_argument("--vitre", type=int, default=100, help="ce qui reste de la vitre du poste, en pour cent (avec Vitre dans --modifs)")
a.add_argument("--teintes", default="", help="couleurs du garage, 0 à 255 : Coque=40/92/196,Noyau=38/52/96,Lumiere=40/215/255 ; métallisée : Coque=255/186/58/m")
a = a.parse_args()
TEINTES = {c: [(int(v) / 255) ** 2.2 if v != "m" else 1 for v in t.split("/")] for c, t in (x.split("=") for x in a.teintes.split(",") if x)}

def mat(nom, c, rough=.45, metal=0., emit=0.):
    m = bpy.data.materials.new(nom); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = emit
    return m

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models/Arachnide.glb"))
M = {"Coque": mat("c", (.30, .32, .355)), "Noyau": mat("n", (.035, .038, .05), .4, .6), "Accent": mat("a", (1, .19, .01), .5, 0, 1.6)}
if "Lumiere" in TEINTES: M["Accent"] = mat("a", TEINTES["Lumiere"], .5, 0, 1.6)
def texture(jeu, teinte=None):
    base = os.path.join(ROOT, "assets", "textures", (jeu.replace("/", "_") if "/" in jeu else f"Arachnide_{jeu}") + "_")
    if not os.path.exists(base + "Couleur.png"): return None
    m = mat(jeu, (1, 1, 1)); nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    for genre, prise in (("Couleur", "Base Color"), ("Rugosite", "Roughness"), ("Metal", "Metallic"), ("Relief", None)):
        jeuDe = "Chrome_" if teinte and len(teinte) > 3 and genre != "Relief" else "Nue_" if teinte and genre == "Couleur" else ""
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(base + jeuDe + genre + ".png")
        if genre != "Couleur": n.image.colorspace_settings.name = "Non-Color"
        if teinte and genre == "Couleur":
            x = nt.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = 1
            nt.links.new(n.outputs[0], x.inputs[6]); x.inputs[7].default_value = (*teinte[:3], 1); nt.links.new(x.outputs[2], b.inputs[prise])
        elif prise: nt.links.new(n.outputs[0], b.inputs[prise])
        else:
            nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(n.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m
T = {(j, z): texture(j, TEINTES.get(z)) for j in ("Tronc", "Pattes") for z in ("Coque", "Noyau")}
def couleur(n): return "Accent" if n.endswith("Lumiere") else "Coque" if n.endswith("Coque") else "Noyau"
fiche = {}
for l in open(os.path.join(ROOT, "src/shared/Robots/ArachnideFiche.luau"), encoding="utf-8"):
    m = re.search(r'Nom = "(\w+)", Segment = "(\w+)".*?Centre = Vector3.new\(([^)]*)\)', l)
    if m: fiche[m[1]] = (m[2], Vector([float(x) for x in m[3].split(",")]))
src = {n: bpy.data.objects[n].data for n in fiche}
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
s = bpy.context.scene
def lien(n, data):
    o = bpy.data.objects.new(n, data); s.collection.objects.link(o); return o
montes = []  # (objet, chemin, décalage)
for n, (seg, c) in fiche.items():
    src[n].materials.clear(); src[n].materials.append((None if n.endswith('Lumiere') else T['Pattes' if seg[-1] in 'DG' else 'Tronc', 'Coque' if n.endswith('Coque') else 'Noyau']) or M[couleur(n)])
    for q in ([None] if seg[-1] not in "DG" else [i for i in range(8)]):
        montes.append((n, seg, q, c))
images = json.load(open(a.poses))
objs = []
for n, seg, q, c in montes:
    if q is not None and images[0]["Pattes"][q]["Cote"] != seg[-1]: continue
    loc = B @ Matrix.Translation(c) @ B.inverted()
    if seg == "Tete":  # tête réduite comme dans le jeu (Arachnide.EchelleTete)
        k = float(re.search(r"ECHELLE_TETE = ([\d.]+)", open(os.path.join(ROOT, "src/shared/Robots/Arachnide.luau")).read())[1])
        cou = Matrix.Translation((0, 0, 5.775)); loc = cou @ Matrix.Scale(k, 4) @ cou.inverted() @ loc
    if seg[:-1] == "Pince": loc = Matrix.Scale(float(re.search(r"EchellePince = ([\d.]+)", open(os.path.join(ROOT, "src/shared/Robots/Arachnide.luau")).read())[1]), 4) @ loc
    objs.append((lien(n, src[n]), seg, q, loc))
# armes : couleurs simples
armes = []
if any("Arme" in im for im in images):
    avant = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models/Armes.glb"))
    neufs = [o for o in bpy.data.objects if o not in avant]
    envoi = dict(re.findall(r'Nom = "(\w+)".*?Envoi = Vector3.new\(([^)]*)\)', open(os.path.join(ROOT, "src/shared/Robots/ArmesFiche.luau"), encoding="utf-8").read()))
    centre = dict(re.findall(r'Nom = "(\w+)".*?Centre = Vector3.new\(([^)]*)\)', open(os.path.join(ROOT, "src/shared/Robots/ArmesFiche.luau"), encoding="utf-8").read()))
    for n, e in envoi.items():
        d = bpy.data.objects[n].data; d.materials.clear(); d.materials.append(M[couleur(n)])
        c = Vector([float(x) for x in centre[n].split(",")])
        armes.append((lien("arme", d), n.split("_")[0], B @ Matrix.Translation(c) @ B.inverted()))
    for o in neufs: bpy.data.objects.remove(o)
# modifications : mêmes places que dans RobotPieces
SUR = {"Obusier": "Canon", "Mitrailleur": "Canon", "Cryo": "Canon", "Verins": "Tibia", "Epaule": "Cuisse", "Pointes": "Cuisse", "Marteau": "Pince", "Scie": "Pince", "Foreuse": "Pince", "Poing": "Pince", "Fourche": "Pince",
       "BossCrane": "Tete", "BossEpaule": "Cuisse", "BossTibia": "Tibia", "BossGriffe": "Pince"}
def verre(c, alpha):  # la vitre : comme dans RobotPieces, une matière lisse à moitié transparente
    m = mat("verre", c, .08); m.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = alpha; return m
VERRE = {"Vitre_Verre": verre((.45, .62, .72), .3), "Vitre_Fissures": verre((.95, .98, 1), .85), "Vitre_Casse": verre((.95, .98, 1), .85), "Vitre_Eclats": verre((.6, .75, .82), .6)}
for fichier in ("Modifs", "Boss") if a.modifs else ():
    choix = dict((x.split(":") + [""])[:2] for x in a.modifs.split(",") if x.startswith("Boss") == (fichier == "Boss"))
    if not choix: continue
    avant = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, f"assets/models/{fichier}.glb"))
    neufs = {o.name: o for o in bpy.data.objects if o not in avant}
    texte = open(os.path.join(ROOT, f"src/shared/Robots/{fichier}Fiche.luau"), encoding="utf-8").read()
    axes = {n: Vector([float(x) for x in v.split(",")]) for n, v in re.findall(r"(\w+) = Vector3.new\(([^)]*)\),\n", texte[:texte.index("Pieces")])}
    mm = texture(f"{fichier}/Tout", TEINTES.get("Coque") if fichier == "Modifs" else None) or M["Coque"]
    for n, seg, c in re.findall(r'Nom = "(\w+)", Segment = "(\w+)".*?Centre = Vector3.new\(([^)]*)\)', texte):
        base = next((k for k in sorted(choix, key=len, reverse=True) if seg.startswith(k)), None)
        if not base: continue
        if base == "Vitre" and n not in ["Vitre_Corps"] + (["Vitre_Eclats"] if a.vitre <= 0 else ["Vitre_Verre"] + ["Vitre_Fissures"] * (a.vitre < 75) + ["Vitre_Casse"] * (a.vitre < 40)): continue
        sur = SUR.get(base, "Corps"); d = neufs[n].data; d.materials.clear(); d.materials.append(M["Accent"] if n.endswith("Lumiere") else VERRE[n] if n in VERRE else mm)
        pattes = [int(choix[base]) - 1] if choix[base] else range(8) if sur in ("Cuisse", "Tibia") or base == "BossGriffe" else [None]
        for q in pattes:
            for cote in (1, -1) if seg == "PosteManche" else (1,):
                axe = axes.get(seg, Vector()) * 1; axe = Vector((axe.x * cote, axe.y, axe.z))
                objs.append((lien(n, d), sur + ("D" if q is not None else ""), q, B @ Matrix.Translation(axe + Vector([float(x) for x in c.split(",")])) @ B.inverted()))
        if sur == "Pince" and fichier == "Modifs":  # l'outil remplace les mâchoires
            for o in [o for o, s2, q, _ in objs if q == pattes[0] and re.search("_Pince_(Int|Ext)", o.name)]:
                objs = [x for x in objs if x[0] is not o]; bpy.data.objects.remove(o)
    for o in neufs.values(): bpy.data.objects.remove(o)
# châssis : mêmes places que dans RobotPieces (Modifs.PiecesChassis)
if a.chassis:
    nom, ferme = (a.chassis.split(":") + ["0"])[:2]; ferme = float(ferme)
    avant = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models/Chassis.glb"))
    neufs = {o.name: o for o in bpy.data.objects if o not in avant}
    texte = open(os.path.join(ROOT, "src/shared/Robots/ChassisFiche.luau"), encoding="utf-8").read()
    axes = {n: Vector([float(x) for x in v.split(",")]) for n, v in re.findall(r"(\w+) = Vector3.new\(([^)]*)\),\n", texte[:texte.index("Pieces")])}
    for o in [o for o, s2, q, _ in objs if re.search("^(Tete_Coque|Tete_Phares|Tete_Lumiere|._Cuisse_Coque|._Tibia_Coque|._Tibia_Lumiere)", o.name) or (q is not None and q < 2 and "_Pince_" in o.name)]:
        objs = [x for x in objs if x[0] is not o]; bpy.data.objects.remove(o)
    mm = texture("Chassis/Tout", TEINTES.get("Coque")) or M["Coque"]
    for n, seg, c in re.findall(r'Nom = "(\w+)", Segment = "(\w+)".*?Centre = Vector3.new\(([^)]*)\)', texte):
        if not seg.startswith(nom): continue
        genre = seg[len(nom):]; sur = {"Tete": "Tete", "Cuisse": "Cuisse", "Tibia": "Tibia", "Gant": "Pince", "Ext": "Pince", "Int": "Pince"}.get(genre, "Corps")
        d = neufs[n].data; d.materials.clear(); d.materials.append(M["Accent"] if n.endswith("Lumiere") else mm)
        centre = B @ Matrix.Translation(Vector([float(x) for x in c.split(",")])) @ B.inverted()
        places = [Matrix()]
        if genre == "Queue": places = [B @ Matrix.Translation(Vector((s2 * axes["Queue"].x, axes["Queue"].y, axes["Queue"].z))) @ B.inverted() @ Matrix.Rotation(s2 * .24, 4, "Y") for s2 in (1, -1)]
        if genre == "Volet":
            places = []
            for k, deg in enumerate((0, 47, 94, 137)):
                for s2 in (1, -1) if deg else (1,):
                    v = axes[f"Volet{k}"]
                    places.append(B @ Matrix.Translation(Vector((s2 * v.x, v.y, v.z))) @ B.inverted() @ Matrix.Rotation(-s2 * math.radians(deg), 4, "Z") @ Matrix.Rotation(ferme * (1.45 if deg < 90 else 1.25), 4, "X"))
        for q in range(8) if sur in ("Cuisse", "Tibia") else (0, 1) if sur == "Pince" else (None,):
            for pl in places: objs.append((lien(n, d), sur + ("D" if q is not None else ""), q, pl @ centre))
    for o in neufs.values(): bpy.data.objects.remove(o)
# turbos et voyants du canon : mêmes places que dans RobotPieces
import bmesh
for noms, seg, axe, places, taille in (
    [(n, "Corps", a, [(x, 4.6 + y, 0) for x in (-3.05, 3.05)], (d / 2, h)) for n, a, y, h, d in
        (("Noyau", 0, .6, 0, .95), ("Coque", 1, 0, 1.2, 1), ("Accent", 1, .3, .16, 1.06), ("Noyau", 1, -.7, .25, .7), ("Noyau", 1, -.92, .25, .95), ("Voyant", 1, -1.03, .06, .7))]
    + [("Voyant", "Canon", 2, [(0, 0, -.957 - n * .119) for n in range(1, 6)], (.131, .066))]
    + [("Coque", "Bras", 3, [(x * .27, 0, 0) for x in (-1, 1)], (.14, .14))]):
    if "Voyant" not in M: M["Voyant"] = mat("v", (1, .19, .01), .5, 0, 3)
    for p in places:
        me = bpy.data.meshes.new(noms); bm = bmesh.new()
        if axe: bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=taille[0], radius2=taille[0], depth=taille[1])
        else: bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=taille[0])
        bm.to_mesh(me); bm.free(); me.materials.append(M[noms])
        objs.append((lien(noms, me), seg, None, Matrix.Translation((p[0], -p[2], p[1])) @ (Matrix() if axe < 2 else Matrix.Rotation(math.pi / 2, 4, "X" if axe == 2 else "Y"))))
rails = []
for x, l, h, n in ((.24, .1, .16, "Noyau"), (.3, .03, .05, "Accent")):
    for c in (-1, 1):
        me = bpy.data.meshes.new("rail"); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bm.to_mesh(me); bm.free(); me.materials.append(M[n])
        rails.append((lien("rail", me), c * x, l, h))
autres = [(lien(o.name, o.data), seg, q, loc) for o, seg, q, loc in objs] if any("Autre" in im for im in images) else []
# pilote : blocs de la taille d'un personnage ordinaire (dev/tests/pilote.test.luau ajoute sa pose)
pilote = {}
if any("Pilote" in im for im in images):
    peau, haut, bas = mat("peau", (.8, .55, .38), .6), mat("haut", (.05, .25, .75), .7), mat("bas", (.03, .05, .1), .7)
    for nom, taille, m in [("LowerTorso", (2, .4, 1), bas), ("UpperTorso", (2, 1.6, 1), haut), ("Head", (1.2, 1.2, 1.2), peau), ("Torso", (2, 2, 1), haut)] + [
        (c + n, t, m) for c in ("Left", "Right") for n, t, m in (("UpperArm", (1, 1.17, 1), haut), ("LowerArm", (1, 1.05, 1), peau), ("Hand", (1, .3, 1), peau),
            ("UpperLeg", (1, 1.22, 1), bas), ("LowerLeg", (1, 1.19, 1), bas), ("Foot", (1, .3, 1), peau), (" Arm", (1, 2, 1), peau), (" Leg", (1, 2, 1), bas))]:
        me = bpy.data.meshes.new(nom); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, verts=bm.verts, vec=(taille[0] * .98, taille[2] * .98, taille[1])); bm.to_mesh(me); bm.free(); me.materials.append(m)
        pilote[nom] = lien(nom, me)
def cf(v): return B @ Matrix(((v[3], v[4], v[5], v[0]), (v[6], v[7], v[8], v[1]), (v[9], v[10], v[11], v[2]), (0, 0, 0, 1))) @ B.inverted()

# sol : même relief que le test
g = bpy.data.meshes.new("sol"); f = lambda y: max(0, min(2.2, (y - 22) * .28))
ys = [-60, 0, 22, 22 + 2.2 / .28, 90]
g.from_pydata([(x, y, f(y)) for y in ys for x in (-60, 60)], [], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(4)])
gm = mat("sol", (.2, .23, .28), .9); nt = gm.node_tree; ch = nt.nodes.new("ShaderNodeTexChecker"); ch.inputs["Scale"].default_value = .25
ch.inputs["Color1"].default_value = (.17, .19, .23, 1); ch.inputs["Color2"].default_value = (.23, .26, .31, 1)
tc = nt.nodes.new("ShaderNodeTexCoord"); nt.links.new(tc.outputs["Object"], ch.inputs["Vector"]); nt.links.new(ch.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
g.materials.append(gm); sol = lien("sol", g)

s.render.engine = "CYCLES"; s.cycles.samples = a.qualite; s.cycles.use_denoising = True; s.cycles.max_bounces = 3
s.render.threads_mode = "AUTO"; s.render.use_persistent_data = True
s.render.resolution_x = a.res; s.render.resolution_y = int(a.res * .8); s.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .6, .75, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
l = lien("l", bpy.data.lights.new("l", "SUN")); l.data.energy = 3; l.data.angle = .1; l.rotation_euler = (.6, .35, .4)
cam = lien("cam", bpy.data.cameras.new("cam")); s.camera = cam; cam.data.type = "ORTHO"; cam.data.ortho_scale = a.cadre; cam.data.clip_end = 400
os.makedirs(a.dossier, exist_ok=True)
nums = [int(x) for x in a.images.split(",")] if a.images else list(range(len(images)))
k, n = map(int, a.part.split("/"))
for i in nums[k::n]:
    im = images[i]
    for pieces, r in ((objs, im), (autres, im.get("Autre", {}))):
        for o, seg, q, loc in pieces:
            if q is None and seg not in r or q is not None and ("Pattes" not in r or r["Pattes"][q].get("Absente")): o.hide_render = True; continue
            o.hide_render = False
            rep = cf(r[seg] if q is None else r["Pattes"][q][seg[:-1]])
            m = q is not None and seg[:-1] == "Pince" and r["Pattes"][q].get("Machoires")
            if m: rep = rep @ cf(m[1 if "Ext" in o.name else 0])
            o.matrix_world = rep @ loc
    for nom, o in pilote.items():
        o.hide_render = nom not in im.get("Pilote", {})
        if not o.hide_render: o.matrix_world = cf(im["Pilote"][nom])
    for o, nom, loc in armes:
        o.hide_render = im.get("Arme", {}).get("Nom") != nom
        if not o.hide_render: o.matrix_world = cf(im["Arme"]["Place"]) @ loc
    for o, x, l, h in rails:
        long = .3 + im.get("Sortie", 0); o.hide_render = "Bras" not in im
        if "Bras" in im: o.matrix_world = cf(im["Bras"]) @ Matrix.Translation((x, .15 - long / 2, 0)) @ Matrix.Diagonal((l, long, h, 1))
    r = im["Racine"]; cible = Vector((r[0], -r[2], r[1] + 1.6)); v = Vector(VUES.get(a.vue, (1, 0, 0))).normalized()
    cam.location = cible + v * 80; cam.rotation_euler = (-v).to_track_quat("-Z", "Y").to_euler()
    if a.schema:  # Corps, Tete (avec le canon) et Patte1 à Patte8, chacun seul sur fond transparent
        cible = Vector((r[0], -r[2], 0)); cam.location = cible + Vector((0, 0, 80)); cam.rotation_euler = (0, 0, 0)
        sol.hide_render = True; s.render.film_transparent = True; s.render.resolution_y = int(a.res * 1.125); cam.data.sensor_fit = "HORIZONTAL"
        for o, *_ in rails: o.hide_render = True
        for partie in ["Corps", "Tete"] + [f"Patte{q + 1}" for q in range(8)]:
            for o, seg, q, _ in objs:
                o.hide_render = partie != (f"Patte{q + 1}" if q is not None else "Corps" if seg == "Corps" else "Tete")
            s.render.filepath = os.path.abspath(os.path.join(a.dossier, partie + ".png")); bpy.ops.render.render(write_still=True)
        break
    s.render.filepath = os.path.abspath(os.path.join(a.dossier, f"{a.vue}_{i:04}.png")); bpy.ops.render.render(write_still=True)
