"""Image d'une carte sans Roblox : mêmes blocs, mêmes pièces, lumière approchée.
  lune run dev/tests/cartes.test.luau cartes.json
  python3 tools/modeles/apercu_carte.py cartes.json Arene image.png --de 0,9,56 --vers 0,6,0 [--angle 70] [--res 960] [--qualite 24]
La cinématique, image par image (--images : numéros, ou --part i/n pour se partager le travail) :
  lune run dev/tests/film.test.luau film.json 12
  python3 tools/modeles/apercu_carte.py cartes.json Hangar dossier --film film.json --res 640 --qualite 8 [--images 10,60]
Coordonnées Roblox, depuis le centre de la carte. `--contours` : montre les boîtes solides à la place des pièces."""
import argparse, json, math, os, re
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox -> Blender
STUDS = {"Pont": 16, "Blindage": 22, "Beton": 24, "Grille": 8, "Terre": 28, "Tole": 10, "Sable": 26, "Papier": 12, "Moquette": 14, "Dalle": 16, "Glacier": 30, "Neige": 26, "Regolithe": 44, "Piste": 24, "Carreau": 18, "Faience": 10}
p = argparse.ArgumentParser()
for x in ("cartes", "nom", "image"): p.add_argument(x)
p.add_argument("--de", default="0,9,50"); p.add_argument("--vers", default="0,6,0"); p.add_argument("--film"); p.add_argument("--images"); p.add_argument("--part", default="0/1"); p.add_argument("--angle", type=float, default=70)
p.add_argument("--res", type=int, default=960); p.add_argument("--qualite", type=int, default=24); p.add_argument("--contours", action="store_true")
p.add_argument("--haut", action="store_true")  # avec le plafond du combat de boss
a = p.parse_args()
carte = json.load(open(a.cartes))[a.nom]
la = lambda x: x.get("Toit") in (None, "Haut" if a.haut else "Bas")
carte["Blocs"], carte["Lampes"] = [b for b in carte["Blocs"] if la(b)], [l for l in carte["Lampes"] if la(l)]
if a.haut and carte.get("Toits"): carte["Plafond"] = carte["Toits"]["Haut"]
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
        else:
            nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(n.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
            if studs:  # sans dépliage, le relief n'est juste que sur ce qui est couché : les sols
                nm.space = "OBJECT"; ge = nt.nodes.new("ShaderNodeNewGeometry"); po = nt.nodes.new("ShaderNodeSeparateXYZ"); ma = nt.nodes.new("ShaderNodeMath"); ma.operation = "GREATER_THAN"; ma.inputs[1].default_value = .8
                nt.links.new(ge.outputs["Normal"], po.inputs[0]); nt.links.new(po.outputs[2], ma.inputs[0])
                me = nt.nodes.new("ShaderNodeMix"); me.data_type = "VECTOR"; nt.links.new(ma.outputs[0], me.inputs[0]); nt.links.new(ge.outputs["Normal"], me.inputs[4]); nt.links.new(nm.outputs[0], me.inputs[5]); nt.links.new(me.outputs[1], b.inputs["Normal"])
    mats[cle] = m
    return m
def rangee(z): return max(0, min(4, int((56 - z) / 22.4)))  # rangées de lampes de la cinématique, de l'entrée vers le fond
neons = []  # (matière, force, rangée)
def neon(c, force=1.6, rang=None):
    cle = ("neon", tuple(round(x, 3) for x in c), rang)
    if cle not in mats:
        mats[cle] = mat("neon", lin(c), .5, 0, force); neons.append((mats[cle], force, rang))
    return mats[cle]
T = os.path.join(ROOT, "assets", "textures"); M = os.path.join(ROOT, "assets", "matieres")

jeux = {}  # pièces qui ont un jeu de textures à elles
def lire(glb, fiche, prefixe=""):
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models", glb))
    r = {}
    for l in open(os.path.join(ROOT, fiche), encoding="utf-8"):
        m = re.search(r'Nom = "(\w+)", Segment = "(\w+)", (?:Jeu = "(\w+)", )?.*?Centre = Vector3.new\(([^)]*)\)', l)
        if m:
            r.setdefault(m[2], []).append((m[1], bpy.data.objects[m[1]].data, Vector([float(x) for x in m[4].split(",")])))
            if m[3]: jeux[m[2]] = m[3]
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    return r
decor = lire("Decor.glb", "src/shared/Cartes/DecorFiche.luau")
forge = lire("Forge.glb", "src/shared/Cartes/ForgeFiche.luau"); decor |= forge
abysse = lire("Abysse.glb", "src/shared/Cartes/AbysseFiche.luau"); decor |= abysse
paquets = {n: "Forge_Tout" for n in forge} | {n: "Abysse_Tout" for n in abysse}
for x in ("Banquise", "Gare", "Usine", "Tempete", "Lune"):
    lot = lire(f"{x}.glb", f"src/shared/Cartes/{x}Fiche.luau"); decor |= lot; paquets |= {n: f"{x}_{jeux.get(n, 'Tout')}" for n in lot}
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
    if b["Matiere"] == "Neon": m = neon(b["Teinte"], rang=rangee(b["Cadre"][2]))
    elif b["Matiere"] == "SmoothPlastic":
        cle = ("lisse", tuple(b["Teinte"]), b.get("Reflet"))
        if cle not in mats: mats[cle] = mat("lisse", lin(b["Teinte"]), .12 if b.get("Reflet") else .5)
        m = mats[cle]
        if b.get("Verre"): m.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 1 - b["Verre"]
    else: m = texture(os.path.join(M, b["Matiere"]), b["Teinte"], STUDS[b["Matiere"]])
    o = pose(forme(b["Forme"], b["Taille"]), cf(b["Cadre"]), m)
    # Dans Roblox, la lumière ambiante traverse les plafonds.
    if b.get("Verre"): o.visible_shadow = o.visible_diffuse = False
    if carte.get("Plafond") and b["Cadre"][1] > carte["Plafond"]: o.visible_diffuse = o.visible_shadow = o.visible_glossy = False
for q in carte["Marques"]:
    cle = ("marque", q["Image"], tuple(q.get("Teinte") or (1, 1, 1)), q.get("Voile") or 0)
    if cle not in mats:
        m = mats[cle] = mat("marque", (1, 1, 1), .95); nt = m.node_tree; b = nt.nodes["Principled BSDF"]; t = nt.nodes.new("ShaderNodeTexImage"); t.image = image(os.path.join(ROOT, "assets", "effets", q["Image"] + ".png"), False)
        x = nt.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = 1; x.inputs[7].default_value = (*lin(cle[2]), 1)
        nt.links.new(t.outputs[0], x.inputs[6]); nt.links.new(x.outputs[2], b.inputs["Base Color"])
        k = nt.nodes.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = 1 - cle[3]; nt.links.new(t.outputs[1], k.inputs[0]); nt.links.new(k.outputs[0], b.inputs["Alpha"])
    if "marque" not in formes:
        me = bpy.data.meshes.new("marque"); me.from_pydata([(-.5, -.5, 0), (.5, -.5, 0), (.5, .5, 0), (-.5, .5, 0)], [], [[0, 1, 2, 3]]); uv = me.uv_layers.new(); [setattr(uv.data[i], "uv", p_) for i, p_ in enumerate(((0, 0), (1, 0), (1, 1), (0, 1)))]; formes["marque"] = me
    pose(formes["marque"], cf(q["Cadre"]) @ Matrix.Diagonal((q["Large"], q["Long"], 1, 1)), mats[cle]).visible_shadow = False
for l in carte["Lampes"]:
    if l.get("Tube"): pose(forme("Bloc", l["Tube"]), cf(l["Place"] + [1, 0, 0, 0, 1, 0, 0, 0, 1]), neon(l["Couleur"], 3)).visible_shadow = False
ORANGE = (1, .478, .094)
def fusion(nom, studs, force):
    """Croûte ou filets du métal en fusion : image transparente posée juste au-dessus du néon."""
    m = mat(nom, (0, 0, 0)); nt = m.node_tree; b = nt.nodes["Principled BSDF"]; t = nt.nodes.new("ShaderNodeTexImage"); t.image = image(os.path.join(ROOT, "assets", "effets", nom + ".png"), False)
    co, mp = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / studs,) * 3; nt.links.new(co.outputs["Object"], mp.inputs[0])
    t.projection = "BOX"; nt.links.new(mp.outputs[0], t.inputs[0]); nt.links.new(t.outputs[0], b.inputs["Base Color"]); nt.links.new(t.outputs[1], b.inputs["Alpha"])
    nt.links.new(t.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = force
    return m
for k in carte["Coulees"]:
    pose(forme("Cylindre" if k["Chute"] else "Bloc", [x + .06 for x in k["Taille"]]), cf(k["Cadre"]), fusion("Coulee" if k["Chute"] else "Croute", 8 if k["Chute"] else 16, 2 if k["Chute"] else .6))
if not a.contours:
    for q in carte["Pieces"]:
        k = Matrix.Diagonal((q["Taille"][0], q["Taille"][2], q["Taille"][1], 1))
        for nom, data, c in decor[q["Nom"]]:
            m = neon(q.get("Lueur") or ORANGE, rang=rangee(q["Cadre"][2])) if nom.endswith("Lumiere") else texture(os.path.join(T, paquets.get(q["Nom"], "Decor_Tout")), q.get("Teinte") or (1, 1, 1))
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
                pose(data, cf(r["Cadre"]) @ Matrix.Scale(r["Echelle"], 4) @ cf(x["Cadre"]) @ loc, neon(ORANGE, rang="statue" if r["Echelle"] > 2 else rangee(r["Cadre"][2])) if nom.endswith("Lumiere") else texture(os.path.join(T, jeu), (.34, .36, .42) if a.film and r["Echelle"] > 2 else (1, 1, 1)))

def lien(n, d):
    o = bpy.data.objects.new(n, d); s.collection.objects.link(o); return o
lampes = []
def eclairer(l):
    d = bpy.data.lights.new("l", "SPOT" if l.get("Vers") else "POINT"); o = lien("l", d)
    o.location = (l["Place"][0], -l["Place"][2], l["Place"][1]); d.color = lin(l["Couleur"]); d.energy = l["Force"] * l["Portee"] ** 2 * (1.6 if l.get("Vers") else .9); d.shadow_soft_size = .6
    lampes.append([d, d.energy, None if l["Place"][1] < 5 else rangee(l["Place"][2])])  # la lampe sous la statue reste allumée
    if l.get("Vers"):
        v = l["Vers"]; d.spot_size = math.radians(l.get("Angle") or 80); d.spot_blend = .6
        o.rotation_euler = (Vector((v[0], -v[2], v[1])) - o.location).to_track_quat("-Z", "Y").to_euler()
for l in carte["Lampes"]: eclairer(l)
# Soleil (ou lune) et ciel : approchés d'après l'heure.
h = (amb["Heure"] - 12) / 24 * 2 * math.pi; la = math.radians(amb.get("Latitude", 0))
jour = math.cos(h) > .02
if not jour: h += math.pi
dir_ = Vector((-math.sin(h), math.cos(h) * math.sin(la), math.cos(h) * math.cos(la)))
haut = max(0, min(1, (dir_.z - .02) * 3)) if jour else 0
d = bpy.data.lights.new("soleil", "SUN"); o = lien("soleil", d); d.angle = .02
d.energy = amb["Force"] * (1.35 if jour else .12); soleil = (d, d.energy); d.color = (1, .55 + .4 * haut, .3 + .6 * haut) if jour else (.6, .72, 1)
o.rotation_euler = (-dir_).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; nt = w.node_tree; bg = nt.nodes["Background"]
deh = lin(amb["Dehors"]); air = lin(amb["Air"]["Couleur"])
tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); rp = nt.nodes.new("ShaderNodeValToRGB"); nt.links.new(tc.outputs["Generated"], sp.inputs[0]); nt.links.new(sp.outputs[2], rp.inputs[0])
rp.color_ramp.elements[0].color = (*air, 1); rp.color_ramp.elements[0].position = 0
zen = (.16, .3, .62) if jour and haut > .6 else (.25, .24, .38) if jour else (.012, .014, .03)
rp.color_ramp.elements[1].color = (*zen, 1); rp.color_ramp.elements[1].position = .55
lp = nt.nodes.new("ShaderNodeLightPath"); mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; nt.links.new(lp.outputs["Is Camera Ray"], mx.inputs[0])
mx.inputs[6].default_value = (*(x * 3.2 for x in deh), 1); nt.links.new(rp.outputs[0], mx.inputs[7]); nt.links.new(mx.outputs[2], bg.inputs[0])
def affiche(m, nom, teinte=None):
    """Image d'effet qui brille d'elle-même, transparente autour."""
    n = m.node_tree; t = n.nodes.new("ShaderNodeTexImage"); t.image = image(os.path.join(ROOT, "assets", "effets", nom + ".png"), False); b = n.nodes["Principled BSDF"]
    n.links.new(t.outputs[0], b.inputs["Emission Color"]); n.links.new(t.outputs[1], b.inputs["Alpha"]); b.inputs["Base Color"].default_value = (0, 0, 0, 1); b.inputs["Emission Strength"].default_value = 1.2
if carte.get("Ciel") == "Etoiles":
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = image(os.path.join(ROOT, "assets", "effets", "Etoiles1.png"), False); t.projection = "BOX"
    mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (.5,) * 3; mp.inputs["Location"].default_value = (.5,) * 3; nt.links.new(tc.outputs["Generated"], mp.inputs[0]); nt.links.new(mp.outputs[0], t.inputs[0]); nt.links.new(t.outputs[0], mx.inputs[7])
    v = Vector((carte["Terre"]["Vers"][0], -carte["Terre"]["Vers"][2], carte["Terre"]["Vers"][1])).normalized()
    bpy.ops.mesh.primitive_plane_add(size=1800 * carte["Terre"]["Taille"], location=v * 1800, rotation=(-v).to_track_quat("Z", "Y").to_euler()); o = bpy.context.object
    m = mat("terre", (0, 0, 0)); affiche(m, "Terre"); o.data.materials.append(m); o.visible_shadow = False
if carte.get("Mer"):
    bpy.ops.mesh.primitive_plane_add(size=carte["Mer"]["Cote"] * 2, location=(0, 0, carte["Mer"]["Y"])); o = bpy.context.object
    m = mat("mer", (.004, .014, .024), .12); n = m.node_tree; co = n.nodes.new("ShaderNodeTexCoord"); no = n.nodes.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = .05; no.inputs["Detail"].default_value = 6
    bu = n.nodes.new("ShaderNodeBump"); bu.inputs["Distance"].default_value = 5; n.links.new(co.outputs["Object"], no.inputs[0]); n.links.new(no.outputs[0], bu.inputs["Height"]); n.links.new(bu.outputs[0], n.nodes["Principled BSDF"].inputs["Normal"]); o.data.materials.append(m)
if carte.get("Flamme"):
    f, t = carte["Flamme"]["Place"], carte["Flamme"]["Taille"]
    bpy.ops.mesh.primitive_uv_sphere_add(location=(f[0], -f[2], f[1] + t * .8), scale=(t * .35, t * .35, t)); bpy.context.object.data.materials.append(neon((1, .45, .1), 5))

s.render.engine = "CYCLES"; s.cycles.samples = a.qualite; s.cycles.use_denoising = True; s.cycles.max_bounces = 3; s.cycles.sample_clamp_indirect = 4
s.render.threads_mode = "FIXED"; s.render.threads = 2
s.render.resolution_x = a.res; s.render.resolution_y = a.res * 9 // 16
s.view_settings.view_transform = "AgX"; s.view_settings.look = "AgX - Punchy"; s.view_settings.exposure = .35 + amb["Exposition"]
cam = lien("cam", bpy.data.cameras.new("cam")); s.camera = cam; cam.data.angle = math.radians(a.angle) * 1.25; cam.data.clip_end = 6000
de, vers = ([float(x) for x in q.split(",")] for q in (a.de, a.vers))
cam.location = (de[0], -de[2], de[1]); cam.rotation_euler = (Vector((vers[0], -vers[2], vers[1])) - cam.location).to_track_quat("-Z", "Y").to_euler()
if not a.film:
    s.render.filepath = os.path.abspath(a.image); bpy.ops.render.render(write_still=True)
    raise SystemExit

# ---- La cinématique : robot, personnage en blocs, télécommande, lampes et caméra de chaque image.
film = json.load(open(a.film)); os.makedirs(a.image, exist_ok=True)
for i, l in enumerate(film[0]["Projecteurs"]): eclairer(l); lampes[-1][2] = ("film", i)
poursuite = s.collection.objects[-1]
D = B.inverted()
def locale(c): return B @ Matrix.Translation(c) @ D
objets = []  # (objet, fonction(image) -> matrice Roblox en Blender)
corps_neon, voyant = neon(ORANGE, rang="robot"), neon(ORANGE, rang="canon")
for seg, morceaux in robot.items():
    for nom, data, c in morceaux:
        loc = locale(c); cote = seg[-1] if seg[-1] in "DG" else None
        if seg == "Tete":
            cou = Matrix.Translation((0, 0, 5.775)); loc = cou @ Matrix.Scale(K_TETE, 4) @ cou.inverted() @ loc
        if seg[:-1] == "Pince": loc = Matrix.Scale(K_PINCE, 4) @ loc
        m = corps_neon if nom.endswith("Lumiere") else texture(os.path.join(T, "Arachnide_Pattes" if cote else "Arachnide_Tronc"), (1, 1, 1))
        for i in range(8) if cote else [None]:
            if cote and film[0]["Robot"]["Pattes"][i]["Cote"] != cote: continue
            sens = -1 if nom.endswith("_Int") else 1 if nom.endswith("_Ext") else 0
            def place(f, seg=seg, i=i, loc=loc, sens=sens):
                r = f["Robot"]
                if i is None: return cf(r[seg]) @ loc
                q = r["Pattes"][i]; mm = cf(q[seg[:-1]])
                if sens and q["Ouvre"]:
                    pivot = Matrix.Translation((.39 * K_PINCE * sens, 0, -.15 * K_PINCE)); mm = mm @ pivot @ Matrix.Rotation(-q["Ouvre"] * sens, 4, "Y") @ pivot.inverted()
                return mm @ loc
            objets.append((pose(data, Matrix(), m), place))
# Personnage : les blocs de Roblox.
CORPS = {"LowerTorso": (2, .4, 1), "UpperTorso": (2, 1.6, 1), "Head": (1.2, 1.2, 1.2)}
for cote in ("Left", "Right"): CORPS |= {cote + k: v for k, v in {"UpperArm": (1, 1.17, 1), "LowerArm": (1, 1.05, 1), "Hand": (1, .3, 1), "UpperLeg": (1, 1.22, 1), "LowerLeg": (1, 1.19, 1), "Foot": (1, .3, 1)}.items()}
peau, haut_, bas_ = mat("peau", (.62, .36, .2)), mat("haut", (.05, .09, .2)), mat("bas", (.03, .03, .04))
tete = []
for nom, t3 in CORPS.items():
    o = pose(forme("Bloc", tuple(x * .96 for x in t3)), Matrix(), peau if nom in ("Head", "LeftHand", "RightHand") or "LowerArm" in nom else bas_ if "Leg" in nom or "Foot" in nom else haut_)
    objets.append((o, lambda f, nom=nom: cf(f["Pilote"][nom])))
    if nom == "Head": tete.append(o)
# Télécommande.
avant_import = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models/Telecommande.glb"))
nouveaux = [o for o in bpy.data.objects if o not in avant_import]
donnees = {o.name.split(".")[0]: o.data for o in nouveaux}
for o in nouveaux: bpy.data.objects.remove(o)
txt = open(os.path.join(ROOT, "src/shared/Film/TelecommandeFiche.luau"), encoding="utf-8").read()
v3 = lambda cle: Vector([float(x) for x in re.search(cle + r" = (?:\{ Place = )?Vector3.new\(([^)]*)\)", txt)[1].split(",")])
MANCHE, BOUTON, ANTENNE, ECRAN = v3("Manche"), v3("Bouton"), v3("Antenne"), v3("Ecran")
COURSE = float(re.search(r"Course = ([\d.]+)", txt)[1])
tele_neon, ecran_m = neon(ORANGE, rang="tele"), neon((1, .5, .12), .9, rang="ecran")
ecran_m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.01, .006, .003, 1)  # éteint, il est noir
for m_ in re.finditer(r'Nom = "(\w+)", Segment = "(\w+)".*?Centre = Vector3.new\(([^)]*)\)', txt):
    nom, seg, c = m_[1], m_[2], Vector([float(x) for x in m_[3].split(",")])
    for sens in ((1, -1) if seg == "Manche" else (0,)):
        o = pose(donnees[nom], Matrix(), tele_neon if nom.endswith("Lumiere") else texture(os.path.join(T, "Telecommande_Tout"), (1, 1, 1)))
        def place(f, seg=seg, c=c, sens=sens):
            q = f["Tele"]; mm = cf(q["Cadre"])
            if seg == "Manche":
                x, y = q["MancheD" if sens > 0 else "MancheG"]
                mm = mm @ locale(Vector((MANCHE.x * sens, MANCHE.y, MANCHE.z))) @ B @ Matrix.Rotation(-.55 * y, 4, "X") @ D
            elif seg == "Bouton": mm = mm @ locale(BOUTON + Vector((0, -.07 * q["Bouton"], 0)))
            elif seg == "Antenne": mm = mm @ locale(ANTENNE + Vector((0, 0, COURSE * (1 - q["Antenne"]))))
            return mm @ locale(c)
        objets.append((o, place))
e = pose(forme("Bloc", (.9, .005, .47)), Matrix(), ecran_m); objets.append((e, lambda f: cf(f["Tele"]["Cadre"]) @ locale(ECRAN)))
ecl = bpy.data.lights.new("ecran", "POINT"); ecl.color = lin(ORANGE); ecl.shadow_soft_size = .2; lo = lien("ecran", ecl)
objets.append((lo, lambda f: cf(f["Tele"]["Cadre"]) @ locale(ECRAN + Vector((0, .5, 0)))))
flamme_m = neon((.16, .74, 1), 6, rang="flamme"); flammes = []
for x in (-3.05, 3.05):
    o = pose(forme("Cylindre", (.7, 3, .7)), Matrix(), flamme_m); flammes.append(o)
    objets.append((o, lambda f, x=x: cf(f["Robot"]["Corps"]) @ locale(Vector((x, 2, 0)))))
fl = bpy.data.lights.new("flamme", "POINT"); fl.color = (.16, .6, 1); lf = lien("flamme", fl); objets.append((lf, lambda f: cf(f["Robot"]["Corps"]) @ locale(Vector((0, 1, 0)))))
bouche = pose(forme("Cylindre", (.5, .1, .5)), Matrix(), neon((.5, .85, 1), 4, rang="charge")); objets.append((bouche, lambda f: cf(f["Robot"]["Canon"]) @ locale(Vector((0, 0, -3.25)))))
ambiantes = [(m, m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value) for c_, m in mats.items() if c_[0] != "neon"]
cam.data.sensor_fit = "VERTICAL"; cam.data.clip_start = .02
s.render.use_persistent_data = True; s.render.threads = 2
choix = [int(x) for x in a.images.split(",")] if a.images else range(len(film))
pi, pn = (int(x) for x in a.part.split("/"))
for rang, n in enumerate(choix):
    if rang % pn != pi or n >= len(film): continue
    f = film[n]; r = f["Robot"]; j = f["Jour"]
    for o, place in objets: o.matrix_world = place(f)
    for o in tete: o.hide_render = not f["Tete"]
    for o in flammes: o.hide_render = not r["Vol"]
    bouche.hide_render = r["Charge"] < .02
    niveau = {"robot": r["Lumiere"], "canon": r["Voyants"], "tele": 1 if f["T"] > 5.45 else .05, "ecran": f["Tele"]["Ecran"], "flamme": 1, "charge": r["Charge"], "statue": .25 * f["Rangees"][2], None: 1}
    for m, force, rg in neons: m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = force * (f["Rangees"][rg] if isinstance(rg, int) else niveau[rg])
    for d, force, rg in lampes: d.energy = force * (1 if rg is None else f["Lampes"][rg[1]] if isinstance(rg, tuple) else f["Rangees"][rg])
    for m, force in ambiantes: m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = force * (.3 + .6 * j)
    soleil[0].energy = soleil[1] * .55 * j; bg.inputs[1].default_value = .06 + .16 * j; poursuite.location = B @ Vector(f["Suit"])
    ecl.energy = 6 * f["Tele"]["Ecran"]; fl.energy = 900 if r["Vol"] else 0
    cam.matrix_world = cf(f["Camera"]) @ Matrix.Rotation(math.pi / 2, 4, "X"); cam.data.angle_y = math.radians(f["Champ"])
    cam.data.dof.use_dof = f["Flou"] > .02; cam.data.dof.focus_distance = f["Net"]; cam.data.dof.aperture_fstop = .35 / max(f["Flou"], .05)
    s.render.filepath = os.path.join(os.path.abspath(a.image), f"f_{n:04d}.png"); bpy.ops.render.render(write_still=True)
