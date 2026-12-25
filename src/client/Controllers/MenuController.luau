--!strict
-- Menu du combat libre : aller dans une arène sans attendre de partie, y invoquer ou en retirer un robot IA. Il sert aussi à lancer tout de suite ou à
-- arrêter une partie où l'on est seul, à rentrer au hangar et à ouvrir les paramètres. Le vote, lui, est en bas de l'écran (VoteController) ; le serveur
-- décide (VoteService, PartieService). Il s'ouvre par le bouton du haut, par celui de la barre du vote, et par sa touche pendant une partie.
-- Les boutons du haut de l'écran (combat libre, paramètres, retour, aide) ont leur place dans `Habillage.Rangee`.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Difficultes = require(ReplicatedStorage.Shared.Robots.Difficultes)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local DecorController = require(script.Parent.DecorController)
local Habillage = require(script.Parent.Habillage)
local PartieController = require(script.Parent.PartieController)
local PartieVue = require(script.Parent.PartieVue)
local PreferencesController = require(script.Parent.PreferencesController)
local ReglagesController = require(script.Parent.ReglagesController)
local ViseeController = require(script.Parent.ViseeController)
local VoteController = require(script.Parent.VoteController)

local MenuController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local LARGE, HAUT = 780, 416
local GAUCHE, LARGEUR = 20, 512 -- les arènes, quatre par ligne
local COLONNES, VIGNETTE = 4, Vector2.new(123.5, 70)
local DROITE, COLONNE = 548, 212 -- les robots IA
local PORTAIL = 0.1 -- secondes entre deux regards sur le portail des modes
local APPROCHE = 34 -- studs : si près du portail d'une arène, on prépare déjà son décor
local ouvert = false
local niveau = 0 -- du robot IA ; 0 : sans
local arenes: { string } = {}
local arene = ""
local souris = true -- état du curseur avant l'ouverture
local cadre: ImageLabel
local boutonMenu: Habillage.Bouton
local boutonLancer: Habillage.Bouton
local boutonRetirer: Habillage.Bouton
local boutonRentrer: Habillage.Bouton
local particularite: TextLabel -- de l'arène choisie
local choixNiveaux: { [number]: Habillage.Bouton } = {}
local choixArenes: { [string]: Habillage.Bouton } = {}
local evenement: RemoteEvent?

local montrer: (boolean) -> ()

-- Le robot IA invoqué en combat libre, ici ; 0 : aucun.
local function niveauActuel(): number
	return if evenement then (evenement:GetAttribute(`Niveau_{DecorController.carte().Nom}`) or 0) :: number else 0
end

-- La partie d'ici : son état (nil : rien ne se joue), et ce qu'on peut y faire.
local function partie(): (string?, boolean, boolean)
	local f = if DecorController.arene() then PartieController.fiche() else nil
	if not f or not f:GetAttribute("Mode") then
		return nil, false, false
	end
	local presents = 0
	for _, j in Players:GetPlayers() do
		if j:GetAttribute("Carte") == f.Name then
			presents += 1
		end
	end
	local seul = presents <= 1
	local pret = f:GetAttribute("Etat") == "Attente" and not f:GetAttribute("Manque")
	return f:GetAttribute("Etat") :: string?, pret and (seul or f:GetAttribute("Meneur") == Players.LocalPlayer.UserId), seul
end

type Geste = "Invoquer" | "Entrer" | "Commencer" | "Arreter" | "Attendre"

-- Ce que fait le gros bouton en ce moment.
local function geste(): (Geste, string)
	if arene ~= DecorController.carte().Nom then
		local titre = Liste.Cartes[arene].Titre
		return "Entrer", if VoteController.lire().Carte == arene then `REJOINDRE LA PARTIE : {titre}` else `ENTRER : {titre}`
	end
	local etat, commence, seul = partie()
	if etat and etat ~= "Fin" then
		if commence then
			return "Commencer", "COMMENCER MAINTENANT"
		elseif seul then
			return "Arreter", "ARRÊTER LA PARTIE"
		end
		return "Attendre", if etat == "Attente" then "ÇA VA COMMENCER" else "PARTIE EN COURS"
	elseif etat then
		return "Attendre", "PARTIE TERMINÉE"
	elseif niveau == 0 then
		return "Attendre", "CHOISIS UN ROBOT IA"
	end
	return "Invoquer", `{if niveauActuel() > 0 then "REMPLACER PAR" else "INVOQUER UN ROBOT"} : {PartieVue.majuscules(Difficultes[niveau].Nom)}`
end

local function rafraichir()
	local ici = DecorController.arene()
	boutonMenu.Texte.Text = if not ici then "Combat libre" elseif partie() then "La partie" else "Robots IA"
	Habillage.ranger(boutonMenu, "Jouer", ici)
	if not ouvert then
		return
	end
	for i, b in choixNiveaux do
		b.Choisi.Visible = i == niveau
		b.Peindre(if i ~= niveau then C.Sombre elseif i == 0 then C.Acier else Difficultes[i].Couleur, if i == niveau then 0 else 0.25)
	end
	local x = VoteController.lire()
	for nom, b in choixArenes do
		b.Choisi.Visible = nom == arene
		b.Texte.TextColor3 = if nom == arene or nom == x.Carte then C.Accent else C.Blanc
	end
	particularite.Text = if x.Mode and x.Carte == arene then `{x.Mode.Nom} · {VoteController.avancee(arene)}` else Liste.Cartes[arene].Texte
	local quoi, texte = geste()
	boutonLancer.Texte.Text = texte
	boutonLancer.Peindre(if quoi == "Attendre" then C.Sombre elseif quoi == "Arreter" then C.Rouge else C.Accent)
	boutonRetirer.Objet.Visible = ici and niveauActuel() > 0
	boutonRentrer.Objet.Visible = ici
end

function montrer(oui: boolean)
	if oui == ouvert then
		return
	end
	ouvert = oui
	PreferencesController.bloquer("MenuRobot", oui)
	cadre.Visible = oui
	VoteController.cacher(oui)
	PartieController.cacher(oui)
	ViseeController.liberer(oui)
	if oui then
		Habillage.surgir(cadre)
		ContextActionService:BindActionAtPriority("FermerMenuRobot", function(_, etat)
			if etat == Enum.UserInputState.Begin then
				montrer(false)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 5, Enum.KeyCode.ButtonB)
		souris = UserInputService.MouseIconEnabled
		UserInputService.MouseIconEnabled = true
		rafraichir()
		local manette = UserInputService:GetLastInputType().Name:match("^Gamepad") ~= nil
		GuiService.SelectedObject = if manette then boutonLancer.Objet else nil
	else
		ContextActionService:UnbindAction("FermerMenuRobot")
		UserInputService.MouseIconEnabled = souris
		GuiService.SelectedObject = nil
		rafraichir()
	end
end

local function agir()
	local quoi = geste()
	if quoi == "Attendre" then
		return
	elseif quoi == "Entrer" then
		VoteController.libre(arene)
	elseif quoi == "Invoquer" then
		if evenement then
			evenement:FireServer(niveau)
		end
	else
		PartieController.demander(quoi)
	end
	montrer(false)
end

function MenuController.rentrer()
	montrer(false)
	local retour = ReplicatedStorage:FindFirstChild("RetourHangar") :: RemoteEvent?
	if retour and DecorController.arene() then
		retour:FireServer()
	end
end

-- Un bouton parmi plusieurs : celui qui est choisi est entouré.
local function choix(nom: string, texte: string, x: number, y: number, large: number, haut: number, icone: string?, faire: () -> ()): Habillage.Bouton
	local b = Habillage.bouton(cadre, nom, texte, UDim2.fromOffset(x, y), UDim2.fromOffset(large, haut), C.Sombre, icone)
	b.Objet.Activated:Connect(function()
		faire()
		rafraichir()
	end)
	return b
end

local function ecrire(parent: Instance, texte: string, corps: number, police: Font, x: number, y: number, large: number, haut: number, couleur: Color3?): TextLabel
	return Habillage.texte(parent, texte, corps, police, UDim2.fromOffset(x, y), UDim2.fromOffset(large, haut), couleur)
end

local function remplir()
	Habillage.entete(cadre, "COMBAT LIBRE", 300, function()
		montrer(false)
	end)

	-- À gauche, les arènes : la photo remplit le bouton ; son nom est écrit sur le bas, déjà assombri.
	ecrire(cadre, "ARÈNE", 16, P.Titre, GAUCHE, 57, LARGEUR, 18, C.Accent)
	for i, nom in arenes do
		local place = Vector2.new((i - 1) % COLONNES * (VIGNETTE.X + 6), (i - 1) // COLONNES * (VIGNETTE.Y + 5))
		local b = choix(nom, " ", GAUCHE + place.X, 78 + place.Y, VIGNETTE.X, VIGNETTE.Y, nil, function()
			arene = nom
		end)
		local vue = Habillage.photo(b.Objet, nom)
		vue.Position, vue.Size = UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -8)
		vue.ZIndex = 0
		local t = b.Texte
		t.FontFace, t.ZIndex = P.Titre, 2
		Habillage.ajuster(t, 16)
		t.Text = Liste.Cartes[nom].Titre
		t.AnchorPoint = Vector2.new(0, 1)
		t.Position, t.Size = UDim2.new(0, 3, 1, -5), UDim2.new(1, -6, 0, 18)
		b.Choisi.ImageColor3 = C.Accent
		b.Choisi.ZIndex = 3
		choixArenes[nom] = b
	end

	-- À droite, le robot IA : un par ligne, un cran de plus par niveau.
	ecrire(cadre, "ROBOT IA", 16, P.Titre, DROITE, 57, COLONNE, 18, C.Accent)
	for force = 0, #Difficultes do
		local nom = if force == 0 then "Sans" else Difficultes[force].Nom
		local b = choix(nom, nom, DROITE, 78 + force * 45, COLONNE, 40, nil, function()
			niveau = force
		end)
		choixNiveaux[force] = b
		Habillage.grossir(b.Texte, 17)
		b.Texte.TextXAlignment = Enum.TextXAlignment.Left
		b.Texte.Position, b.Texte.Size = UDim2.fromOffset(16, 0), UDim2.new(1, -90, 1, -3)
		for n = 1, if force == 0 then 0 else #Difficultes do
			local cran = Instance.new("Frame")
			cran.Name = "Cran"
			cran.BorderSizePixel = 0
			cran.BackgroundColor3 = if n <= force then C.Blanc else C.Noir
			cran.BackgroundTransparency = if n <= force then 0.1 else 0.55
			cran.Position = UDim2.new(1, -76 + (n - 1) * 15, 0.5, -4)
			cran.Size = UDim2.fromOffset(12, 5)
			cran.Parent = b.Objet
		end
	end
	particularite = Habillage.centrer(ecrire(cadre, "", 17, P.Texte, GAUCHE, 304, LARGE - 40, 20, C.Blanc))
	particularite.Name = "Particularite"
	Habillage.ajuster(particularite, 17)
	boutonLancer = Habillage.bouton(cadre, "Lancer", " ", UDim2.fromOffset(GAUCHE, 326), UDim2.fromOffset(LARGE - 40, 42), C.Accent)
	Habillage.grossir(boutonLancer.Texte, 21, P.Choc)
	boutonLancer.Texte.Position, boutonLancer.Texte.Size = UDim2.fromOffset(26, 0), UDim2.new(1, -52, 1, -3)
	boutonLancer.Objet.Activated:Connect(agir)

	-- En bas : le reste.
	local bas = 374
	local parametres = Habillage.bouton(cadre, "Parametres", "Paramètres", UDim2.fromOffset(GAUCHE, bas), UDim2.fromOffset(170, 30), C.Sombre, "Reglages")
	parametres.Objet.Activated:Connect(function()
		montrer(false)
		ReglagesController.montrer(true)
	end)
	boutonRetirer = Habillage.bouton(cadre, "Retirer", "Retirer le robot IA", UDim2.fromOffset(GAUCHE + 178, bas), UDim2.fromOffset(200, 30), C.Sombre)
	boutonRetirer.Objet.Activated:Connect(function()
		if evenement then
			evenement:FireServer(0)
		end
		montrer(false)
	end)
	boutonRentrer = Habillage.bouton(cadre, "Rentrer", "Retour au hangar", UDim2.fromOffset(GAUCHE + 386, bas), UDim2.fromOffset(326, 30), C.Sombre, "Hangar")
	boutonRentrer.Objet.Activated:Connect(MenuController.rentrer)
	for _, b in { parametres, boutonRetirer, boutonRentrer } do
		Habillage.grossir(b.Texte, 16)
	end
end

local function interface()
	local gui = Habillage.ecran("MenuRobot", 5)
	boutonMenu = Habillage.bouton(gui, "Ouvrir", " ", UDim2.new(), UDim2.fromOffset(210, 38), C.Sombre, "Libre")
	boutonMenu.Objet.Selectable = false
	Habillage.ajuster(boutonMenu.Texte, 18) -- le nom d'un bouton de manette est long
	boutonMenu.Objet.Activated:Connect(function()
		montrer(not ouvert)
	end)

	cadre = Habillage.plaque(gui, "Panneau", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(LARGE, HAUT))
	cadre.Name = "Menu"
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Active = true -- un clic sur le menu ne traverse pas
	cadre.Visible = false
	local echelle = Instance.new("UIScale")
	echelle.Parent = cadre
	-- Il rétrécit pour tenir sur un téléphone, et grandit sur un grand écran.
	local function ajuster()
		echelle.Scale = math.clamp(math.min((gui.AbsoluteSize.Y - 12) / HAUT, (gui.AbsoluteSize.X - 12) / LARGE), 0.45, 1.5)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
	remplir()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ajuster()
	rafraichir()
end

-- Traverser le portail du milieu fait rejoindre la partie, ou déplie le vote. Il faut en ressortir pour qu'il serve encore.
local function guetter()
	local hangar = Liste.Cartes[Liste.Accueil]
	local avant: Vector3? = nil
	local dedans = false
	while true do
		task.wait(PORTAIL)
		local personnage = Players.LocalPlayer.Character
		local racine = if personnage then personnage:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if DecorController.arene() or not racine then
			avant, dedans = nil, false
			continue
		end
		local ici = racine.Position
		local passe = false
		for _, porte in hangar.Portes do
			passe = passe or (not porte.Vers and Plan.traverse(porte, hangar.Centre, avant, ici))
			if porte.Vers and (porte.Cadre.Position + hangar.Centre - ici).Magnitude < APPROCHE then
				DecorController.preparer(porte.Vers) -- il va sans doute y entrer
			end
		end
		avant = ici
		if passe and not dedans and not PreferencesController.bloque() then
			VoteController.franchir()
		end
		dedans = passe
	end
end

function MenuController.demarrer()
	for _, nom in Liste.Ordre do
		if nom ~= Liste.Accueil then
			table.insert(arenes, nom)
		end
	end
	arene = arenes[1]
	interface()
	Players.LocalPlayer:GetAttributeChangedSignal("Carte"):Connect(function()
		montrer(false)
		if DecorController.arene() then
			arene = DecorController.carte().Nom
		end
		rafraichir()
	end)
	PartieController.surChangement(function()
		if ouvert and partie() == "Compte" then
			montrer(false) -- ça commence
		end
		rafraichir()
	end)
	VoteController.surLibre(function()
		montrer(true)
	end)
	VoteController.surChangement(rafraichir)
	task.spawn(function()
		local e = ReplicatedStorage:WaitForChild("Invoquer") :: RemoteEvent
		evenement = e
		e.AttributeChanged:Connect(rafraichir)
		rafraichir()
	end)
	PreferencesController.lier("Invoquer", function(etat)
		if etat ~= Enum.UserInputState.Begin then
			return nil
		elseif ouvert then
			montrer(false)
		elseif not PreferencesController.pris("Vote") and not VoteController.basculer() then
			montrer(true) -- une partie se joue ici : pas de vote à montrer
		end
		return nil
	end, nil, true)
	PreferencesController.surChangement(rafraichir)
	task.spawn(guetter)
end

return MenuController
