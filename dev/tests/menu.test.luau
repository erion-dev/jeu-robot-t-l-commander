--[[
	Menu des paramètres : fait tourner le vrai code sur un faux écran (lib/ecran), appuie sur tout, essaie les images et les codes de viseur.
	  lune run dev/tests/menu.test.luau [menu.json]    (le fichier sert à tools/apercu_menu.py)
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local ecran = require("./lib/ecran")

local rien = function() end
local Enum = require("@lune/roblox").Enum :: any

-- ---- Ce que le menu trouve autour de lui
local joueur = ecran.creer("Folder")
local dossier = ecran.creer("Folder")
dossier.Name = "PlayerGui"
dossier.Parent = joueur
local entrees = ecran.creer("Folder")
local images = ecran.creer("Folder")
local ecriture: any = nil
local function service(o: any, plus: any): any
	return setmetatable(plus, { __index = o })
end
ecran.services.Players = { LocalPlayer = joueur }
ecran.services.RunService = service(images, {})
ecran.services.GuiService = {}
ecran.services.SoundService = ecran.creer("Folder")
ecran.services.ContextActionService = { BindAction = rien, BindActionAtPriority = rien, UnbindAction = rien }
ecran.services.UserInputService = service(entrees, {
	TouchEnabled = true, KeyboardEnabled = true, MouseEnabled = true, MouseIconEnabled = false,
	GetLastInputType = function()
		return Enum.UserInputType.Keyboard
	end,
	GetStringForKeyCode = function()
		return ""
	end,
	GetFocusedTextBox = function()
		return ecriture
	end,
})
local fiches: { [number]: any } = {
	[4048495272] = { AssetTypeId = 13, Name = "Crosshair" }, [777777] = { AssetTypeId = 1, Name = "[ Content Deleted ]" }, [888888] = { AssetTypeId = 10, Name = "Un modèle" },
	[999999] = { AssetTypeId = 1, Name = "Privée" },
}
ecran.services.MarketplaceService = { GetProductInfoAsync = function(_, id: number)
	return assert(fiches[id], "introuvable")
end }
ecran.services.ContentProvider = { PreloadAsync = function(_, liste: any, dire: any)
	dire("", if liste[1].Image:find("999999") then Enum.AssetFetchStatus.Failure else Enum.AssetFetchStatus.Success)
end }
ecran.modules["src/client/Controllers/DecorController.luau"] = { arene = function()
	return false
end }
ecran.modules["src/client/Controllers/ViseeController.luau"] = { liberer = rien }
local vraies = ecran.charger("src/client/Controllers/PreferencesController.luau")
vraies.demarrer()

local Preferences = ecran.charger("src/shared/Reglages/Preferences.luau")
local Viseur = ecran.charger("src/shared/Reglages/Viseur.luau")
local Assets = ecran.charger("src/shared/Assets.luau")
local Menu = ecran.charger("src/client/Controllers/ReglagesController.luau")
Menu.demarrer()
Menu.montrer(true)
local gui = dossier:WaitForChild("Reglages")
local cadre = gui:WaitForChild("Menu")
local page = cadre:WaitForChild("Viseur")

local function v(): any
	return vraies.valeurs()
end
local function avis(): string
	return cadre:WaitForChild("Avis").Text
end
local function appuyer(ou: any, texte: string)
	for _, t in ecran.tous(ou, "TextLabel") do
		if t.Text == texte and t.Parent:IsA("ImageButton") then
			ecran.tirer(t.Parent, "Activated")
			return
		end
	end
	error(`pas de bouton « {texte} »`)
end
local function ligneDe(texte: string): any
	for _, t in ecran.tous(page, "TextLabel") do
		if t.Text == texte then
			return t.Parent
		end
	end
	error(`pas de ligne « {texte} »`)
end
local function visible(texte: string): boolean
	return ligneDe(texte).Visible
end
local vues: { any } = {}
local function photo(nom: string, bas: number?)
	table.insert(vues, { Nom = nom, Bas = bas or 0, Taille = { 1090, 712 }, Arbre = ecran.arbre(cadre) })
end

for _, nom in { "Touches", "Caméra", "Son et écran", "Viseur" } do
	appuyer(cadre, nom)
end
photo("Viseur de départ")

-- Chaque bouton de la page, puis chaque glissière d'un bout à l'autre : jamais d'erreur, toujours un viseur valable.
local function verifier()
	local propre = Preferences.valider(v())
	for _, cle in Viseur.Cles do
		assert(propre[cle] == v()[cle], `{cle} vaut {v()[cle]}, pas valable`)
	end
	ecran.tirer(images, "RenderStepped", 1 / 60)
end
local boutons = ecran.tous(page, "TextButton")
for _, b in ecran.tous(page, "ImageButton") do
	table.insert(boutons, b)
end
assert(#boutons > 80, `{#boutons} boutons`)
for _, b in boutons do
	ecran.tirer(b, "Activated")
	verifier()
end
for _, z in boutons do
	if z:IsA("TextButton") and z.Text == "" and not z.AutoButtonColor then
		for _, x in { 5000, -5000, 640 } do
			local doigt = { UserInputType = Enum.UserInputType.Touch, Position = { X = x, Y = 0 } }
			ecran.tirer(z, "InputBegan", doigt)
			verifier()
			ecran.tirer(entrees, "InputChanged", doigt)
			ecran.tirer(entrees, "InputEnded", doigt)
		end
	end
end
for _ = 1, 60 do
	appuyer(cadre, "Au hasard")
	verifier()
end
appuyer(cadre, "Viseur de départ")
assert(Viseur.code(v()) == Viseur.code(Preferences.defaut()))

-- Seules les lignes utiles se voient.
assert(not visible("Longueur des traits") and not visible("Ma couleur") and not visible("Donner ma couleur à l'image") and not visible("Image à la place de la forme"))

-- Images : la galerie, un lien, et tout ce que Roblox peut refuser.
local champs = ecran.tous(cadre, "TextBox")
local code, lien = nil, nil
for _, c in champs do
	if c.PlaceholderText:find("MR1") then
		code = c
	else
		lien = c
	end
end
assert(code and lien)
local function coller(texte: string)
	ecran.actif(lien, true)
	lien.Text = texte
	ecran.actif(lien, false)
	appuyer(page, "METTRE")
end
for _, x in { { "bonjour", "Colle le numéro" }, { "123456", "ne trouve rien" }, { "777777", "retiré" }, { "888888", "n'est pas celui" }, { "999999", "n'a pas donné" } } do
	coller(x[1])
	assert(avis():find(x[2], 1, true), `{x[1]} : {avis()}`)
	assert(v().ViseurImage == 0 and not v().ViseurAvecImage)
end
coller("https://create.roblox.com/store/asset/4048495272/Crosshair")
assert(avis():find("Image mise", 1, true) and v().ViseurImage == 4048495272 and v().ViseurAvecImage and not v().ViseurImageCouleur, avis())
assert(visible("Donner ma couleur à l'image") and visible("Taille de l'image") and not visible("Taille") and not visible("Écart du centre") and not visible("Contour"))
local montrees = {}
for _, i in ecran.tous(cadre, "ImageLabel") do
	montrees[i.Image] = true
end
assert(montrees["rbxthumb://type=Asset&id=4048495272&w=420&h=420"] and montrees[`rbxassetid://{Assets.Viseurs.ViseurCible}`])

-- Code d'un ami : bon, puis mauvais.
local ami = Viseur.code(Preferences.valider({ ViseurForme = "Fleches", ViseurCouleur = "Cyan", ViseurPoint = 3, ViseurTaille = 130 }))
ecran.actif(code, true)
code.Text = ami
ecran.actif(code, false)
assert(v().ViseurForme == "Fleches" and v().ViseurPoint == 3 and code.Text == ami)
ecran.actif(code, true)
code.Text = "MR1.pas.bon"
ecran.actif(code, false)
assert(v().ViseurForme == "Fleches" and code.Text == ami and avis():find("pas bon", 1, true))
-- Un code avec une image : elle est vérifiée comme les autres, et refusée elle laisse la forme.
for id, bonne in { [4048495272] = true, [777777] = false, [Assets.Viseurs.ViseurCoeur] = true } do
	ecran.actif(code, true)
	code.Text = Viseur.code(Preferences.valider({ ViseurForme = "Radar", ViseurAvecImage = true, ViseurImage = id, ViseurImageCouleur = true }))
	ecran.actif(code, false)
	assert(v().ViseurForme == "Radar" and v().ViseurAvecImage == bonne and v().ViseurImageCouleur, `code avec l'image {id}`)
end
-- Un viseur gardé revient tel quel, et « Viseur de départ » ne l'efface pas.
do
	v().ViseursGardes = { "", "", "" }
	appuyer(cadre, "Au hasard")
	appuyer(ligneDe("Place 2 : libre"), "GARDER")
	local mien = Viseur.code(v())
	assert(v().ViseursGardes[2] == mien and v().ViseursGardes[1] == "")
	appuyer(cadre, "Viseur de départ")
	assert(Viseur.code(v()) ~= mien)
	appuyer(ligneDe("Viseur 2"), "REPRENDRE")
	assert(Viseur.code(v()) == mien)
end
appuyer(cadre, "Au hasard")
assert(avis():find("s'applique", 1, true), "l'alerte reste alors que tout va bien")
photo("Au hasard", 0)

for _, x in { { ViseurAvecImage = true, ViseurImage = Assets.Viseurs.ViseurGriffes, ViseurImageCouleur = true, ViseurCouleur = "Perso" }, { ViseurForme = "Croix", ViseurCouleur = "Perso", ViseurContour = 2, ViseurPoint = 4, ViseurPointCouleur = "Blanc" } } do
	for cle, valeur in x :: any do
		v()[cle] = valeur
	end
	vraies.changer()
	photo("Faits", 0)
	photo("Formes", 420)
	photo("Images", 800)
	photo("Couleur", 1090)
	photo("Traits", 1600)
	photo("Combat", 5000)
	v().ViseurAvecImage = false
end

-- Taper dans une case ne ferme pas le menu ; tout remettre et fermer marchent encore.
appuyer(cadre, "Tout remettre\npar défaut")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
assert(not Menu.ouvert() and #ecran.envois == 1 and ecran.envois[1][1] == "Preferences")

if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", vues))
end
print(`menu : OK ({#boutons} boutons, {#ecran.tous(cadre)} objets)`)
process.exit(0)
