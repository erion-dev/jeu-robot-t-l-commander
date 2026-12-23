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
local Accent = require(ReplicatedStorage.Shared.Robots.Arachnide).Couleurs.Accent
local Assets = require(ReplicatedStorage.Shared.Assets)
local Preferences = require(ReplicatedStorage.Shared.Reglages.Preferences)
local Viseur = require(ReplicatedStorage.Shared.Reglages.Viseur)
local DecorController = require(script.Parent.DecorController)
local PreferencesController = require(script.Parent.PreferencesController)
local Reticule = require(script.Parent.Reticule)
local ViseeController = require(script.Parent.ViseeController)

local ReglagesController = {}

local FOND = Color3.fromRGB(24, 27, 33)
local CASE = Color3.fromRGB(36, 40, 48)
local GRIS = Color3.fromRGB(55, 60, 70)
local PALE = Color3.fromRGB(165, 172, 184)
local BLANC = Color3.new(1, 1, 1)
local LARGEUR, HAUTEUR, ONGLETS = 660, 440, 150
local LIGNE = 44
local PAGES = { "Touches", "Caméra", "Viseur", "Son et écran" }
local FORMES: { [string]: string } = {
	Rond = "Rond", Croix = "Croix", CroixPoint = "Croix + point", Point = "Point", Cercle = "Cercle", Chevron = "Chevron", Te = "T",
	Diagonale = "Diagonale", Lunette = "Lunette", Radar = "Radar", Hexagone = "Hexagone", Losange = "Losange", Triangle = "Triangle",
	Crochets = "Crochets", Fleches = "Flèches",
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
local cadre: Frame
local boutonOuvrir: TextButton
local engrenage: Frame
local pages: { [string]: ScrollingFrame } = {}
local onglets: { [string]: TextButton } = {}
local relire: { () -> () } = {} -- remet chaque ligne à jour
local attente: { Cle: string, Appareil: Preferences.Appareil, Bouton: TextButton }? -- touche qu'on est en train de choisir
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

local function arrondir(objet: Instance, rayon: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, rayon)
	c.Parent = objet
end

local function border(objet: Instance, couleur: Color3, epais: number): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = couleur
	s.Thickness = epais
	s.Parent = objet
	return s
end

local function ecrire(parent: Instance, texte: string, corps: number, place: UDim2, taille: UDim2): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamMedium
	t.TextSize = corps
	t.TextColor3 = BLANC
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Position, t.Size = place, taille
	t.Text = texte
	t.Parent = parent
	return t
end

local function bouton(parent: Instance, texte: string, place: UDim2, taille: UDim2, couleur: Color3, action: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Position, b.Size = place, taille
	b.BackgroundColor3 = couleur
	b.BorderSizePixel = 0
	b.TextColor3 = BLANC
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Text = texte
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.Parent = parent
	arrondir(b, 8)
	b.Activated:Connect(function()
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

local function ligne(page: ScrollingFrame, haut: number?): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -12, 0, haut or LIGNE)
	f.BackgroundColor3 = CASE
	f.BorderSizePixel = 0
	f.LayoutOrder = #page:GetChildren()
	f.Parent = page
	arrondir(f, 8)
	return f
end

local function intertitre(page: ScrollingFrame, texte: string)
	local t = ecrire(page, texte, 13, UDim2.new(), UDim2.new(1, -12, 0, 24))
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = Accent
	t.TextYAlignment = Enum.TextYAlignment.Bottom
	t.LayoutOrder = #page:GetChildren()
end

-- `utile` : la ligne disparaît quand elle ne sert à rien. `rampe` : couleurs du rail.
local function curseur(page: ScrollingFrame, cle: string, texte: string, montrer: (number) -> string, utile: (() -> boolean)?, rampe: (() -> ColorSequence)?)
	local r = Preferences.Nombres[cle]
	local f = ligne(page)
	ecrire(f, texte, 14, UDim2.fromOffset(12, 0), UDim2.new(0, 170, 1, 0))
	local valeur = ecrire(f, "", 14, UDim2.new(1, -106, 0, 0), UDim2.new(0, 54, 1, 0))
	valeur.Font = Enum.Font.GothamBold
	valeur.TextXAlignment = Enum.TextXAlignment.Center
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
	local rail = Instance.new("Frame")
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.fromScale(0, 0.5)
	rail.Size = UDim2.new(1, 0, 0, 6)
	rail.BackgroundColor3 = GRIS
	rail.BorderSizePixel = 0
	rail.Parent = zone
	arrondir(rail, 3)
	local plein = Instance.new("Frame")
	plein.BackgroundColor3 = Accent
	plein.BorderSizePixel = 0
	plein.Parent = rail
	arrondir(plein, 3)
	local rond = Instance.new("Frame")
	rond.AnchorPoint = Vector2.new(0.5, 0.5)
	rond.Size = UDim2.fromOffset(16, 16)
	rond.BackgroundColor3 = BLANC
	rond.BorderSizePixel = 0
	rond.Parent = rail
	arrondir(rond, 8)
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
		rail.Size = UDim2.new(1, 0, 0, 12)
		rail.BackgroundColor3 = BLANC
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
		plein.Size = UDim2.fromScale(part, 1)
		rond.Position = UDim2.fromScale(part, 0.5)
	end)
end

local function bascule(page: ScrollingFrame, cle: string, texte: string, utile: (() -> boolean)?)
	local f = ligne(page)
	ecrire(f, texte, 14, UDim2.fromOffset(12, 0), UDim2.new(1, -120, 1, 0))
	local b = bouton(f, "", UDim2.new(1, -98, 0.5, -16), UDim2.fromOffset(84, 32), GRIS, function()
		changer(cle, not v()[cle])
	end)
	table.insert(relire, function()
		if utile then
			f.Visible = utile()
		end
		b.Text = if v()[cle] then "OUI" else "NON"
		b.BackgroundColor3 = if v()[cle] then Accent else GRIS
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
		local b, p = a.Bouton, entree.Position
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
		local t = ecrire(entete, nom, 13, UDim2.new(1, if i == 1 then -270 else -132, 0, 0), UDim2.fromOffset(if i == 1 then 130 else 124, 24))
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = Accent
		t.TextXAlignment = Enum.TextXAlignment.Center
	end
	for _, a in Preferences.Actions do
		local f = ligne(page, 40)
		ecrire(f, a.Texte, 14, UDim2.fromOffset(12, 0), UDim2.new(1, -286, 1, 0))
		for i, appareil in { "Clavier", "Manette" } :: { Preferences.Appareil } do
			local b: TextButton
			b = bouton(f, "", UDim2.new(1, if i == 1 then -270 else -132, 0.5, -15), UDim2.fromOffset(if i == 1 then 130 else 124, 30), GRIS, function()
				if occupe() then
					return
				end
				task.wait(0.05) -- le clic qui ouvre l'attente n'est pas la touche choisie
				attente = { Cle = a.Cle, Appareil = appareil, Bouton = b }
				b.Text = "Appuie..."
				b.BackgroundColor3 = Accent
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
			b.TextSize = 13
			table.insert(relire, function()
				local t = (v().Touches[a.Cle] :: any)[appareil] :: string
				b.Text = PreferencesController.nomDe(t)
				b.BackgroundColor3 = GRIS
				b.TextColor3 = if t == "" then PALE else BLANC
			end)
		end
	end
	local f = ligne(page, 40)
	ecrire(f, "Marcher : touches de Roblox (ne changent pas)", 13, UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0)).TextColor3 = PALE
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
	t.BackgroundColor3 = FOND
	t.BorderSizePixel = 0
	t.Font = Enum.Font.GothamMedium
	t.TextSize = 13
	t.TextColor3 = BLANC
	t.PlaceholderColor3 = PALE
	t.PlaceholderText = fantome
	t.Text = ""
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.ClearTextOnFocus = false
	t.ClipsDescendants = true
	t.Parent = parent
	arrondir(t, 6)
	border(t, GRIS, 1)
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

-- Une ligne de pastilles de couleur. `pareil` : la première case garde la couleur du viseur.
local function palette(page: ScrollingFrame, cle: string, texte: string, pareil: boolean)
	local f = ligne(page, 74)
	ecrire(f, texte, 14, UDim2.fromOffset(12, 6), UDim2.new(1, -24, 0, 22))
	local cases: { string } = if pareil then { Preferences.Pareil } else {}
	for _, c in Preferences.Couleurs do
		table.insert(cases, c.Nom)
	end
	local pas = 436 / #cases
	for i, nom in cases do
		local b = bouton(f, if nom == Preferences.Pareil then "=" elseif nom == "Perso" then "+" else "", UDim2.fromOffset(12 + (i - 1) * pas, 32), UDim2.fromOffset(31, 31), if nom == Preferences.Pareil then GRIS else BLANC, function()
			changer(cle, nom)
		end)
		b.TextColor3 = if nom == "Perso" then FOND else BLANC
		local bord = border(b, BLANC, 3)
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
	arrondir(vue, 8)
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
	ecrire(tete, "Code à copier, ou colle celui d'un ami :", 12, UDim2.fromOffset(180, 44), UDim2.new(1, -192, 0, 18)).TextColor3 = PALE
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
	local function case(f: Frame, i: number, faire: () -> ()): (TextButton, UIStroke)
		local x, y = (i - 1) % 5, (i - 1) // 5
		local b = bouton(f, "", UDim2.fromOffset(10 + x * 89, 10 + y * 64), UDim2.fromOffset(83, 58), GRIS, faire)
		return b, border(b, Accent, 2)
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
		dessin.Size = UDim2.new(1, 0, 1, -16)
		dessin.Parent = b
		local nom = ecrire(b, FORMES[forme], 11, UDim2.new(0, 0, 1, -17), UDim2.new(1, 0, 0, 14))
		nom.TextXAlignment = Enum.TextXAlignment.Center
		local peint = ""
		table.insert(relire, function()
			bord.Enabled = v().ViseurForme == forme and not v().ViseurAvecImage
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
		dessin.Position = UDim2.fromScale(0.5, 0.5)
		dessin.Size = UDim2.fromOffset(46, 46)
		dessin.BackgroundTransparency = 1
		dessin.Image = Reticule.adresse(id)
		dessin.Parent = b
		table.insert(relire, function()
			bord.Enabled = v().ViseurAvecImage and v().ViseurImage == id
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
	ecrire(f, "Cherche un décal sur create.roblox.com/store, copie son lien.", 12, UDim2.fromOffset(12, 46), UDim2.new(1, -24, 0, 18)).TextColor3 = PALE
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
	local function perso(): boolean
		return v().ViseurCouleur == "Perso" or v().ViseurPointCouleur == "Perso"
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

	intertitre(page, "MOUVEMENT")
	curseur(page, "ViseurRotation", "Inclinaison", function(x)
		return `{x}°`
	end)
	curseur(page, "ViseurTourne", "Tourne tout seul", rien)
	curseur(page, "ViseurBouge", "S'écarte en action", function(x)
		return if x == 0 then "NON" else `{x} %`
	end)

	intertitre(page, "EN COMBAT")
	bascule(page, "ViseurGris", "Devient gris pendant la recharge")
	bascule(page, "ViseurTouche", "Croix quand un de mes coups touche")
	curseur(page, "ViseurToucheTaille", "Taille de cette croix", pour, function()
		return v().ViseurTouche
	end)
end

local function montrerPage(nom: string)
	for autre, page in pages do
		page.Visible = autre == nom
		if entetes[autre] then
			entetes[autre].Visible = autre == nom
		end
		onglets[autre].BackgroundColor3 = if autre == nom then Accent else CASE
	end
end

local function placerBouton()
	local arene = DecorController.arene()
	-- Dans une arène, les boutons du robot prennent le milieu.
	engrenage.Visible = arene
	boutonOuvrir.Text = if arene then "" else "Paramètres" .. PreferencesController.indice("Reglages")
	boutonOuvrir.Size = UDim2.fromOffset(if arene then 44 else 180, 44)
	boutonOuvrir.Position = UDim2.new(0.5, if arene then 220 else 0, 0, 8)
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
		souris = UserInputService.MouseIconEnabled
		UserInputService.MouseIconEnabled = true
		dire(AVIS)
		rafraichir()
		GuiService.SelectedObject = if PreferencesController.appareil() == "Manette" then onglets[PAGES[1]] else nil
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
	local gui = Instance.new("ScreenGui")
	gui.Name = "Reglages"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8

	boutonOuvrir = bouton(gui, "", UDim2.new(), UDim2.fromOffset(180, 44), Color3.fromRGB(32, 35, 42), function()
		ReglagesController.montrer(not ouvert)
	end)
	boutonOuvrir.Name = "Ouvrir"
	boutonOuvrir.AnchorPoint = Vector2.new(0.5, 0)
	boutonOuvrir.Selectable = false
	border(boutonOuvrir, Accent, 2)
	engrenage = Instance.new("Frame")
	engrenage.AnchorPoint = Vector2.new(0.5, 0.5)
	engrenage.Position = UDim2.fromScale(0.5, 0.5)
	engrenage.BackgroundTransparency = 1
	engrenage.Parent = boutonOuvrir
	for i = 1, 6 do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Rotation = if i <= 4 then i * 45 else 0
		f.Size = if i <= 4 then UDim2.fromOffset(26, 6) elseif i == 5 then UDim2.fromOffset(19, 19) else UDim2.fromOffset(8, 8)
		f.BackgroundColor3 = if i == 6 then Color3.fromRGB(32, 35, 42) else BLANC
		f.BorderSizePixel = 0
		f.ZIndex = 1 + i
		f.Parent = engrenage
		arrondir(f, if i <= 4 then 2 else 10)
	end

	cadre = Instance.new("Frame")
	cadre.Name = "Menu"
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Position = UDim2.fromScale(0.5, 0.5)
	cadre.Size = UDim2.fromOffset(LARGEUR, HAUTEUR)
	cadre.BackgroundColor3 = FOND
	cadre.BackgroundTransparency = 0.03
	cadre.BorderSizePixel = 0
	cadre.Active = true -- un clic sur le menu ne traverse pas
	cadre.Visible = false
	cadre.Parent = gui
	arrondir(cadre, 14)
	border(cadre, GRIS, 1)
	local echelle = Instance.new("UIScale")
	echelle.Parent = cadre
	local function ajuster()
		echelle.Scale = math.clamp(math.min((gui.AbsoluteSize.Y - 16) / HAUTEUR, (gui.AbsoluteSize.X - 16) / LARGEUR), 0.45, 1.25)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)

	local titre = ecrire(cadre, "PARAMÈTRES", 18, UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 36))
	titre.Font = Enum.Font.GothamBold
	local fermer = bouton(cadre, "X", UDim2.new(1, -46, 0, 10), UDim2.fromOffset(34, 34), GRIS, function()
		ReglagesController.montrer(false)
	end)
	fermer.Modal = true -- rend la souris libre pendant le pilotage
	avis = ecrire(cadre, "", 13, UDim2.new(0, 16, 1, -38), UDim2.new(1, -32, 0, 30))
	avis.TextWrapped = true

	for i, nom in PAGES do
		local page = Instance.new("ScrollingFrame")
		page.Name = nom
		page.Position = UDim2.fromOffset(ONGLETS + 26, 54)
		page.Size = UDim2.new(1, -ONGLETS - 38, 1, -98)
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
		onglets[nom] = bouton(cadre, nom, UDim2.fromOffset(14, 54 + (i - 1) * 46), UDim2.fromOffset(ONGLETS, 40), CASE, function()
			montrerPage(nom)
		end)
	end
	local remettre: TextButton
	local sur = 0
	remettre = bouton(cadre, "Tout remettre\npar défaut", UDim2.new(0, 14, 1, -98), UDim2.fromOffset(ONGLETS, 46), GRIS, function()
		-- Deux appuis : on ne perd pas tous ses réglages d'un doigt qui glisse.
		if os.clock() - sur > 3 then
			sur = os.clock()
			remettre.Text = "Sûr ? Appuie\nencore"
			remettre.BackgroundColor3 = Color3.fromRGB(190, 60, 50)
			task.delay(3, function()
				remettre.Text = "Tout remettre\npar défaut"
				remettre.BackgroundColor3 = GRIS
			end)
			return
		end
		sur = 0
		PreferencesController.reinitialiser()
		rafraichir()
		dire("Tous les réglages sont revenus à ceux du départ.")
	end)
	remettre.TextSize = 13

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
	tete.Size = UDim2.new(1, -ONGLETS - 38, 0, TETE)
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
	bascule(son, "ListeTouches", "Liste des touches à l'écran")
	if UserInputService.TouchEnabled then
		curseur(son, "BoutonsTactiles", "Taille des boutons", function(x)
			return `{x} %`
		end)
	end
	bascule(son, "Film", "Cinématique au début")
	local f = ligne(son)
	ecrire(f, "Revoir la cinématique", 14, UDim2.fromOffset(12, 0), UDim2.new(1, -120, 1, 0))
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
		voir.BackgroundColor3 = if DecorController.arene() then GRIS else Accent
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
