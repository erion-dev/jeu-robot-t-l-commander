--!strict
-- Menu des modes de jeu : choisir le mode, le niveau des robots IA et (dans le hangar) l'arène, puis lancer. Dans une arène, il sert aussi
-- à invoquer ou retirer un robot IA, à arrêter la partie, à rentrer au hangar et à ouvrir les paramètres. Le serveur décide (PartieService).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Accent = require(ReplicatedStorage.Shared.Robots.Arachnide).Couleurs.Accent
local Difficultes = require(ReplicatedStorage.Shared.Robots.Difficultes)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Modes = require(ReplicatedStorage.Shared.Modes)
local DecorController = require(script.Parent.DecorController)
local PartieController = require(script.Parent.PartieController)
local PartieVue = require(script.Parent.PartieVue)
local PreferencesController = require(script.Parent.PreferencesController)
local ReglagesController = require(script.Parent.ReglagesController)
local ViseeController = require(script.Parent.ViseeController)

local MenuController = {}

local FOND = Color3.fromRGB(24, 27, 33)
local GRIS = Color3.fromRGB(55, 60, 70)
local SOMBRE = Color3.fromRGB(36, 40, 48)
local BLANC = Color3.new(1, 1, 1)
local ROUGE = Color3.fromRGB(190, 55, 45)
local LARGE, HAUT = 600, 352
local DROITE = 318 -- où commence la colonne de droite

local ouvert = false
local mode = Modes.ParCle.Duel
local niveau = 2
local arenes: { string } = {}
local arene = ""
local souris = true -- état du curseur avant l'ouverture
local cadre: Frame
local boutonMenu: TextButton
local boutonLancer: TextButton
local boutonRetirer: TextButton
local boutonRentrer: TextButton
local regle: TextLabel
local titreArene: TextLabel
local choixModes: { [string]: TextButton } = {}
local choixNiveaux: { [number]: TextButton } = {}
local choixArenes: { [string]: TextButton } = {}
local evenement: RemoteEvent?

local montrer: (boolean) -> ()

-- Le robot IA invoqué en combat libre, ici ; 0 : aucun.
local function niveauActuel(): number
	return if evenement then (evenement:GetAttribute(`Niveau_{DecorController.carte().Nom}`) or 0) :: number else 0
end

-- Partie de l'arène choisie, ou de celle où l'on est : son mode, son état, et si on peut l'arrêter.
local function partie(): (Modes.Mode?, string, boolean)
	local ici = DecorController.arene()
	local f = PartieController.fiche(if ici then nil else arene)
	local cle = if f then f:GetAttribute("Mode") :: string? else nil
	if not f or not cle then
		return nil, "", false
	end
	local presents = 0
	for _, j in Players:GetPlayers() do
		if j:GetAttribute("Carte") == f.Name then
			presents += 1
		end
	end
	return Modes.ParCle[cle], (f:GetAttribute("Etat") or "") :: string, ici and (f:GetAttribute("Meneur") == Players.LocalPlayer.UserId or presents <= 1)
end

type Geste = "Lancer" | "Invoquer" | "Entrer" | "Commencer" | "Arreter" | "Attendre"

-- Ce que fait le gros bouton en ce moment.
local function geste(): (Geste, string)
	local joue, etat, maitre = partie()
	local ici = DecorController.arene()
	if joue and etat ~= "Fin" then
		if not ici then
			return "Entrer", `REJOINDRE : {PartieVue.majuscules(joue.Nom)}`
		elseif maitre and etat == "Attente" then
			return "Commencer", "COMMENCER MAINTENANT"
		elseif maitre then
			return "Arreter", "ARRÊTER LA PARTIE"
		end
		return "Attendre", `PARTIE EN COURS : {PartieVue.majuscules(joue.Nom)}`
	elseif mode.Cle ~= "Libre" then
		return "Lancer", if joue == mode and ici then "REJOUER" else `LANCER : {PartieVue.majuscules(mode.Nom)}`
	elseif not ici then
		return "Entrer", "ENTRER"
	elseif joue then
		return "Attendre", "PARTIE EN COURS"
	end
	return "Invoquer", `{if niveauActuel() > 0 then "REMPLACER PAR" else "INVOQUER UN ROBOT"} : {PartieVue.majuscules(Difficultes[niveau].Nom)}`
end

local function allumer(b: TextButton, oui: boolean)
	local trait = b:FindFirstChildOfClass("UIStroke")
	if trait then
		trait.Enabled = oui
	end
	b.BackgroundTransparency = if oui then 0 else 0.5
end

local function rafraichir()
	local ici = DecorController.arene()
	boutonMenu.Text = (if ici then "Modes de jeu" else "JOUER") .. PreferencesController.indice("Invoquer")
	boutonMenu.Position = UDim2.new(0.5, if ici then -84 else 0, 0, 6)
	boutonMenu.Size = UDim2.fromOffset(if ici then 162 else 200, 34)
	boutonMenu.BackgroundColor3 = if ici then Color3.fromRGB(32, 35, 42) else Accent
	if not ouvert then
		return
	end
	for cle, b in choixModes do
		allumer(b, cle == mode.Cle)
	end
	for i, b in choixNiveaux do
		allumer(b, i == niveau)
	end
	for nom, b in choixArenes do
		b.Visible = not ici
		allumer(b, nom == arene)
	end
	titreArene.Text = if ici then PartieVue.majuscules(mode.Nom) else "ARÈNE"
	regle.Visible = ici
	regle.Text = mode.Texte
	local quoi, texte = geste()
	boutonLancer.Text = texte
	boutonLancer.BackgroundColor3 = if quoi == "Attendre" then GRIS elseif quoi == "Arreter" then ROUGE else Accent
	boutonRetirer.Visible = ici and niveauActuel() > 0
	boutonRentrer.Visible = ici
end

function montrer(oui: boolean)
	if oui == ouvert then
		return
	end
	ouvert = oui
	PreferencesController.bloquer("MenuRobot", oui)
	cadre.Visible = oui
	ViseeController.liberer(oui)
	if oui then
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
		GuiService.SelectedObject = if manette then boutonLancer else nil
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
	elseif quoi == "Lancer" then
		PartieController.demander("Lancer", mode.Cle, niveau, if DecorController.arene() then nil else arene)
	elseif quoi == "Entrer" then
		PartieController.demander("Lancer", "Libre", niveau, arene)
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

local function bouton(nom: string, parent: Instance, x: number, y: number, largeur: number, hauteur: number, couleur: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = nom
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(largeur, hauteur)
	b.BackgroundColor3 = couleur
	b.BorderSizePixel = 0
	b.TextColor3 = BLANC
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Parent = parent
	local coin = Instance.new("UICorner")
	coin.CornerRadius = UDim.new(0, 8)
	coin.Parent = b
	return b
end

-- Un bouton parmi plusieurs : celui qui est choisi est entouré.
local function choix(nom: string, x: number, y: number, largeur: number, hauteur: number, couleur: Color3, texte: string, faire: () -> ()): TextButton
	local b = bouton(nom, cadre, x, y, largeur, hauteur, couleur)
	b.Text = texte
	local trait = Instance.new("UIStroke")
	trait.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trait.Color = BLANC
	trait.Thickness = 2
	trait.Parent = b
	b.Activated:Connect(function()
		faire()
		rafraichir()
	end)
	return b
end

local function ecrire(texte: string, corps: number, x: number, y: number, largeur: number, hauteur: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(x, y)
	t.Size = UDim2.fromOffset(largeur, hauteur)
	t.Font = Enum.Font.GothamBold
	t.TextSize = corps
	t.TextColor3 = BLANC
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = texte
	t.Parent = cadre
	return t
end

local function remplir()
	local colonne = DROITE - 28 -- largeur de la colonne de gauche
	ecrire("MODES DE JEU", 16, 14, 10, 260, 26)
	local fermer = bouton("Fermer", cadre, LARGE - 42, 8, 32, 30, GRIS)
	fermer.Text = "X"
	fermer.Modal = true -- rend la souris libre pendant le pilotage
	fermer.Activated:Connect(function()
		montrer(false)
	end)

	-- À gauche : les modes. Le combat libre prend toute la largeur.
	for i, m in Modes.Liste do
		local n = i - 2
		local moitie = (colonne - 8) / 2
		local libre = m.Cle == "Libre"
		local b = choix(m.Cle, if libre then 14 else 14 + n % 2 * (moitie + 8), if libre then 44 else 92 + n // 2 * 70, if libre then colonne else moitie, if libre then 42 else 62, GRIS, "", function()
			mode = m
		end)
		local nom = ecrire(m.Nom, 15, 0, if libre then 5 else 12, 0, 18)
		local resume = ecrire(m.Resume, 12, 0, if libre then 22 else 33, 0, 15)
		for _, t in { nom, resume } do
			t.Size = UDim2.new(1, 0, 0, t.Size.Y.Offset)
			t.TextXAlignment = Enum.TextXAlignment.Center
			t.Parent = b
		end
		resume.Font = Enum.Font.GothamMedium
		resume.TextColor3 = Color3.fromRGB(205, 210, 220)
		choixModes[m.Cle] = b
	end

	-- À droite : la force des robots, puis l'arène (dans le hangar) ou la règle du mode (dans une arène).
	local large = LARGE - DROITE - 14
	local moitie = (large - 8) / 2
	ecrire("ROBOTS IA", 12, DROITE, 44, large, 16).TextColor3 = Accent
	for i, d in Difficultes do
		choixNiveaux[i] = choix(d.Nom, DROITE + (i - 1) % 2 * (moitie + 8), 64 + (i - 1) // 2 * 36, moitie, 30, d.Couleur, d.Nom, function()
			niveau = i
		end)
	end
	titreArene = ecrire("ARÈNE", 12, DROITE, 142, large, 16)
	titreArene.TextColor3 = Accent
	for i, nom in arenes do
		choixArenes[nom] = choix(nom, DROITE + (i - 1) % 2 * (moitie + 8), 162 + (i - 1) // 2 * 32, moitie, 27, GRIS, "", function()
			arene = nom
		end)
		choixArenes[nom].Text = Liste.Cartes[nom].Titre
		choixArenes[nom].TextSize = 11
	end
	regle = ecrire("", 14, DROITE, 162, large, 90)
	regle.Font = Enum.Font.GothamMedium
	regle.TextWrapped = true
	regle.TextYAlignment = Enum.TextYAlignment.Top
	boutonLancer = bouton("Lancer", cadre, DROITE, 260, large, 42, Accent)
	boutonLancer.TextSize = 15
	boutonLancer.Activated:Connect(agir)

	-- En bas : le reste.
	local bas = HAUT - 40
	local parametres = bouton("Parametres", cadre, 14, bas, 140, 28, SOMBRE)
	parametres.Text = "Paramètres"
	parametres.TextSize = 13
	parametres.Activated:Connect(function()
		montrer(false)
		ReglagesController.montrer(true)
	end)
	boutonRetirer = bouton("Retirer", cadre, 162, bas, 142, 28, SOMBRE)
	boutonRetirer.Text = "Retirer le robot IA"
	boutonRetirer.TextSize = 13
	boutonRetirer.Activated:Connect(function()
		if evenement then
			evenement:FireServer(0)
		end
		montrer(false)
	end)
	boutonRentrer = bouton("Rentrer", cadre, DROITE, bas, large, 28, SOMBRE)
	boutonRentrer.Text = "Retour au hangar"
	boutonRentrer.TextSize = 13
	boutonRentrer.Activated:Connect(MenuController.rentrer)
end

local function interface()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MenuRobot"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	boutonMenu = bouton("Ouvrir", gui, 0, 6, 200, 34, Accent)
	boutonMenu.AnchorPoint = Vector2.new(0.5, 0)
	boutonMenu.TextScaled = true -- le nom d'un bouton de manette est long
	local borne = Instance.new("UITextSizeConstraint")
	borne.MaxTextSize = 14
	borne.Parent = boutonMenu
	boutonMenu.Selectable = false
	local bord = Instance.new("UIStroke")
	bord.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bord.Color = Accent
	bord.Thickness = 2
	bord.Parent = boutonMenu
	boutonMenu.Activated:Connect(function()
		montrer(not ouvert)
	end)

	cadre = Instance.new("Frame")
	cadre.Name = "Menu"
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Position = UDim2.fromScale(0.5, 0.5)
	cadre.Size = UDim2.fromOffset(LARGE, HAUT)
	cadre.BackgroundColor3 = FOND
	cadre.BackgroundTransparency = 0.05
	cadre.Active = true -- un clic sur le menu ne traverse pas
	cadre.Visible = false
	cadre.Parent = gui
	local coin = Instance.new("UICorner")
	coin.CornerRadius = UDim.new(0, 14)
	coin.Parent = cadre
	local echelle = Instance.new("UIScale")
	echelle.Parent = cadre
	-- Téléphone : le menu rétrécit pour tenir.
	local function ajuster()
		echelle.Scale = math.clamp(math.min((gui.AbsoluteSize.Y - 12) / HAUT, (gui.AbsoluteSize.X - 12) / LARGE), 0.45, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
	remplir()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ajuster()
	rafraichir()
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
		-- Le menu montre d'abord le mode qui se joue ici.
		local joue = partie()
		if joue and DecorController.arene() and not ouvert then
			mode = joue
		end
		rafraichir()
	end)
	task.spawn(function()
		local e = ReplicatedStorage:WaitForChild("Invoquer") :: RemoteEvent
		evenement = e
		e.AttributeChanged:Connect(rafraichir)
		rafraichir()
	end)
	PreferencesController.lier("Invoquer", function(etat)
		if etat ~= Enum.UserInputState.Begin or PreferencesController.pris("MenuRobot") then
			return nil
		elseif PartieController.finie() and not ouvert then
			PartieController.rejouer()
		else
			montrer(not ouvert)
		end
		return nil
	end, nil, true)
	PreferencesController.surChangement(rafraichir)
end

return MenuController
