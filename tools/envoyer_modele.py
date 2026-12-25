"""Envoie un modèle 3D de assets/models dans l'inventaire Roblox et écrit son id dans
src/shared/Assets.luau. L'objet est privé (utilisable seulement par les jeux de son créateur).

  python3 tools/envoyer_modele.py Arachnide              (forme et textures)
  python3 tools/envoyer_modele.py Arachnide --textures   (textures seules)
  python3 tools/envoyer_modele.py Arachnide --forme      (forme seule : dépliage inchangé)
  python3 tools/envoyer_modele.py --nues [Nom]           (peintures claires : tools/modeles/peintures.py ; le reste vient du jeu d'origine)
  python3 tools/envoyer_modele.py --chromes [Nom]        (peintures polies, pareil)
  python3 tools/envoyer_modele.py --effets               (textures de assets/effets, pareil)
  python3 tools/envoyer_modele.py --interface            (images de assets/interface, pareil)
  python3 tools/envoyer_modele.py --matieres             (matières de assets/matieres, pareil ; donne assets/variantes)

Les textures assets/textures/<Nom>_<Jeu>_<Genre>.png donnent assets/Surfaces.model.json
(une SurfaceAppearance par jeu, rangée dans ServerStorage).

CreatorUserId : tools/roblox.json. Clé : variable ROBLOX_API_KEY, jamais affichée.
"""
import json, os, re, struct, sys, time, urllib.error, urllib.request, uuid
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = "https://apis.roblox.com/assets/v1"


def requete(methode, url, corps=None, entetes=None):
    req = urllib.request.Request(url, data=corps, method=methode, headers={
        "x-api-key": os.environ["ROBLOX_API_KEY"].strip(), **(entetes or {})})
    try:
        with urllib.request.urlopen(req, timeout=300) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"Échec HTTP {e.code} : {e.read().decode(errors='replace')[:400]}")


# Matière de Roblox remplacée, et taille du motif en studs. La première est aussi dans src/shared/Cartes/Plan.luau.
MATIERES = {"Pont": ("Metal", 16), "Blindage": ("Metal", 22), "Beton": ("Concrete", 24), "Grille": ("Metal", 8), "Terre": ("Ground", 28), "Tole": ("CorrodedMetal", 10),
            "Sable": ("Sand", 26), "Papier": ("Fabric", 12), "Moquette": ("Fabric", 14), "Dalle": ("Concrete", 16),
            "Glacier": ("Ice", 30), "Neige": ("Snow", 26), "Regolithe": ("Ground", 44), "Piste": ("Concrete", 24), "Carreau": ("CeramicTiles", 18), "Faience": ("CeramicTiles", 10)}
CARTES = {"Couleur": "ColorMap", "Relief": "NormalMap", "Rugosite": "RoughnessMap", "Metal": "MetalnessMap"}


def createur():
    with open(os.path.join(ROOT, "tools", "roblox.json"), encoding="utf-8") as f:
        return str(json.load(f)["CreatorUserId"])


def envoyer(chemin, genre, titre, mime):
    """Envoie un fichier et attend le contrôle de Roblox ; renvoie l'id."""
    with open(chemin, "rb") as f:
        contenu = f.read()
    demande = json.dumps({"assetType": genre, "displayName": titre, "description": "Robot du jeu.",
                          "creationContext": {"creator": {"userId": createur()}}})
    b = uuid.uuid4().hex
    corps = (f'--{b}\r\nContent-Disposition: form-data; name="request"\r\nContent-Type: application/json\r\n\r\n{demande}\r\n'
             f'--{b}\r\nContent-Disposition: form-data; name="fileContent"; filename="{os.path.basename(chemin)}"\r\n'
             f"Content-Type: {mime}\r\n\r\n").encode() + contenu + f"\r\n--{b}--\r\n".encode()
    op = requete("POST", f"{API}/assets", corps, {"Content-Type": f"multipart/form-data; boundary={b}"})
    for _ in range(60):
        if op.get("done"):
            break
        time.sleep(3)
        op = requete("GET", f"{API}/{op.get('path') or 'operations/' + op['operationId']}")
    if not op.get("done") or op.get("error"):
        sys.exit(f"Roblox n'a pas accepté {titre} : {op}")
    r = op["response"]
    print(f"{titre} envoyé : id {r['assetId']}, contrôle : {r.get('moderationResult')}")
    return r["assetId"]


def images(dossier, motif):
    """Envoie les images <jeu>_<Genre>.png, quatre à la fois ; renvoie {jeu: {propriété: id}}."""
    trouves = [m for m in (re.fullmatch(rf"({motif})_({'|'.join(CARTES)})\.png", f) for f in sorted(os.listdir(dossier))) if m]
    jeux = {}
    with ThreadPoolExecutor(4) as pool:
        for m, numero in zip(trouves, pool.map(lambda m: envoyer(os.path.join(dossier, m[0]), "Image", m[0][:-4].replace("_", " "), "image/png"), trouves)):
            jeux.setdefault(m[1], {})[CARTES[m[2]]] = f"rbxassetid://{numero}"
    return jeux


def noms_justes(chemin):
    """Dans un GLB, chaque forme doit porter le nom de sa pièce : Roblox nomme parfois une pièce d'après sa forme, et le jeu ne la reconnaît plus."""
    with open(chemin, "rb") as f:
        b = f.read()
    n = struct.unpack("<I", b[12:16])[0]
    arbre = json.loads(b[20:20 + n])
    porteurs = {}
    for x in arbre["nodes"]:
        if "mesh" in x:
            if x["mesh"] in porteurs:
                sys.exit(f"{x['name']} et {porteurs[x['mesh']]} partagent la même forme : il en faut une chacune.")
            porteurs[x["mesh"]] = x["name"]
    faux = [i for i, nom in porteurs.items() if re.sub(r"\.\d+$", "", arbre["meshes"][i].get("name", "")) != nom]
    if not faux:
        return
    for i in faux:
        print(f"forme {arbre['meshes'][i].get('name')} renommée {porteurs[i]}")
        arbre["meshes"][i]["name"] = f"{porteurs[i]}.001"
    texte = json.dumps(arbre, separators=(",", ":")).encode()
    texte += b" " * (-len(texte) % 4)
    reste = b[20 + n:]
    with open(chemin, "wb") as f:
        f.write(b[:4] + struct.pack("<II", 2, 20 + len(texte) + len(reste)) + struct.pack("<I", len(texte)) + b[16:20] + texte + reste)


def matieres(choisies):
    variantes = os.path.join(ROOT, "assets", "variantes")
    os.makedirs(variantes, exist_ok=True)
    for nom, cartes in images(os.path.join(ROOT, "assets", "matieres"), "|".join(choisies or MATIERES)).items():
        base, studs = MATIERES[nom]
        with open(os.path.join(variantes, f"{nom}.model.json"), "w", encoding="utf-8") as f:
            json.dump({"ClassName": "MaterialVariant", "Properties": {"BaseMaterial": base, "StudsPerTile": studs, **cartes}}, f, indent=2)


# Les seules peintures en 2048 points : ce qu'on voit en grand ou de tout près. Le reste, et tous les reliefs, en 1024 : quatre fois moins
# à télécharger avant de voir le jeu, sans différence à l'écran.
GRANDES = re.compile(r"^(Arachnide_Pattes|Arachnide_Tronc|Decor_Tout|Forge_Tout|Abysse_Tout|Banquise_Tout|Gare_Tout|Usine_Tout|Tempete_Tout|Lune_Base|Lune_Engins|Lune_Roche)_Couleur\.png$|^Lune_Roche_Relief\.png$")


def alleger(dossier, motif):
    from PIL import Image
    for nom in sorted(os.listdir(dossier)):
        if not re.fullmatch(rf"(?:{motif})_(Couleur|Relief)\.png", nom) or GRANDES.match(nom):
            continue
        chemin = os.path.join(dossier, nom)
        image = Image.open(chemin)
        if image.width > 1024:
            image.convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS if nom.endswith("Couleur.png") else Image.Resampling.BOX).save(chemin, optimize=True)
            print(f"{nom} : 1024 points")


def textures(motif):
    dossier = os.path.join(ROOT, "assets", "textures")
    alleger(dossier, motif)
    jeux = images(dossier, motif)
    surfaces = os.path.join(ROOT, "assets", "Surfaces.model.json")
    with open(surfaces, encoding="utf-8") as f:
        arbre = json.load(f)
    connus = {c["Name"]: c["Properties"] for c in arbre["Children"]} | jeux
    for k in jeux:
        jeux[k] = {**connus.get(re.sub("_(Nue|Chrome)$", "", k), {}), **jeux[k]}
    autres = [c for c in arbre["Children"] if c["Name"] not in jeux]
    arbre["Children"] = autres + [{"Name": k, "ClassName": "SurfaceAppearance", "Properties": v} for k, v in jeux.items()]
    with open(surfaces, "w", encoding="utf-8") as f:
        json.dump(arbre, f, indent=2)


def lot(option, sous, genre, mime):
    """Envoie les fichiers de assets/<sous> (ou seulement les noms donnés après l'option)."""
    assets = os.path.join(ROOT, "src", "shared", "Assets.luau")
    dossier = os.path.join(ROOT, "assets", sous)
    choisis = sys.argv[sys.argv.index(option) + 1:]
    for fichier in sorted(os.listdir(dossier)):
        nom = os.path.splitext(fichier)[0]
        if choisis and nom not in choisis:
            continue
        with open(assets, encoding="utf-8") as f:
            texte = f.read()
        if not re.search(rf"\b{nom} = \d+", texte):
            sys.exit(f"{nom} n'est pas dans Assets.luau.")
        numero = envoyer(os.path.join(dossier, fichier), genre, f"Robots {nom}", mime)
        with open(assets, "w", encoding="utf-8") as f:
            f.write(re.sub(rf"\b{nom} = \d+", f"{nom} = {numero}", texte))


def main():
    if "--effets" in sys.argv:
        return lot("--effets", "effets", "Image", "image/png")
    if "--viseurs" in sys.argv:
        return lot("--viseurs", "viseurs", "Image", "image/png")
    if "--interface" in sys.argv:
        return lot("--interface", "interface", "Image", "image/png")
    if "--matieres" in sys.argv:
        return matieres(sys.argv[sys.argv.index("--matieres") + 1:])
    for option, sorte in (("--nues", "Nue"), ("--chromes", "Chrome")):
        if option in sys.argv:
            return textures(rf"{''.join(sys.argv[2:3])}\w+_{sorte}")
    nom = sys.argv[1]
    if "--forme" not in sys.argv:
        textures(rf"{nom}_\w+(?<!_Nue)(?<!_Chrome)")
    if "--textures" in sys.argv:
        return
    assets = os.path.join(ROOT, "src", "shared", "Assets.luau")
    with open(assets, encoding="utf-8") as f:
        texte = f.read()
    if not re.search(rf"\b{nom} = \d+", texte):
        sys.exit(f"{nom} n'est pas dans Assets.luau.")
    noms_justes(os.path.join(ROOT, "assets", "models", f"{nom}.glb"))
    numero = envoyer(os.path.join(ROOT, "assets", "models", f"{nom}.glb"), "Model", f"Robot {nom}", "model/gltf-binary")
    with open(assets, "w", encoding="utf-8") as f:
        f.write(re.sub(rf"\b{nom} = \d+", f"{nom} = {numero}", texte))


if __name__ == "__main__":
    main()
