"""Monte l'aperçu de la cinématique : les images de apercu_carte.py --film, plus les bandes, les touches, et le titre (sans son : ceux du jeu sont chez Roblox).
  lune run dev/tests/film.test.luau film.json 12
  python3 tools/modeles/apercu_carte.py cartes.json Hangar images --film film.json --res 640 --qualite 8 [--part 0/2, --part 1/2]
  python3 tools/modeles/apercu_film.py film.json images sortie.mp4 [images par seconde : 12]
Les effets de particules (flammes, cratère, ondes) n'y sont pas : seul Roblox les montre."""
import json, os, re, subprocess, sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
film, dossier, sortie = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3]
ips = float(sys.argv[4]) if len(sys.argv) > 4 else 12
txt = open(os.path.join(ROOT, "src/shared/Film/Ouverture.luau"), encoding="utf-8").read()
nombre = lambda x: float(x) if re.match(r"[\d.]+$", x) else float(re.search(x + r"\b[^=\n]*= (.*)", txt)[1].split(",")[re.search(r"local (.*" + x + r".*?) =", txt)[1].split(", ").index(x)])
pauses = [(float(a), t) for a, t in re.findall(r'\{ A = ([\d.]+), (?:Texte = "(\w+)", )?Rythme', txt)]
evenements = [(nombre(a), n, int(k or 1)) for a, n, k in re.findall(r'\{ A = ([\w.]+), Nom = "(\w+)"(?:, N = (\d))? \}', txt)]
police = lambda n: ImageFont.truetype(next(p for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf") if os.path.exists(p)), n)


def instant(a):
    return next(i for i, f in enumerate(film) if f["T"] >= a) / ips


w, h = Image.open(os.path.join(dossier, "f_0000.png")).size
ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", str(ips), "-i", "-", "-c:v", "libx264", "-crf", "19", "-pix_fmt", "yuv420p", "-movflags", "+faststart", sortie], stdin=subprocess.PIPE)
titre = instant(next(a for a, n, _ in evenements if n == "Titre"))
for i, f in enumerate(film):
    im = Image.open(os.path.join(dossier, f"f_{i:04d}.png")).convert("RGB"); d = ImageDraw.Draw(im, "RGBA")
    b = int(h * .105 * f["Bandes"]); d.rectangle((0, 0, w, b), fill=(0, 0, 0)); d.rectangle((0, h - b, w, h), fill=(0, 0, 0))
    # Le temps n'avance presque plus : on attend le joueur.
    if i and f["T"] - film[i - 1]["T"] < .4 / ips:
        action = min(pauses, key=lambda p: abs(p[0] - f["T"]))[1]
        p1, p2 = police(h // 26), police(h // 17); touche = "N'IMPORTE QUELLE TOUCHE" if action else "APPUIE SUR N'IMPORTE QUELLE TOUCHE"
        l1, l2 = d.textlength(touche, p1) + 24, d.textlength(action, p2); x = (w - l1 - l2 - 14) / 2; y = h * .77
        d.rounded_rectangle((x, y - h * .042, x + l1, y + h * .042), 8, fill=(255, 122, 26)); d.text((x + 12, y), touche, font=p1, fill=(8, 9, 12), anchor="lm"); d.text((x + l1 + 14, y), action, font=p2, fill=(255, 255, 255), anchor="lm")
    u = i / ips - titre
    if u > 0:
        e = 1 - (1 - min(u / .5, 1)) ** 3; k = 1.35 + (.98 - 1.35) * e + .008 * u; al = int(255 * min(u / .22, 1))
        d.text((w / 2, h * .22), "MECHA ROBOTNICS", font=police(int(w / 14 * k)), fill=(255, 255, 255, al), anchor="mm")
        d.rectangle((w / 2 - w * .19 * e, h * .31, w / 2 + w * .19 * e, h * .31 + 2), fill=(255, 122, 26, al))
    if f["Noir"] > 0: im = Image.blend(im, Image.new("RGB", (w, h)), min(f["Noir"], 1))
    ff.stdin.write(im.tobytes())
ff.stdin.close(); ff.wait(); print(sortie, len(film), "images")
