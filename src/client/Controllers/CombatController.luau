--!strict
-- Commandes et affichage du combat. Frapper avec une pince : clic gauche, gâchette droite ou bouton,
-- sur la partie regardée ; en restant appuyé, la pince reste devant, ouverte, pour saisir et arracher une patte. Laser, plus rare : clic droit, gâchette gauche ou
-- bouton ; il chauffe puis part en rafale ou en rayon continu (C, croix droite ou bouton pour choisir). Bloquer (maintenir) : F, L1 ou bouton. Pince tendue, pour saisir
-- et arracher une patte (maintenir) : E, X (manette) ou bouton. Avec un objet en main : appui bref pour frapper
-- avec, maintenir puis lâcher pour le lancer. Se remettre une patte arrachée : G, croix bas ou bouton. Le serveur décide de tout
-- le reste. À l'écran : les touches (AideController) et la série ; jamais de message sur ce qui vient de se passer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Robots = ReplicatedStorage.Shared.Robots
local Arachnide = require(Robots.Arachnide)
local Combat = require(Robots.Combat)
local Equilibre = require(Robots.Equilibre)
local Modes = require(ReplicatedStorage.Shared.Modes)
local AideController = require(script.Parent.AideController)
local AnimationController = require(script.Parent.AnimationController)
local DecorController = require(script.Parent.DecorController)
local PartieController = require(script.Parent.PartieController)
local PilotageController = require(script.Parent.PilotageController)
local PreferencesController = require(script.Parent.PreferencesController)
local MembreController = require(script.Parent.MembreController)
local EffetsController = require(script.Parent.EffetsController)
local ViseeController = require(script.Parent.ViseeController)
local VisionController = require(script.Parent.VisionController)
local EtatRobot = require(script.Parent.EtatRobot)

local CombatController = {}

local FOND = Color3.fromRGB(24, 27, 33)
local ORANGE = Arachnide.Couleurs.Accent
local ROUGE = Color3.fromRGB(235, 70, 60)
local BLEU = Color3.fromRGB(90, 170, 255)
local MOUVEMENT = Color3.fromRGB(20, 130, 185) -- boutons tactiles pour bouger

local joueur = Players.LocalPlayer
local MAINTIEN = 0.22 -- secondes d'appui avant que la pince reste ouverte devant
local appuis: { [any]: boolean } = {} -- ce qui maintient l'attaque (clic, gâchette, doigt)
local appuiDebut: number? = nil
local coupVoulu = 0 -- un coup demandé pendant la recharge part dès que possible, jusqu'à cet instant
local prochainCoup, serie, dernierCoup = 0, 0, 0
local tensions: { [any]: boolean } = {} -- ce qui maintient la pince tendue
local tensionEnvoyee: Model?
local armeVisee = false -- cet appui lancera ce qu'on porte
local priseDebut: number? = nil
local prochainTir, prochainArrache, numero = 0, 0, 0
local messageJusqua = 0
local mode: Combat.Mode = "Rafale"
local salve: Combat.Salve?
local barreTurbo: Frame
local boutonSaut: TextButton
local boutonDash: TextButton
local boutonSprint: TextButton
local boutonMode: TextButton

local panneau: Frame
local schemaMoi: EtatRobot.Schema
local schemaEnnemi: EtatRobot.Schema
local echelles: { UIScale } = {}
local barreEquilibre: Frame
local message: TextLabel
local boutonTir: TextButton
local boutonCoup: TextButton
local boutonArrache: TextButton
local ecrasePret, aEcrase = false, false
local rayonSol = RaycastParams.new()
rayonSol.FilterType = Enum.RaycastFilterType.Include
local boutonBloque: TextButton
local boutonGrenade: TextButton
local cadreSerie: Frame
local texteSerie: TextLabel
local gardes: { [any]: boolean } = {} -- ce qui maintient la garde
local etaitSonne = false
local boutonRemettre: TextButton
local gardeEnvoyee: Model? -- robot pour lequel le serveur nous sait en garde

local function arrondir(objet: GuiObject, rayon: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = rayon
	c.Parent = objet
end

local function dire(texte: string, duree: number)
	message.Text = texte
	message.Visible = true
	messageJusqua = os.clock() + duree
end

local PORTEE_ETAT = 60 -- distance à laquelle on voit l'état de l'adversaire

local function envoyer(nom: string, ...: any)
	local evenement = ReplicatedStorage:FindFirstChild(nom) :: RemoteEvent?
	if evenement then
		evenement:FireServer(...)
	end
end

-- Lance la chauffe du laser ; `mitrailler` envoie la suite.
local function tirer()
	local modele = ViseeController.tir()
	local maintenant = os.clock()
	if not modele or maintenant < prochainTir or modele:GetAttribute("Gele") or modele:GetAttribute("Detruit") or modele:GetAttribute("Etourdi") or next(gardes) or PreferencesController.bloque() then
		return
	end
	local s = Combat.salve(mode, maintenant)
	salve = s
	prochainTir = s.Fin + Combat.Recharge
	envoyer("Charger", mode)
end

local function grenader()
	local modele = ViseeController.tir()
	if not modele or PreferencesController.bloque() or not modele.PrimaryPart then
		return
	end
	if (modele:GetAttribute("Grenades") or 0) == 0 then
		return
	end
	local lacet, site = ViseeController.regard(modele.PrimaryPart)
	envoyer("Grenade", lacet, site)
end

-- Remet une patte : celle qu'on tient, sinon une au sol tout près.
local function remettre()
	if ViseeController.tir() and not PreferencesController.bloque() then
		envoyer("Remettre")
	end
end

-- Compteur de série, en haut de l'écran.
local function compter(modele: Model?)
	local serie = (if modele then modele:GetAttribute("Eliminations") or 0 else 0) :: number
	local grenades = (if modele then modele:GetAttribute("Grenades") or 0 else 0) :: number
	cadreSerie.Visible = modele ~= nil and (serie > 0 or grenades > 0)
	boutonGrenade.Visible = boutonGrenade.Visible and grenades > 0
	if not cadreSerie.Visible then
		return
	end
	local pret = grenades > 0
	texteSerie.Text = if pret then `SÉRIE {serie} · GRENADE{if grenades > 1 then ` x{grenades}` else ""}`
		else `SÉRIE {serie} · grenade dans {Combat.Grenade.Serie - serie % Combat.Grenade.Serie}`
	cadreSerie.BackgroundColor3 = if pret then ORANGE:Lerp(ROUGE, 0.5 + 0.5 * math.sin(os.clock() * 6)) else FOND
end

local function changerMode()
	mode = if mode == "Rafale" then "Continu" else "Rafale"
end

-- Coups de la salve en cours, au rythme prévu.
local function mitrailler()
	local s = salve
	local modele, canon = ViseeController.tir()
	if not s then
		return
	end
	if not (modele and canon) or next(gardes) or modele:GetAttribute("Etourdi") or s.Coups <= 0 then
		salve = nil
		return
	end
	local maintenant = os.clock()
	local direction = canon.LookVector
	local origine = canon * Vector3.new(0, 0, -Arachnide.LongueurCanon)
	if s.Mode == "Continu" and maintenant >= s.Debut then
		EffetsController.rayon(modele, origine, EffetsController.viser(modele, origine, direction))
	end
	if Combat.coupSuivant(s, maintenant, 0) then
		numero += 1
		if s.Mode == "Rafale" then
			EffetsController.tir(`{modele.Name}/{numero}`, origine, direction, modele)
			AnimationController.reculer(modele)
		end
		envoyer("Tirer", origine, direction, numero)
	end
end

local function ennemi(modele: Model, autre: Instance): boolean
	return autre ~= modele and not autre:GetAttribute("Detruit") and not autre:GetAttribute("Protege") and not Modes.camarades(modele, autre)
end

-- Robot ennemi le plus proche qu'on peut toucher.
local function plusProche(modele: Model, portee: number): Model?
	local moi = modele.PrimaryPart
	local robots = workspace:FindFirstChild("Robots")
	local cible: Model?, record = nil, portee
	for _, autre in if robots and moi then robots:GetChildren() else {} do
		local r = (autre :: Model).PrimaryPart
		if r and ennemi(modele, autre) then
			local d = (r.Position - (moi :: BasePart).Position).Magnitude
			if d <= record then
				cible, record = autre :: Model, d
			end
		end
	end
	return cible
end

-- Le geste part tout de suite sur notre écran ; le serveur dit s'il touche.
local function frapper(): boolean
	local modele = ViseeController.tir()
	local camera = workspace.CurrentCamera
	local maintenant = os.clock()
	if not (modele and camera) or maintenant < prochainCoup or modele:GetAttribute("Gele") or modele:GetAttribute("Chute") or modele:GetAttribute("Etourdi") or modele:GetAttribute("Prise") or next(gardes) or next(tensions) then
		return false
	end
	local etat = Equilibre.etat(modele:GetAttribute("Pattes") :: string?)
	if etat.Restantes == 0 then
		return false
	end
	local massue = MembreController.porte(modele)
	local recharge = if massue then MembreController.arme(massue).Recharge else Combat.RechargeCoup
	prochainCoup = maintenant + recharge
	serie = if maintenant - dernierCoup <= recharge + Combat.SerieMax then serie % 3 + 1 else 1
	dernierCoup = maintenant
	local regard = camera.CFrame.LookVector
	local lacet = math.atan2(-regard.X, -regard.Z)
	local _, cap = (modele.PrimaryPart :: BasePart).CFrame:ToOrientation()
	AnimationController.coup(modele, Combat.bras(Equilibre.Pieds, etat.Absentes, lacet - cap, serie % 2 == 0), lacet, serie)
	local evenement = ReplicatedStorage:FindFirstChild("Frapper") :: RemoteEvent?
	if evenement then
		local cible = plusProche(modele, if massue then MembreController.arme(massue).Portee else Combat.PorteeCoup)
		evenement:FireServer(lacet, if cible then ViseeController.siteVers(cible.PrimaryPart :: BasePart) else 0)
	end
	return true
end

-- Appui bref : un coup. Appui long : le coup part, puis la pince reste ouverte devant.
local function attaquer()
	local maintenant = os.clock()
	if maintenant < coupVoulu and frapper() then
		coupVoulu = 0
	end
	if next(appuis) then
		appuiDebut = appuiDebut or maintenant
		if maintenant - (appuiDebut :: number) > MAINTIEN and not next(gardes) then
			tensions.attaque = true
		end
	else
		local modele = ViseeController.tir()
		if appuiDebut and not tensions.attaque and modele and MembreController.porte(modele) then
			coupVoulu = maintenant + 0.3 -- appui bref avec une patte en main
		end
		appuiDebut = nil
		tensions.attaque = nil
	end
end

local function appuyer(cle: any)
	appuis[cle] = true
	appuiDebut = appuiDebut or os.clock()
	-- Une patte en main : on attend de savoir s'il frappe (bref) ou s'il la lance (maintenu).
	local modele = ViseeController.tir()
	if not (modele and MembreController.porte(modele)) then
		coupVoulu = os.clock() + 0.3
	end
end

-- Robot dont la pince tendue saisirait une patte, et cette patte.
local function aPortee(modele: Model): (Model?, number?)
	local moi = modele.PrimaryPart
	local robots = workspace:FindFirstChild("Robots")
	local lacet = if moi then ViseeController.regard(moi) else nil
	if not (moi and robots and lacet) then
		return nil, nil
	end
	local cible: Model?, patte: number?, record = nil, nil, math.huge
	for _, autre in robots:GetChildren() do
		local r = (autre :: Model).PrimaryPart
		if r and ennemi(modele, autre) then
			local absentes = Equilibre.etat(autre:GetAttribute("Pattes") :: string?).Absentes
			local i, ecart = Equilibre.saisissable(r.CFrame, absentes, moi.Position, lacet)
			if i and ecart < record and (r.Position - moi.Position).Magnitude <= Combat.PorteeRompue then
				cible, patte, record = autre :: Model, i, ecart
			end
		end
	end
	return cible, patte
end

-- Dit au serveur quand une action maintenue commence ou s'arrête. Renvoie le robot connu du serveur.
local function maintenir(nom: string, voulue: Model?, envoyee: Model?, ...: any): Model?
	local evenement = ReplicatedStorage:FindFirstChild(nom) :: RemoteEvent?
	if voulue == envoyee or not evenement then
		return envoyee
	end
	evenement:FireServer(voulue ~= nil, ...)
	return voulue
end

local function garder(modele: Model?)
	gardeEnvoyee = maintenir("Bloquer", if next(gardes) then modele else nil, gardeEnvoyee)
	local avant = tensionEnvoyee
	local lacet: number?, site: number? = nil, nil
	if modele and modele.PrimaryPart then
		lacet, site = ViseeController.regard(modele.PrimaryPart)
	end
	tensionEnvoyee = maintenir("Arracher", if next(tensions) then modele else nil, tensionEnvoyee, lacet, site)
	if tensionEnvoyee ~= avant then
		armeVisee = tensionEnvoyee ~= nil and MembreController.porte(tensionEnvoyee) ~= nil
	end
end

-- PC et manette : en bas à gauche. Téléphone : en haut à gauche, plus petit, hors des pouces.
local function placer(tactile: boolean)
	local cadre = schemaMoi.Cadre
	cadre.AnchorPoint = Vector2.new(0, if tactile then 0 else 1)
	cadre.Position = if tactile then UDim2.fromOffset(8, 4) else UDim2.new(0, 12, 1, -12)
	for _, e in echelles do
		e.Scale = if tactile then 0.72 else 1
	end
end

type Moment = { Membre: Instance?, AuSol: Instance?, Patte: boolean, Tend: boolean, Remettre: boolean, Ecraser: boolean, Sonne: boolean }

-- Touches utiles à cet instant : ce qu'on peut faire, jamais ce qui vient de se passer.
local function conseiller(modele: Model, x: Moment)
	local conseils: { AideController.Conseil } = {}
	local function dis(touche: string, texte: string, vif: boolean?)
		table.insert(conseils, { Touche = touche, Texte = texte, Vif = vif })
	end
	local grenades = (modele:GetAttribute("Grenades") or 0) :: number
	local arme = if x.Membre then MembreController.arme(x.Membre) else nil
	if grenades > 0 then
		dis("Grenade", "LANCER LA GRENADE", true)
	end
	if priseDebut then
		dis("Dash", "arracher d'un coup", true)
	elseif modele:GetAttribute("Prise") then
		dis("Bouger", "t'éloigner pour te dégager", true)
	elseif x.Membre and x.Tend then
		dis("Lancer", if armeVisee then "lâche pour lancer !" else "lâche, puis recommence pour lancer")
	elseif arme then
		dis("Frapper", if arme.Special then `frapper · 3e coup : {arme.Special}` else "frapper")
		dis("Lancer", if arme.Nom == "Carcasse" then "lancer : elle explose" else "lancer")
	elseif x.Ecraser then
		dis("Sauter", "lâche : retombe sur lui !", true)
	elseif x.AuSol then
		dis("Saisir", `ramasser : {MembreController.arme(x.AuSol).Nom:lower()}`)
	elseif x.Patte then
		dis("Saisir", if x.Sonne then "il est sonné : arrache-lui la patte !" else "lui arracher la patte", x.Sonne)
	end
	if x.Remettre then
		dis("Remettre", "te remettre la patte", true)
	end
	AideController.montrer(true, {
		Laser = if mode == "Rafale" then "Laser : rafale" else "Laser : rayon continu",
		Saisir = if x.Membre then "Lancer" else "Saisir, arracher, ramasser",
		Grenade = if grenades > 0 then `Lancer la grenade{if grenades > 1 then ` (x{grenades})` else ""}` else `Grenade (après {Combat.Grenade.Serie} destructions)`,
	}, { Grenade = grenades > 0, Remettre = x.Remettre }, conseils)
end

local function rafraichir(dt: number)
	mitrailler()
	EffetsController.avancer(dt, AnimationController.bouche)
	local maintenant = os.clock()
	local modele = ViseeController.tir()
	if message.Visible and maintenant > messageJusqua then
		message.Visible = false
	end
	panneau.Visible = modele ~= nil
	local tactile = UserInputService.TouchEnabled and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	boutonTir.Visible = modele ~= nil and tactile
	boutonCoup.Visible = modele ~= nil and tactile
	boutonArrache.Visible = modele ~= nil and tactile
	boutonBloque.Visible = modele ~= nil and tactile
	boutonRemettre.Visible = modele ~= nil and tactile
	for _, b in { boutonSaut, boutonDash, boutonSprint, boutonMode, boutonGrenade } do
		b.Visible = modele ~= nil and tactile
	end
	compter(modele)
	if PreferencesController.bloque() then
		table.clear(appuis)
	end
	if not modele then
		AnimationController.designer(nil, nil)
		MembreController.designer(nil)
		table.clear(tensions)
		AnimationController.tendre(false)
		priseDebut = nil
		table.clear(appuis)
		table.clear(gardes)
		garder(nil)
		VisionController.alerter(false)
		VisionController.avancer(nil, dt)
		-- À pied dans le hangar : les touches à connaître.
		AideController.montrer(false, {}, {}, if DecorController.arene() or tactile or PreferencesController.bloque() then {} else {
			{ Touche = "Invoquer", Texte = "jouer", Vif = true },
			{ Touche = "Dash", Texte = "foncer" },
			{ Touche = "Sprint", Texte = "courir" },
			{ Touche = "Reglages", Texte = "paramètres" },
		})
		EtatRobot.montrer(schemaMoi, nil, "")
		EtatRobot.montrer(schemaEnnemi, nil, "")
		return
	end
	attaquer()
	garder(modele)
	local charge = 1 - (prochainTir - maintenant) / Combat.Recharge
	boutonTir.BackgroundTransparency = if charge >= 1 then 0.1 else 0.65
	ViseeController.etat(charge)

	local ici = (modele.PrimaryPart :: BasePart).Position
	VisionController.alerter(PartieController.dehors() or MembreController.colleeSur(modele.PrimaryPart :: BasePart) or MembreController.danger(ici, modele.Name))
	VisionController.avancer((EtatRobot.vies(modele)), dt)
	EtatRobot.montrer(schemaMoi, modele, "Ton robot")
	-- Saut en cours : est-il monté assez haut pour écraser ?
	local dessous = workspace:Raycast(ici, Vector3.new(0, -40, 0), rayonSol)
	local saut = if dessous then dessous.Distance - Arachnide.Racine.Hauteur else 0
	if saut < 1 then
		ecrasePret, aEcrase = false, false
	elseif saut >= Combat.ChuteMin and not aEcrase then
		ecrasePret = true
	end
	local adversaire = if tactile then nil else plusProche(modele, PORTEE_ETAT)
	EtatRobot.montrer(schemaEnnemi, adversaire, if adversaire then tostring(adversaire:GetAttribute("Titre") or "Adversaire") else "")
	placer(tactile)

	local equilibre = ((modele:GetAttribute("Equilibre") or 100) :: number) / 100
	barreEquilibre.Size = UDim2.fromScale(math.clamp(equilibre, 0, 1), 1)
	barreEquilibre.BackgroundColor3 = if equilibre > 0.35 then BLEU else ROUGE
	local carburant, elan = PilotageController.turbo()
	barreTurbo.Size = UDim2.fromScale(carburant, 1)
	barreTurbo.BackgroundColor3 = if carburant > 0.3 then Color3.fromRGB(40, 190, 255) else ORANGE
	boutonDash.BackgroundTransparency = if elan >= 1 then 0.1 else 0.65
	boutonSprint.BackgroundColor3 = if PilotageController.lance() then ORANGE else MOUVEMENT
	boutonMode.Text = if mode == "Rafale" then "RAFALE" else "RAYON"
	local bouclier, casse = EtatRobot.bouclier(modele)
	local sonne = modele:GetAttribute("Etourdi") == true
	ViseeController.bouclier(bouclier, if casse then Color3.fromRGB(150, 156, 168) else EffetsController.couleurBouclier(bouclier), bouclier < 1 or next(gardes) ~= nil)
	boutonBloque.BackgroundTransparency = if casse then 0.65 else 0.15
	if sonne and not etaitSonne then
		VisionController.troubler(0.55)
	end
	etaitSonne = sonne
	local pattes = (modele:GetAttribute("Pattes") or "99999999") :: string
	local etat = Equilibre.etat(pattes)

	local membre = MembreController.porte(modele)
	local cible, patteVisee = aPortee(modele)
	local peut = etat.Restantes > 0 and not next(gardes) and not modele:GetAttribute("Chute") and not sonne
	local tend = next(tensions) ~= nil and peut
	AnimationController.tendre(tend)
	local pret = cible ~= nil and maintenant >= prochainArrache and peut and not membre
	AnimationController.designer(if pret then cible else nil, if pret then patteVisee else nil)
	local lacetVu = ViseeController.regard(modele.PrimaryPart :: BasePart)
	local auSol = if peut and not membre and not pret and lacetVu then MembreController.proche(ici, lacetVu) else nil
	-- Une place vide et une patte à y mettre, tenue ou au sol tout près.
	local remise = Equilibre.placeVide(etat.Absentes) ~= nil
		and not next(gardes)
		and not modele:GetAttribute("Chute")
		and not sonne
		and not modele:GetAttribute("Prise")
		and (if membre then MembreController.genre(membre) == "Patte" else MembreController.patteAutour(ici))
	boutonRemettre.BackgroundTransparency = if remise then 0.1 else 0.65
	MembreController.designer(auSol)
	boutonArrache.Text = if membre then "LANCER" elseif auSol then "RAMASSER" else "ARRACHER"
	boutonArrache.BackgroundTransparency = if pret or membre or auSol then 0.1 else 0.65
	conseiller(modele, {
		Membre = membre,
		AuSol = auSol,
		Patte = pret,
		Tend = tend,
		Remettre = remise,
		Ecraser = ecrasePret and adversaire ~= nil,
		Sonne = cible ~= nil and cible:GetAttribute("Etourdi") == true,
	})
end

local function interface()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Combat"
	gui.ResetOnSpawn = false

	panneau = Instance.new("Frame")
	panneau.Name = "Etat"
	panneau.AnchorPoint = Vector2.new(0.5, 1)
	panneau.Position = UDim2.new(0.5, 0, 1, -10)
	panneau.Size = UDim2.fromOffset(290, 48)
	panneau.BackgroundColor3 = FOND
	panneau.BackgroundTransparency = 0.25
	panneau.Visible = false
	panneau.Parent = gui
	arrondir(panneau, UDim.new(0, 12))

	local function barre(nom: string, y: number): Frame
		local titre = Instance.new("TextLabel")
		titre.BackgroundTransparency = 1
		titre.Position = UDim2.fromOffset(12, y)
		titre.Size = UDim2.fromOffset(66, 14)
		titre.Font = Enum.Font.GothamBold
		titre.TextSize = 12
		titre.TextColor3 = Color3.new(1, 1, 1)
		titre.TextXAlignment = Enum.TextXAlignment.Left
		titre.Text = nom
		titre.Parent = panneau
		local fond = Instance.new("Frame")
		fond.Position = UDim2.fromOffset(84, y)
		fond.Size = UDim2.fromOffset(194, 14)
		fond.BackgroundColor3 = Color3.fromRGB(55, 60, 70)
		fond.BorderSizePixel = 0
		fond.Parent = panneau
		arrondir(fond, UDim.new(0, 5))
		local plein = Instance.new("Frame")
		plein.Size = UDim2.fromScale(1, 1)
		plein.BorderSizePixel = 0
		plein.Parent = fond
		arrondir(plein, UDim.new(0, 5))
		return plein
	end
	barreEquilibre = barre("Équilibre", 8)
	barreTurbo = barre("Turbos", 26)
	schemaMoi = EtatRobot.nouveau(gui, "MonRobot")
	schemaEnnemi = EtatRobot.nouveau(gui, "Adversaire")
	schemaEnnemi.Cadre.AnchorPoint = Vector2.new(1, 1)
	schemaEnnemi.Cadre.Position = UDim2.new(1, -12, 1, -12)
	for _, schema in { schemaMoi, schemaEnnemi } do
		local e = Instance.new("UIScale")
		e.Parent = schema.Cadre
		table.insert(echelles, e)
	end

	local function texte(taille: number): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextSize = taille
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeTransparency = 0.6
		return t
	end
	cadreSerie = Instance.new("Frame")
	cadreSerie.AnchorPoint = Vector2.new(0.5, 0)
	cadreSerie.Position = UDim2.new(0.5, 0, 0, 92) -- sous les scores
	cadreSerie.Size = UDim2.fromOffset(250, 26)
	cadreSerie.BackgroundColor3 = FOND
	cadreSerie.BackgroundTransparency = 0.15
	cadreSerie.Visible = false
	cadreSerie.Parent = gui
	arrondir(cadreSerie, UDim.new(1, 0))
	texteSerie = texte(14)
	texteSerie.Size = UDim2.fromScale(1, 1)
	texteSerie.Parent = cadreSerie
	message = texte(24)
	message.AnchorPoint = Vector2.new(0.5, 0)
	message.Position = UDim2.new(0.5, 0, 0.2, 24)
	message.Size = UDim2.new(0.9, 0, 0, 34)
	message.Visible = false
	message.Parent = gui

	local tactiles: { { Bouton: TextButton, Taille: number, X: number, Y: number, Texte: number } } = {}
	local function bouton(nom: string, libelle: string, taille: number, x: number, y: number, corps: number?): TextButton
		local b = Instance.new("TextButton")
		b.Name = nom
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(1, x, 1, y)
		b.Size = UDim2.fromOffset(taille, taille)
		b.BackgroundColor3 = ORANGE
		b.BackgroundTransparency = 0.15
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.Text = libelle
		b.Visible = false
		b.Selectable = false
		b.Parent = gui
		arrondir(b, UDim.new(1, 0))
		table.insert(tactiles, { Bouton = b, Taille = taille, X = x, Y = y, Texte = corps or 14 })
		return b
	end
	boutonCoup = bouton("Coup", "COUP", 92, -75, -150)
	boutonArrache = bouton("Arracher", "ARRACHER", 78, -170, -95)
	boutonTir = bouton("Tir", "TIR", 66, -165, -190)
	boutonBloque = bouton("Bloquer", "BLOQUER", 74, -75, -245)
	boutonBloque.BackgroundColor3 = Color3.fromRGB(45, 110, 185)
	boutonBloque.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			gardes[entree] = true
		end
	end)
	boutonRemettre = bouton("Remettre", "REMETTRE", 66, -160, -262, 11)
	boutonRemettre.BackgroundColor3 = Color3.fromRGB(60, 165, 95)
	boutonRemettre.Activated:Connect(remettre)
	boutonSaut = bouton("Saut", "SAUT", 76, -258, -68)
	boutonSaut.BackgroundColor3 = MOUVEMENT
	boutonSaut.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			PilotageController.sauter(entree, true)
		end
	end)
	boutonDash = bouton("Dash", "DASH", 62, -246, -156)
	boutonDash.BackgroundColor3 = MOUVEMENT
	boutonDash.Activated:Connect(PilotageController.dash)
	boutonSprint = bouton("Sprint", "SPRINT", 62, -340, -62, 12)
	boutonSprint.Activated:Connect(PilotageController.courir)
	boutonGrenade = bouton("Grenade", "GRENADE", 70, -335, -130, 12)
	boutonGrenade.BackgroundColor3 = ROUGE
	boutonGrenade.Activated:Connect(grenader)
	boutonMode = bouton("Mode", "RAFALE", 54, -228, -232, 11)
	boutonMode.BackgroundColor3 = Color3.fromRGB(55, 60, 70)
	boutonMode.Activated:Connect(changerMode)
	boutonTir.Activated:Connect(tirer)
	PreferencesController.surChangement(function(v)
		local k = v.BoutonsTactiles / 100
		for _, x in tactiles do
			x.Bouton.Size = UDim2.fromOffset(x.Taille * k, x.Taille * k)
			x.Bouton.Position = UDim2.new(1, x.X * k, 1, x.Y * k)
			x.Bouton.TextSize = x.Texte * k
		end
	end)
	boutonCoup.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			appuyer(entree)
		end
	end)
	UserInputService.InputEnded:Connect(function(entree)
		appuis[entree] = nil
		gardes[entree] = nil
		tensions[entree] = nil
		PilotageController.sauter(entree, false)
	end)
	boutonArrache.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			tensions[entree] = true
		end
	end)
	gui.Parent = joueur:WaitForChild("PlayerGui")
end

-- Nom et vie au-dessus des autres robots.
local function etiquette(modele: Model)
	local racine = modele:WaitForChild("Racine", 30) :: BasePart?
	if not racine or modele:GetAttribute("Film") or modele:GetAttribute("Pilote") == joueur.UserId then
		return
	end
	local panneauVie = Instance.new("BillboardGui")
	panneauVie.Name = "Etiquette"
	panneauVie.Size = UDim2.fromOffset(170, 52)
	panneauVie.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
	panneauVie.AlwaysOnTop = true
	panneauVie.MaxDistance = 160
	local titre = Instance.new("TextLabel")
	titre.BackgroundTransparency = 1
	titre.Size = UDim2.new(1, 0, 0, 18)
	titre.Font = Enum.Font.GothamBold
	titre.TextSize = 14
	titre.TextColor3 = Color3.new(1, 1, 1)
	titre.TextStrokeTransparency = 0.5
	local function nommer()
		local serie = (modele:GetAttribute("Eliminations") or 0) :: number
		titre.Text = `{modele:GetAttribute("Titre") or modele.Name}{if serie > 1 then ` · série {serie}` else ""}`
	end
	-- Bleu : avec nous ; rouge : contre nous.
	local function teindre()
		titre.TextColor3 = PartieController.couleur(modele) or Color3.new(1, 1, 1)
	end
	nommer()
	teindre()
	modele:GetAttributeChangedSignal("Eliminations"):Connect(nommer)
	modele:GetAttributeChangedSignal("Equipe"):Connect(teindre)
	task.delay(0.5, teindre) -- la fiche de la partie arrive parfois après le robot
	titre.Parent = panneauVie
	local fond = Instance.new("Frame")
	fond.Position = UDim2.fromOffset(10, 20)
	fond.Size = UDim2.new(1, -20, 0, 8)
	fond.BackgroundColor3 = FOND
	fond.BorderSizePixel = 0
	fond.Parent = panneauVie
	arrondir(fond, UDim.new(0, 4))
	local plein = Instance.new("Frame")
	plein.BorderSizePixel = 0
	plein.Parent = fond
	arrondir(plein, UDim.new(0, 4))
	local fond2 = Instance.new("Frame")
	fond2.Position = UDim2.fromOffset(10, 30)
	fond2.Size = UDim2.new(1, -20, 0, 5)
	fond2.BackgroundColor3 = FOND
	fond2.BorderSizePixel = 0
	fond2.Parent = panneauVie
	arrondir(fond2, UDim.new(0, 3))
	local plein2 = Instance.new("Frame")
	plein2.BorderSizePixel = 0
	plein2.Parent = fond2
	arrondir(plein2, UDim.new(0, 3))
	local detail = titre:Clone()
	detail.Position = UDim2.fromOffset(0, 36)
	detail.Size = UDim2.new(1, 0, 0, 16)
	detail.TextSize = 12
	detail.Parent = panneauVie
	local function vie()
		local part, corps = EtatRobot.vies(modele)
		local ecran, casse = EtatRobot.bouclier(modele)
		EtatRobot.remplir(plein2, ecran, casse)
		detail.Text = if modele:GetAttribute("Etourdi") then "SONNÉ" else `Tête {math.ceil(part * 100)} % · Corps {math.ceil(corps * 100)} %`
		plein.Size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
		plein.BackgroundColor3 = EtatRobot.couleur(part)
		panneauVie.Enabled = part > 0
	end
	vie()
	for _, nom in { "Tete", "Corps", "Bouclier", "BouclierCasse", "Etourdi" } do
		modele:GetAttributeChangedSignal(nom):Connect(vie)
	end
	panneauVie.Parent = racine
end

type Touche = { Zone: string, Arrachee: boolean, Bloque: boolean, Lourd: boolean?, Arme: string?, Poussee: Vector3? }

local function ecouter()
	local function evenement(nom: string): RemoteEvent
		return ReplicatedStorage:WaitForChild(nom) :: RemoteEvent
	end
	evenement("TirVu").OnClientEvent:Connect(function(modele: Model?, n: number, origine: Vector3, direction: Vector3)
		if modele then
			EffetsController.tir(`{modele.Name}/{n}`, origine, direction, modele)
			AnimationController.reculer(modele)
		end
	end)
	local function mien(modele: Model?): boolean
		return modele ~= nil and modele:GetAttribute("Pilote") == joueur.UserId
	end
	-- Un de nos coups porte : le viseur le montre tout de suite.
	local function porter(info: Touche)
		local tete = info.Zone == "Tete"
		ViseeController.marquer(if info.Bloque then BLEU elseif tete or info.Arrachee then ROUGE else Color3.new(1, 1, 1), info.Arrachee or tete or info.Lourd == true)
		EffetsController.tic(tete or info.Arrachee)
	end
	-- Suites d'une touche sur nous ou par nous. `force` : trouble de la vue si la tête est touchée.
	local function touche(auteur: Model?, cible: Model, info: Touche, force: number)
		if mien(auteur) and auteur ~= cible then
			porter(info)
		end
		if mien(cible) and info.Zone == "Tete" then
			VisionController.troubler(if info.Bloque then force * 0.25 else force)
		end
	end
	-- Un laser atteint un robot : la carrosserie s'illumine, fond et recule.
	local function bruler(auteur: Model?, cible: Model, position: Vector3, info: Touche, force: number)
		local r, a = cible.PrimaryPart, if auteur then auteur.PrimaryPart else nil
		local vers = if r and a then r.Position - a.Position else Vector3.new(0, -1, 0)
		vers = if vers.Magnitude > 0.1 then vers.Unit else Vector3.new(0, -1, 0)
		if info.Bloque then
			EffetsController.parade(position, -vers)
		else
			local place = AnimationController.encaisser(cible, position, vers, force, force > 0.5 or math.random() < 0.35)
			if force > 0.5 then
				EffetsController.impactRobot(place, -vers, info.Arrachee)
			else
				EffetsController.ronger(place, -vers)
			end
			if info.Arrachee then
				EffetsController.arrachage(place)
			end
		end
		if mien(cible) then
			PilotageController.pousser(info.Poussee or Vector3.zero)
			VisionController.secouer(if info.Bloque then 0.2 else 0.25 + 0.35 * force)
		end
	end
	evenement("ImpactVu").OnClientEvent:Connect(function(modele: Model?, n: number, position: Vector3, normale: Vector3, cible: Model?, info: Touche)
		local aMontrer = if modele then EffetsController.finir(`{modele.Name}/{n}`, position) else true
		if cible then
			bruler(modele, cible, position, info, 0.9)
			touche(modele, cible, info, 0.35)
		elseif aMontrer then
			EffetsController.impactLaser(position, normale)
		end
	end)
	evenement("RayonVu").OnClientEvent:Connect(function(modele: Model?, point: Vector3, cible: Model?, info: Touche?)
		if not modele then
			return
		end
		-- Le nôtre est déjà dessiné, plus précisément.
		local bouche = AnimationController.bouche(modele)
		if bouche and not mien(modele) then
			EffetsController.rayon(modele, bouche.Position, point)
		end
		if cible and info then
			bruler(modele, cible, point, info, 0.45)
			touche(modele, cible, info, 0.15)
		end
	end)
	evenement("GesteVu").OnClientEvent:Connect(function(modele: Model?, bras: number?, lacet: number, rang: number)
		if not modele then
			return
		elseif mien(modele) then
			serie = rang -- le nôtre est déjà parti : on se cale seulement sur la série du serveur
		else
			AnimationController.coup(modele, bras, lacet, rang)
		end
	end)
	evenement("PlasmaVu").OnClientEvent:Connect(function(_: Model?, place: Vector3, vers: Vector3)
		EffetsController.plasma(place, vers)
	end)
	evenement("SeismeVu").OnClientEvent:Connect(function(_: Model?, place: Vector3, lourd: boolean)
		EffetsController.seisme(place, lourd)
	end)
	evenement("EcraseVu").OnClientEvent:Connect(function(modele: Model?, cible: Model?, direct: boolean, poussee: Vector3, arrachee: boolean, bloque: boolean)
		if not (modele and cible and modele.PrimaryPart and cible.PrimaryPart) then
			return
		end
		local bas = Vector3.new(0, -Arachnide.Racine.Hauteur, 0)
		if bloque then
			local recu = if direct then Vector3.new(0, 1, 0) else -poussee.Unit
			EffetsController.parade(cible.PrimaryPart.Position + Vector3.new(0, 1, 0) + recu * 6, recu)
		end
		if not (bloque and direct) then
			EffetsController.onde((if direct then cible.PrimaryPart else modele.PrimaryPart).Position + bas)
		end
		if (direct or arrachee) and not bloque then
			EffetsController.impact(cible.PrimaryPart.Position + Vector3.new(0, 2, 0), true)
		end
		if modele:GetAttribute("Pilote") == joueur.UserId then
			porter({ Zone = "Corps", Arrachee = arrachee, Bloque = bloque, Lourd = direct })
			if direct then
				ecrasePret, aEcrase = false, true -- il faut retoucher le sol avant de recommencer
				PilotageController.pousser(-poussee.Unit * 10, 15)
			end
		elseif cible:GetAttribute("Pilote") == joueur.UserId then
			VisionController.troubler(if bloque then 0.15 elseif direct then 0.9 else 0.4)
			PilotageController.pousser(poussee)
		end
	end)
	evenement("CoupVu").OnClientEvent:Connect(function(modele: Model?, cible: Model?, position: Vector3, poussee: Vector3, info: Touche)
		if not cible then
			return
		end
		if info.Bloque then
			EffetsController.parade(position, -poussee)
		else
			EffetsController.impact(position, info.Arrachee or info.Lourd == true)
			if info.Arme then
				EffetsController.coupArme(info.Arme, position, info.Lourd == true)
			end
		end
		touche(modele, cible, info, if info.Lourd then 0.85 else 0.5)
		if mien(cible) then
			PilotageController.pousser(poussee)
		end
	end)
	evenement("DetruitVu").OnClientEvent:Connect(function(auteur: Model?, cible: Model?, serie: number, gagne: boolean)
		if not (auteur and cible) or mien(cible) or auteur:GetAttribute("Carte") ~= joueur:GetAttribute("Carte") then
			return
		elseif mien(auteur) then
			local r = auteur.PrimaryPart
			if r and (serie > 1 or gagne) then
				EffetsController.serie(r.Position - Vector3.new(0, 3, 0), gagne)
				dire(if gagne then `SÉRIE DE {serie} ! Grenade gagnée !`
					elseif serie == 2 then "DOUBLE ! Encore un pour la grenade"
					else `SÉRIE DE {serie} ! Inarrêtable !`, 3)
			end
		elseif serie > 1 then
			dire(`{auteur:GetAttribute("Titre") or auteur.Name} : série de {serie} !`, 2.5)
		end
	end)
	evenement("GrenadeVue").OnClientEvent:Connect(function(place: Vector3, touches: { { Cible: Model?, Bloque: boolean, Poussee: Vector3 } })
		EffetsController.grenade(place)
		for _, t in touches do
			if t.Cible and t.Cible:GetAttribute("Pilote") == joueur.UserId then
				PilotageController.pousser(t.Poussee)
				VisionController.troubler(if t.Bloque then 0.5 else 1)
			end
		end
	end)
	evenement("JetVu").OnClientEvent:Connect(function(modele: Model?, cible: Model?, position: Vector3, poussee: Vector3, info: Touche)
		if not cible then
			return
		end
		if info.Bloque then
			EffetsController.parade(position, -poussee)
		else
			EffetsController.impact(position, true)
		end
		touche(modele, cible, info, 0.85)
		if cible:GetAttribute("Pilote") == joueur.UserId then
			PilotageController.pousser(poussee)
		end
	end)
	evenement("ChargeVue").OnClientEvent:Connect(function(modele: Model?, cible: Model?, poussee: Vector3, info: Touche)
		if not (modele and cible and modele.PrimaryPart and cible.PrimaryPart) then
			return
		end
		local milieu = modele.PrimaryPart.Position:Lerp(cible.PrimaryPart.Position, 0.55) + Vector3.new(0, 1, 0)
		if info.Bloque then
			EffetsController.parade(milieu, -poussee)
		else
			EffetsController.impact(milieu, true)
		end
		touche(modele, cible, info, 0.4)
		if modele:GetAttribute("Pilote") == joueur.UserId then
			PilotageController.arreter(-poussee.Unit * 7)
		elseif cible:GetAttribute("Pilote") == joueur.UserId then
			PilotageController.pousser(poussee)
			VisionController.secouer(0.9)
		end
	end)
	evenement("PriseVue").OnClientEvent:Connect(function(modele: Model?, cible: Model?, patte: number, elan: Vector3)
		if not (modele and cible and cible.PrimaryPart) then
			return
		end
		AnimationController.saisir(modele, cible, patte)
		EffetsController.impact((cible.PrimaryPart :: BasePart).CFrame * Equilibre.pied(patte), false)
		if modele:GetAttribute("Pilote") == joueur.UserId then
			prochainArrache = os.clock() + Combat.RechargeArracher
			priseDebut = os.clock()
			PilotageController.pousser(elan)
		end
	end)
	evenement("ArracheVu").OnClientEvent:Connect(function(modele: Model?, cible: Model?, position: Vector3, reussi: boolean)
		if modele and cible then
			AnimationController.relacher(modele, cible, reussi)
		end
		if reussi then
			EffetsController.arrachage(position + Vector3.new(0, 2.5, 0))
		end
		if modele and modele:GetAttribute("Pilote") == joueur.UserId then
			priseDebut = nil
			if reussi then
				porter({ Zone = "Patte", Arrachee = true, Bloque = false })
			end
		end
	end)
end

function CombatController.demarrer()
	rayonSol.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	interface()
	-- Un appui, seulement quand on pilote.
	local function appui(action: string, faire: () -> ())
		PreferencesController.lier(action, function(etat)
			if etat == Enum.UserInputState.Begin and ViseeController.tir() then
				faire()
			end
			return nil
		end)
	end
	-- Une touche qu'on maintient.
	local function maintien(action: string, liste: { [any]: any })
		PreferencesController.lier(action, function(etat)
			liste.touche = if etat == Enum.UserInputState.Begin and ViseeController.tir() then true else nil
			return nil
		end)
	end
	PreferencesController.lier("Frapper", function(etat)
		if etat == Enum.UserInputState.Begin and ViseeController.tir() then
			appuyer("touche")
		elseif etat == Enum.UserInputState.Begin and not PreferencesController.bloque() then
			PartieController.suivant() -- sans robot, on passe au suivant
		else
			appuis.touche = nil
		end
		return nil
	end)
	appui("Laser", tirer)
	appui("Mode", changerMode)
	appui("Grenade", grenader)
	appui("Remettre", remettre)
	maintien("Saisir", tensions)
	maintien("Bloquer", gardes)

	task.spawn(ecouter)
	task.spawn(function()
		local robots = workspace:WaitForChild("Robots")
		local function suivre(modele: Instance)
			task.spawn(etiquette, modele :: Model)
		end
		robots.ChildAdded:Connect(suivre)
		for _, modele in robots:GetChildren() do
			suivre(modele)
		end
	end)
	RunService:BindToRenderStep("Combat", Enum.RenderPriority.Camera.Value + 2, rafraichir)
end

return CombatController
