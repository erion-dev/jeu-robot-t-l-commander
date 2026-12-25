"""Textures du robot arachnide : dépliage, relevé de la surface par Blender, peinture par calcul.
Appelé par arachnide.py. Deux jeux de textures (Tronc, Pattes), chacun : Couleur, Relief (OpenGL),
Rugosite, Metal, dans assets/textures/."""
import math, os
import bpy
import numpy as np

import canon

TAILLE = 2048
# Couleurs linéaires. `BLANC` est un gris acier : un vrai blanc éblouissait en plein soleil.
ORANGE, NOIR = np.array([0.62, 0.135, 0.013]), np.array([0.022, 0.024, 0.029])
BLANC, ACIER, GRIS = np.array([0.30, 0.32, 0.355]), np.array([0.34, 0.345, 0.36]), np.array([0.055, 0.06, 0.074])


def deplier(obs, agrandis=(), serre=False):
    """Un seul dépliage partagé par tous les objets, à densité égale (sauf les noms `agrandis`). `serre` : range aussi dans le creux des anneaux."""
    vl = bpy.context.view_layer
    for o in bpy.data.objects:
        o.select_set(False)
    for o in obs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    vl.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.002, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in obs:
        if o.name.startswith(tuple(agrandis)) and agrandis:
            uv = o.data.uv_layers.active.data
            a = np.empty(len(uv) * 2)
            uv.foreach_get("uv", a)
            uv.foreach_set("uv", a * 1.7)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.0035, rotate=True, shape_method="CONCAVE" if serre else "AABB")
    bpy.ops.object.mode_set(mode="OBJECT")


def releves(obs, portee=0.45, biseau_vu=0.05, classes=False):
    """Pour chaque texel : position dans le segment, normale, creux (0 à 1), arête (0 à 1), numéro de pièce.
    `portee` et `biseau_vu` : taille des creux et des arêtes, en studs. `classes` : relève aussi l'attribut « classe » des faces."""
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.render.bake.use_clear = False
    s.render.bake.margin = 10
    s.render.bake.margin_type = "EXTEND"
    mat = bpy.data.materials.new("releve")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    sortie, em, cible = N("ShaderNodeOutputMaterial"), N("ShaderNodeEmission"), N("ShaderNodeTexImage")
    nt.links.new(em.outputs[0], sortie.inputs[0])
    nt.nodes.active = cible
    coord, geo, infos = N("ShaderNodeTexCoord"), N("ShaderNodeNewGeometry"), N("ShaderNodeObjectInfo")
    ao = N("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value, ao.samples, ao.only_local = portee, 24, True
    biseau, point, inv = N("ShaderNodeBevel"), N("ShaderNodeVectorMath"), N("ShaderNodeMath")
    biseau.inputs["Radius"].default_value, biseau.samples = biseau_vu, 12
    point.operation, inv.operation = "DOT_PRODUCT", "SUBTRACT"
    inv.inputs[0].default_value = 1
    nt.links.new(biseau.outputs[0], point.inputs[0])
    nt.links.new(geo.outputs["True Normal"], point.inputs[1])
    nt.links.new(point.outputs["Value"], inv.inputs[1])
    for i, o in enumerate(obs):
        o.data.materials.clear()
        o.data.materials.append(mat)
        o.pass_index = i + 1
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    res = {}
    attribut = N("ShaderNodeAttribute")
    attribut.attribute_name = "classe"
    passes = (("classe", attribut.outputs["Fac"], 1),) if classes else ()
    for nom, prise, n in passes + (("pos", coord.outputs["Object"], 1), ("nor", geo.outputs["True Normal"], 1), ("ao", ao.outputs["AO"], 4),
                          ("arete", inv.outputs[0], 6), ("id", infos.outputs["Object Index"], 1)):
        im = bpy.data.images.new(nom, TAILLE, TAILLE, float_buffer=True, is_data=True)
        im.generated_color = (0, 0, 0, 0)
        cible.image = im
        nt.links.new(prise, em.inputs[0])
        s.cycles.samples = n
        bpy.ops.object.bake(type="EMIT")
        a = np.empty(TAILLE * TAILLE * 4, np.float32)
        im.pixels.foreach_get(a)
        res[nom] = a.reshape(TAILLE, TAILLE, 4)[..., :3]
    for o in obs:
        o.data.materials.clear()
    return res


def bruit(p, echelle, graine=0):
    """Bruit de valeur lissé en 3D, entre 0 et 1."""
    q = p * echelle + graine * 17.31
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    def h(dx, dy, dz):
        n = (i[..., 0] + dx) * 374761393 + (i[..., 1] + dy) * 668265263 + (i[..., 2] + dz) * 2147483647 + graine * 974711
        n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0
    x, y, z = f[..., 0], f[..., 1], f[..., 2]
    mel = lambda a, b, t: a + (b - a) * t
    return mel(mel(mel(h(0, 0, 0), h(1, 0, 0), x), mel(h(0, 1, 0), h(1, 1, 0), x), y),
               mel(mel(h(0, 0, 1), h(1, 0, 1), x), mel(h(0, 1, 1), h(1, 1, 1), x), y), z).astype(np.float32)


def nuage(p, e, g=0):
    return bruit(p, e, g) * 0.55 + bruit(p, e * 2.1, g + 1) * 0.3 + bruit(p, e * 4.3, g + 2) * 0.15


def pas(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def joints(u, epaisseur):
    """1 au milieu d'un joint placé à chaque valeur entière de u ; epaisseur dans l'unité de u."""
    return 1 - pas(epaisseur * 0.5, epaisseur, np.abs(u - np.round(u)))


def peindre(r, noms, disque):
    """disque : (centre, repère) de la tête, pour des panneaux en couronne."""
    p, numero = r["pos"], np.round(r["id"][..., 0]).astype(int)
    forme = p.shape[:2]
    couleur = np.zeros(forme + (3,), np.float32) + GRIS.astype(np.float32)
    metal, rugo = np.full(forme, 0.75, np.float32), np.full(forme, 0.5, np.float32)
    haut = np.zeros(forme, np.float32)
    joint, teinte = np.zeros(forme, np.float32), np.zeros(forme, np.float32)
    orange, coque = np.zeros(forme, bool), np.zeros(forme, bool)

    for i, nom in enumerate(noms):
        m = numero == i + 1
        if m.any() and nom.endswith("Poignet"):  # bouts des charnières peints
            q = np.abs(p[m])
            bout = (q[:, 1] > 0.155) & (np.hypot(q[:, 0] - 0.39, p[m][:, 2] + 0.15) < 0.12)
            orange[m], coque[m] = bout, bout
        if not m.any() or not nom.endswith("Coque"):
            continue
        coque |= m
        q = p[m]
        x, y, z = q[:, 0], q[:, 1], q[:, 2]
        if nom.startswith(("Tete", "Corps")):
            if nom.startswith("Tete"):
                q = (q - disque[0]) @ disque[1].T
                x, y, z = q[:, 0], q[:, 1], q[:, 2]
            ray = np.hypot(x, y)
            secteur = np.arctan2(y, x) * 18 / (2 * math.pi)
            j = np.maximum(joints(secteur, 0.028 / np.maximum(ray, 0.5) * 2.9), joints(ray / 0.95 + 0.3, 0.028))
            cellule = np.stack([np.round(secteur + 0.5), np.floor(ray / 0.95 + 0.8), np.zeros_like(ray)], -1)
            o = (ray > 1.9) & (ray < 2.32) & (z > 0) if nom.startswith("Tete") else None
            if nom.startswith("Corps"):
                o = (ray > 2.05) & (ray < 2.4) & (np.floor(secteur + 0.5) % 3 == 0)
        elif nom.startswith("Canon"):
            x, y, z = (q / canon.ECHELLE_CANON).T  # motifs dessinés à la taille du modèle non réduit
            a = np.arctan2(z, x) * 6 / (2 * math.pi)
            j = np.maximum(joints(y / 0.75 + 0.4, 0.03), joints(a, 0.035) * (y < 1.6))
            cellule = np.stack([np.round(a), np.floor(y / 0.75), 0 * y], -1)
            o = ((y > 0.98) & (y < 1.28)) | ((y > 3.9) & (y < 4.12))
        elif nom.startswith("Tourelle"):
            x, y, z = (q / canon.ECHELLE_TOURELLE).T
            j = np.maximum(joints(y / 0.8 + 0.25, 0.025), joints(z / 0.62 + 0.1, 0.03))
            cellule = np.stack([np.sign(x), np.floor(y / 0.8), np.floor(z / 0.62)], -1)
            o = (np.abs(x) > 0.5) & (((y + z) / 0.42) % 2 < 1) & (z > 0.72) & (z < 1.0) & (y < 0.35)
        elif "Tibia" in nom:
            j = joints((x * 0.8 - z * 0.6) / 1.3 + 0.2, 0.018)
            cellule = np.stack([np.floor((x * 0.8 - z * 0.6) / 1.3), 0 * x, np.sign(y)], -1)
            bas = x * 0.42 - z * 0.9  # distance vers la cheville
            o = (bas > 2.75) & (bas < 3.2) & (((x * 0.9 + z * 0.42 + bas * 0.8) / 0.34) % 2 < 1)
            sombre = (bas > 2.75) & (bas < 3.2) & ~o
            tmp = couleur[m]; tmp[sombre] = NOIR; couleur[m] = tmp
            noirs = np.zeros(forme, bool); noirs[m] = sombre
        else:  # cuisse
            j = joints((x + z * 0.4) / 0.9 + 0.3, 0.022)
            cellule = np.stack([np.floor((x + z * 0.4) / 0.9), 0 * x, np.sign(y)], -1)
            o = (z > 0.3) & (z < 0.52)
        joint[m] = j
        teinte[m] = bruit(cellule.astype(np.float32) + 0.5, 1.0, i + 3)
        orange[m] = o

    masque_noir = locals().get("noirs", np.zeros(forme, bool))
    peint = coque & ~masque_noir
    couleur[peint] = (BLANC * (0.9 + 0.16 * teinte[peint])[:, None]).astype(np.float32)
    couleur[orange] = (ORANGE * (0.92 + 0.12 * teinte[orange])[:, None]).astype(np.float32)
    metal[coque] = 0.0
    rugo[coque] = 0.42

    brule = np.zeros(forme, np.float32)
    # Bouche du canon noircie par les tirs.
    tache = nuage(p, 3.1, 23)
    for i, nom in enumerate(noms):
        if nom.startswith("Canon"):
            brule = np.where(numero == i + 1, pas(4.25, 4.85, p[..., 1] / canon.ECHELLE_CANON[1] + (tache - 0.5) * 0.5) * 0.85, brule)
    # Ombre peinte : creux et dessous plus foncés, pour garder du volume même sur un téléphone sans ombres.
    ombre = (0.55 + 0.45 * np.clip(r["ao"][..., 0], 0, 1)) * (1 - 0.38 * pas(0.15, -0.75, r["nor"][..., 2]))
    return finir(r, couleur * ombre[..., None], metal, rugo, haut, joint, coque, brule)


def finir(r, couleur, metal, rugo, haut, joint, coque, brule=None, usure=1.0, propre=None, crasse=(0.23, 0.19, 0.15)):
    """Saleté, usure, rayures et relief, communs au robot et aux armes. `coque` : surfaces peintes. `crasse` : ce que la saleté laisse de la couleur."""
    p, ao, numero = r["pos"], r["ao"][..., 0], np.round(r["id"][..., 0]).astype(int)
    arete = np.clip(r["arete"][..., 0] * 5, 0, 1)
    gros, fin, tache = nuage(p, 1.6, 5), nuage(p, 7.0, 11), nuage(p, 3.1, 23)
    rayure = bruit(p * np.array([1.0, 1.0, 9.0], np.float32), 5.0, 31) * bruit(p * np.array([9.0, 1.0, 1.0], np.float32), 4.0, 37)
    # Saleté : creux, joints et grandes traces.
    creux = np.clip((1 - ao) * 1.5, 0, 1)
    sale = np.clip(creux * (0.55 + 0.6 * gros) + pas(0.56, 0.8, gros) * 0.32 + joint * 0.6, 0, 0.92)[..., None]
    if propre is not None:
        sale = np.where(propre[..., None], sale * 0.15, sale)
    couleur = couleur * (1 - sale) + couleur * np.array(crasse) * sale
    rugo = rugo + 0.3 * sale[..., 0] + (fin - 0.5) * 0.16
    # Usure : peinture partie sur les arêtes, éclats et rayures, le métal apparaît.
    use = np.clip(pas(0.16, 0.5, arete * (0.35 + 1.1 * tache)) + pas(0.71, 0.77, tache) * 0.9 + pas(0.6, 0.68, rayure) * 0.7, 0, 1)
    use *= np.where(coque, 1.0, 0.55) * usure
    couleur = couleur * (1 - use[..., None]) + (ACIER * (0.7 + 0.5 * fin)[..., None]) * use[..., None]
    metal = metal * (1 - use) + 0.95 * use
    rugo = rugo * (1 - use) + 0.36 * use
    haut -= joint * 0.02 + use * np.where(coque, 0.004, 0.001)
    haut += (fin - 0.5) * 0.003

    if brule is not None:
        couleur = couleur * (1 - brule[..., None]) + NOIR * brule[..., None]
        rugo = rugo + 0.25 * brule

    # Relief : pentes de la hauteur, en studs, dans le sens des axes de la texture.
    valide = numero > 0
    dp = np.linalg.norm(np.diff(p, axis=1, append=p[:, -1:]), axis=-1)
    studs = float(np.median(dp[valide & (dp > 0) & (dp < 0.1)]))
    gx = (np.roll(haut, -1, 1) - np.roll(haut, 1, 1)) / (2 * studs)
    gy = (np.roll(haut, -1, 0) - np.roll(haut, 1, 0)) / (2 * studs)
    n = np.stack([-gx, -gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    n[~valide] = (0, 0, 1)
    print(f"  densité : {1 / studs:.0f} texels par stud ; surface utilisée {valide.mean() * 100:.0f} %")
    srgb = np.where(couleur <= 0.0031308, couleur * 12.92, 1.055 * np.clip(couleur, 1e-6, 1) ** (1 / 2.4) - 0.055)
    return {"Couleur": srgb, "Relief": n * 0.5 + 0.5, "Rugosite": np.clip(rugo, 0.12, 1), "Metal": np.clip(metal, 0, 1)}


def enregistrer(cartes, nom, dossier):
    from PIL import Image
    os.makedirs(dossier, exist_ok=True)
    for genre, a in cartes.items():
        octets = (np.clip(a, 0, 1)[::-1] * 255 + 0.5).astype(np.uint8)
        im = Image.fromarray(octets)
        if genre in ("Rugosite", "Metal"):
            im = im.resize((TAILLE // 2, TAILLE // 2), Image.LANCZOS)
        im.save(os.path.join(dossier, f"{nom}_{genre}.png"), optimize=True)
