"""Image d'un menu du jeu sans Roblox : place les objets donnés par dev/tests/lib/ecran.luau comme le ferait Roblox, puis photographie avec Chromium.
  lune run dev/tests/menu.test.luau menu.json && python3 tools/apercu_menu.py menu.json image.png
Les polices diffèrent un peu de celles de Roblox ; les places, tailles et couleurs sont les vraies."""
import base64, html, json, os, re, subprocess, sys, tempfile

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NOTRES = {}
for nom, numero in re.findall(r"(Viseur\w+) = (\d+)", open(os.path.join(RACINE, "src/shared/Assets.luau")).read()):
    f = os.path.join(RACINE, "assets/viseurs", nom + ".png")
    if os.path.exists(f):
        NOTRES[numero] = "data:image/png;base64," + base64.b64encode(open(f, "rb").read()).decode()

rgb = lambda c, a=1.0: f"rgba({c[0]},{c[1]},{c[2]},{a:.3f})"
mesure = lambda u, p: u[0] * p + u[1]
fils = lambda o, classe: next((e for e in o["Enfants"] if e["Classe"] == classe), None)
DESSINES = {"Frame", "TextLabel", "TextButton", "TextBox", "ImageLabel", "ScrollingFrame", "ScreenGui"}


def boite(o, large, haut, defile=0):
    """HTML d'un objet dans un parent de cette taille."""
    if not o.get("Visible", True):
        return ""
    l, h = mesure(o["Size"][:2], large), mesure(o["Size"][2:], haut)
    x = mesure(o["Position"][:2], large) - o["AnchorPoint"][0] * l
    y = mesure(o["Position"][2:], haut) - o["AnchorPoint"][1] * h
    return poser(o, x, y, l, h, defile)


def poser(o, x, y, l, h, defile=0):
    clair, texte = o.get("BackgroundTransparency", 0), o["Classe"] in ("TextLabel", "TextButton", "TextBox")
    s = [f"left:{x:.2f}px;top:{y:.2f}px;width:{l:.2f}px;height:{h:.2f}px;z-index:{o.get('ZIndex', 1)}"]
    degrade, coin, bord = fils(o, "UIGradient"), fils(o, "UICorner"), fils(o, "UIStroke")
    if clair < 1:
        s.append(f"background:{rgb(o['BackgroundColor3'], 1 - clair)}")
        if degrade:
            points = ",".join(f"{rgb(c)} {t * 100:.0f}%" for t, c in degrade["Color"])
            s.append(f"background:linear-gradient({90 + degrade.get('Rotation', 0)}deg,{points})")
    if coin:
        c = coin["CornerRadius"]; s.append(f"border-radius:{min(c[0] * min(l, h) + c[1], min(l, h) / 2):.2f}px")
    lettres = bord and texte and bord.get("ApplyStrokeMode") != "Border"  # le trait suit les lettres, pas la boîte
    if bord and bord.get("Enabled", True) and not lettres:
        s.append(f"box-shadow:0 0 0 {bord['Thickness']}px {rgb(bord['Color'], 1 - bord.get('Transparency', 0))}")
    if o.get("Rotation"):
        s.append(f"transform:rotate({o['Rotation']}deg)")
    if o.get("ClipsDescendants") or o["Classe"] == "ScrollingFrame":
        s.append("overflow:hidden")
    dedans = ""
    if texte:
        contenu, couleur = o["Text"], o["TextColor3"]
        if o["Classe"] == "TextBox" and not contenu:
            contenu = o.get("PlaceholderText", "")
        cote = {"Left": "flex-start", "Center": "center", "Right": "flex-end"}[o["TextXAlignment"]]
        place = {"Top": "flex-start", "Center": "center", "Bottom": "flex-end"}[o["TextYAlignment"]]
        marge = fils(o, "UIPadding"); m = marge["PaddingLeft"][1] if marge else 0
        dedans = (f"<div style='position:absolute;inset:0;padding:0 {m}px;box-sizing:border-box;display:flex;overflow:hidden;justify-content:{cote};align-items:{place};"
                  f"color:{rgb(couleur)};font-size:{o['TextSize'] * .93:.1f}px;white-space:{'pre-wrap' if o.get('TextWrapped') else 'pre'};{'paint-order:stroke fill;-webkit-text-stroke:3px ' + rgb(bord['Color'], 1 - bord.get('Transparency', 0)) + ';' if lettres else ''}text-align:{o['TextXAlignment'].lower()}'><span>{html.escape(contenu)}</span></div>")
    if o["Classe"] == "ImageLabel" and o.get("Image"):
        numero = re.search(r"\d{4,}", o["Image"]).group(); source = NOTRES.get(numero)
        if source:
            dedans = (f"<div style='position:absolute;inset:0;opacity:{1 - o.get('ImageTransparency', 0)};background:{rgb(o['ImageColor3'])};"
                      f"-webkit-mask:url({source}) center/contain no-repeat'></div>")
        else:
            dedans = "<div style='position:absolute;inset:0;border:1px dashed #fff;color:#fff;font-size:10px'>image du joueur</div>"
    pile = fils(o, "UIListLayout")
    if pile:
        bas, enfants = 0, ""
        for e in sorted((e for e in o["Enfants"] if e["Classe"] in DESSINES and e.get("Visible", True)), key=lambda e: e.get("LayoutOrder", 0)):
            el, eh = mesure(e["Size"][:2], l), mesure(e["Size"][2:], h)
            enfants += poser(e, 0, bas, el, eh); bas += eh + pile["Padding"][1]
        monte = max(min(defile, bas - h), 0)
        dedans += f"<div style='position:absolute;left:0;top:{-monte}px;width:100%;height:{bas}px'>{enfants}</div>"
        if bas > h:
            dedans += f"<div style='position:absolute;right:0;top:{monte / bas * h}px;width:6px;height:{h / bas * h}px;background:rgb(255,122,26)'></div>"
    else:
        dedans += "".join(boite(e, l, h, defile) for e in o["Enfants"] if e["Classe"] in DESSINES)
    return f"<div style='position:absolute;{';'.join(s)}'>{dedans}</div>"


if __name__ == "__main__":
    vues = json.load(open(sys.argv[1])); col = 2; L, H = 700, 500; lignes = -(-len(vues) // col); corps = ""
    for i, vue in enumerate(vues):
        o = vue["Arbre"]; o["Visible"] = True
        corps += (f"<div style='position:absolute;left:{i % col * L}px;top:{i // col * H}px;width:{L}px;height:{H}px;background:linear-gradient(120deg,#59616b,#8b939c)'>"
                  f"<div style='position:absolute;left:20px;top:4px;color:#fff;font-size:13px'>{html.escape(vue['Nom'])}</div>{boite(o, L, H + 16, vue['Bas'])}</div>")
    page = tempfile.NamedTemporaryFile("w", suffix=".html", delete=False)
    page.write(f"<meta charset=utf-8><body style='margin:0;font-family:Montserrat,Poppins,\"DejaVu Sans\",sans-serif;font-weight:600'>{corps}</body>"); page.close()
    subprocess.run(["node", "-e", "const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:+process.argv[3],height:+process.argv[4]},deviceScaleFactor:2});"
                    "await p.goto('file://'+process.argv[1]);await p.screenshot({path:process.argv[2]});await b.close()})()", page.name, sys.argv[2], str(col * L), str(lignes * H)], check=True)
    os.unlink(page.name)
