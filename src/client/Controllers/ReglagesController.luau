--!strict
-- Menu des paramètres : touches, caméra, viseur, son et écran. Une touche, le bouton du haut, ou le menu du robot IA à la manette.
-- Tout s'applique tout de suite ; le serveur le garde quand le menu se ferme.

local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Assets = require(ReplicatedStorage.Shared.Assets)
local Preferences = require(ReplicatedStorage.Shared.Reglages.Preferences)
local Viseur = require(ReplicatedStorage.Shared.Reglages.Viseur)
local DecorController = require(script.Parent.DecorController)
local Habillage = require(script.Parent.Habillage)
local PreferencesController = require(script.Parent.PreferencesController)
local Reticule = require(script.Parent.Reticule)
local ViseeController = require(script.Parent.ViseeController)

local ReglagesController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local Accent, GRIS, PALE, BLANC = C.Accent, C.Acier, C.Pale, C.Blanc
local LARGEUR, HAUTEUR, ONGLETS = 700, 456, 158
local HAUT = 60 -- où commencent les pages, sous le titre
local GAUCHE = 20 + ONGLETS + 12
local LIGNE = 44
local PAGES = { "Touches", "Caméra", "Viseur", "Son et écran" }
local ICONES = { "Touches", "Camera", "Viseur", "Son" }
local FORMES: { [string]: string } = {
	Rond = "Rond", Croix = "Croix", CroixPoint = "Croix + point", Point = "Point", Cercle = "Cercle", Chevron = "Chevron", Te = "T",
	Diagonale = "Diagonale", Lunette = "Lunette", Radar = "Radar", Hexagone = "Hexagone", Losange = "Losange", Triangle = "Triangle",
	Crochets = "Crochets", Fleches = "Flèches", Carre = "Carré", Cible = "Cible", Etoile = "Étoile", Arcs = "Arcs", Trident = "Trident",
	Graduee = "Graduée", Points = "Points", DoubleChevron = "Chevrons", Helice = "Hélice", Arachnide = "Arachnide",
}
local GALERIE = {
	"ViseurAraignee", "ViseurGriffes", "ViseurEngrenage", "ViseurNoyau", "ViseurPilote", "ViseurCible", "ViseurPrecision", "ViseurLames",
	"ViseurCoeur", "ViseurCrane",
}
local AVIS = "Tout s'applique tout de suite et reste d'une partie à l'autre."
local TETE = 98 -- hauteur de l'aperçu du viseur
local arc: { ColorSequenceKeypoint } = {}
for i = 0, 6 do
	table.insert(arc, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 1, 1)))
end
local ARC = ColorSequence.new(arc)

local ouvert = false
local souris = true -- état du curseur avant l'ouverture
local cadre: ImageLabel
local boutonOuvrir: Habillage.Bouton
local pages: { [string]: ScrollingFrame } = {}
local onglets: { [string]: Habillage.Bouton } = {}
local relire: { () -> () } = {} -- remet chaque ligne à jour
local attente: { Cle: string, Appareil: Preferences.Appareil, Bouton: Habillage.Bouton }? -- touche qu'on est en train de choisir
local choisiA = 0 -- quand la dernière touche a été choisie
local avis: TextLabel
local actionFilm: (() -> ())?
local entetes: { [string]: Frame } = {} -- haut d'une page, qui ne défile pas
local apercu: Reticule.Reticule?

function ReglagesController.ouvert(): boolean
	return ouvert
end

-- La cinématique donne ici de quoi la revoir.
function ReglagesController.surFilm(faire: () -> ())
	actionFilm = faire
end

local function v(): any
	return PreferencesController.valeurs()
end

local function dire(texte: string, alerte: boolean?)
	avis.Text = texte
	avis.TextColor3 = if alerte then Color3.fromRGB(255, 150, 110) else PALE
end

local function ecrire(parent: Instance, texte: string, corps: number, place: UDim2, taille: UDim2): TextLabel
	return Habillage.texte(parent, texte, corps, P.Texte, place, taille)
end

local function bouton(parent: Instance, texte: string, place: UDim2, taille: UDim2, couleur: Color3, action: () -> (), icone: string?): Habillage.Bouton
	local b = Habillage.bouton(parent, "Bouton", texte, place, taille, couleur, icone)
	Habillage.grossir(b.Texte, 17, P.Gras)
	b.Objet.Activated:Connect(function()
		action()
	end)
	return b
end

local function rafraichir()
	for _, faire in relire do
		faire()
	end
end

local function changer(cle: string, valeur: any)
	if v()[cle] ~= valeur then
		v()[cle] = valeur
		PreferencesController.changer()
		rafraichir()
		dire(AVIS)
	end
end

-- ---- Lignes

local function ligne(page: ScrollingFrame, haut: number?): ImageLabel
	local f = Habillage.plaque(nil, "Case", UDim2.new(), UDim2.new(1, -12, 0, haut or LIGNE), C.Ligne)
	f.LayoutOrder = #page:GetChildren()
	f.Parent = page
	return f
end

local function intertitre(page: ScrollingFrame, texte: string)
	local t = ecrire(page, texte, 16, UDim2.new(), UDim2.new(1, -12, 0, 26))
	t.FontFace = P.Titre
	t.TextColor3 = Accent
	t.TextYAlignment = Enum.TextYAlignment.Bottom
	t.LayoutOrder = #page:GetChildren()
end

-- `utile` : la ligne disparaît quand elle ne sert à rien. `rampe` : couleurs du rail.
local function curseur(page: ScrollingFrame, cle: string, texte: string, montrer: (number) -> string, utile: (() -> boolean)?, rampe: (() -> ColorSequence)?)
	local r = Preferences.Nombres[cle]
	local f = ligne(page)
	ecrire(f, texte, 17, UDim2.fromOffset(12, 0), UDim2.new(0, 172, 1, 0))
	local valeur = Habillage.centrer(ecrire(f, "", 18, UDim2.new(1, -106, 0, 0), UDim2.new(0, 54, 1, 0)))
	valeur.FontFace = P.Gras
	local function cran(sens: number)
		changer(cle, math.clamp(v()[cle] + sens * r.Pas, r.Min, r.Max))
	end
	bouton(f, "–", UDim2.new(1, -142, 0.5, -16), UDim2.fromOffset(32, 32), GRIS, function()
		cran(-1)
	end)
	bouton(f, "+", UDim2.new(1, -46, 0.5, -16), UDim2.fromOffset(32, 32), GRIS, function()
		cran(1)
	end)
	-- Zone large sous le doigt, trait fin à l'œil.
	local zone = Instance.new("TextButton")
	zone.Text = ""
	zone.AutoButtonColor = false
	zone.Selectable = false
	zone.BackgroundTransparency = 1
	zone.Position = UDim2.new(0, 186, 0, 0)
	zone.Size = UDim2.new(1, -186 - 158, 1, 0)
	zone.Parent = f
	local jauge = Habillage.jauge(zone, UDim2.fromScale(0, 0.5), UDim.new(1, 0), 12)
	local rail, plein = jauge.Fond, jauge.Plein
	rail.AnchorPoint = Vector2.new(0, 0.5)
	local tirette = Habillage.plaque(rail, "Touche", UDim2.new(), UDim2.fromOffset(16, 28), C.Touche)
	tirette.AnchorPoint = Vector2.new(0.5, 0.5)
	local tient: InputObject?
	local function suivre(x: number)
		local part = math.clamp((x - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
		changer(cle, r.Min + math.round((r.Max - r.Min) * part / r.Pas) * r.Pas)
	end
	zone.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.MouseButton1 or entree.UserInputType == Enum.UserInputType.Touch then
			tient = entree
			page.ScrollingEnabled = false
			suivre(entree.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(entree)
		local t = tient
		if t and (entree == t or (t.UserInputType == Enum.UserInputType.MouseButton1 and entree.UserInputType == Enum.UserInputType.MouseMovement)) then
			suivre(entree.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(entree)
		if entree == tient or (tient and entree.UserInputType == Enum.UserInputType.MouseButton1) then
			tient = nil
			page.ScrollingEnabled = true
		end
	end)
	local couleurs: UIGradient? = nil
	if rampe then
		local g = Instance.new("UIGradient")
		g.Parent = rail
		rail.BackgroundColor3, rail.BackgroundTransparency = BLANC, 0
		plein.Visible = false
		couleurs = g
	end
	table.insert(relire, function()
		if utile then
			f.Visible = utile()
		end
		if couleurs and rampe then
			couleurs.Color = rampe()
		end
		local x = v()[cle]
		local part = (x - r.Min) / (r.Max - r.Min)
		valeur.Text = montrer(x)
		Habillage.remplir(jauge, part)
		tirette.Position = UDim2.fromScale(part, 0.5)
	end)
end

local function bascule(page: ScrollingFrame, cle: string, texte: string, utile: (() -> boolean)?)
	local f = ligne(page)
	ecrire(f, texte, 17, UDim2.fromOffset(12, 0), UDim2.new(1, -120, 1, 0))
	local b = bouton(f, "", UDim2.new(1, -98, 0.5, -16), UDim2.fromOffset(84, 32), GRIS, function()
		changer(cle, not v()[cle])
	end)
	table.insert(relire, function()
		if utile then
			f.Visible = utile()
		end
		b.Texte.Text = if v()[cle] then "OUI" else "NON"
		b.Peindre(if v()[cle] then Accent else C.Sombre)
	end)
end

-- ---- Choix d'une touche

-- Le même appui choisit une touche et fait autre chose (valider un bouton, fermer le menu) : on l'ignore un instant.
local function occupe(): boolean
	return attente ~= nil or os.clock() - choisiA < 0.5
end

local function finirAttente()
	attente = nil
	rafraichir()
end

local function capter(entree: InputObject)
	local a = attente
	if not a then
		return
	end
	local type = entree.UserInputType
	local nom: string? = nil
	if type == Enum.UserInputType.Keyboard or type.Name:match("^Gamepad") then
		nom = entree.KeyCode.Name
	elseif type.Name:match("^MouseButton") then
		nom = type.Name
	end
	if not nom then
		return
	end
	local manette = type.Name:match("^Gamepad") ~= nil
	if type == Enum.UserInputType.MouseButton1 then
		-- Un clic ailleurs annule ; le clic gauche lui-même se choisit en cliquant sur la case.
		local b, p = a.Bouton.Objet, entree.Position
		local dans = p.X >= b.AbsolutePosition.X and p.X <= b.AbsolutePosition.X + b.AbsoluteSize.X
			and p.Y >= b.AbsolutePosition.Y and p.Y <= b.AbsolutePosition.Y + b.AbsoluteSize.Y
		nom = if dans then nom else "Escape"
	end
	if nom == "Escape" then
		dire("Touche inchangée.")
		choisiA = os.clock()
		finirAttente()
		return
	elseif manette ~= (a.Appareil == "Manette") then
		dire(if a.Appareil == "Manette" then "Appuie sur un bouton de la manette." else "Appuie sur une touche du clavier ou de la souris.", true)
		return
	end
	local touche: string = nom :: any
	local ok, autre = Preferences.assigner(PreferencesController.valeurs(), a.Cle, a.Appareil, touche)
	if not ok then
		dire(`{PreferencesController.nomDe(touche)} sert déjà à marcher ou à Roblox. Choisis-en une autre.`, true)
		return
	end
	local texte = `Touche choisie : {PreferencesController.nomDe(touche)}.`
	if autre then
		for _, x in Preferences.Actions do
			if x.Cle == autre then
				local reste = (PreferencesController.valeurs().Touches[autre] :: any)[a.Appareil] :: string
				texte = `{PreferencesController.nomDe(touche)} servait à « {x.Texte} », qui passe sur {PreferencesController.nomDe(reste)}.`
			end
		end
	end
	dire(texte)
	-- À l'image suivante : cet appui ne doit pas déclencher l'action, ni recliquer le bouton.
	task.delay(0.12, function()
		PreferencesController.changer(true)
		finirAttente()
	end)
	attente = nil
	choisiA = os.clock()
end

local function touches(page: ScrollingFrame)
	local entete = Instance.new("Frame")
	entete.BackgroundTransparency = 1
	entete.Size = UDim2.new(1, -12, 0, 24)
	entete.LayoutOrder = 0
	entete.Parent = page
	for i, nom in { "Clavier, souris", "Manette" } do
		local t = Habillage.centrer(ecrire(entete, nom, 16, UDim2.new(1, if i == 1 then -276 else -138, 0, 0), UDim2.fromOffset(130, 24)))
		t.FontFace = P.Titre
		t.TextColor3 = Accent
	end
	for _, a in Preferences.Actions do
		local f = ligne(page, 40)
		ecrire(f, a.Texte, 17, UDim2.fromOffset(12, 0), UDim2.new(1, -292, 1, 0))
		for i, appareil in { "Clavier", "Manette" } :: { Preferences.Appareil } do
			local b: Habillage.Bouton
			b = bouton(f, "", UDim2.new(1, if i == 1 then -276 else -138, 0.5, -16), UDim2.fromOffset(130, 32), GRIS, function()
				if occupe() then
					return
				end
				task.wait(0.05) -- le clic qui ouvre l'attente n'est pas la touche choisie
				attente = { Cle = a.Cle, Appareil = appareil, Bouton = b }
				b.Texte.Text = "Appuie..."
				b.Peindre(Accent)
				dire(if appareil == "Manette" then "Appuie sur un bouton de la manette." else "Appuie sur une touche, ou clique ici avec le bouton voulu.")
				-- Personne n'appuie : on laisse comme avant.
				local ici = attente
				task.delay(6, function()
					if attente == ici then
						dire("Touche inchangée.")
						finirAttente()
					end
				end)
			end)
			table.insert(relire, function()
				local t = (v().Touches[a.Cle] :: any)[appareil] :: string
				b.Texte.Text = PreferencesController.nomDe(t)
				b.Peindre(if t == "" then C.Sombre else GRIS)
				b.Texte.TextColor3 = if t == "" then PALE else BLANC
			end)
		end
	end
	local f = ligne(page, 40)
	ecrire(f, "Marcher : touches de Roblox (ne changent pas)", 16, UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0)).TextColor3 = PALE
end

-- ---- Viseur

-- Un viseur entier arrive : code, hasard, viseur de départ.
local function prendre(neuf: Preferences.Valeurs)
	for _, cle in Viseur.Cles do
		v()[cle] = (neuf :: any)[cle]
	end
	PreferencesController.changer()
	rafraichir()
	dire(AVIS)
end

local function saisie(parent: Instance, place: UDim2, taille: UDim2, fantome: string): TextBox
	local t = Instance.new("TextBox")
	t.Position, t.Size = place, taille
	t.BackgroundColor3 = C.Noir
	t.BorderSizePixel = 0
	Habillage.grossir(t, 16, P.Texte)
	t.TextColor3 = BLANC
	t.PlaceholderColor3 = PALE
	t.PlaceholderText = fantome
	t.Text = ""
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.ClearTextOnFocus = false
	t.ClipsDescendants = true
	t.Parent = parent
	local bord = Instance.new("UIStroke")
	bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bord.Color = GRIS
	bord.Parent = t
	local marge = Instance.new("UIPadding")
	marge.PaddingLeft, marge.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	marge.Parent = t
	return t
end

-- Cherche cette image chez Roblox, et ne la met que si c'en est une et qu'il veut bien la donner.
local recherche = 0
local function mettreImage(texte: string, teintee: boolean)
	local id = Viseur.lireImage(texte)
	if not id then
		dire("Colle le numéro d'une image Roblox, ou le lien de sa page.", true)
		return
	end
	recherche += 1
	local ici = recherche
	dire("Je cherche cette image...")
	local ok, fiche = pcall(function()
		return MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.Asset)
	end)
	if ici ~= recherche then
		return
	elseif not ok or type(fiche) ~= "table" then
		dire("Roblox ne trouve rien à ce numéro.", true)
		return
	elseif fiche.AssetTypeId ~= Enum.AssetType.Image.Value and fiche.AssetTypeId ~= Enum.AssetType.Decal.Value then
		dire("Ce numéro n'est pas celui d'une image (« décal » sur Roblox).", true)
		return
	elseif tostring(fiche.Name):lower():find("content deleted", 1, true) then
		dire("Roblox a retiré cette image. Choisis-en une autre.", true)
		return
	end
	local essai = Instance.new("ImageLabel")
	essai.Image = Reticule.adresse(id)
	local refusee = false
	pcall(function()
		ContentProvider:PreloadAsync({ essai }, function(_, etat)
			refusee = etat == Enum.AssetFetchStatus.Failure
		end)
	end)
	essai:Destroy()
	if ici ~= recherche then
		return
	elseif refusee then
		dire("Roblox n'a pas donné cette image : elle est privée, refusée ou encore en vérification.", true)
		return
	end
	v().ViseurImage, v().ViseurAvecImage, v().ViseurImageCouleur = id, true, teintee
	PreferencesController.changer()
	rafraichir()
	dire(`Image mise : {fiche.Name}`)
end

-- Une ligne de pastilles de couleur. `pareil` : la première case ne change rien.
local function palette(page: ScrollingFrame, cle: string, texte: string, pareil: boolean, utile: (() -> boolean)?)
	local f = ligne(page, 74)
	ecrire(f, texte, 17, UDim2.fromOffset(12, 6), UDim2.new(1, -24, 0, 22))
	local cases: { string } = if pareil then { Preferences.Pareil } else {}
	for _, c in Preferences.Couleurs do
		table.insert(cases, c.Nom)
	end
	local pas = 464 / #cases
	if utile then
		table.insert(relire, function()
			f.Visible = utile()
		end)
	end
	for i, nom in cases do
		-- Une couleur se montre telle quelle : un carré uni, sans relief.
		local b = Instance.new("TextButton")
		b.Name = nom
		b.Position, b.Size = UDim2.fromOffset(12 + (i - 1) * pas, 34), UDim2.fromOffset(28, 30)
		b.BackgroundColor3 = if nom == Preferences.Pareil then GRIS else BLANC
		b.BorderSizePixel = 0
		Habillage.grossir(b, 22, P.Choc)
		b.TextColor3 = if nom == "Perso" then C.Noir else BLANC
		b.Text = if nom == Preferences.Pareil then "=" elseif nom == "Perso" then "+" else ""
		b.Parent = f
		b.Activated:Connect(function()
			changer(cle, nom)
		end)
		local bord = Instance.new("UIStroke")
		bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		bord.LineJoinMode = Enum.LineJoinMode.Miter
		bord.Color, bord.Thickness = BLANC, 3
		bord.Parent = b
		if nom == "ArcEnCiel" then
			local g = Instance.new("UIGradient")
			g.Color = ARC
			g.Parent = b
		end
		table.insert(relire, function()
			bord.Enabled = v()[cle] == nom
			if nom ~= Preferences.Pareil and nom ~= "ArcEnCiel" then
				local r, g, bleu = Preferences.couleur(PreferencesController.valeurs(), nom)
				b.BackgroundColor3 = Color3.fromRGB(r, g, bleu)
			end
		end)
	end
end

-- Haut de la page, toujours visible : le viseur en grand, le hasard, le départ et le code à partager.
local function enteteViseur(tete: Frame)
	local vue = Instance.new("Frame")
	vue.Size = UDim2.fromOffset(170, TETE)
	vue.BorderSizePixel = 0
	vue.ClipsDescendants = true
	vue.BackgroundColor3 = BLANC
	vue.Parent = tete
	local bord = Instance.new("UIStroke")
	bord.LineJoinMode = Enum.LineJoinMode.Miter
	bord.Color, bord.Thickness = C.Acier, 2
	bord.Parent = vue
	-- Moitié claire, moitié sombre : on voit s'il reste lisible partout.
	local fond = Instance.new("UIGradient")
	fond.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 52, 60)), ColorSequenceKeypoint.new(0.62, Color3.fromRGB(70, 76, 86)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 178, 190)),
	})
	fond.Rotation = 35
	fond.Parent = vue
	table.insert(relire, function()
		apercu = Reticule.dessiner(vue, PreferencesController.valeurs())
	end)
	bouton(tete, "Au hasard", UDim2.fromOffset(180, 0), UDim2.new(0.5, -95, 0, 34), Accent, function()
		prendre(Viseur.hasard(PreferencesController.valeurs(), function(a, b)
			return math.random(a, b)
		end))
	end)
	bouton(tete, "Viseur de départ", UDim2.new(0.5, 91, 0, 0), UDim2.new(0.5, -103, 0, 34), GRIS, function()
		prendre(Viseur.depart(PreferencesController.valeurs()))
	end)
	ecrire(tete, "Code à copier, ou colle celui d'un ami :", 16, UDim2.fromOffset(180, 42), UDim2.new(1, -192, 0, 20)).TextColor3 = PALE
	local code = saisie(tete, UDim2.fromOffset(180, 66), UDim2.new(1, -192, 0, 32), "MR1...")
	code.Focused:Connect(function()
		-- Tout est choisi d'avance : il ne reste qu'à copier, ou à coller par-dessus.
		code.SelectionStart, code.CursorPosition = 1, #code.Text + 1
	end)
	code.FocusLost:Connect(function()
		local actuel = Viseur.code(PreferencesController.valeurs())
		if code.Text ~= actuel and code.Text ~= "" then
			local neuf = Viseur.lire(PreferencesController.valeurs(), code.Text)
			if neuf then
				local image = if neuf.ViseurAvecImage and not Reticule.notre(neuf.ViseurImage) then neuf.ViseurImage else nil
				neuf.ViseurAvecImage = neuf.ViseurAvecImage and not image
				prendre(neuf)
				dire("Viseur changé avec ce code.")
				if image then
					mettreImage(string.format("%d", image), neuf.ViseurImageCouleur)
				end
			else
				dire("Ce code de viseur n'est pas bon.", true)
			end
		end
		code.Text = Viseur.code(PreferencesController.valeurs())
	end)
	table.insert(relire, function()
		if not code:IsFocused() then
			code.Text = Viseur.code(PreferencesController.valeurs())
		end
	end)
end

local function viseur(page: ScrollingFrame)
	-- Cases d'une grille de cinq : la largeur de la page est connue (LARGEUR).
	local function case(f: ImageLabel, i: number, faire: () -> ()): (ImageButton, ImageLabel)
		local x, y = (i - 1) % 5, (i - 1) // 5
		local b = bouton(f, "", UDim2.fromOffset(10 + x * 94, 10 + y * 64), UDim2.fromOffset(88, 58), C.Sombre, faire)
		b.Choisi.ImageColor3 = Accent
		b.Choisi.ZIndex = 3
		return b.Objet, b.Choisi
	end

	intertitre(page, "TOUT FAITS")
	local faits = ligne(page, 10 + math.ceil(#Viseur.Modeles / 5) * 64 + 4)
	for i, modele in Viseur.Modeles do
		local b = case(faits, i, function()
			prendre(Viseur.modele(PreferencesController.valeurs(), i))
		end)
		local dessin = Instance.new("Frame")
		dessin.BackgroundTransparency = 1
		dessin.Size = UDim2.new(1, 0, 1, -18)
		dessin.Parent = b
		Habillage.centrer(ecrire(b, modele.Nom, 14, UDim2.new(0, 0, 1, -21), UDim2.new(1, 0, 0, 16)))
		Reticule.dessiner(dessin, Viseur.modele(PreferencesController.valeurs(), i), nil, 0.66)
	end

	intertitre(page, "MES VISEURS")
	for i = 1, Preferences.Gardes do
		local f = ligne(page, 52)
		local vue = Instance.new("Frame")
		vue.Position, vue.Size = UDim2.fromOffset(8, 5), UDim2.fromOffset(72, 42)
		vue.BackgroundColor3 = C.Noir
		vue.BorderSizePixel = 0
		vue.ClipsDescendants = true
		vue.Parent = f
		local nom = ecrire(f, "", 17, UDim2.fromOffset(92, 0), UDim2.new(1, -300, 1, 0))
		local utiliser = bouton(f, "REPRENDRE", UDim2.new(1, -204, 0.5, -16), UDim2.fromOffset(96, 32), Accent, function()
			local neuf = Viseur.lire(PreferencesController.valeurs(), v().ViseursGardes[i])
			if neuf then
				prendre(neuf)
			end
		end)
		bouton(f, "GARDER", UDim2.new(1, -102, 0.5, -16), UDim2.fromOffset(88, 32), GRIS, function()
			v().ViseursGardes[i] = Viseur.code(PreferencesController.valeurs())
			PreferencesController.changer()
			rafraichir()
			dire(`Viseur gardé à la place {i}.`)
		end)
		local peint: string? = nil
		table.insert(relire, function()
			local code = v().ViseursGardes[i]
			if code == peint then
				return
			end
			peint = code
			local garde = if code ~= "" then Viseur.lire(PreferencesController.valeurs(), code) else nil
			nom.Text = if garde then `Viseur {i}` else `Place {i} : libre`
			nom.TextColor3 = if garde then BLANC else PALE
			utiliser.Objet.Visible = garde ~= nil
			vue.Visible = garde ~= nil
			if garde then
				Reticule.dessiner(vue, garde, nil, 0.7)
			end
		end)
	end

	intertitre(page, "FORME")
	local formes = ligne(page, 10 + math.ceil(#Preferences.Formes / 5) * 64 + 4)
	for i, forme in Preferences.Formes do
		local b, bord = case(formes, i, function()
			v().ViseurAvecImage = false
			v().ViseurForme = forme
			PreferencesController.changer()
			rafraichir()
		end)
		local dessin = Instance.new("Frame")
		dessin.BackgroundTransparency = 1
		dessin.Size = UDim2.new(1, 0, 1, -18)
		dessin.Parent = b
		Habillage.centrer(ecrire(b, FORMES[forme], 14, UDim2.new(0, 0, 1, -21), UDim2.new(1, 0, 0, 16)))
		local peint = ""
		table.insert(relire, function()
			bord.Visible = v().ViseurForme == forme and not v().ViseurAvecImage
			local r, g, bleu = Preferences.couleur(PreferencesController.valeurs())
			local couleur = `{v().ViseurCouleur}{r}/{g}/{bleu}`
			if couleur ~= peint then
				peint = couleur
				local modele: any = Viseur.depart(PreferencesController.valeurs())
				for _, cle in { "ViseurCouleur", "ViseurTeinte", "ViseurVif", "ViseurClair" } do
					modele[cle] = v()[cle]
				end
				Reticule.dessiner(dessin, modele, forme, 0.8)
			end
		end)
	end

	intertitre(page, "IMAGE ROBLOX")
	local galerie = ligne(page, 10 + math.ceil(#GALERIE / 5) * 64 + 4)
	for i, nom in GALERIE do
		local id = (Assets.Viseurs :: any)[nom] :: number
		local b, bord = case(galerie, i, function()
			recherche += 1
			v().ViseurImage, v().ViseurAvecImage, v().ViseurImageCouleur = id, true, true
			PreferencesController.changer()
			rafraichir()
		end)
		local dessin = Instance.new("ImageLabel")
		dessin.AnchorPoint = Vector2.new(0.5, 0.5)
		dessin.Position = UDim2.new(0.5, 0, 0.5, -2)
		dessin.Size = UDim2.fromOffset(44, 44)
		dessin.BackgroundTransparency = 1
		dessin.Image = Reticule.adresse(id)
		dessin.Parent = b
		table.insert(relire, function()
			bord.Visible = v().ViseurAvecImage and v().ViseurImage == id
		end)
	end
	local f = ligne(page, 72)
	local lien = saisie(f, UDim2.fromOffset(12, 8), UDim2.new(1, -122, 0, 32), "Numéro ou lien d'une image Roblox")
	local function mettre()
		mettreImage(lien.Text, false)
	end
	bouton(f, "METTRE", UDim2.new(1, -98, 0, 8), UDim2.fromOffset(84, 32), Accent, mettre)
	lien.FocusLost:Connect(function(entree)
		if entree then
			mettre()
		end
	end)
	ecrire(f, "Cherche un décal sur create.roblox.com/store, copie son lien.", 15, UDim2.fromOffset(12, 45), UDim2.new(1, -24, 0, 20)).TextColor3 = PALE
	table.insert(relire, function()
		if not lien:IsFocused() and v().ViseurImage > 0 then
			lien.Text = string.format("%d", v().ViseurImage)
		end
	end)
	local function image(): boolean
		return v().ViseurAvecImage
	end
	bascule(page, "ViseurAvecImage", "Image à la place de la forme", function()
		return v().ViseurImage > 0
	end)
	local pour = function(x: number)
		return `{x} %`
	end
	curseur(page, "ViseurImageTaille", "Taille de l'image", pour, image)
	bascule(page, "ViseurImageCouleur", "Donner ma couleur à l'image", image)

	local px = function(x: number)
		return tostring(x)
	end
	local rien = function(x: number)
		return if x == 0 then "NON" else tostring(x)
	end
	intertitre(page, "COULEUR")
	palette(page, "ViseurCouleur", "Couleur du viseur", false)
	palette(page, "ViseurPointCouleur", "Couleur du point au centre", true)
	palette(page, "ViseurEnnemi", "Couleur quand je vise un robot", true)
	palette(page, "ViseurContourCouleur", "Couleur du contour", true, function()
		return v().ViseurContour > 0 and not image()
	end)
	local function perso(): boolean
		return v().ViseurCouleur == "Perso" or v().ViseurPointCouleur == "Perso" or v().ViseurEnnemi == "Perso" or v().ViseurContourCouleur == "Perso"
	end
	curseur(page, "ViseurTeinte", "Ma couleur", function(x)
		return `{x}°`
	end, perso, function()
		return ARC
	end)
	curseur(page, "ViseurVif", "Couleur vive", pour, perso, function()
		return ColorSequence.new(Color3.fromHSV(0, 0, v().ViseurClair / 100), Color3.fromHSV(v().ViseurTeinte / 360, 1, v().ViseurClair / 100))
	end)
	curseur(page, "ViseurClair", "Luminosité", pour, perso, function()
		return ColorSequence.new(Color3.new(), Color3.fromHSV(v().ViseurTeinte / 360, v().ViseurVif / 100, 1))
	end)
	curseur(page, "ViseurOpacite", "Opacité", pour)

	intertitre(page, "TAILLE ET TRAITS")
	local function forme(): boolean
		return not image() and v().ViseurForme ~= "Point"
	end
	curseur(page, "ViseurTaille", "Taille", pour, function()
		return not image()
	end)
	curseur(page, "ViseurLongueur", "Longueur des traits", px, function()
		return not image() and Viseur.Branches[v().ViseurForme] == true
	end)
	curseur(page, "ViseurTrait", "Épaisseur", px, function()
		return not image()
	end)
	curseur(page, "ViseurEcart", "Écart du centre", px, function()
		return forme() and v().ViseurForme ~= "Chevron"
	end)
	curseur(page, "ViseurPoint", "Point au centre", function(x)
		return if x > 0 then tostring(x) elseif not image() and Viseur.Pointees[v().ViseurForme] then "AUTO" else "NON"
	end)
	curseur(page, "ViseurContour", "Contour", rien, function()
		return not image()
	end)
	curseur(page, "ViseurHauteur", "Hauteur", pour, forme)
	curseur(page, "ViseurHalo", "Halo lumineux", function(x)
		return if x == 0 then "NON" else `{x} %`
	end, function()
		return not image()
	end)

	intertitre(page, "MOUVEMENT")
	curseur(page, "ViseurRotation", "Inclinaison", function(x)
		return `{x}°`
	end)
	curseur(page, "ViseurTourne", "Tourne tout seul", rien)
	local part = function(x: number)
		return if x == 0 then "NON" else `{x} %`
	end
	curseur(page, "ViseurBouge", "S'écarte en action", part)
	curseur(page, "ViseurRecul", "Saute quand je tire", part)
	curseur(page, "ViseurBat", "Bat comme un cœur", part)

	intertitre(page, "EN COMBAT")
	bascule(page, "ViseurGris", "Devient gris pendant la recharge")
	bascule(page, "ViseurTouche", "Marque quand un de mes coups touche")
	curseur(page, "ViseurToucheForme", "Sa forme", function(x)
		return Viseur.Touches[x]
	end, function()
		return v().ViseurTouche
	end)
	curseur(page, "ViseurToucheTaille", "Sa taille", pour, function()
		return v().ViseurTouche
	end)
end

local function montrerPage(nom: string)
	for autre, page in pages do
		page.Visible = autre == nom
		if entetes[autre] then
			entetes[autre].Visible = autre == nom
		end
		local b = onglets[autre]
		b.Peindre(if autre == nom then Accent else C.Sombre)
	end
end

local function placerBouton()
	Habillage.ranger(boutonOuvrir, "Reglages", DecorController.arene())
end

function ReglagesController.montrer(oui: boolean)
	if oui == ouvert or (oui and PreferencesController.pris("Reglages")) then
		return
	end
	ouvert = oui
	attente = nil
	PreferencesController.bloquer("Reglages", oui)
	ViseeController.liberer(oui)
	cadre.Visible = oui
	if oui then
		Habillage.surgir(cadre)
		souris = UserInputService.MouseIconEnabled
		UserInputService.MouseIconEnabled = true
		dire(AVIS)
		rafraichir()
		GuiService.SelectedObject = if PreferencesController.appareil() == "Manette" then onglets[PAGES[1]].Objet else nil
		ContextActionService:BindActionAtPriority("FermerReglages", function(_, etat)
			if occupe() then
				return Enum.ContextActionResult.Pass
			elseif etat == Enum.UserInputState.Begin then
				ReglagesController.montrer(false)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 5, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction("FermerReglages")
		UserInputService.MouseIconEnabled = souris
		GuiService.SelectedObject = nil
		PreferencesController.envoyer()
	end
end

local function interface()
	local gui = Habillage.ecran("Reglages", 8)
	boutonOuvrir = Habillage.bouton(gui, "Ouvrir", "", UDim2.new(), UDim2.fromOffset(46, 38), C.Sombre, "Reglages")
	boutonOuvrir.Objet.Selectable = false
	boutonOuvrir.Objet.Activated:Connect(function()
		ReglagesController.montrer(not ouvert)
	end)

	cadre = Habillage.plaque(gui, "Panneau", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(LARGEUR, HAUTEUR))
	cadre.Name = "Menu"
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Active = true -- un clic sur le menu ne traverse pas
	cadre.Visible = false
	local echelle = Instance.new("UIScale")
	echelle.Parent = cadre
	-- Il rétrécit pour tenir sur un téléphone, et grandit sur un grand écran.
	local function ajuster()
		echelle.Scale = math.clamp(math.min((gui.AbsoluteSize.Y - 12) / HAUTEUR, (gui.AbsoluteSize.X - 12) / LARGEUR), 0.45, 1.5)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)

	Habillage.entete(cadre, "PARAMÈTRES", 216, function()
		ReglagesController.montrer(false)
	end)
	avis = ecrire(cadre, "", 16, UDim2.new(0, GAUCHE, 1, -46), UDim2.new(1, -GAUCHE - 44, 0, 34))
	avis.Name = "Avis"
	avis.TextWrapped = true

	for i, nom in PAGES do
		local page = Instance.new("ScrollingFrame")
		page.Name = nom
		page.Position = UDim2.fromOffset(GAUCHE, HAUT)
		page.Size = UDim2.new(1, -GAUCHE - 18, 1, -HAUT - 50)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 6
		page.ScrollBarImageColor3 = Accent
		page.CanvasSize = UDim2.new()
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.ScrollingDirection = Enum.ScrollingDirection.Y
		page.Selectable = false
		page.Parent = cadre
		local pile = Instance.new("UIListLayout")
		pile.SortOrder = Enum.SortOrder.LayoutOrder
		pile.Padding = UDim.new(0, 6)
		pile.Parent = page
		pages[nom] = page
		onglets[nom] = bouton(cadre, nom, UDim2.fromOffset(20, HAUT + (i - 1) * 50), UDim2.fromOffset(ONGLETS, 44), C.Sombre, function()
			montrerPage(nom)
		end, ICONES[i])
		onglets[nom].Texte.TextXAlignment = Enum.TextXAlignment.Left
	end
	local remettre: Habillage.Bouton
	local sur = 0
	remettre = bouton(cadre, "Tout remettre\npar défaut", UDim2.new(0, 20, 1, -72), UDim2.fromOffset(ONGLETS, 50), C.Sombre, function()
		-- Deux appuis : on ne perd pas tous ses réglages d'un doigt qui glisse.
		if os.clock() - sur > 3 then
			sur = os.clock()
			remettre.Texte.Text = "Sûr ? Appuie\nencore"
			remettre.Peindre(C.Rouge)
			task.delay(3, function()
				remettre.Texte.Text = "Tout remettre\npar défaut"
				remettre.Peindre(C.Sombre)
			end)
			return
		end
		sur = 0
		PreferencesController.reinitialiser()
		rafraichir()
		dire("Tous les réglages sont revenus à ceux du départ.")
	end)
	Habillage.grossir(remettre.Texte, 16)

	touches(pages["Touches"])

	local camera = pages["Caméra"]
	local fois = function(x: number)
		return string.format("%.2f", x)
	end
	intertitre(camera, "SENSIBILITÉ")
	curseur(camera, "Souris", "Souris", fois)
	curseur(camera, "Stick", "Stick de la manette", fois)
	curseur(camera, "Doigt", "Doigt", fois)
	bascule(camera, "Inverse", "Inverser haut et bas")
	intertitre(camera, "VUE")
	curseur(camera, "Champ", "Champ de vision", function(x)
		return `{x}°`
	end)
	curseur(camera, "Secousses", "Secousses", function(x)
		return `{x} %`
	end)

	local page = pages["Viseur"]
	local tete = Instance.new("Frame")
	tete.BackgroundTransparency = 1
	tete.Position = page.Position
	tete.Size = UDim2.new(1, -GAUCHE - 18, 0, TETE)
	tete.Parent = cadre
	entetes["Viseur"] = tete
	page.Position += UDim2.fromOffset(0, TETE + 8)
	page.Size -= UDim2.fromOffset(0, TETE + 8)
	enteteViseur(tete)
	viseur(page)
	-- L'aperçu bouge comme en jeu : de temps en temps, il court et il tire.
	RunService.RenderStepped:Connect(function(dt)
		if ouvert and tete.Visible and apercu then
			local t = os.clock() % 2.4
			apercu.Avancer(dt, if t < 0.1 then t * 10 else math.exp(-(t - 0.1) * 3))
		end
	end)

	local son = pages["Son et écran"]
	curseur(son, "Volume", "Volume du jeu", function(x)
		return `{x} %`
	end)
	curseur(son, "Effets", "Effets visuels", function(x)
		return if x == 1 then "Auto" elseif x == 2 then "Moins" else "Tous"
	end)
	bascule(son, "ListeTouches", "Liste des touches à l'écran")
	if UserInputService.TouchEnabled then
		curseur(son, "BoutonsTactiles", "Taille des boutons", function(x)
			return `{x} %`
		end)
	end
	bascule(son, "Sang", "Sang quand un joueur est tué")
	bascule(son, "Film", "Cinématiques")
	local f = ligne(son)
	ecrire(f, "Revoir la cinématique", 17, UDim2.fromOffset(12, 0), UDim2.new(1, -120, 1, 0))
	local voir = bouton(f, "VOIR", UDim2.new(1, -98, 0.5, -16), UDim2.fromOffset(84, 32), Accent, function()
		local faire = actionFilm
		if DecorController.arene() then
			dire("Rentre d'abord au hangar : elle s'y passe.", true)
		elseif faire then
			ReglagesController.montrer(false)
			faire()
		end
	end)
	table.insert(relire, function()
		voir.Peindre(if DecorController.arene() then C.Sombre else Accent)
	end)

	montrerPage(PAGES[1])
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ajuster()
end

function ReglagesController.demarrer()
	interface()
	UserInputService.InputBegan:Connect(capter)
	PreferencesController.lier("Reglages", function(etat)
		if etat == Enum.UserInputState.Begin and not occupe() and not UserInputService:GetFocusedTextBox() then
			ReglagesController.montrer(not ouvert)
		end
		return nil
	end, nil, true)
	PreferencesController.surChangement(function()
		placerBouton()
		if ouvert and not attente then
			rafraichir()
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("Carte"):Connect(function()
		ReglagesController.montrer(false)
		placerBouton()
	end)
end

return ReglagesController
