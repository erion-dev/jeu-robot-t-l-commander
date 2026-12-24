--!strict
-- Le garage : le robot du joueur tourne sur un plateau du hangar, et un menu change ses pièces et ses couleurs. Chaque écran a son propre
-- robot sur ce plateau. On l'ouvre en marchant sur la plaque devant lui, ou par le bouton du haut. Tout est gratuit.
-- Le choix est un texte (Modifs.ecrire) gardé avec les autres réglages : le serveur le vérifie et le donne au prochain robot.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Modifs = require(ReplicatedStorage.Shared.Robots.Modifs)
local AnimationController = require(script.Parent.AnimationController)
local DecorController = require(script.Parent.DecorController)
local Habillage = require(script.Parent.Habillage)
local PreferencesController = require(script.Parent.PreferencesController)
local RobotPieces = require(script.Parent.RobotPieces)
local SonController = require(script.Parent.SonController)
local ViseeController = require(script.Parent.ViseeController)

local GarageController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local joueur = Players.LocalPlayer
local LARGE, HAUT = 516, 440
local GAUCHE, COLONNE = 16, 150 -- la colonne des emplacements
local DROITE, LARGEUR = 178, 322 -- celle des choix
local RANGEE, CASE = 6, Vector2.new(54, 39) -- couleurs par ligne, et la place de chacune
local PAS = 36 -- d'un emplacement au suivant
local SOCLE = 1.02 -- hauteur du plateau
local CHAMP = 50
local PLACE = 0.1 -- secondes entre deux regards sur la plaque
local TOURNE = 0.35 -- radians par seconde, quand on n'y touche pas
local PAUSE = 4 -- secondes avant qu'il se remette à tourner seul
local AUTRES = { "MenuRobot", "Emotes", "Reglages", "Telecommande", "Marche" } -- rangés pendant qu'il est ouvert
local PLUS, MOINS = Color3.fromRGB(140, 226, 130), Color3.fromRGB(255, 158, 118)

local ICONES: { [string]: { [string]: string } } = {
	Chassis = { Arachnide = "Araignee", Scorpion = "Scorpion", Crabe = "Crabe" },
	Canon = { Standard = "Rayon", Obusier = "Tir", Mitrailleur = "Rafale", Cryo = "Flocon", Autocanon = "Balles", Pompe = "Cartouche", Precision = "Precision" },
	Turbos = { Standard = "Turbo", Reacteurs = "Saut", Propulseurs = "Dash", Verins = "Verin" },
	Blindage = { Standard = "Robot", Lourd = "Bloquer", Leger = "Plume", Pointes = "Pointes" },
}
-- Pour bien voir chaque emplacement : angle du robot (0 : de face), et l'émote qui le montre.
local VUES: { [string]: { Angle: number, Emote: string?, Duree: number? } } = {
	Chassis = { Angle = 0.75 },
	Droite = { Angle = 0.5, Emote = "Muscles" },
	Gauche = { Angle = -0.5, Emote = "Muscles" },
	Canon = { Angle = 0.85 },
	Turbos = { Angle = 2.2, Emote = "Victoire", Duree = 2.6 },
	Blindage = { Angle = 0.6 },
	Laser = { Angle = 0.85 },
}
type Fiche = { Nom: string, Plus: string, Moins: string }
local FICHES: { [string]: { [string]: Fiche } } = {
	Chassis = Modifs.Chassis :: any, Droite = Modifs.Outils :: any, Gauche = Modifs.Outils :: any, Canon = Modifs.Canons :: any, Turbos = Modifs.Turbos :: any, Blindage = Modifs.Blindages :: any,
}

local ouvert = false
local choisi = "Droite" -- emplacement ou zone de couleur
local robot: Model? = nil
local socle: BasePart
local porte = "" -- ce que porte le robot du plateau
local angle, but, touche = 0.5, 0.5, 0 -- angle du plateau, celui où il va, et dernière fois qu'on y a touché
local suivi = false -- il va vers `but`
local numero = 0
local prise: InputObject? = nil -- le doigt ou la souris qui fait tourner
local stick = 0
local souris = true
local cachees: { BasePart } = {}
local fige: BasePart? = nil
local ranges: { ScreenGui } = {}
local tactile = false
local gui: ScreenGui
local boutonHaut: Habillage.Bouton
local cadre: ImageLabel
local echelle: UIScale
local titre: TextLabel
local cases: { [string]: Habillage.Bouton } = {}
local pages: { [string]: Frame } = {}
local options: { [string]: { [string]: Habillage.Bouton } } = {}
local pastilles: { [string]: Frame } = {} -- la couleur choisie, sur chaque zone
local fiche: Frame
local ficheIcone: ImageLabel
local fichePastille: Frame
local ficheNom: TextLabel
local fichePlus: TextLabel
local ficheMoins: TextLabel

local function equipement(): Modifs.Equipement
	return Modifs.lire(PreferencesController.valeurs().Robot)
end

local function iconeDe(cle: string, choix: string): string
	return if ICONES[cle] then ICONES[cle][choix] elseif FICHES[cle] then choix elseif cle == "Laser" then "Eclair" else "Peinture"
end

-- ---- Le robot sur son plateau

-- Il montre un instant ce qu'il sait faire : la carapace se ferme, les queues frappent, le canon se charge de la couleur choisie.
local function demontrer(cle: string)
	local modele = robot
	if not modele then
		return
	end
	numero += 1
	local moi = numero
	modele:SetAttribute("Carapace", nil)
	modele:SetAttribute("Canon", nil)
	local quoi = if cle == "Laser" then "Canon" elseif cle == "Chassis" and equipement().Chassis == "Crabe" then "Carapace" else nil
	if quoi then
		modele:SetAttribute(quoi, if quoi == "Canon" then "Chauffe" else true)
		task.delay(1.6, function()
			if numero == moi then
				modele:SetAttribute(quoi, nil)
			end
		end)
	elseif cle == "Chassis" and equipement().Chassis == "Scorpion" then
		AnimationController.piquer(modele)
	end
end

-- Il a ce qu'on vient de choisir.
local function monter()
	local texte = PreferencesController.valeurs().Robot
	local modele = robot
	if modele and texte ~= porte then
		porte = texte
		modele:SetAttribute("Equipement", texte)
		task.spawn(AnimationController.rhabiller, modele) -- le menu, lui, répond tout de suite
	end
end

local function montrerPiece(cle: string, geste: boolean)
	local vue = VUES[cle]
	if vue then
		but, suivi, touche = vue.Angle, true, os.clock()
	end
	local modele = robot
	if not modele then
		return
	end
	modele:SetAttribute("Emote", nil)
	if vue and vue.Emote and geste then
		numero += 1
		local texte = `{vue.Emote}#{numero}`
		modele:SetAttribute("Emote", texte)
		task.delay(vue.Duree or 5, function()
			if modele:GetAttribute("Emote") == texte then
				modele:SetAttribute("Emote", nil)
			end
		end)
	end
end

local function installer(g: { Cadre: CFrame, Zone: CFrame }, centre: Vector3)
	local modele = Instance.new("Model")
	modele.Name = "RobotGarage"
	for cle, x in { Robot = "Arachnide", Carte = Liste.Accueil, Film = true, Socle = true, Poste = true } :: { [string]: any } do
		modele:SetAttribute(cle, x)
	end
	socle = RobotPieces.forme(modele, Enum.PartType.Block, Vector3.one, C.Blanc, Enum.Material.SmoothPlastic)
	socle.Name = "Racine"
	socle.Transparency = 1
	socle.CFrame = (g.Cadre + centre) * CFrame.new(0, SOCLE + Arachnide.Racine.Hauteur, 0)
	local robots = workspace:WaitForChild("Robots") :: Instance
	porte = PreferencesController.valeurs().Robot
	modele:SetAttribute("Equipement", porte)
	modele.Parent = robots
	robot = modele
end

-- À chaque image, avant que le robot soit dessiné.
local function tourner(dt: number)
	local g = Liste.Cartes[Liste.Accueil].Garage
	local modele = robot
	if not (g and modele) or DecorController.arene() then
		return
	end
	if math.abs(stick) > 0.15 then
		angle += stick * 2.6 * dt
		suivi, touche = false, os.clock()
	elseif suivi then
		local reste = (but - angle + math.pi) % (2 * math.pi) - math.pi
		angle += reste * (1 - math.exp(-5 * dt))
	end
	if not prise and os.clock() - touche > PAUSE then
		suivi = false
		angle += TOURNE * dt
	end
	socle.CFrame = (g.Cadre + Liste.Cartes[Liste.Accueil].Centre) * CFrame.new(0, SOCLE + Arachnide.Racine.Hauteur, 0) * CFrame.Angles(0, angle, 0)
	local _, lacet = socle.CFrame:ToOrientation()
	modele:SetAttribute("ViseeLacet", lacet % (2 * math.pi))
	modele:SetAttribute("ViseeSite", if ouvert and (choisi == "Canon" or choisi == "Laser") then 0.25 + 0.2 * math.sin(os.clock() * 1.4) else 0.06)
end

-- La caméra du garage : le robot au milieu de la place que laisse le menu, en entier quelle que soit la forme de l'écran.
local function filmer()
	local camera = workspace.CurrentCamera
	local g = Liste.Cartes[Liste.Accueil].Garage
	if not (ouvert and camera and g) then
		return
	end
	local ecran = camera.ViewportSize
	local pris = math.clamp((cadre.AbsolutePosition.X + cadre.AbsoluteSize.X) / math.max(ecran.X, 1), 0, 0.7)
	local haut = math.tan(math.rad(CHAMP) / 2)
	local large = haut * ecran.X / math.max(ecran.Y, 1)
	local loin = math.clamp(math.max(15 / (2 * large * (1 - pris)), 13 / (2 * haut)), 14, 30)
	local ici = (g.Cadre + Liste.Cartes[Liste.Accueil].Centre) * CFrame.new(pris * large * loin, 0, 0) -- la droite de l'image est du côté -X
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = CHAMP
	camera.CFrame = CFrame.lookAt(ici * Vector3.new(0, 8.6, -loin), ici * Vector3.new(0, 5.6, 0))
	-- Les joueurs qui passent devant ne cachent pas le robot.
	for _, j in Players:GetPlayers() do
		local personnage = j.Character
		local racine = personnage and personnage:FindFirstChild("HumanoidRootPart") :: BasePart?
		if personnage and racine and (racine.Position - ici.Position).Magnitude < loin + 14 then
			for _, d in personnage:GetDescendants() do
				if d:IsA("BasePart") and d.LocalTransparencyModifier < 1 then
					d.LocalTransparencyModifier = 1
					table.insert(cachees, d)
				end
			end
		end
	end
end

-- ---- Le menu

-- Un reflet en travers d'une couleur métallisée, pour la reconnaître. Un dégradé multiplie la couleur : il ne peut qu'assombrir.
local REFLET = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.new(0.62, 0.62, 0.62)), ColorSequenceKeypoint.new(0.36, Color3.new(0.5, 0.5, 0.5)),
	ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.62, Color3.new(0.95, 0.95, 0.95)),
	ColorSequenceKeypoint.new(0.7, Color3.new(0.45, 0.45, 0.45)), ColorSequenceKeypoint.new(1, Color3.new(0.75, 0.75, 0.75)),
})
local function briller(objet: GuiObject, oui: boolean)
	local reflet = objet:FindFirstChild("Reflet") :: UIGradient?
	if oui and not reflet then
		local g = Instance.new("UIGradient")
		g.Name = "Reflet"
		g.Color = REFLET
		g.Rotation = 38
		g.Parent = objet
	elseif reflet then
		reflet.Enabled = oui
	end
end

local function rafraichir()
	local e = equipement()
	local onglet = FICHES[choisi]
	for cle, b in cases do
		local oui = cle == choisi
		b.Choisi.Visible = oui
		b.Peindre(if oui then C.Acier else C.Sombre, if oui then 0 else 0.25)
		local icone = b.Icone :: ImageLabel
		Habillage.dessiner(icone, iconeDe(cle, e[cle]))
		icone.ImageColor3 = if oui then C.Accent else C.Pale
		if pastilles[cle] then
			local couleur, _, metal = Modifs.couleur(e, cle)
			pastilles[cle].BackgroundColor3 = couleur
			briller(pastilles[cle], metal)
		end
	end
	for cle, page in pages do
		page.Visible = cle == choisi
	end
	for choix, b in options[choisi] do
		local oui = e[choisi] == choix
		b.Choisi.Visible = oui
		b.Choisi.ImageColor3 = if onglet then C.Accent else C.Blanc
		if onglet then
			b.Peindre(if oui then C.Acier else C.Sombre, if oui then 0 else 0.15);
			(b.Icone :: ImageLabel).ImageColor3 = if oui then C.Accent else C.Blanc
		end
	end
	-- Une couleur n'a que son nom à dire : la fiche laisse sa place à la palette.
	fiche.Position = UDim2.fromOffset(DROITE, if onglet then 292 else 333)
	fiche.Size = UDim2.fromOffset(LARGEUR, if onglet then 90 else 49)
	ficheIcone.Visible, fichePastille.Visible = onglet ~= nil, onglet == nil
	if onglet then
		local x = onglet[e[choisi]]
		Habillage.dessiner(ficheIcone, iconeDe(choisi, e[choisi]))
		ficheNom.Text, fichePlus.Text, ficheMoins.Text = x.Nom, `+  {x.Plus}`, `-  {x.Moins}`
	else
		for _, z in Modifs.Zones do
			for _, t in if z.Cle == choisi then z.Teintes else {} do
				if t.Cle == e[choisi] then
					fichePastille.BackgroundColor3 = t.Couleur
					briller(fichePastille, t.Metal == true)
					ficheNom.Text, fichePlus.Text, ficheMoins.Text = t.Nom, "", ""
				end
			end
		end
	end
	for _, x in Modifs.Emplacements do
		titre.Text = if x.Cle == choisi then x.Nom:upper() else titre.Text
	end
	for _, z in Modifs.Zones do
		titre.Text = if z.Cle == choisi then `COULEUR : {z.Nom:upper()}` else titre.Text
	end
end

local function donner(e: { [string]: string }, cle: string?)
	PreferencesController.valeurs().Robot = Modifs.ecrire(e)
	PreferencesController.changer()
	monter()
	if cle then
		montrerPiece(cle, true)
	end
	if robot and cle then
		demontrer(cle)
	end
	if robot then
		SonController.jouer(if cle and FICHES[cle] then "Ferraille" else "Geste", socle, 1.3, 0.4)
	end
	rafraichir()
end

-- Le menu à gauche ; il rétrécit pour tenir sur un téléphone, et grandit sur un grand écran.
local function ajuster()
	echelle.Scale = math.clamp(math.min((gui.AbsoluteSize.Y - 12) / HAUT, gui.AbsoluteSize.X * 0.53 / LARGE), 0.45, 1.4)
end

local montrer: (boolean) -> ()

function montrer(oui: boolean)
	if oui == ouvert or (oui and (DecorController.arene() or not robot)) then
		return
	end
	ouvert = oui
	PreferencesController.bloquer("Garage", oui)
	ViseeController.liberer(oui)
	cadre.Visible = oui
	prise, stick = nil, 0
	local camera = workspace.CurrentCamera
	if oui then
		local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if racine and not racine.Anchored then
			racine.Anchored = true -- il ne marche pas pendant qu'on choisit
			fige = racine
		end
		for _, nom in AUTRES do
			local autre = joueur:WaitForChild("PlayerGui"):FindFirstChild(nom)
			if autre and autre:IsA("ScreenGui") and autre.Enabled then
				autre.Enabled = false
				table.insert(ranges, autre)
			end
		end
		tactile = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false
		ajuster()
		souris = UserInputService.MouseIconEnabled
		UserInputService.MouseIconEnabled = true
		montrerPiece(choisi, false)
		rafraichir()
		GuiService.SelectedObject = if PreferencesController.appareil() == "Manette" then cases[choisi].Objet else nil
		local haute = Enum.ContextActionPriority.High.Value + 5
		ContextActionService:BindActionAtPriority("FermerGarage", function(_, etat)
			if etat == Enum.UserInputState.Begin then
				montrer(false)
			end
			return Enum.ContextActionResult.Sink
		end, false, haute, Enum.KeyCode.ButtonB)
		ContextActionService:BindActionAtPriority("TournerGarage", function(_, _, objet: InputObject)
			stick = objet.Position.X
			return Enum.ContextActionResult.Sink
		end, false, haute, Enum.KeyCode.Thumbstick2)
	else
		ContextActionService:UnbindAction("FermerGarage")
		ContextActionService:UnbindAction("TournerGarage")
		UserInputService.MouseIconEnabled = souris
		GuiService.SelectedObject = nil
		GuiService.TouchControlsEnabled = tactile
		for _, autre in ranges do
			autre.Enabled = true
		end
		table.clear(ranges)
		if fige then
			fige.Anchored = false
			fige = nil
		end
		for _, d in cachees do
			d.LocalTransparencyModifier = 0
		end
		table.clear(cachees)
		if robot then
			robot:SetAttribute("Emote", nil)
		end
		if camera then
			camera.CameraType = Enum.CameraType.Custom
		end
		PreferencesController.changer() -- le champ de vision reprend celui des réglages
		PreferencesController.envoyer()
	end
end

-- Un petit carré de couleur, bordé de clair pour que les teintes sombres se voient.
local function pastille(dans: Instance, place: UDim2, cote: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Pastille"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position, f.Size = place, UDim2.fromOffset(cote, cote)
	f.BorderSizePixel = 0
	f.Parent = dans
	local trait = Instance.new("UIStroke")
	trait.Color, trait.Thickness = C.Pale, 1.5
	trait.Parent = f
	return f
end

local function caseDe(cle: string, nom: string, y: number)
	local b = Habillage.bouton(cadre, cle, nom, UDim2.fromOffset(GAUCHE, y), UDim2.fromOffset(COLONNE, PAS - 3), C.Sombre, "Peinture")
	b.Texte.TextXAlignment = Enum.TextXAlignment.Left
	Habillage.grossir(b.Texte, 16)
	b.Objet.Activated:Connect(function()
		choisi = cle
		montrerPiece(cle, false)
		rafraichir()
	end)
	cases[cle] = b
	local page = Instance.new("Frame")
	page.Name = `Page{cle}`
	page.BackgroundTransparency = 1
	page.Position, page.Size = UDim2.fromOffset(DROITE, 84), UDim2.fromOffset(LARGEUR, if FICHES[cle] then 200 else 240)
	page.Visible = false
	page.Parent = cadre
	pages[cle] = page
	options[cle] = {}
end

local function remplir()
	Habillage.entete(cadre, "GARAGE", 128, function()
		montrer(false)
	end)
	for i, x in Modifs.Emplacements do
		caseDe(x.Cle, x.Nom, 60 + (i - 1) * PAS)
		local moitie = (LARGEUR - 8) / 2
		for n, choix in x.Choix do
			local b = Habillage.bouton(pages[x.Cle], choix, FICHES[x.Cle][choix].Nom, UDim2.fromOffset((n - 1) % 2 * (moitie + 8), (n - 1) // 2 * 51), UDim2.fromOffset(moitie, 45), C.Sombre, iconeDe(x.Cle, choix))
			b.Texte.TextXAlignment = Enum.TextXAlignment.Left
			Habillage.ajuster(b.Texte, 16)
			b.Objet.Activated:Connect(function()
				local e = table.clone(equipement())
				e[x.Cle] = choix
				donner(e, x.Cle)
			end)
			options[x.Cle][choix] = b
		end
	end
	for i, z in Modifs.Zones do
		caseDe(z.Cle, z.Nom, 60 + (#Modifs.Emplacements + i - 1) * PAS + 9)
		pastilles[z.Cle] = pastille(cases[z.Cle].Objet, UDim2.new(1, -20, 0.5, 0), 15)
		for n, t in z.Teintes do
			local b = Habillage.bouton(pages[z.Cle], t.Cle, "", UDim2.fromOffset((n - 1) % RANGEE * CASE.X, (n - 1) // RANGEE * CASE.Y), UDim2.fromOffset(CASE.X - 5, CASE.Y - 5), t.Couleur)
			briller(b.Objet, t.Metal == true)
			b.Objet.Activated:Connect(function()
				local e = table.clone(equipement())
				e[z.Cle] = t.Cle
				donner(e, if z.Cle == "Laser" then z.Cle else nil)
			end)
			options[z.Cle][t.Cle] = b
		end
	end
	titre = Habillage.texte(cadre, "", 17, P.Titre, UDim2.fromOffset(DROITE, 58), UDim2.fromOffset(LARGEUR, 20), C.Accent)

	fiche = Instance.new("Frame")
	fiche.Name = "Fiche"
	fiche.BackgroundTransparency = 1
	fiche.Position, fiche.Size = UDim2.fromOffset(DROITE, 292), UDim2.fromOffset(LARGEUR, 90)
	fiche.Parent = cadre
	Habillage.plaque(fiche, "Case", UDim2.new(), UDim2.fromScale(1, 1), C.Ligne)
	ficheIcone = Habillage.icone(fiche, "Pince", UDim2.fromOffset(28, 24), 32, C.Accent)
	fichePastille = pastille(fiche, UDim2.fromOffset(28, 24), 26)
	ficheNom = Habillage.texte(fiche, "", 20, P.Choc, UDim2.fromOffset(52, 11), UDim2.fromOffset(LARGEUR - 64, 26))
	fichePlus = Habillage.texte(fiche, "", 17, P.Gras, UDim2.fromOffset(14, 42), UDim2.fromOffset(LARGEUR - 28, 19), PLUS)
	ficheMoins = Habillage.texte(fiche, "", 17, P.Gras, UDim2.fromOffset(14, 62), UDim2.fromOffset(LARGEUR - 28, 19), MOINS)
	Habillage.ajuster(ficheNom, 20)
	Habillage.ajuster(fichePlus, 17)
	Habillage.ajuster(ficheMoins, 17)

	local moitie = (LARGEUR - 8) / 2
	local hasard = Habillage.bouton(cadre, "Hasard", "Au hasard", UDim2.fromOffset(DROITE, 391), UDim2.fromOffset(moitie, 34), C.Accent, "Tour")
	hasard.Objet.Activated:Connect(function()
		donner(Modifs.hasard(0.8, function()
			return math.random()
		end), nil)
		but, suivi, touche = 0.5, true, os.clock()
	end)
	local origine = Habillage.bouton(cadre, "Origine", "D'origine", UDim2.fromOffset(DROITE + moitie + 8, 391), UDim2.fromOffset(moitie, 34), C.Sombre, "Retour")
	origine.Objet.Activated:Connect(function()
		donner(Modifs.Defaut, nil)
	end)
end

local function interface()
	gui = Habillage.ecran("Garage", 5)
	boutonHaut = Habillage.bouton(gui, "Ouvrir", "GARAGE", UDim2.new(), UDim2.fromOffset(150, 38), C.Sombre, "Garage")
	boutonHaut.Objet.Selectable = false
	boutonHaut.Objet.Activated:Connect(function()
		if ouvert or not PreferencesController.bloque() then
			montrer(not ouvert)
		end
	end)
	Habillage.ranger(boutonHaut, "Garage", false)
	cadre = Habillage.plaque(gui, "Panneau", UDim2.new(0, 10, 0.5, 0), UDim2.fromOffset(LARGE, HAUT))
	cadre.Name = "Menu"
	cadre.AnchorPoint = Vector2.new(0, 0.5)
	cadre.Active = true
	cadre.Visible = false
	echelle = Instance.new("UIScale")
	echelle.Parent = cadre
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
	remplir()
	gui.Parent = joueur:WaitForChild("PlayerGui")
	ajuster()
	rafraichir()
end

-- Glisser à côté du menu fait tourner le robot.
local function glisser()
	UserInputService.InputBegan:Connect(function(entree, traitee)
		local type = entree.UserInputType
		if ouvert and not traitee and not prise and (type == Enum.UserInputType.MouseButton1 or type == Enum.UserInputType.Touch) then
			prise = entree
		end
	end)
	UserInputService.InputChanged:Connect(function(entree)
		local p = prise
		if ouvert and p and (entree == p or (p.UserInputType == Enum.UserInputType.MouseButton1 and entree.UserInputType == Enum.UserInputType.MouseMovement)) then
			angle += entree.Delta.X * 0.011
			suivi, touche = false, os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(entree)
		if entree == prise then
			prise = nil
		end
	end)
end

-- Marcher sur la plaque ouvre le garage. Une fois fermé, il faut en descendre pour qu'il s'ouvre encore.
local function guetter(zone: CFrame)
	local dessus = false
	while true do
		task.wait(PLACE)
		local personnage: Model? = joueur.Character
		local racine = personnage and personnage:FindFirstChild("HumanoidRootPart") :: BasePart?
		if DecorController.arene() or not racine then
			dessus = false
			continue
		end
		local p = zone:PointToObjectSpace(racine.Position)
		local ici = math.abs(p.X) < 5 and math.abs(p.Z) < 2.8 and p.Y > -1 and p.Y < 7
		if ici and not dessus and not PreferencesController.bloque() then
			montrer(true)
		end
		dessus = ici and (dessus or ouvert)
	end
end

function GarageController.demarrer()
	interface()
	local carte = Liste.Cartes[Liste.Accueil]
	local g = carte.Garage
	if not g then
		return
	end
	joueur:GetAttributeChangedSignal("Carte"):Connect(function()
		montrer(false)
	end)
	PreferencesController.surChangement(function()
		monter() -- ses réglages viennent d'arriver du serveur
		rafraichir()
	end)
	task.spawn(installer, g, carte.Centre)
	task.spawn(guetter, g.Zone + carte.Centre)
	glisser()
	RunService:BindToRenderStep("GarageRobot", Enum.RenderPriority.Camera.Value, tourner)
	RunService:BindToRenderStep("GarageVue", Enum.RenderPriority.Camera.Value + 6, function()
		filmer()
		boutonHaut.Objet.Visible = not (ouvert or DecorController.arene())
	end)
end

return GarageController
