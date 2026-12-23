--!strict
-- Menu des paramètres : touches, caméra, viseur, son et écran. Une touche, le bouton du haut, ou le menu du robot IA à la manette.
-- Tout s'applique tout de suite ; le serveur le garde quand le menu se ferme.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Accent = require(ReplicatedStorage.Shared.Robots.Arachnide).Couleurs.Accent
local Preferences = require(ReplicatedStorage.Shared.Reglages.Preferences)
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
local FORMES = { Rond = "Rond", Croix = "Croix", CroixPoint = "Croix + point", Point = "Point", Cercle = "Cercle", Chevron = "Chevron" }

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

local function curseur(page: ScrollingFrame, cle: string, texte: string, montrer: (number) -> string)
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
	table.insert(relire, function()
		local x = v()[cle]
		local part = (x - r.Min) / (r.Max - r.Min)
		valeur.Text = montrer(x)
		plein.Size = UDim2.fromScale(part, 1)
		rond.Position = UDim2.fromScale(part, 0.5)
	end)
end

local function bascule(page: ScrollingFrame, cle: string, texte: string)
	local f = ligne(page)
	ecrire(f, texte, 14, UDim2.fromOffset(12, 0), UDim2.new(1, -120, 1, 0))
	local b = bouton(f, "", UDim2.new(1, -98, 0.5, -16), UDim2.fromOffset(84, 32), GRIS, function()
		changer(cle, not v()[cle])
	end)
	table.insert(relire, function()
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

local function viseur(page: ScrollingFrame)
	local haut = ligne(page, 170)
	local vue = Instance.new("Frame")
	vue.Position = UDim2.fromOffset(10, 10)
	vue.Size = UDim2.fromOffset(150, 150)
	vue.BorderSizePixel = 0
	vue.ClipsDescendants = true
	vue.BackgroundColor3 = BLANC
	vue.Parent = haut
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
		Reticule.dessiner(vue, PreferencesController.valeurs())
	end)
	for i, forme in Preferences.Formes do
		local x, y = (i - 1) % 3, (i - 1) // 3
		local b = bouton(haut, "", UDim2.new(0, 172, 0, 10 + y * 78), UDim2.fromOffset(94, 72), GRIS, function()
			changer("ViseurForme", forme)
		end)
		b.Position = UDim2.new(0, 172 + x * 100, 0, 10 + y * 78)
		local bord = border(b, Accent, 2)
		local dessin = Instance.new("Frame")
		dessin.BackgroundTransparency = 1
		dessin.Size = UDim2.new(1, 0, 1, -18)
		dessin.Parent = b
		local nom = ecrire(b, FORMES[forme :: any], 11, UDim2.new(0, 0, 1, -20), UDim2.new(1, 0, 0, 16))
		nom.TextXAlignment = Enum.TextXAlignment.Center
		table.insert(relire, function()
			bord.Enabled = v().ViseurForme == forme
			local modele = table.clone(PreferencesController.valeurs())
			modele.ViseurTaille, modele.ViseurTrait, modele.ViseurEcart, modele.ViseurOpacite, modele.ViseurContour = 100, 2, 5, 100, false
			Reticule.dessiner(dessin, modele, forme)
		end)
	end
	local f = ligne(page)
	ecrire(f, "Couleur", 14, UDim2.fromOffset(12, 0), UDim2.new(0, 120, 1, 0))
	for i, c in Preferences.Couleurs do
		local b = bouton(f, "", UDim2.new(1, -14 - (#Preferences.Couleurs - i + 1) * 38, 0.5, -15), UDim2.fromOffset(30, 30), Color3.fromRGB(c.R, c.V, c.B), function()
			changer("ViseurCouleur", c.Nom)
		end)
		local bord = border(b, BLANC, 3)
		table.insert(relire, function()
			bord.Enabled = v().ViseurCouleur == c.Nom
		end)
	end
	local pour = function(x: number)
		return `{x} %`
	end
	local px = function(x: number)
		return tostring(x)
	end
	curseur(page, "ViseurTaille", "Taille", pour)
	curseur(page, "ViseurTrait", "Épaisseur", px)
	curseur(page, "ViseurEcart", "Écart du centre", px)
	curseur(page, "ViseurOpacite", "Opacité", pour)
	bascule(page, "ViseurContour", "Contour noir")
end

local function montrerPage(nom: string)
	for autre, page in pages do
		page.Visible = autre == nom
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
		dire("Tout s'applique tout de suite et reste d'une partie à l'autre.")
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

	viseur(pages["Viseur"])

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
		if etat == Enum.UserInputState.Begin and not occupe() then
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
