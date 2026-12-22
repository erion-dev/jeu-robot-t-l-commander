"""Reconstruit le robot arachnide à partir de assets/source/arachnide.glb.

  python3 tools/modeles/arachnide.py     écrit assets/models/Arachnide.glb et sa fiche
                                         src/shared/Robots/ArachnideFiche.luau
Dépend de bpy (Blender en module Python).

- Une seule patte est extraite, mise à plat sur l'axe de son genou et coupée en segments
  (Cuisse, Tibia, Pince), origine sur l'articulation. Pattes D et G : miroir exact.
- Corps et tête : on garde une moitié, puis miroir. La tête d'origine était tournée de 18 degrés.
- Repères : Blender X à droite, Y devant, Z en haut ; Roblox (x, y, z) = Blender (x, z, -y).
"""
import json, math, os
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SOURCE = os.path.join(ROOT, "assets", "source", "arachnide.glb")
GLB = os.path.join(ROOT, "assets", "models", "Arachnide.glb")
FICHE = os.path.join(ROOT, "src", "shared", "Robots", "ArachnideFiche.luau")
ECHELLE = 1.25  # studs par unité du modèle d'origine
HANCHE = np.array([-0.274, 0.0, 1.678])  # dans le repère de la patte, genou à l'origine
CHEVILLE = np.array([2.5, 0.0, -1.86])


def ilots(ob, mats=None):
    """Morceaux connexes d'un objet, sommets doublés fusionnés : [(sommets, faces, matériaux)]."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.transform(ob.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    vus, res = set(), []
    for depart in bm.verts:
        if depart in vus:
            continue
        pile, comp = [depart], []
        vus.add(depart)
        while pile:
            v = pile.pop()
            comp.append(v)
            for e in v.link_edges:
                w = e.other_vert(v)
                if w not in vus:
                    vus.add(w)
                    pile.append(w)
        rang = {v: i for i, v in enumerate(comp)}
        faces, noms = {}, []
        for f in {f for v in comp for f in v.link_faces}:
            faces.setdefault(frozenset(rang[v] for v in f.verts), ([rang[v] for v in f.verts], f.material_index))
        res.append((np.array([v.co[:] for v in comp]), [f for f, _ in faces.values()], [m for _, m in faces.values()]))
    bm.free()
    return res


def milieu(v):
    return (v.min(0) + v.max(0)) / 2


def fusion(liste):
    """Réunit des morceaux (sommets, faces)."""
    vs, fs, n = [], [], 0
    for v, f in liste:
        vs.append(v)
        fs += [[i + n for i in face] for face in f]
        n += len(v)
    return np.vstack(vs), fs


def choisir(morceau, garder):
    """Garde les faces dont l'indice passe `garder` et retire les sommets inutiles."""
    v, f = morceau
    faces = [face for i, face in enumerate(f) if garder(i, v[face].mean(0))]
    utiles = sorted({i for face in faces for i in face})
    rang = {a: b for b, a in enumerate(utiles)}
    return v[utiles], [[rang[i] for i in face] for face in faces]


def objet(nom, morceau, tris, miroir=False, dissoudre=4.0):
    """Maillage propre et allégé. miroir : garde x >= 0 et reflète exactement."""
    me = bpy.data.meshes.new(nom)
    me.from_pydata(morceau[0].tolist(), [], morceau[1])
    ob = bpy.data.objects.new(nom, me)
    bpy.context.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    if miroir:
        g = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=g, plane_co=(0, 0, 0), plane_no=(1, 0, 0), clear_inner=True, dist=1e-4)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-3)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(dissoudre), verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    n = len(bm.faces)
    bm.free()
    but = tris / (2 if miroir else 1)
    if n > but:
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio = but / n
        m.use_collapse_triangulate = True
        appliquer(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    if miroir:
        for v in bm.verts:
            if abs(v.co.x) < 2e-3:
                v.co.x = 0
        copie = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])["geom"]
        for x in copie:
            if isinstance(x, bmesh.types.BMVert):
                x.co.x = -x.co.x
        bmesh.ops.reverse_faces(bm, faces=[x for x in copie if isinstance(x, bmesh.types.BMFace)])
        axe = [v for v in bm.verts if v.co.x == 0]
        bmesh.ops.remove_doubles(bm, verts=axe, dist=1e-4)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-4)
    bm.to_mesh(ob.data)
    bm.free()
    ombrage(ob)
    return ob


def appliquer(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    ob.data = me


def ombrage(ob):
    ob.data.validate()
    ob.data.shade_smooth()
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for e in bm.edges:
        e.smooth = e.is_manifold and e.calc_face_angle(0) < math.radians(32)
    bm.to_mesh(ob.data)
    bm.free()
    ob.modifiers.new("n", "WEIGHTED_NORMAL").keep_sharp = True
    appliquer(ob)


def refleter(ob, nom):
    """Copie exacte de l'objet, reflétée d'avant en arrière (Y)."""
    copie = bpy.data.objects.new(nom, ob.data.copy())
    copie.data.name = nom
    bpy.context.collection.objects.link(copie)
    copie.data.transform(Matrix.Scale(-1, 4, (0, 1, 0)))
    copie.data.flip_normals()
    return copie


def patte(src):
    """Morceaux de la patte modèle, genou à l'origine, X vers le pied, Z en haut, à plat sur Y = 0."""
    def pres(nom, c, taille=None):
        def note(t):
            d = np.linalg.norm(milieu(t[0]) - c)
            return d + (np.linalg.norm(np.ptp(t[0], 0) - taille) if taille is not None else 0)
        return min(src[nom], key=note)[:2]

    genou = pres("Cylinder.001", (2.3, -1.15, 1.49))
    p = {
        "tibia": pres("Plane.003", (3.70, -1.28, 0.64), (2.97, 0.6, 2.37)),
        "disque": pres("Plane.003", (3.74, -1.38, 0.6), (0.46, 0.2, 0.46)),
        "coque": pres("Plane.001", (2.44, -1.04, 2.9)),
        "noyau": pres("Plane.002", (2.34, -1.12, 2.04)),
        "hanche": pres("Cylinder", (2.16, -0.94, 3.0)),
        "genou": genou,
        "pince": fusion([t[:2] for t in src["Cube"] if np.linalg.norm(milieu(t[0]) - (4.8, -1.48, -0.62)) < 0.6]),
    }
    centre = genou[0].mean(0)
    q = genou[0] - centre
    h = np.linalg.eigh(q.T @ q)[1][:, 0]  # axe du genou
    h *= np.sign(h[1])
    x = np.cross(h, (0, 0, 1))
    x /= np.linalg.norm(x)
    rep = np.array([x, h, np.cross(x, h)])
    return {k: ((v - centre) @ rep.T, f) for k, (v, f) in p.items()}


def construire():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SOURCE)
    src = {o.name: ilots(o) for o in bpy.data.objects if o.type == "MESH" and o.name != "Cube.001"}
    bpy.ops.wm.read_factory_settings(use_empty=True)

    pieces = []  # (nom, segment, objet)
    def ajoute(nom, segment, *a, **k):
        pieces.append((nom, segment, objet(nom, *a, **k)))

    # --- pattes
    p = patte(src)

    def place(cles, pivot):
        v, f = fusion([p[c] for c in cles])
        return (v - pivot) * ECHELLE, f

    genou = np.zeros(3)
    for nom, segment, morceau, tris, dissoudre in (
        ("Cuisse_Coque", "Cuisse", place(["coque"], HANCHE), 520, 4.0),
        ("Cuisse_Noyau", "Cuisse", place(["noyau", "hanche"], HANCHE), 620, 4.0),
        ("Tibia_Coque", "Tibia", place(["tibia"], genou), 300, 1.0),
        ("Tibia_Genou", "Tibia", place(["genou"], genou), 260, 4.0),
        ("Tibia_Lumiere", "Tibia", place(["disque"], genou), 220, 4.0),
        ("Pince", "Pince", place(["pince"], CHEVILLE), 300, 4.0),
    ):
        droite = objet(f"D_{nom}", morceau, tris, dissoudre=dissoudre)
        pieces.append((droite.name, f"{segment}D", droite))
        gauche = refleter(droite, f"G_{nom}")
        pieces.append((gauche.name, f"{segment}G", gauche))

    # --- corps et tête, tournés pour regarder vers +Y
    def tourne(morceau, angle):
        c, s = math.cos(angle), math.sin(angle)
        return morceau[0] @ np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]).T * ECHELLE, morceau[1]

    socle = max(src["Plane"], key=lambda t: len(t[0]))[:2]
    feu = min(src["Plane"], key=lambda t: len(t[0]))[:2]
    axe = src["Cylinder.002"][0][:2]
    axe = (axe[0] - (0, milieu(axe[0])[1], 0), axe[1])
    cercle = sorted(src["Circle"], key=lambda t: -np.ptp(t[0], 0).max())
    disque, phares = cercle[0], cercle[1:]
    # Les phares vont par paires (dedans, milieu, bord) : leur axe de symétrie donne le lacet de la tête.
    par_angle = sorted((milieu(t[0]) for t in phares), key=lambda c: math.atan2(c[1], c[0]))
    lacet = float(np.mean([math.atan2(a[0] - b[0], b[1] - a[1]) for a, b in zip(par_angle[:3], par_angle[:2:-1])]))
    print(f"tête : lacet d'origine corrigé de {math.degrees(lacet):.1f} degrés")
    DROIT, TETE = math.pi / 2, math.pi / 2 - lacet

    cables = [t[:2] for i in list(range(75, 81)) + list(range(84, 90)) for t in src[f"Plane.{i:03}"]]
    ajoute("Corps_Coque", "Corps", tourne(choisir(socle, lambda i, c: c[2] < COU), DROIT), 4200, miroir=True)
    ajoute("Corps_Cables", "Corps", tourne(fusion(cables + [feu]), DROIT), 1300)

    ajoute("Tete_Coque", "Tete", tourne(disque[:2], TETE), 9000, miroir=True)
    lampes = [(choisir(t[:2], lambda i, c, m=t[2]: m[i] == 0), choisir(t[:2], lambda i, c, m=t[2]: m[i] != 0)) for t in phares]
    ajoute("Tete_Phares", "Tete", tourne(fusion([a for a, _ in lampes]), TETE), 2400, miroir=True)
    ajoute("Tete_Lumiere", "Tete", tourne(fusion([b for _, b in lampes if len(b[1])]), TETE), 600, miroir=True)
    cou = choisir(socle, lambda i, c: c[2] >= COU)
    cous = [t[:2] for i in range(60, 75) for t in src[f"Plane.{i:03}"]]
    ajoute("Tete_Cou", "Tete", tourne(fusion([cou, axe] + cous), DROIT), 1700, miroir=True)
    return pieces


COU = 4.62


def exporter(pieces):
    """Range les pièces des pattes à part (aucun chevauchement), écrit le GLB et la fiche."""
    decale = {"CuisseD": (14, 0, 0), "TibiaD": (14, 8, 0), "PinceD": (14, 16, 0),
              "CuisseG": (-14, 0, 0), "TibiaG": (-14, 8, 0), "PinceG": (-14, 16, 0)}
    lignes, total = [], 0
    for nom, segment, ob in pieces:
        v = np.array([x.co[:] for x in ob.data.vertices])
        o = np.array(decale.get(segment, (0, 0, 0)), float)
        c, t = milieu(v), np.ptp(v, 0)
        ob.location = Vector(c + o)
        ob.data.transform(Matrix.Translation(-Vector(c)))
        ob.data.calc_loop_triangles()
        n = len(ob.data.loop_triangles)
        total += n * (4 if o.any() else 1)
        rbx = lambda a: ", ".join(f"{x:.4f}" for x in (a[0], a[2], -a[1]))
        lignes.append(f'\t{{ Nom = "{nom}", Segment = "{segment}", Triangles = {n}, Centre = Vector3.new({rbx(c)}), '
                      f'Taille = Vector3.new({rbx((t[0], -t[1], t[2]))}), Envoi = Vector3.new({rbx(c + o)}) }},')
        print(f"{nom:18} {n:5} triangles  taille {t.round(2)}")
    print("total du robot monté :", total)
    long1 = np.linalg.norm(HANCHE) * ECHELLE
    os.makedirs(os.path.dirname(FICHE), exist_ok=True)
    with open(FICHE, "w", encoding="utf-8") as f:
        f.write("--!strict\n-- Écrit par tools/modeles/arachnide.py : ne pas modifier à la main.\n"
                "-- Centre et Taille : dans le repère du segment (articulation à l'origine, X vers le pied).\n"
                "-- Envoi : position de la pièce dans le fichier GLB.\nreturn {\n"
                f"\tEchelle = {ECHELLE},\n"
                f"\tHancheVersGenou = Vector2.new({-HANCHE[0] * ECHELLE:.4f}, {-HANCHE[2] * ECHELLE:.4f}),\n"
                f"\tGenouVersCheville = Vector2.new({CHEVILLE[0] * ECHELLE:.4f}, {CHEVILLE[2] * ECHELLE:.4f}),\n"
                f"\tHauteurPince = {(2.42 - 1.86) * ECHELLE:.4f},\n\tPieces = {{\n" + "\n".join("\t" + x for x in lignes) + "\n\t},\n}\n")
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_apply=True, export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    exporter(construire())
