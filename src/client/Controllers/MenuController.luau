--!strict
-- Menu des modes de jeu : choisir le mode, le niveau des robots IA et (dans le hangar) l'arène, puis lancer. Dans une arène, il sert aussi
-- à invoquer ou retirer un robot IA, à arrêter la partie, à rentrer au hangar et à ouvrir les paramètres. Le serveur décide (PartieService).
-- Il s'ouvre par le bouton du haut, par sa touche, ou en traversant le portail bleu au fond du hangar.
-- Les boutons du haut de l'écran (jouer, paramètres, retour, aide) ont leur place dans `Habillage.Rangee`.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Difficultes = require(ReplicatedStorage.Shared.Robots.Difficultes)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Modes = require(ReplicatedStorage.Shared.Modes)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local DecorController = require(script.Parent.DecorController)
local Habillage = require(script.Parent.Habillage)
local PartieController = require(script.Parent.PartieController)
local PartieVue = require(script.Parent.PartieVue)
local PreferencesController = require(script.Parent.PreferencesController)
local ReglagesController = require(script.Parent.ReglagesController)
local ViseeController = require(script.Parent.ViseeController)

local MenuController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local LARGE, HAUT = 700, 386
local GAUCHE, COLONNE = 20, 318 -- la colonne des modes
local DROITE, LARGEUR = 354, 326 -- celle des robots, des arènes et du gros bouton
local PORTAIL = 0.1 -- secondes entre deux regards sur le portail des modes
local APPROCHE = 34 -- studs : si près du portail d'une arène, on prépare déjà son décor
local ouvert = false
local mode = Modes.ParCle.Duel
local niveau = 2
local arenes: { string } = {}
local arene = ""
local souris = true -- état du curseur avant l'ouverture
local cadre: ImageLabel
local boutonMenu: Habillage.Bouton
local boutonLancer: Habillage.Bouton
local boutonRetirer: Habillage.Bouton
local boutonRentrer: Habillage.Bouton
local consigne: Frame -- dans une arène : la règle du mode, à la place des photos
local regle: TextLabel
local nomMode: TextLabel
local iconeMode: ImageLabel
local titreArene: TextLabel
local choixModes: { [string]: Habillage.Bouton } = {}
local choixNiveaux: { [number]: Habillage.Bouton } = {}
local choixArenes: { [string]: Habillage.Bouton } = {}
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

local function rafraichir()
	local ici = DecorController.arene()
	boutonMenu.Texte.Text = (if ici then "Modes de jeu" else "JOUER") .. PreferencesController.indice("Invoquer")
	Habillage.ranger(boutonMenu, "Jouer", ici)
	boutonMenu.Peindre(if ici then C.Sombre else C.Accent)
	if not ouvert then
		return
	end
	for cle, b in choixModes do
		local oui = cle == mode.Cle
		b.Choisi.Visible = oui
		b.Peindre(if oui then C.Acier else C.Sombre, if oui then 0 else 0.25);
		(b.Icone :: ImageLabel).ImageColor3 = if oui then C.Accent else C.Pale
	end
	for i, b in choixNiveaux do
		b.Choisi.Visible = i == niveau
		b.Peindre(if i == niveau then Difficultes[i].Couleur else C.Sombre, if i == niveau then 0 else 0.25)
	end
	for nom, b in choixArenes do
		b.Objet.Visible = not ici
		b.Choisi.Visible = nom == arene
		b.Texte.TextColor3 = if nom == arene then C.Accent else C.Blanc
	end
	titreArene.Text = if ici then "RÈGLE DU JEU" else "ARÈNE"
	consigne.Visible = ici
	regle.Text = mode.Texte
	nomMode.Text = PartieVue.majuscules(mode.Nom)
	Habillage.dessiner(iconeMode, mode.Cle)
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
	elseif quoi == "Lancer" then
		DecorController.preparer(arene)
		PartieController.demander("Lancer", mode.Cle, niveau, if DecorController.arene() then nil else arene)
	elseif quoi == "Entrer" then
		DecorController.preparer(arene)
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
	Habillage.entete(cadre, "MODES DE JEU", 236, function()
		montrer(false)
	end)

	-- À gauche : les modes. Le combat libre prend toute la largeur.
	for i, m in Modes.Liste do
		local n = i - 2
		local moitie = (COLONNE - 8) / 2
		local libre = m.Cle == "Libre"
		local large, haut = if libre then COLONNE else moitie, if libre then 52 else 68
		local b = choix(m.Cle, " ", if libre then GAUCHE else GAUCHE + n % 2 * (moitie + 8), if libre then 60 else 120 + n // 2 * 75, large, haut, m.Cle, function()
			mode = m
		end)
		local icone = b.Icone :: ImageLabel
		icone.Position = UDim2.new(0, 25, 0.5, -1)
		icone.Size = UDim2.fromOffset(32, 32)
		local reste = large - 48
		local nom = b.Texte
		nom.TextXAlignment = Enum.TextXAlignment.Left
		nom.Text = m.Nom
		Habillage.ajuster(nom, 16)
		nom.Position = UDim2.fromOffset(46, if libre then 6 else 13)
		nom.Size = UDim2.fromOffset(reste, 20)
		Habillage.ajuster(ecrire(b.Objet, m.Resume, 16, P.Texte, 46, if libre then 25 else 33, reste, 18, C.Pale), 16)
		choixModes[m.Cle] = b
	end

	-- À droite : la force des robots, puis l'arène (dans le hangar) ou la règle du mode (dans une arène).
	ecrire(cadre, "ROBOTS IA", 16, P.Titre, DROITE, 57, LARGEUR, 18, C.Accent)
	for i, d in Difficultes do
		local large = (LARGEUR - 18) / 4
		local b = choix(d.Nom, d.Nom, DROITE + (i - 1) * (large + 6), 78, large, 40, nil, function()
			niveau = i
		end)
		b.Texte.TextSize = 16
		b.Texte.Position = UDim2.fromOffset(2, 4)
		b.Texte.Size = UDim2.new(1, -4, 0, 18)
		-- Un cran de plus par niveau.
		for n = 1, 4 do
			local cran = Instance.new("Frame")
			cran.BorderSizePixel = 0
			cran.BackgroundColor3 = if n <= i then C.Blanc else C.Noir
			cran.BackgroundTransparency = if n <= i then 0.1 else 0.55
			cran.Position = UDim2.new(0.5, (n - 3) * 13 + 1, 0, 26)
			cran.Size = UDim2.fromOffset(11, 4)
			cran.Parent = b.Objet
		end
	end
	titreArene = ecrire(cadre, "ARÈNE", 16, P.Titre, DROITE, 124, LARGEUR, 18, C.Accent)
	for i, nom in arenes do
		local large = (LARGEUR - 16) / 3
		local b = choix(nom, " ", DROITE + (i - 1) % 3 * (large + 8), 145 + (i - 1) // 3 * 67, large, 60, nil, function()
			arene = nom
		end)
		-- La photo remplit le bouton ; son nom est écrit sur le bas, déjà assombri.
		local vue = Habillage.photo(b.Objet, nom)
		vue.Position, vue.Size = UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -8)
		vue.ZIndex = 0
		local t = b.Texte
		t.FontFace, t.ZIndex = P.Gras, 2
		Habillage.ajuster(t, 15)
		t.Text = Liste.Cartes[nom].Titre
		t.AnchorPoint = Vector2.new(0, 1)
		t.Position, t.Size = UDim2.new(0, 3, 1, -5), UDim2.new(1, -6, 0, 17)
		b.Choisi.ImageColor3 = C.Accent
		b.Choisi.ZIndex = 3
		choixArenes[nom] = b
	end
	consigne = Instance.new("Frame")
	consigne.Name = "Consigne"
	consigne.BackgroundTransparency = 1
	consigne.Position, consigne.Size = UDim2.fromOffset(DROITE, 145), UDim2.fromOffset(LARGEUR, 127)
	consigne.Parent = cadre
	Habillage.plaque(consigne, "Case", UDim2.new(), UDim2.fromScale(1, 1), C.Ligne)
	iconeMode = Habillage.icone(consigne, "Duel", UDim2.fromOffset(48, 62), 60, C.Accent)
	nomMode = ecrire(consigne, "", 21, P.Choc, 94, 14, LARGEUR - 106, 24)
	regle = ecrire(consigne, "", 18, P.Texte, 94, 42, LARGEUR - 106, 78, C.Pale)
	regle.TextWrapped = true
	regle.TextYAlignment = Enum.TextYAlignment.Top
	regle.TextTruncate = Enum.TextTruncate.None
	boutonLancer = Habillage.bouton(cadre, "Lancer", " ", UDim2.fromOffset(DROITE, 281), UDim2.fromOffset(LARGEUR, 50), C.Accent)
	boutonLancer.Texte.FontFace = P.Choc
	boutonLancer.Texte.TextSize = 21
	boutonLancer.Texte.Position, boutonLancer.Texte.Size = UDim2.fromOffset(26, 0), UDim2.new(1, -52, 1, -3)
	for _, x in { 12, LARGEUR - 24 } do -- deux bandes de chantier : c'est le bouton qui démarre tout
		local bande = Habillage.danger(boutonLancer.Objet, UDim2.fromOffset(x, 11), UDim2.fromOffset(12, 26), C.Noir, 12)
		bande.ImageTransparency = 0.45
	end
	boutonLancer.Objet.Activated:Connect(agir)

	-- En bas : le reste.
	local bas = 341
	local parametres = Habillage.bouton(cadre, "Parametres", "Paramètres", UDim2.fromOffset(GAUCHE, bas), UDim2.fromOffset(145, 30), C.Sombre, "Reglages")
	parametres.Objet.Activated:Connect(function()
		montrer(false)
		ReglagesController.montrer(true)
	end)
	boutonRetirer = Habillage.bouton(cadre, "Retirer", "Retirer le robot IA", UDim2.fromOffset(GAUCHE + 151, bas), UDim2.fromOffset(167, 30), C.Sombre)
	boutonRetirer.Objet.Activated:Connect(function()
		if evenement then
			evenement:FireServer(0)
		end
		montrer(false)
	end)
	boutonRentrer = Habillage.bouton(cadre, "Rentrer", "Retour au hangar", UDim2.fromOffset(DROITE, bas), UDim2.fromOffset(LARGEUR - 26, 30), C.Sombre, "Hangar")
	boutonRentrer.Objet.Activated:Connect(MenuController.rentrer)
	for _, b in { parametres, boutonRetirer, boutonRentrer } do
		b.Texte.TextSize = 16
	end
end

local function interface()
	local gui = Habillage.ecran("MenuRobot", 5)
	boutonMenu = Habillage.bouton(gui, "Ouvrir", " ", UDim2.new(), UDim2.fromOffset(210, 38), C.Accent, "Araignee")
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

-- Traverser le portail des modes ouvre le menu. Une fois fermé, il faut en ressortir pour qu'il s'ouvre encore.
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
			montrer(true)
		end
		dedans = passe and (dedans or ouvert)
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
	task.spawn(guetter)
end

return MenuController
