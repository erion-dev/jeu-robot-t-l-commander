"""Image d'une carte sans Roblox : mêmes blocs, mêmes pièces, lumière approchée.
  lune run dev/tests/cartes.test.luau cartes.json
  python3 tools/modeles/apercu_carte.py cartes.json Arene image.png --de 0,9,56 --vers 0,6,0 [--angle 70] [--res 960] [--qualite 24]
Coordonnées Roblox, depuis le centre de la carte. `--contours` : montre les boîtes solides à la place des pièces."""
import argparse, json, math, os, re
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox -> Blender
STUDS = {"Pont": 16, "Blindage": 22, "Beton": 24, "Grille": 8, "Terre": 28, "Tole": 10}
p = argparse.ArgumentParser()
for x in ("cartes", "nom", "image"): p.add_argument(x)
p.add_argument("--de", required=True); p.add_argument("--vers", required=True); p.add_argument("--angle", type=float, default=70)
p.add_argument("--res", type=int, default=960); p.add_argument("--qualite", type=int, default=24); p.add_argument("--contours", action="store_true")
a = p.parse_args()
carte = json.load(open(a.cartes))[a.nom]
amb = carte["Ambiance"]
lin = lambda c: tuple((x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for x in c)

bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
def mat(nom, c, rough=.5, metal=0., emit=0.):
    m = bpy.data.materials.new(nom); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = emit
    return m
images = {}
def image(chemin, donnees):
    if chemin not in images:
        images[chemin] = bpy.data.images.load(chemin)
        if donnees: images[chemin].colorspace_settings.name = "Non-Color"
    return images[chemin]
mats = {}
def texture(base, teinte, studs=None):
    """Jeu de textures teinté ; `studs` : se répète, projeté sur les six faces."""
    cle = (base, tuple(round(x, 3) for x in teinte), studs)
    if cle in mats: return mats[cle]
    m = mat(base, (1, 1, 1)); nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    if studs:
        co = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / studs,) * 3
        nt.links.new(co.outputs["Object"], mp.inputs[0])
    for genre, prise in (("Couleur", "Base Color"), ("Rugosite", "Roughness"), ("Metal", "Metallic"), ("Relief", None)):
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = image(f"{base}_{genre}.png", genre != "Couleur")
        if studs:
            n.projection = "BOX"; nt.links.new(mp.outputs[0], n.inputs[0])
        if genre == "Couleur":
            x = nt.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = 1
            x.inputs[7].default_value = (*lin(teinte), 1); nt.links.new(n.outputs[0], x.inputs[6]); nt.links.new(x.outputs[2], b.inputs[prise])
            nt.links.new(x.outputs[2], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = sum(lin(amb["Ambiant"])) / 3 * .9  # lumière ambiante
        elif prise: nt.links.new(n.outputs[0], b.inputs[prise])
        elif not studs:
            nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(n.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
    mats[cle] = m
    return m
def neon(c, force=1.6):
    cle = ("neon", tuple(round(x, 3) for x in c))
    if cle not in mats: mats[cle] = mat("neon", lin(c), .5, 0, force)
    return mats[cle]
T = os.path.join(ROOT, "assets", "textures"); M = os.path.join(ROOT, "assets", "matieres")

def lire(glb, fiche, prefixe=""):
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models", glb))
    r = {}
    for l in open(os.path.join(ROOT, fiche), encoding="utf-8"):
        m = re.search(r'Nom = "(\w+)", Segment = "(\w+)".*?Centre = Vector3.new\(([^)]*)\)', l)
        if m: r.setdefault(m[2], []).append((m[1], bpy.data.objects[m[1]].data, Vector([float(x) for x in m[3].split(",")])))
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    return r
decor = lire("Decor.glb", "src/shared/Cartes/DecorFiche.luau")
robot = lire("Arachnide.glb", "src/shared/Robots/ArachnideFiche.luau")
txt = open(os.path.join(ROOT, "src/shared/Robots/Arachnide.luau")).read()
K_TETE, K_PINCE = float(re.search(r"ECHELLE_TETE = ([\d.]+)", txt)[1]), float(re.search(r"EchellePince = ([\d.]+)", txt)[1])
def cf(v): return B @ Matrix(((v[3], v[4], v[5], v[0]), (v[6], v[7], v[8], v[1]), (v[9], v[10], v[11], v[2]), (0, 0, 0, 1))) @ B.inverted()
def pose(data, m, matiere):
    o = bpy.data.objects.new("o", data); s.collection.objects.link(o); o.matrix_world = m
    if not data.materials: data.materials.append(None)
    o.material_slots[0].link = "OBJECT"; o.material_slots[0].material = matiere
    return o
formes = {}
def forme(genre, t):
    cle = (genre, tuple(round(x, 3) for x in t))
    if cle not in formes:
        me = bpy.data.meshes.new("b"); x, z, y = (q / 2 for q in t)
        if genre == "Cylindre":
            n = 48; v = [(x * math.cos(2 * math.pi * i / n), x * math.sin(2 * math.pi * i / n), k) for k in (-z, z) for i in range(n)]
            f = [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, (i + 1) % n + n, i + n] for i in range(n)]
        else:
            v = [(i * x, j * y, k * z) for k in (-1, 1) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            f = [[3, 2, 1, 0], [4, 5, 6, 7]] + [[i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4] for i in range(4)]
        me.from_pydata(v, [], f); formes[cle] = me
    return formes[cle]
for b in carte["Blocs"]:
    if b.get("Barriere") or (bool(b.get("Contour")) and not a.contours): continue
    m = neon(b["Teinte"]) if b["Matiere"] == "Neon" else texture(os.path.join(M, b["Matiere"]), b["Teinte"], STUDS[b["Matiere"]])
    pose(forme(b["Forme"], b["Taille"]), cf(b["Cadre"]), m)
ORANGE = (1, .478, .094)
if not a.contours:
    for q in carte["Pieces"]:
        k = Matrix.Diagonal((q["Taille"][0], q["Taille"][2], q["Taille"][1], 1))
        for nom, data, c in decor[q["Nom"]]:
            m = neon(q.get("Lueur") or ORANGE) if nom.endswith("Lumiere") else texture(os.path.join(T, "Decor_Tout"), q.get("Teinte") or (1, 1, 1))
            pose(data, cf(q["Cadre"]) @ k @ B @ Matrix.Translation(c) @ B.inverted(), m)
    for r in carte["Robots"]:
        for x in r["Segments"]:
            seg = x["Segment"]
            for nom, data, c in robot[seg]:
                loc = B @ Matrix.Translation(c) @ B.inverted()
                if seg == "Tete":
                    cou = Matrix.Translation((0, 0, 5.775)); loc = cou @ Matrix.Scale(K_TETE, 4) @ cou.inverted() @ loc
                if seg[:-1] == "Pince": loc = Matrix.Scale(K_PINCE, 4) @ loc
                jeu = "Arachnide_Pattes" if seg[-1] in "DG" else "Arachnide_Tronc"
                pose(data, cf(r["Cadre"]) @ Matrix.Scale(r["Echelle"], 4) @ cf(x["Cadre"]) @ loc, neon(ORANGE) if nom.endswith("Lumiere") else texture(os.path.join(T, jeu), (1, 1, 1)))

def lien(n, d):
    o = bpy.data.objects.new(n, d); s.collection.objects.link(o); return o
for l in carte["Lampes"]:
    d = bpy.data.lights.new("l", "SPOT" if l.get("Vers") else "POINT"); o = lien("l", d)
    o.location = (l["Place"][0], -l["Place"][2], l["Place"][1]); d.color = lin(l["Couleur"]); d.energy = l["Force"] * l["Portee"] ** 2 * (1.6 if l.get("Vers") else .9); d.shadow_soft_size = .6
    if l.get("Vers"):
        v = l["Vers"]; d.spot_size = math.radians(l.get("Angle") or 80); d.spot_blend = .6
        o.rotation_euler = (Vector((v[0], -v[2], v[1])) - o.location).to_track_quat("-Z", "Y").to_euler()
# Soleil (ou lune) et ciel : approchés d'après l'heure.
h = (amb["Heure"] - 12) / 24 * 2 * math.pi; la = math.radians(amb.get("Latitude", 0))
jour = math.cos(h) > .02
if not jour: h += math.pi
dir_ = Vector((-math.sin(h), math.cos(h) * math.sin(la), math.cos(h) * math.cos(la)))
haut = max(0, min(1, (dir_.z - .02) * 3)) if jour else 0
d = bpy.data.lights.new("soleil", "SUN"); o = lien("soleil", d); d.angle = .02
d.energy = amb["Force"] * (1.35 if jour else .12); d.color = (1, .55 + .4 * haut, .3 + .6 * haut) if jour else (.6, .72, 1)
o.rotation_euler = (-dir_).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; nt = w.node_tree; bg = nt.nodes["Background"]
deh = lin(amb["Dehors"]); air = lin(amb["Air"]["Couleur"])
tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); rp = nt.nodes.new("ShaderNodeValToRGB"); nt.links.new(tc.outputs["Generated"], sp.inputs[0]); nt.links.new(sp.outputs[2], rp.inputs[0])
rp.color_ramp.elements[0].color = (*air, 1); rp.color_ramp.elements[0].position = 0
zen = (.16, .3, .62) if jour and haut > .6 else (.25, .24, .38) if jour else (.012, .014, .03)
rp.color_ramp.elements[1].color = (*zen, 1); rp.color_ramp.elements[1].position = .55
lp = nt.nodes.new("ShaderNodeLightPath"); mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; nt.links.new(lp.outputs["Is Camera Ray"], mx.inputs[0])
mx.inputs[6].default_value = (*(x * 3.2 for x in deh), 1); nt.links.new(rp.outputs[0], mx.inputs[7]); nt.links.new(mx.outputs[2], bg.inputs[0])

s.render.engine = "CYCLES"; s.cycles.samples = a.qualite; s.cycles.use_denoising = True; s.cycles.max_bounces = 3; s.cycles.sample_clamp_indirect = 4
s.render.threads_mode = "FIXED"; s.render.threads = 2
s.render.resolution_x = a.res; s.render.resolution_y = a.res * 9 // 16
s.view_settings.view_transform = "AgX"; s.view_settings.look = "AgX - Punchy"; s.view_settings.exposure = .35 + amb["Exposition"]
cam = lien("cam", bpy.data.cameras.new("cam")); s.camera = cam; cam.data.angle = math.radians(a.angle) * 1.25; cam.data.clip_end = 2000
de, vers = ([float(x) for x in q.split(",")] for q in (a.de, a.vers))
cam.location = (de[0], -de[2], de[1]); cam.rotation_euler = (Vector((vers[0], -vers[2], vers[1])) - cam.location).to_track_quat("-Z", "Y").to_euler()
s.render.filepath = os.path.abspath(a.image); bpy.ops.render.render(write_still=True)
