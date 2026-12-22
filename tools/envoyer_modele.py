"""Envoie un modèle 3D de assets/models dans l'inventaire Roblox et écrit son id dans
src/shared/Assets.luau. L'objet est privé (utilisable seulement par les jeux de son créateur).

  python3 tools/envoyer_modele.py Arachnide

CreatorUserId : tools/roblox.json. Clé : variable ROBLOX_API_KEY, jamais affichée.
"""
import json, os, re, sys, time, urllib.error, urllib.request, uuid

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


def main():
    nom = sys.argv[1]
    assets = os.path.join(ROOT, "src", "shared", "Assets.luau")
    with open(assets, encoding="utf-8") as f:
        texte = f.read()
    if not re.search(rf"\b{nom} = \d+", texte):
        sys.exit(f"{nom} n'est pas dans Assets.luau.")
    with open(os.path.join(ROOT, "tools", "roblox.json"), encoding="utf-8") as f:
        createur = json.load(f)["CreatorUserId"]
    with open(os.path.join(ROOT, "assets", "models", f"{nom}.glb"), "rb") as f:
        contenu = f.read()
    demande = json.dumps({"assetType": "Model", "displayName": f"Robot {nom}", "description": "Robot du jeu.",
                          "creationContext": {"creator": {"userId": str(createur)}}})
    b = uuid.uuid4().hex
    corps = (f'--{b}\r\nContent-Disposition: form-data; name="request"\r\nContent-Type: application/json\r\n\r\n{demande}\r\n'
             f'--{b}\r\nContent-Disposition: form-data; name="fileContent"; filename="{nom}.glb"\r\n'
             "Content-Type: model/gltf-binary\r\n\r\n").encode() + contenu + f"\r\n--{b}--\r\n".encode()
    op = requete("POST", f"{API}/assets", corps, {"Content-Type": f"multipart/form-data; boundary={b}"})
    for _ in range(60):
        if op.get("done"):
            break
        time.sleep(3)
        op = requete("GET", f"{API}/{op.get('path') or 'operations/' + op['operationId']}")
    if not op.get("done") or op.get("error"):
        sys.exit(f"Roblox n'a pas accepté le modèle : {op}")
    numero = op["response"]["assetId"]
    with open(assets, "w", encoding="utf-8") as f:
        f.write(re.sub(rf"\b{nom} = \d+", f"{nom} = {numero}", texte))
    print(f"{nom} envoyé : id {numero}, contrôle : {op['response'].get('moderationResult')}")


if __name__ == "__main__":
    main()
