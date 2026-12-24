"""Image d'une interface du jeu sans Roblox : donne à Chromium les objets rendus par dev/tests/lib/ecran.luau, placés et habillés comme le ferait Roblox.
  lune run dev/tests/menu.test.luau menu.json && python3 tools/apercu_menu.py menu.json image.png [colonnes] [largeur x hauteur d'une vue]
Une vue : { Nom, Bas (défilement), Arbre, Taille?, Echelle? }. Les polices sont les vraies (Google Fonts, gardées dans ~/.cache/robots-polices) ; `TextSize`
est la hauteur de la ligne, comme dans Roblox. --large : texte 15 % plus gros, pour voir ce qui serait juste."""
import base64, functools, html, io, json, os, re, subprocess, sys, tempfile, urllib.request
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NOTRES = {}
for nom, numero in re.findall(r"(\w+) = (\d+)", open(os.path.join(RACINE, "src/shared/Assets.luau")).read()):
    for dossier in ("viseurs", "interface"):
        f = os.path.join(RACINE, "assets", dossier, nom + ".png")
        if os.path.exists(f):
            NOTRES[numero] = f
LARGE = 1.15 if "--large" in sys.argv else 1.0
GRAISSES = {400: "Regular", 500: "Medium", 600: "SemiBold", 700: "Bold", 800: "ExtraBold", 900: "Black"}
LIGNE = {"Rajdhani": 1.276, "Barlow": 1.2, "Montserrat": 1.219}  # hauteur de ligne pour une taille de 1
utiles = set()


def police(o):
    famille, graisse = o.get("FontFace") or ("Montserrat", 600)
    famille = {"12187375422": "Rajdhani", "12187372847": "Barlow"}.get(famille, famille)
    if famille not in ("Rajdhani", "Barlow"):
        famille = "Montserrat"
    utiles.add((famille, graisse))
    return famille, graisse


def styles():
    cache = os.path.expanduser("~/.cache/robots-polices"); os.makedirs(cache, exist_ok=True); s = ""
    for famille, graisse in sorted(utiles):
        nom = "Montserrat%5Bwght%5D" if famille == "Montserrat" else f"{famille}-{GRAISSES[graisse]}"; f = os.path.join(cache, nom + ".ttf")
        if not os.path.exists(f):
            with urllib.request.urlopen(f"https://raw.githubusercontent.com/google/fonts/main/ofl/{famille.lower()}/{nom}.ttf", timeout=60) as r:
                open(f, "wb").write(r.read())
        s += f"@font-face{{font-family:{famille};font-weight:{graisse};src:url(data:font/ttf;base64,{base64.b64encode(open(f, 'rb').read()).decode()})}}"
    return s


@functools.lru_cache(None)
def teinte(numero, couleur, rect):
    """Notre image, avec sa couleur et découpée, prête pour la page."""
    im = Image.open(NOTRES[numero]).convert("RGBA")
    if rect:
        im = im.crop(rect)
    r, g, b, a = im.split(); r, g, b = (x.point([v * k // 255 for v in range(256)]) for x, k in zip((r, g, b), couleur))
    t = io.BytesIO(); Image.merge("RGBA", (r, g, b, a)).save(t, "PNG")
    return "data:image/png;base64," + base64.b64encode(t.getvalue()).decode()


rgb = lambda c, a=1.0: f"rgba({c[0]},{c[1]},{c[2]},{a:.3f})"
mesure = lambda u, p: u[0] * p + u[1]
fils = lambda o, classe: next((e for e in o["Enfants"] if e["Classe"] == classe), None)
TEXTES = {"TextLabel", "TextButton", "TextBox"}
IMAGES = {"ImageLabel", "ImageButton"}
DESSINES = TEXTES | IMAGES | {"Frame", "ScrollingFrame", "ScreenGui", "CanvasGroup", "BillboardGui"}


def taille_texte(o):
    famille, _ = police(o)
    return o["TextSize"] / LIGNE[famille] * LARGE


def longueur(o):
    """Largeur du texte, pour les objets qui s'y ajustent."""
    from PIL import ImageFont
    famille, graisse = police(o); styles()
    nom = "Montserrat%5Bwght%5D" if famille == "Montserrat" else f"{famille}-{GRAISSES[graisse]}"
    return ImageFont.truetype(os.path.expanduser(f"~/.cache/robots-polices/{nom}.ttf"), 200).getlength(o["Text"]) / 200 * taille_texte(o)


def dimensions(o, large, haut):
    l, h = mesure(o["Size"][:2], large), mesure(o["Size"][2:], haut)
    if o.get("AutomaticSize") in ("X", "XY"):
        m = fils(o, "UIPadding"); m = m["PaddingLeft"][1] + m["PaddingRight"][1] if m else 0
        pile = fils(o, "UIListLayout"); e = [e for e in o["Enfants"] if e["Classe"] in DESSINES and e.get("Visible", True)]
        if o["Classe"] in TEXTES:
            l = max(l, longueur(o) + m)
        elif pile and pile.get("FillDirection") == "Horizontal":
            l = max(l, m + sum(dimensions(x, 0, h)[0] for x in e) + pile["Padding"][1] * max(len(e) - 1, 0))
        else:
            l = max([l] + [m + mesure(x["Position"][:2], 0) + dimensions(x, 0, h)[0] for x in e])
    if o.get("AutomaticSize") in ("Y", "XY") and fils(o, "UIListLayout"):
        m = fils(o, "UIPadding"); h = max(h, (m["PaddingTop"][1] + m["PaddingBottom"][1] if m else 0) + sum(dimensions(x, l, 0)[1] for x in o["Enfants"] if x["Classe"] in DESSINES and x.get("Visible", True)))
    return l, h


def boite(o, large, haut, defile=0):
    """HTML d'un objet dans un parent de cette taille."""
    if not o.get("Visible", True):
        return ""
    if o["Classe"] == "ScreenGui":
        return poser(o, 0, 0, large, haut, defile)
    l, h = dimensions(o, large, haut); k = (fils(o, "UIScale") or {}).get("Scale", 1)
    x = mesure(o["Position"][:2], large) - o["AnchorPoint"][0] * l * k
    y = mesure(o["Position"][2:], haut) - o["AnchorPoint"][1] * h * k
    return poser(o, x, y, l, h, defile, k)


def poser(o, x, y, l, h, defile=0, k=1):
    clair, texte = o.get("BackgroundTransparency", 0), o["Classe"] in TEXTES
    s = [f"left:{x:.2f}px;top:{y:.2f}px;width:{l:.2f}px;height:{h:.2f}px;z-index:{o.get('ZIndex', 1)}"]
    degrade, coin, bord = fils(o, "UIGradient"), fils(o, "UICorner"), fils(o, "UIStroke")
    if o["Classe"] == "ScreenGui": clair = 1
    if clair < 1:
        s.append(f"background:{rgb(o['BackgroundColor3'], 1 - clair)}")
        if degrade:
            sens = f"linear-gradient({90 + degrade.get('Rotation', 0)}deg,"
            s.append("background:" + sens + ",".join(f"{rgb([round(a * b / 255) for a, b in zip(c, o['BackgroundColor3'])])} {t * 100:.0f}%" for t, c in degrade["Color"]) + ")")
            s.append("opacity:%.3f" % (1 - clair))
    if degrade and isinstance(degrade.get("Transparency"), list):
        s.append(f"-webkit-mask-image:linear-gradient({90 + degrade.get('Rotation', 0)}deg," + ",".join(f"rgba(0,0,0,{1 - v:.3f}) {t * 100:.0f}%" for t, v in degrade["Transparency"]) + ")")
    if coin:
        c = coin["CornerRadius"]; s.append(f"border-radius:{min(c[0] * min(l, h) + c[1], min(l, h) / 2):.2f}px")
    lettres = bord and texte and bord.get("ApplyStrokeMode") != "Border"  # le trait suit les lettres, pas la boîte
    if bord and bord.get("Enabled", True) and not lettres:
        s.append(f"box-shadow:0 0 0 {bord['Thickness']}px {rgb(bord['Color'], 1 - bord.get('Transparency', 0))}")
    if k != 1:
        s.append(f"transform-origin:0 0;transform:scale({k:.4f})")
    if o.get("Rotation"):
        s.append(f"transform:rotate({o['Rotation']}deg)")
    if o.get("ClipsDescendants") or o["Classe"] == "ScrollingFrame":
        s.append("overflow:hidden")
    dedans = ""
    if texte:
        contenu, couleur = o["Text"], o["TextColor3"]
        if o["Classe"] == "TextBox" and not contenu:
            contenu, couleur = o.get("PlaceholderText", ""), [140, 146, 156]
        cote = {"Left": "flex-start", "Center": "center", "Right": "flex-end"}[o["TextXAlignment"]]
        place = {"Top": "flex-start", "Center": "center", "Bottom": "flex-end"}[o["TextYAlignment"]]
        marge = fils(o, "UIPadding"); m, d = (marge["PaddingLeft"][1], marge["PaddingRight"][1]) if marge else (0, 0)
        famille, graisse = police(o); corps, lignes = taille_texte(o), contenu.count("\n") + 1
        if o.get("TextScaled"):
            borne = fils(o, "UITextSizeConstraint"); corps = min(h / LIGNE[famille] / lignes, (borne["MaxTextSize"] if borne else 100) / LIGNE[famille], corps * l / max(longueur(o), 1))
        if o.get("TextTransparency", 0) < 1:
            dedans = (f"<div style='position:absolute;inset:0;padding:0 {d}px 0 {m}px;box-sizing:border-box;display:flex;overflow:{'visible' if lettres else 'hidden'};justify-content:{cote};align-items:{place};"
                      f"color:{rgb(couleur, 1 - o.get('TextTransparency', 0))};font:{graisse} {corps:.2f}px/{LIGNE[famille]} {famille};white-space:{'pre-wrap' if o.get('TextWrapped') else 'pre'};"
                      f"{'paint-order:stroke fill;-webkit-text-stroke:' + str(bord['Thickness'] * 2) + 'px ' + rgb(bord['Color'], 1 - bord.get('Transparency', 0)) + ';' if lettres else ''}text-align:{o['TextXAlignment'].lower()}'><span>{html.escape(contenu)}</span></div>")
    if o["Classe"] in IMAGES and o.get("Image"):
        numero = re.search(r"\d{4,}", o["Image"]).group(); plein = 1 - o.get("ImageTransparency", 0)
        if numero in NOTRES:
            a, b = o.get("ImageRectOffset", [0, 0]), o.get("ImageRectSize", [0, 0])
            url = teinte(numero, tuple(o["ImageColor3"]), tuple(int(v) for v in (a[0], a[1], a[0] + b[0], a[1] + b[1])) if b[0] else None)
            if o.get("ScaleType") == "Slice":
                c, n = o["SliceCenter"], Image.open(NOTRES[numero]).size; e = o["SliceScale"]; c = (c[1], n[0] - c[2], n[1] - c[3], c[0])
                fond = f"border-style:solid;border-width:{' '.join(f'{v * e:.2f}px' for v in c)};border-image:url({url}) {' '.join(f'{v:.0f}' for v in c)} fill stretch"
            elif o.get("ScaleType") == "Tile":
                t = o["TileSize"]; fond = f"background:url({url}) 0 0/{mesure(t[:2], l):.2f}px {mesure(t[2:], h):.2f}px"
            else:
                fond = f"background:url({url}) center/100% 100% no-repeat"
            dedans = f"<div style='position:absolute;inset:0;box-sizing:border-box;opacity:{plein:.3f};{fond}'></div>"
        else:
            dedans = "<div style='position:absolute;inset:0;border:1px dashed #fff;color:#fff;font-size:10px'>image du joueur</div>"
    pile = fils(o, "UIListLayout"); marge = fils(o, "UIPadding") if not texte else None
    g, hm = (marge["PaddingLeft"][1], marge.get("PaddingTop", [0, 0])[1]) if marge else (0, 0); d = marge["PaddingRight"][1] if marge else 0
    vus = [e for e in o["Enfants"] if e["Classe"] in DESSINES and e.get("Visible", True)]
    if pile and pile.get("FillDirection") == "Horizontal":
        x0 = g
        for e in sorted(vus, key=lambda e: e.get("LayoutOrder", 0)):
            el, eh = dimensions(e, l, h); dedans += poser(e, x0, (h - eh) / 2, el, eh); x0 += el + pile["Padding"][1]
    elif pile:
        bas, enfants = 0, ""
        for e in sorted(vus, key=lambda e: e.get("LayoutOrder", 0)):
            el, eh = dimensions(e, l - g - d, h)
            enfants += poser(e, 0, bas, el, eh); bas += eh + pile["Padding"][1]
        monte = max(min(defile, bas - h), 0) if o["Classe"] == "ScrollingFrame" else 0
        dedans += f"<div style='position:absolute;left:{g}px;top:{hm - monte}px;width:calc(100% - {g + d}px);height:{bas}px'>{enfants}</div>"
        if o["Classe"] == "ScrollingFrame" and bas > h:
            dedans += f"<div style='position:absolute;right:0;top:{monte / bas * h}px;width:6px;height:{h / bas * h}px;background:rgb(255,122,26)'></div>"
    else:
        interieur = "".join(boite(e, l - g - d, h, defile) for e in vus)
        dedans += f"<div style='position:absolute;left:{g}px;top:{hm}px;width:{l - g - d}px;height:{h}px'>{interieur}</div>" if g or hm else interieur
    return f"<div style='position:absolute;{';'.join(s)}'>{dedans}</div>"


def photographier(corps, large, haut, sortie, net=2):
    page = tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8")
    page.write(f"<meta charset=utf-8><style>{styles()}div{{isolation:auto}}</style><body style='margin:0'>{corps}</body>"); page.close()
    subprocess.run(["node", "-e", "const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:+process.argv[3],height:+process.argv[4]},deviceScaleFactor:+process.argv[5]});"
                    "await p.goto('file://'+process.argv[1]);await p.evaluate(()=>document.fonts.ready);await p.screenshot({path:process.argv[2]});await b.close()})()", page.name, sortie, str(large), str(haut), str(net)], check=True)
    os.unlink(page.name)


FOND = "linear-gradient(120deg,#59616b,#8b939c)"
if __name__ == "__main__":
    mots = [x for x in sys.argv[1:] if not x.startswith("--")]
    vues = json.load(open(mots[0])); col = int(mots[2]) if len(mots) > 2 else 2; L, H = map(int, mots[3].split("x")) if len(mots) > 3 else (760, 520); corps = ""
    if not isinstance(vues, list): vues = [vues]
    for i, vue in enumerate(vues):
        o = vue["Arbre"]; o["Visible"] = True; l, h = vue.get("Taille") or (L, H + 16)
        corps += (f"<div style='position:absolute;left:{i % col * L}px;top:{i // col * H}px;width:{L}px;height:{H}px;overflow:hidden;background:{FOND}'>{boite(o, l, h, vue.get('Bas', 0))}"
                  f"<div style='position:absolute;left:20px;top:2px;color:#fff;font:13px sans-serif;z-index:99'>{html.escape(vue['Nom'])}</div></div>")
    photographier(corps, col * L, -(-len(vues) // col) * H, mots[1], 1 if "--petit" in sys.argv else 2)
