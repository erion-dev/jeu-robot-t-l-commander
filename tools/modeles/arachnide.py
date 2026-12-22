"""Reconstruit le robot arachnide à partir de assets/source/arachnide.glb.

  python3 tools/modeles/arachnide.py     écrit assets/models/Arachnide.glb et sa fiche
                                         src/shared/Robots/ArachnideFiche.luau, et peint
                                         assets/textures (--sans-peinture : garde les textures, à ne pas
                                         envoyer : le dépliage peut changer d'une fois à l'autre)
Dépend de bpy (Blender en module Python).

- Une seule patte est extraite, mise à plat sur l'axe de son genou et coupée en segments
  (Cuisse, Tibia, Pince), origine sur l'articulation. Pattes D et G : miroir exact.
- Corps et tête : on garde une moitié, puis miroir. La tête d'origine était tournée de 18 degrés.
- Repères : Blender X à droite, Y devant, Z en haut ; Roblox (x, y, z) = Blender (x, z, -y).
"""
import math, os, sys
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

import canon
import peinture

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


# Charnière des mâchoires dans le repère de la pince, avant ECHELLE_PINCE (Arachnide.EchellePince). La même valeur est dans
# Arachnide.Machoire.Charniere.
ECHELLE_PINCE, CHARNIERE = 1.8, (0.39, -0.15)


def poignet():
    """Relie la patte aux deux mâchoires : rotule sur la cheville, barre et axes des charnières. Cotes en studs du jeu."""
    rotule = canon.tour([(0.43 * math.sin(a), max(0.43 * math.cos(a), 0.05)) for a in np.linspace(-1.5, 1.5, 9)], 18)
    bague = canon.tour([(-0.31, 0.27), (-0.31, 0.34), (0.31, 0.34), (0.31, 0.27)], 18)
    demi = [(0.0, 0.14), (0.5, 0.05), (0.86, -0.1), (0.94, -0.27), (0.84, -0.46), (0.52, -0.44), (0.24, -0.5), (0.0, -0.5)]
    contour = demi + [(-x, z) for x, z in demi[-2:0:-1]]
    v, f = canon.caisse(contour, 0.4, chanfrein=0.06)
    barre = np.stack([v[:, 1], -v[:, 0], v[:, 2]], -1), f
    morceaux = [rotule, bague, barre]
    for cote in (-1, 1):
        axe = canon.tour([(-0.33, 0.13), (-0.29, 0.19), (0.29, 0.19), (0.33, 0.13)], 14)
        morceaux.append(canon.deplacer(axe, (cote * CHARNIERE[0] * ECHELLE_PINCE, 0, CHARNIERE[1] * ECHELLE_PINCE)))
    v, f = canon.fusion(morceaux)
    return v / ECHELLE_PINCE, f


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
        ("Poignet", "Pince", poignet(), 420, 0.5),
    ):
        droite = objet(f"D_{nom}", morceau, tris, dissoudre=dissoudre)
        pieces.append((droite.name, f"{segment}D", droite))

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

    coque, centre, normale = tete_ronde(tourne(disque[:2], TETE))
    ajoute("Tete_Coque", "Tete", coque, 7000, miroir=True)
    lampes = [(choisir(t[:2], lambda i, c, m=t[2]: m[i] == 0), choisir(t[:2], lambda i, c, m=t[2]: m[i] != 0)) for t in phares]
    ajoute("Tete_Phares", "Tete", tourne(fusion([a for a, _ in lampes]), TETE), 2400, miroir=True)
    ajoute("Tete_Lumiere", "Tete", tourne(fusion([b for _, b in lampes if len(b[1])]), TETE), 600, miroir=True)
    cou = choisir(socle, lambda i, c: c[2] >= COU)
    cous = [t[:2] for i in range(60, 75) for t in src[f"Plane.{i:03}"]]
    ajoute("Tete_Cou", "Tete", tourne(fusion([cou, axe] + cous), DROIT), 1700, miroir=True)

    # --- tourelle et canon neufs, sur le sommet de la tête
    inclinaison = math.atan2(normale[1], normale[2])
    pivot = centre + normale * 1.36
    socle_t = canon.deplacer(canon.tour([(-0.5, 0.95), (-0.12, 0.9), (-0.04, 0.8), (0.0, 0.66)], 28, "z"), pivot, -inclinaison)
    ajoute("Tete_Socle", "Tete", socle_t, 400)
    for segment, morceaux in (("Tourelle", canon.tourelle()), ("Canon", canon.canon())):
        for classe, morceau in morceaux.items():
            ajoute(f"{segment}_{classe}", segment, morceau, 2600, dissoudre=0.5)
    articulations = {"PivotTourelle": pivot, "InclinaisonTourelle": -inclinaison, "Tourillon": canon.TOURILLON,
                     "Disque": (centre, np.array([(1, 0, 0), (0, normale[2], -normale[1]), normale]))}
    return pieces, articulations


def texturer(pieces, articulations, peindre=True):
    """Déplie et peint les pièces, puis crée les pattes gauches (mêmes textures, en miroir)."""
    mats = [x for x in pieces if not x[0].endswith("Lumiere")]
    for jeu, obs in (("Pattes", [o for _, s, o in mats if s[-1] == "D"]), ("Tronc", [o for _, s, o in mats if s[-1] != "D"])):
        peinture.deplier(obs, ("Canon", "Tourelle"))
        if peindre:
            print(jeu)
            # Le relevé est long : --repeindre reprend le dernier (build/) si la forme n'a pas changé.
            cache = os.path.join(ROOT, "build", f"releves_{jeu}.npz")
            if "--repeindre" in sys.argv and os.path.exists(cache):
                releves = dict(np.load(cache))
            else:
                releves = peinture.releves(obs)
                os.makedirs(os.path.dirname(cache), exist_ok=True)
                np.savez(cache, **{k: v.astype(np.float32) for k, v in releves.items()})
            cartes = peinture.peindre(releves, [o.name for o in obs], articulations["Disque"])
            peinture.enregistrer(cartes, f"Arachnide_{jeu}", os.path.join(ROOT, "assets", "textures"))
    for nom, segment, ob in list(pieces):
        if segment.endswith("D"):
            gauche = refleter(ob, "G" + nom[1:])
            pieces.append((gauche.name, segment[:-1] + "G", gauche))
    return pieces, articulations


def tete_ronde(morceau):
    """Efface l'ancien canon : la moitié arrière du disque, sans ses antennes, est reflétée vers l'avant.
    Renvoie (maillage, centre du disque, normale du disque)."""
    v, f = morceau
    bord = (np.hypot(v[:, 0], v[:, 1]) > 2.9) & (np.abs(v[:, 0]) > 1)
    o = v[bord].mean(0) * (0, 1, 1)
    q = v[bord] - o
    n = np.linalg.eigh(q.T @ q)[1][:, 0]
    n[0] = 0  # la tête est symétrique
    n *= np.sign(n[2]) / np.linalg.norm(n)
    rep = np.array([(1, 0, 0), (0, n[2], -n[1]), n])
    w = (v - o) @ rep.T
    w[:, 1] -= w[:, 1].min() + np.abs(w[:, 0]).max()  # centre du disque
    decal = (v - o) @ rep.T - w
    centre = o + decal[0] @ rep
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in w]
    for face in f:
        if max(w[i][2] for i in face) < 1.3:
            bm.faces.new([vs[i] for i in face])
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, -1, 0),
                           clear_inner=True, dist=1e-4)
    bmesh.ops.delete(bm, geom=[x for x in bm.verts if not x.link_faces], context="VERTS")
    for x in bm.verts:
        if abs(x.co.y) < 2e-3:
            x.co.y = 0
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(3), verts=bm.verts, edges=bm.edges)
    bm.verts.index_update()
    demi = np.array([x.co[:] for x in bm.verts])
    faces = [[x.index for x in g.verts] for g in bm.faces]
    bm.free()
    tout = fusion([(demi, faces), (demi * (1, -1, 1), [g[::-1] for g in faces])])
    return (tout[0] @ rep + centre, tout[1]), centre, n


def machoires(pieces):
    """Coupe chaque pince en deux mâchoires (Int : côté corps, Ext : dehors) que le jeu ouvre et ferme. Ext est le miroir
    exact de Int : dans le modèle d'origine, les deux n'étaient pas à la même hauteur."""
    sortie = []
    for nom, segment, ob in pieces:
        if not nom.endswith("_Pince"):
            sortie.append((nom, segment, ob))
            continue
        for suffixe, signe in (("Int", -1), ("Ext", 1)):
            copie = bpy.data.objects.new(f"{nom}_{suffixe}", ob.data.copy())
            copie.data.name = copie.name
            bpy.context.collection.objects.link(copie)
            bm = bmesh.new()
            bm.from_mesh(copie.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().x > 0], context="FACES")
            bm.to_mesh(copie.data)
            bm.free()
            if signe > 0:
                copie.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
                copie.data.flip_normals()
            sortie.append((copie.name, segment, copie))
        bpy.data.objects.remove(ob)
    return sortie


COU = 4.62


def exporter(pieces, articulations):
    """Range les pièces des pattes à part (aucun chevauchement), écrit le GLB et la fiche."""
    decale = {"CuisseD": (14, 0, 0), "TibiaD": (14, 8, 0), "PinceD": (14, 16, 0),
              "CuisseG": (-14, 0, 0), "TibiaG": (-14, 8, 0), "PinceG": (-14, 16, 0),
              "Tourelle": (0, 0, 16), "Canon": (0, 10, 16)}
    lignes, total = [], 0
    for nom, segment, ob in pieces:
        v = np.array([x.co[:] for x in ob.data.vertices])
        o = np.array(decale.get(segment, (0, 0, 0)), float)
        c, t = milieu(v), np.ptp(v, 0)
        ob.location = Vector(c + o)
        ob.data.transform(Matrix.Translation(-Vector(c)))
        ob.data.calc_loop_triangles()
        n = len(ob.data.loop_triangles)
        total += n * (4 if segment[-1] in "DG" else 1)
        rbx = lambda a: ", ".join(f"{x:.4f}" for x in (a[0], a[2], -a[1]))
        lignes.append(f'\t{{ Nom = "{nom}", Segment = "{segment}", Triangles = {n}, Centre = Vector3.new({rbx(c)}), '
                      f'Taille = Vector3.new({rbx((t[0], -t[1], t[2]))}), Envoi = Vector3.new({rbx(c + o)}) }},')
        print(f"{nom:18} {n:5} triangles  taille {t.round(2)}")
    print("total du robot monté :", total)
    vec = lambda a: f"Vector3.new({a[0]:.4f}, {a[2]:.4f}, {-a[1]:.4f})"
    os.makedirs(os.path.dirname(FICHE), exist_ok=True)
    with open(FICHE, "w", encoding="utf-8") as f:
        f.write("--!strict\n-- Écrit par tools/modeles/arachnide.py : ne pas modifier à la main.\n"
                "-- Centre et Taille : dans le repère du segment (articulation à l'origine, X vers le pied).\n"
                "-- Envoi : position de la pièce dans le fichier GLB.\nreturn {\n"
                f"\tEchelle = {ECHELLE},\n"
                f"\tHancheVersGenou = Vector2.new({-HANCHE[0] * ECHELLE:.4f}, {-HANCHE[2] * ECHELLE:.4f}),\n"
                f"\tGenouVersCheville = Vector2.new({CHEVILLE[0] * ECHELLE:.4f}, {CHEVILLE[2] * ECHELLE:.4f}),\n"
                f"\tHauteurPince = {(2.42 - 1.86) * ECHELLE:.4f},\n"
                f"\tPivotTourelle = {vec(articulations['PivotTourelle'])},\n"
                f"\tInclinaisonTourelle = {articulations['InclinaisonTourelle']:.4f},\n"
                f"\tTourillon = {vec(articulations['Tourillon'])},\n\tPieces = {{\n" + "\n".join("\t" + x for x in lignes) + "\n\t},\n}\n")
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_apply=True, export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    pieces, articulations = texturer(*construire(), peindre="--sans-peinture" not in sys.argv)
    exporter(machoires(pieces), articulations)
