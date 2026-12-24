--!strict
-- Menu du prochain combat : voter pour le mode, l'arène et les robots IA (aucun si on n'en choisit pas), voir les votes des autres, puis
-- rejoindre la partie. Le combat libre n'a pas besoin de vote : on entre dans l'arène, on y invoque ou retire un robot IA. Le menu sert aussi à
-- arrêter une partie où l'on est seul, à rentrer au hangar et à ouvrir les paramètres. Le serveur décide (VoteService, PartieService).
-- Il s'ouvre par le bouton du haut, par sa touche, en traversant le portail bleu au fond du hangar, et tout seul après une partie.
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
local Vote = require(ReplicatedStorage.Shared.Vote)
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
local LARGE, HAUT = 700, 416
local GAUCHE, COLONNE = 20, 318 -- la colonne des modes
local DROITE, LARGEUR = 354, 326 -- celle des robots, des arènes et du gros bouton
local PORTAIL = 0.1 -- secondes entre deux regards sur le portail des modes
local APPROCHE = 34 -- studs : si près du portail d'une arène, on prépare déjà son décor
local RESULTAT = 5 -- secondes pour lire le résultat d'une partie avant que le vote suivant s'affiche
local ouvert = false
local mode = Modes.ParCle.Duel
local niveau = 0 -- des robots IA ; 0 : sans
local arenes: { string } = {}
local arene = ""
local souris = true -- état du curseur avant l'ouverture
local cadre: ImageLabel
local boutonMenu: Habillage.Bouton
local boutonLancer: Habillage.Bouton
local boutonRetirer: Habillage.Bouton
local boutonRentrer: Habillage.Bouton
local regle: TextLabel -- du mode choisi
local avis: TextLabel -- où en est le vote, ou la partie
local propose = 0 -- quand le résultat d'une partie s'est affiché ; 0 : aucun, -1 : le vote suivant a déjà été montré
local votes: { [string]: { Case: ImageLabel, Texte: TextLabel, Crans: Frame? } } = {} -- voix de chaque choix, au coin de son bouton
local choixModes: { [string]: Habillage.Bouton } = {}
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

type Geste = "Voter" | "Rejoindre" | "Invoquer" | "Entrer" | "Commencer" | "Arreter" | "Attendre"

-- Ce que fait le gros bouton en ce moment.
local function geste(): (Geste, string)
	local x = VoteController.lire()
	local etat, commence, seul = partie()
	if etat and etat ~= "Fin" then
		if commence then
			return "Commencer", "COMMENCER MAINTENANT"
		elseif seul then
			return "Arreter", "ARRÊTER LA PARTIE"
		end
		return "Attendre", if etat == "Attente" then "ÇA VA COMMENCER" else "PARTIE EN COURS"
	elseif x.Etat == "Partie" and x.Mode and (mode.Cle ~= "Libre" or (x.Carte == arene and not DecorController.arene())) then
		return "Rejoindre", `REJOINDRE : {PartieVue.majuscules(x.Mode.Nom)}`
	elseif mode.Cle ~= "Libre" then
		local mien = Players.LocalPlayer:GetAttribute("Vote")
		if mien == Vote.ecrire({ Mode = mode.Cle, Carte = arene, Robots = niveau }) then
			return "Attendre", "VOTE ENVOYÉ"
		end
		return "Voter", if mien then "CHANGER MON VOTE" else `VOTER : {PartieVue.majuscules(mode.Nom)}`
	elseif not DecorController.arene() then
		return "Entrer", "ENTRER"
	elseif etat then
		return "Attendre", "PARTIE EN COURS"
	elseif niveau == 0 then
		return "Attendre", "CHOISIS UN ROBOT IA"
	end
	return "Invoquer", `{if niveauActuel() > 0 then "REMPLACER PAR" else "INVOQUER UN ROBOT"} : {PartieVue.majuscules(Difficultes[niveau].Nom)}`
end

-- La ligne au-dessus du gros bouton ; vrai : c'est un conseil, il se voit.
local function expliquer(): (string, boolean)
	local x = VoteController.lire()
	if x.Etat == "Partie" and x.Mode and x.Carte then
		local robots = if x.Mode.Cle == "Survie" then "" elseif x.Robots > 0 then ", avec robots IA" else ", sans robots IA"
		return `{Liste.Cartes[x.Carte].Titre}{robots} · {VoteController.avancee(x.Carte)}`, false
	elseif mode.Cle == "Libre" then
		return "Pas de partie : chacun fait ce qu'il veut.", false
	elseif niveau == 0 and not Modes.possible(mode, #Players:GetPlayers(), niveau) then
		return "Tu es seul ici : choisis des robots IA pour te battre.", true
	elseif not x.Reste then
		return "Le premier vote lance le compte à rebours.", false
	end
	return `Fin du vote dans {math.ceil(x.Reste)} s · {x.Votants} vote{if x.Votants > 1 then "s" else ""}`, false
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
		b.Peindre(if i ~= niveau then C.Sombre elseif i == 0 then C.Acier else Difficultes[i].Couleur, if i == niveau then 0 else 0.25)
	end
	for nom, b in choixArenes do
		local oui = nom == arene and not (ici and mode.Cle == "Libre")
		b.Choisi.Visible = oui
		b.Texte.TextColor3 = if oui then C.Accent else C.Blanc
	end
	for cle, x in votes do
		local n = VoteController.voix(cle:match("^%a+") :: string, cle:match("_(.+)$"))
		x.Case.Visible = n > 0
		x.Texte.Text = tostring(n)
		if x.Crans then
			x.Crans.Visible = n == 0
		end
	end
	regle.Text = mode.Texte
	local dire, conseil = expliquer()
	avis.Text = dire
	avis.TextColor3 = if conseil then C.Accent else C.Pale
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
	elseif quoi == "Voter" then
		DecorController.preparer(arene)
		VoteController.voter(mode.Cle, arene, niveau)
		return -- on reste voir les votes, puis on rejoint d'ici
	elseif quoi == "Rejoindre" then
		VoteController.rejoindre()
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

-- Le nombre de voix d'un choix, au coin de son bouton. `crans` : sur un petit bouton, il prend la place de ce dessin.
local function compter(b: Habillage.Bouton, cle: string, crans: Frame?)
	local case = Habillage.plaque(b.Objet, "Case", if crans then UDim2.new(0.5, -13, 0, 21) else UDim2.new(1, -17, 0, -5), UDim2.fromOffset(if crans then 26 else 24, if crans then 16 else 21), C.Accent)
	case.Name = "Voix"
	case.ZIndex = 4
	case.Visible = false
	local t = Habillage.centrer(Habillage.texte(case, "", 15, P.Titre, nil, nil, C.Noir))
	votes[cle] = { Case = case, Texte = t, Crans = crans }
end

local function ecrire(parent: Instance, texte: string, corps: number, police: Font, x: number, y: number, large: number, haut: number, couleur: Color3?): TextLabel
	return Habillage.texte(parent, texte, corps, police, UDim2.fromOffset(x, y), UDim2.fromOffset(large, haut), couleur)
end

local function remplir()
	Habillage.entete(cadre, "PROCHAIN COMBAT", 300, function()
		montrer(false)
	end)

	-- À gauche : les modes, puis la règle de celui qu'on a choisi. Le combat libre, hors du vote, prend toute la largeur.
	for i, m in Modes.Liste do
		local n = i - 2
		local moitie = (COLONNE - 8) / 2
		local libre = m.Cle == "Libre"
		local large, haut = if libre then COLONNE else moitie, if libre then 52 else 64
		local b = choix(m.Cle, " ", if libre then GAUCHE else GAUCHE + n % 2 * (moitie + 8), if libre then 60 else 119 + n // 2 * 69, large, haut, m.Cle, function()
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
		nom.Position = UDim2.fromOffset(46, if libre then 6 else 11)
		nom.Size = UDim2.fromOffset(reste, 20)
		Habillage.ajuster(ecrire(b.Objet, m.Resume, 16, P.Texte, 46, if libre then 25 else 31, reste, 18, C.Pale), 16)
		choixModes[m.Cle] = b
		if not libre then
			compter(b, `Mode_{m.Cle}`)
		end
	end
	regle = ecrire(cadre, "", 15, P.Texte, GAUCHE + 2, 325, COLONNE - 4, 43, C.Pale)
	regle.TextWrapped = true
	regle.TextTruncate = Enum.TextTruncate.None
	regle.TextYAlignment = Enum.TextYAlignment.Top
	regle.LineHeight = 0.85 -- deux lignes tiennent

	-- À droite : des robots IA ou non, l'arène, où en est le vote, et le bouton qui fait tout.
	ecrire(cadre, "ROBOTS IA", 16, P.Titre, DROITE, 57, LARGEUR, 18, C.Accent)
	local x = DROITE
	for i, large in { 52, 57, 65, 72, 64 } do
		local force = i - 1
		local nom = if force == 0 then "Sans" else Difficultes[force].Nom
		local b = choix(nom, nom, x, 78, large, 40, nil, function()
			niveau = force
		end)
		x += large + 4
		choixNiveaux[force] = b
		Habillage.ajuster(b.Texte, 16)
		b.Texte.Position, b.Texte.Size = UDim2.fromOffset(3, 2), UDim2.new(1, -6, 0, 18)
		-- Un cran de plus par niveau, aucun sans robots.
		local crans = Instance.new("Frame")
		crans.Name = "Crans"
		crans.BackgroundTransparency = 1
		crans.Position, crans.Size = UDim2.new(0.5, -21, 0, 26), UDim2.fromOffset(42, 4)
		crans.Parent = b.Objet
		compter(b, `Robots_{force}`, crans)
		for n = 1, 4 do
			local cran = Instance.new("Frame")
			cran.BorderSizePixel = 0
			cran.BackgroundColor3 = if n <= force then C.Blanc else C.Noir
			cran.BackgroundTransparency = if n <= force then 0.1 else 0.55
			cran.Position = UDim2.fromOffset((n - 1) * 11, 0)
			cran.Size = UDim2.fromOffset(9, 4)
			cran.Parent = crans
		end
	end
	ecrire(cadre, "ARÈNE", 16, P.Titre, DROITE, 124, LARGEUR, 18, C.Accent)
	for i, nom in arenes do
		local large = (LARGEUR - 16) / 3
		local b = choix(nom, " ", DROITE + (i - 1) % 3 * (large + 8), 145 + (i - 1) // 3 * 66, large, 60, nil, function()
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
		compter(b, `Carte_{nom}`)
	end
	avis = Habillage.centrer(ecrire(cadre, "", 16, P.Gras, DROITE, 279, LARGEUR, 20, C.Pale))
	Habillage.ajuster(avis, 16)
	boutonLancer = Habillage.bouton(cadre, "Lancer", " ", UDim2.fromOffset(DROITE, 304), UDim2.fromOffset(LARGEUR, 56), C.Accent)
	boutonLancer.Texte.FontFace = P.Choc
	boutonLancer.Texte.TextSize = 21
	boutonLancer.Texte.Position, boutonLancer.Texte.Size = UDim2.fromOffset(26, 0), UDim2.new(1, -52, 1, -3)
	for _, cote in { 12, LARGEUR - 24 } do -- deux bandes de chantier : c'est le bouton qui démarre tout
		local bande = Habillage.danger(boutonLancer.Objet, UDim2.fromOffset(cote, 14), UDim2.fromOffset(12, 26), C.Noir, 12)
		bande.ImageTransparency = 0.45
	end
	boutonLancer.Objet.Activated:Connect(agir)

	-- En bas : le reste.
	local bas = 372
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

-- Une partie finit, le vote suivant est déjà lancé : on lit le résultat, puis le menu s'ouvre une fois. Le fermer suffit pour ne pas voter.
local function enchainer()
	if partie() ~= "Fin" then
		propose = 0
	elseif propose == 0 then
		propose = os.clock()
	elseif ouvert then
		propose = -1
	elseif propose > 0 and os.clock() - propose > RESULTAT and not PreferencesController.bloque() then
		propose = -1
		montrer(true)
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
	PartieController.surVoter(function()
		montrer(true)
	end)
	VoteController.surOuvrir(function()
		if mode.Cle == "Libre" then
			mode = Modes.ParCle.Duel
		end
		montrer(true)
	end)
	VoteController.surChangement(function()
		enchainer()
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
		else
			montrer(not ouvert)
		end
		return nil
	end, nil, true)
	PreferencesController.surChangement(rafraichir)
	task.spawn(guetter)
end

return MenuController
