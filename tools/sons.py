"""Les sons du jeu viennent de la bibliothèque Pro Sound Effects de Roblox (src/shared/Sons.luau) : rien à fabriquer ni à envoyer.
  python3 tools/sons.py                    vérifie que chaque id existe, vient bien de cette bibliothèque, et que chaque nom joué est dans la table
  python3 tools/sons.py "metal hit" ...    cherche dans la bibliothèque : id, durée, description"""
import glob, json, os, re, sys, urllib.parse, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUTEUR = 7462895450  # ProSoundEffects, compte vérifié
API = "https://apis.roblox.com/toolbox-service/v1"


def lire(url):
    with urllib.request.urlopen(url, timeout=30) as r:
        return json.load(r)["data"]


def details(ids):
    return [x for k in range(0, len(ids), 30) for x in lire(f"{API}/items/details?assetIds={','.join(map(str, ids[k:k + 30]))}")]


def chercher(mots):
    ids = [x["id"] for x in lire(f"{API}/marketplace/3?limit=30&keyword={urllib.parse.quote(mots)}&creatorType=1&creatorTargetId={AUTEUR}")]
    for x in details(ids) if ids else []:
        a = x["asset"]
        if x["creator"]["id"] == AUTEUR:
            print(f"  {a['id']}  {a['duration']:>3} s  {a['description'].splitlines()[0][:110]}")


def verifier():
    table = open(os.path.join(ROOT, "src/shared/Sons.luau"), encoding="utf-8").read()
    table = table[table.index("local Sons:"):]
    noms = set(re.findall(r"^\t(\w+) = \{", table, re.M))
    ids = sorted({int(i) for bloc in re.findall(r"Ids = \{([^}]*)\}", table) for i in bloc.split(",")})
    bons = {x["asset"]["id"] for x in details(ids) if x["creator"]["id"] == AUTEUR}
    faux = [i for i in ids if i not in bons]
    joues = set()
    for f in glob.glob(os.path.join(ROOT, "src/**/*.luau"), recursive=True):
        t = open(f, encoding="utf-8").read()
        for appel in re.findall(r"(?:SonController\.(?:jouer|boucle|charger)|jouerSon)\(([^\n]*)", t):
            joues |= set(re.findall(r'"(\w+)"', appel))
        if "/Cartes/" in f:
            joues |= set(re.findall(r'^\tSon = "(\w+)"', t, re.M))
            joues |= {"Sol" + nom for nom in re.findall(r'^c\.Sol = "(\w+)"', t, re.M)}  # sous les pas
    joues -= {"Epee"}
    print(f"{len(noms)} sons, {len(ids)} enregistrements")
    for titre, liste in (("introuvables ou d'ailleurs", faux), ("joués mais absents de la table", sorted(joues - noms)), ("jamais joués", sorted(noms - joues))):
        if liste:
            print(f"! {titre} : {', '.join(map(str, liste))}")
    return not faux and joues <= noms


if len(sys.argv) > 1:
    for mots in sys.argv[1:]:
        print("==", mots)
        chercher(mots)
else:
    sys.exit(0 if verifier() else 1)
