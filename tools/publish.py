"""Construit le jeu de robots avec Rojo et l'envoie sur Roblox (Open Cloud).

  python3 tools/publish.py --dry-run   construit et montre la cible, n'envoie rien
  python3 tools/publish.py             version ENREGISTRÉE (visible dans Studio, pas en ligne)
  python3 tools/publish.py --publish   version EN LIGNE pour les joueurs

Cible : UniverseId et PlaceId de tools/roblox.json, et nulle part ailleurs.
Clé : variable ROBLOX_API_KEY, jamais affichée.
Attention : l'envoi remplace le contenu du lieu ; les retouches faites dans Studio sont perdues.
"""
import argparse, json, os, subprocess, sys, time, urllib.error, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build", "Robots.rbxl")
# Identifiants de Moui Barley (univers et lieu) : la clé y a accès, on refuse donc toujours.
INTERDITS = {"10784648048", "123181222542421"}


def verifier(ids):
    """Renvoie (univers, lieu) ou arrête tout si la cible est absente ou interdite."""
    univers, lieu = (str(ids.get(n) or "").strip() for n in ("UniverseId", "PlaceId"))
    if not (univers.isdigit() and lieu.isdigit()):
        sys.exit("Il manque UniverseId ou PlaceId dans tools/roblox.json.")
    if {univers, lieu} & INTERDITS:
        sys.exit("REFUSÉ : cette cible est le jeu Moui Barley.")
    return univers, lieu


def envoyer(univers, lieu, mode):
    url = f"https://apis.roblox.com/universes/v1/{univers}/places/{lieu}/versions?versionType={mode}"
    with open(BUILD, "rb") as f:
        contenu = f.read()
    for essai in range(4):
        req = urllib.request.Request(url, data=contenu, method="POST", headers={
            "x-api-key": os.environ["ROBLOX_API_KEY"].strip(), "Content-Type": "application/octet-stream"})
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                return json.load(r)["versionNumber"]
        except urllib.error.HTTPError as e:
            message = e.read().decode(errors="replace")[:300]
            occupe = "Server is busy" in message  # Roblox répond alors 400
            if (e.code in (409, 429) or occupe) and essai < 3:
                print("Roblox est occupé, nouvel essai...")
                time.sleep(60 if occupe else 3 * (essai + 1))
                continue
            sys.exit(f"Échec HTTP {e.code} : {message}")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--publish", action="store_true")
    p.add_argument("--dry-run", action="store_true")
    a = p.parse_args()
    os.makedirs(os.path.dirname(BUILD), exist_ok=True)
    subprocess.run(["rojo", "build", "-o", BUILD], cwd=ROOT, check=True)
    with open(os.path.join(ROOT, "tools", "roblox.json"), encoding="utf-8") as f:
        univers, lieu = verifier(json.load(f))
    mode = "Published" if a.publish else "Saved"
    print(f"Cible : univers {univers}, lieu {lieu}, {mode}")
    if not a.dry_run:
        print(f"Terminé : version {envoyer(univers, lieu, mode)} ({mode})")


if __name__ == "__main__":
    main()
