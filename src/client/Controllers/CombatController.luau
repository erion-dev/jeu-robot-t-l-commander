--!strict
-- Commandes et affichage du combat. Frapper avec une pince : clic gauche, gâchette droite ou bouton,
-- sur la partie regardée ; en restant appuyé, la pince reste devant, ouverte, pour saisir et arracher une patte. Laser, plus rare : clic droit, gâchette gauche ou
-- bouton ; il chauffe puis part en rafale ou en rayon continu (C, croix droite ou bouton pour choisir). Bloquer (maintenir) : F, L1 ou bouton. Pince tendue, pour saisir
-- et arracher une patte (maintenir) : E, X (manette) ou bouton. Avec une patte en main : appui bref pour frapper
-- avec, maintenir puis lâcher pour la lancer. Se
-- réparer (maintenir) : G, croix bas ou bouton. Le serveur décide de tout le reste.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Robots = ReplicatedStorage.Shared.Robots
local Arachnide = require(Robots.Arachnide)
local Armes = require(Robots.Armes)
local Combat = require(Robots.Combat)
local Equilibre = require(Robots.Equilibre)
local AnimationController = require(script.Parent.AnimationController)
local PilotageController = require(script.Parent.PilotageController)
local MembreController = require(script.Parent.MembreController)
local MenuController = require(script.Parent.MenuController)
local EffetsController = require(script.Parent.EffetsController)
local ViseeController = require(script.Parent.ViseeController)
local VisionController = require(script.Parent.VisionController)
local EtatRobot = require(script.Parent.EtatRobot)

local CombatController = {}

local FOND = Color3.fromRGB(24, 27, 33)
local ORANGE = Arachnide.Couleurs.Accent
local ROUGE = Color3.fromRGB(235, 70, 60)
local BLEU = Color3.fromRGB(90, 170, 255)

local joueur = Players.LocalPlayer
local MAINTIEN = 0.22 -- secondes d'appui avant que la pince reste ouverte devant
local appuis: { [any]: boolean } = {} -- ce qui maintient l'attaque (clic, gâchette, doigt)
local appuiDebut: number? = nil
local coupVoulu = 0 -- un coup demandé pendant la recharge part dès que possible, jusqu'à cet instant
local prochainCoup, serie, dernierCoup = 0, 0, 0
local tensions: { [any]: boolean } = {} -- ce qui maintient la pince tendue
local tensionEnvoyee: Model?
local arme = false -- cet appui lancera la patte qu'on porte
local priseDebut: number? = nil
local prochainTir, prochainArrache, numero = 0, 0, 0
local toucheJusqua, messageJusqua = 0, 0
local mode: Combat.Mode = "Rafale"
local salve: Combat.Salve?
local barreTurbo: Frame
local boutonSaut: TextButton
local boutonDash: TextButton
local boutonMode: TextButton

local panneau: Frame
local schemaMoi: EtatRobot.Schema
local schemaEnnemi: EtatRobot.Schema
local echelles: { UIScale } = {}
local barreEquilibre: Frame
local texteAide: TextLabel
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
local soins: { [any]: boolean } = {} -- ce qui maintient la réparation
local soinEnvoye: Model?
local boutonRepare: TextButton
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
local texteVise: TextLabel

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
	if not modele or maintenant < prochainTir or modele:GetAttribute("Detruit") or next(gardes) or next(soins) or MenuController.ouvert() then
		return
	end
	local s = Combat.salve(mode, maintenant)
	salve = s
	prochainTir = s.Fin + Combat.Recharge
	envoyer("Charger", mode)
end

local function grenader()
	local modele = ViseeController.tir()
	if not modele or MenuController.ouvert() or not modele.PrimaryPart then
		return
	end
	if (modele:GetAttribute("Grenades") or 0) == 0 then
		local n = Combat.Grenade.Serie
		dire(`Grenade : détruis encore {n - ((modele:GetAttribute("Eliminations") or 0) :: number) % n} sans mourir`, 1.5)
		return
	end
	local lacet, site = ViseeController.regard(modele.PrimaryPart)
	envoyer("Grenade", lacet, site)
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
	local manette = UserInputService:GetLastInputType().Name:match("^Gamepad") ~= nil
	local touche = if boutonGrenade.Visible then "" elseif manette then " · croix haut" else " · T"
	texteSerie.Text = if pret then `SÉRIE {serie} · GRENADE{if grenades > 1 then ` x{grenades}` else ""}{touche}`
		else `SÉRIE {serie} · grenade dans {Combat.Grenade.Serie - serie % Combat.Grenade.Serie}`
	cadreSerie.BackgroundColor3 = if pret then ORANGE:Lerp(ROUGE, 0.5 + 0.5 * math.sin(os.clock() * 6)) else FOND
end

local function changerMode()
	mode = if mode == "Rafale" then "Continu" else "Rafale"
	dire(if mode == "Rafale" then "Laser : rafale" else "Laser : rayon continu", 1.2)
end

-- Coups de la salve en cours, au rythme prévu.
local function mitrailler()
	local s = salve
	local modele, canon = ViseeController.tir()
	if not s then
		return
	end
	if not (modele and canon) or next(gardes) or next(soins) or s.Coups <= 0 then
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

-- Robot ennemi le plus proche qu'on peut toucher.
local function plusProche(modele: Model, portee: number): Model?
	local moi = modele.PrimaryPart
	local robots = workspace:FindFirstChild("Robots")
	local cible: Model?, record = nil, portee
	for _, autre in if robots and moi then robots:GetChildren() else {} do
		local r = (autre :: Model).PrimaryPart
		if autre ~= modele and r and not autre:GetAttribute("Detruit") and not autre:GetAttribute("Protege") then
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
	if not (modele and camera) or maintenant < prochainCoup or modele:GetAttribute("Chute") or modele:GetAttribute("Prise") or next(gardes) or next(tensions) or next(soins) then
		return false
	end
	local etat = Equilibre.etat(modele:GetAttribute("Pattes") :: string?)
	if etat.Restantes == 0 then
		return false
	end
	local massue = MembreController.porte(modele)
	prochainCoup = maintenant + (if massue then MembreController.arme(massue).Recharge else Combat.RechargeCoup)
	serie = if maintenant - dernierCoup <= Combat.SerieMax then serie % 3 + 1 else 1
	dernierCoup = maintenant
	local regard = camera.CFrame.LookVector
	local lacet = math.atan2(-regard.X, -regard.Z)
	local _, cap = (modele.PrimaryPart :: BasePart).CFrame:ToOrientation()
	AnimationController.coup(modele, Combat.bras(Equilibre.Pieds, etat.Absentes, lacet - cap, serie % 2 == 0), lacet)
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
		if maintenant - (appuiDebut :: number) > MAINTIEN and not next(gardes) and not next(soins) then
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
		if autre ~= modele and r and not autre:GetAttribute("Detruit") and not autre:GetAttribute("Protege") then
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
		arme = tensionEnvoyee ~= nil and MembreController.porte(tensionEnvoyee) ~= nil
	end
	soinEnvoye = maintenir("Reparer", if next(soins) then modele else nil, soinEnvoye)
end

local NOMS = { Tete = "tête", Corps = "corps", Patte = "patte" }

-- PC et manette : en bas à gauche. Téléphone : en haut à gauche, plus petit, hors des pouces.
local function placer(tactile: boolean)
	local cadre = schemaMoi.Cadre
	cadre.AnchorPoint = Vector2.new(0, if tactile then 0 else 1)
	cadre.Position = if tactile then UDim2.fromOffset(8, 4) else UDim2.new(0, 12, 1, -12)
	for _, e in echelles do
		e.Scale = if tactile then 0.72 else 1
	end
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
	texteVise.Visible = false
	local tactile = UserInputService.TouchEnabled and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	boutonTir.Visible = modele ~= nil and tactile
	boutonCoup.Visible = modele ~= nil and tactile
	boutonArrache.Visible = modele ~= nil and tactile
	boutonBloque.Visible = modele ~= nil and tactile
	boutonRepare.Visible = modele ~= nil and tactile
	for _, b in { boutonSaut, boutonDash, boutonMode, boutonGrenade } do
		b.Visible = modele ~= nil and tactile
	end
	compter(modele)
	if MenuController.ouvert() then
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
		table.clear(soins)
		garder(nil)
		VisionController.avancer(nil, dt)
		EtatRobot.montrer(schemaMoi, nil, "")
		EtatRobot.montrer(schemaEnnemi, nil, "")
		return
	end
	attaquer()
	garder(modele)
	local charge = 1 - (prochainTir - maintenant) / Combat.Recharge
	boutonTir.BackgroundTransparency = if charge >= 1 then 0.1 else 0.65
	ViseeController.etat(charge, maintenant < toucheJusqua)

	VisionController.avancer((EtatRobot.vies(modele)), dt)
	EtatRobot.montrer(schemaMoi, modele, "Ton robot")
	local vieTete, vieCorps, viesPattes = EtatRobot.vies(modele)
	local abime = vieTete < 1 or vieCorps < 1
	local total = (vieTete + vieCorps) * 100
	for _, vie in viesPattes do
		abime = abime or vie < 100
		total += vie
	end
	local touteVie = math.floor(total / (200 + 100 * #Arachnide.Pattes) * 100)
	boutonRepare.BackgroundTransparency = if abime then 0.1 else 0.65
	-- Saut en cours : est-il monté assez haut pour écraser ?
	local place = (modele.PrimaryPart :: BasePart).Position
	local dessous = workspace:Raycast(place, Vector3.new(0, -40, 0), rayonSol)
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
	boutonMode.Text = if mode == "Rafale" then "RAFALE" else "RAYON"
	local pattes = (modele:GetAttribute("Pattes") or "99999999") :: string
	local etat = Equilibre.etat(pattes)

	local membre = MembreController.porte(modele)
	local cible, patteVisee = aPortee(modele)
	local peut = etat.Restantes > 0 and not next(gardes) and not modele:GetAttribute("Chute")
	local tend = next(tensions) ~= nil and peut
	AnimationController.tendre(tend)
	local pret = cible ~= nil and maintenant >= prochainArrache and peut and not membre
	AnimationController.designer(if pret then cible else nil, if pret then patteVisee else nil)
	local lacetVu = ViseeController.regard(modele.PrimaryPart :: BasePart)
	local auSol = if peut and not membre and not pret and lacetVu then MembreController.proche((modele.PrimaryPart :: BasePart).Position, lacetVu) else nil
	MembreController.designer(auSol)
	boutonArrache.Text = if membre then "LANCER" elseif auSol then "RAMASSER" else "ARRACHER"
	boutonArrache.BackgroundTransparency = if pret or membre or auSol then 0.1 else 0.65
	local manette = UserInputService:GetLastInputType().Name:match("^Gamepad") ~= nil
	local nom = if membre then MembreController.arme(membre).Nom elseif auSol then MembreController.arme(auSol).Nom else ""
	if MembreController.colleeSur(modele.PrimaryPart :: BasePart) then
		texteAide.Text = "GRENADE COLLÉE SUR TOI !"
	elseif MembreController.danger((modele.PrimaryPart :: BasePart).Position, modele.Name) then
		texteAide.Text = "GRENADE ! Éloigne-toi vite !"
	elseif priseDebut then
		local part = math.clamp((maintenant - priseDebut) / Combat.DureePrise, 0, 1)
		texteAide.Text = `Ne lâche pas ! {math.floor(part * 100)} % · dash : arrache d'un coup`
	elseif modele:GetAttribute("Prise") then
		texteAide.Text = "Il te tient : éloigne-toi !"
	elseif modele:GetAttribute("Chute") then
		texteAide.Text = "Équilibre perdu !"
	elseif modele:GetAttribute("Repare") then
		texteAide.Text = `Réparation : {touteVie} %`
	elseif next(soins) then
		texteAide.Text = if abime then "Pas maintenant : tu viens d'être touché" else "Ton robot est comme neuf"
	elseif etat.Restantes == 0 and abime and not adversaire then
		texteAide.Text = if tactile then "Répare-toi pour refaire tes pattes" elseif manette then "Maintiens croix bas : refaire tes pattes" else "Maintiens G : refaire tes pattes"
	elseif etat.Restantes == 0 then
		texteAide.Text = "Plus de pattes : il te reste le canon"
	elseif tend then
		texteAide.Text = if membre and arme then "Vise, puis lâche pour lancer !"
			elseif membre then `{nom} en main : tu peux relâcher`
			elseif maintenant < prochainArrache then "La pince se prépare..."
			else "Pince ouverte : touche une patte"
	elseif modele:GetAttribute("Bloque") then
		local _, site = ViseeController.regard(modele.PrimaryPart :: BasePart)
		texteAide.Text = if Combat.gardeHaute(site or 0) then "En garde, devant et au-dessus" else "En garde · regarde en haut pour te protéger du dessus"
	elseif saut > 1.5 and not aEcrase then
		texteAide.Text = if ecrasePret then "Assez haut : retombe sur lui !" else "Double saut ou vol pour écraser"
	elseif membre then
		local coups = `{membre:GetAttribute("Coups") or 0} coups`
		texteAide.Text = if tactile then `{nom} · COUP : frapper ({coups}) · LANCER`
			elseif manette then `{nom} · RT : frapper ({coups}) · maintenir : lancer`
			else `{nom} · clic : frapper ({coups}) · maintenir : lancer`
	elseif auSol then
		texteAide.Text = if tactile then `À ramasser : {nom}` elseif manette then `Maintiens RT : ramasser ({nom})` else `Maintiens le clic : ramasser ({nom})`
	elseif pret and patteVisee then
		texteAide.Text = if tactile then "Arrache-lui une patte !" elseif manette then "Maintiens RT : saisir la patte" else "Maintiens le clic : saisir la patte"
	elseif abime and not adversaire then
		texteAide.Text = if tactile then "Tu peux te réparer" elseif manette then "Maintiens croix bas : te réparer" else "Maintiens G : te réparer"
	elseif not etat.Debout then
		texteAide.Text = "Trop de pattes perdues : tu rampes"
	else
		local n = math.floor(maintenant / 5) % 4
		texteAide.Text = if tactile then ""
			elseif n == 0 then (if manette then "RT : coup, maintenir : saisir · LT : laser" else "Clic : coup, maintenir : saisir · droit : laser")
			elseif n == 1 then (if manette then "A : sauter · A x2 : double saut" else "Espace : sauter · x2 : double saut")
			elseif n == 2 then (if manette then "Maintenir A : voler · R1 : dash" else "Maintenir Espace : voler · Maj : dash")
			else (if manette then "L1 : bloquer · croix droite : rafale ou rayon" else "F : bloquer · C : rafale ou rayon")
	end
	-- Partie que toucherait un coup.
	local proche = plusProche(modele, if membre then MembreController.arme(membre).Portee else Combat.PorteeCoup)
	texteVise.Visible = proche ~= nil and message.Visible == false
	if proche then
		local r = proche.PrimaryPart :: BasePart
		local zone = Combat.zone(ViseeController.siteVers(r), (r.Position - (modele.PrimaryPart :: BasePart).Position).Magnitude)
		texteVise.Text = `Coup : {NOMS[zone]}`
	end
end

local function interface()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Combat"
	gui.ResetOnSpawn = false

	panneau = Instance.new("Frame")
	panneau.Name = "Etat"
	panneau.AnchorPoint = Vector2.new(0.5, 1)
	panneau.Position = UDim2.new(0.5, 0, 1, -10)
	panneau.Size = UDim2.fromOffset(290, 68)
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
	texteAide = texte(12)
	texteAide.Position = UDim2.fromOffset(6, 46)
	texteAide.Size = UDim2.new(1, -12, 0, 16)
	texteAide.TextScaled = true -- un texte long rétrécit au lieu de dépasser
	local taille = Instance.new("UITextSizeConstraint")
	taille.MaxTextSize = 12
	taille.Parent = texteAide
	texteAide.Parent = panneau
	texteVise = texte(14)
	texteVise.AnchorPoint = Vector2.new(0.5, 0)
	texteVise.Position = UDim2.new(0.5, 0, 0.2, 24)
	texteVise.Size = UDim2.fromOffset(200, 20)
	texteVise.Visible = false
	texteVise.Parent = gui
	cadreSerie = Instance.new("Frame")
	cadreSerie.AnchorPoint = Vector2.new(0.5, 0)
	cadreSerie.Position = UDim2.new(0.5, 0, 0, 58)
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

	local function bouton(nom: string, libelle: string, taille: number, x: number, y: number): TextButton
		local b = Instance.new("TextButton")
		b.Name = nom
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(1, x, 1, y)
		b.Size = UDim2.fromOffset(taille, taille)
		b.BackgroundColor3 = ORANGE
		b.BackgroundTransparency = 0.15
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 14
		b.Text = libelle
		b.Visible = false
		b.Selectable = false
		b.Parent = gui
		arrondir(b, UDim.new(1, 0))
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
	boutonRepare = bouton("Reparer", "RÉPARER", 62, -160, -262)
	boutonRepare.BackgroundColor3 = Color3.fromRGB(60, 165, 95)
	boutonRepare.TextSize = 11
	boutonRepare.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			soins[entree] = true
		end
	end)
	local bleu = Color3.fromRGB(20, 130, 185)
	boutonSaut = bouton("Saut", "SAUT", 76, -258, -68)
	boutonSaut.BackgroundColor3 = bleu
	boutonSaut.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			PilotageController.sauter(entree, true)
		end
	end)
	boutonDash = bouton("Dash", "DASH", 62, -246, -156)
	boutonDash.BackgroundColor3 = bleu
	boutonDash.Activated:Connect(PilotageController.dash)
	boutonGrenade = bouton("Grenade", "GRENADE", 70, -335, -130)
	boutonGrenade.BackgroundColor3 = ROUGE
	boutonGrenade.TextSize = 12
	boutonGrenade.Activated:Connect(grenader)
	boutonMode = bouton("Mode", "RAFALE", 54, -228, -232)
	boutonMode.BackgroundColor3 = Color3.fromRGB(55, 60, 70)
	boutonMode.TextSize = 11
	boutonMode.Activated:Connect(changerMode)
	boutonTir.Activated:Connect(tirer)
	boutonCoup.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			appuyer(entree)
		end
	end)
	UserInputService.InputEnded:Connect(function(entree)
		appuis[entree] = nil
		gardes[entree] = nil
		tensions[entree] = nil
		soins[entree] = nil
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
	if not racine or modele:GetAttribute("Pilote") == joueur.UserId then
		return
	end
	local panneauVie = Instance.new("BillboardGui")
	panneauVie.Name = "Etiquette"
	panneauVie.Size = UDim2.fromOffset(170, 46)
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
	nommer()
	modele:GetAttributeChangedSignal("Eliminations"):Connect(nommer)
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
	local detail = titre:Clone()
	detail.Position = UDim2.fromOffset(0, 30)
	detail.Size = UDim2.new(1, 0, 0, 16)
	detail.TextSize = 12
	detail.Parent = panneauVie
	local function vie()
		local part, corps = EtatRobot.vies(modele)
		detail.Text = `Tête {math.ceil(part * 100)} % · Corps {math.ceil(corps * 100)} %`
		plein.Size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
		plein.BackgroundColor3 = EtatRobot.couleur(part)
		panneauVie.Enabled = part > 0
	end
	vie()
	modele:GetAttributeChangedSignal("Tete"):Connect(vie)
	modele:GetAttributeChangedSignal("Corps"):Connect(vie)
	panneauVie.Parent = racine
end

type Touche = { Zone: string, Arrachee: boolean, Bloque: boolean, Lourd: boolean? }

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
	-- Suites d'une touche sur nous ou par nous. `force` : trouble de la vue si la tête est touchée.
	local function touche(auteur: Model?, cible: Model, info: Touche, force: number)
		local nous = cible:GetAttribute("Pilote") == joueur.UserId
		if auteur and auteur:GetAttribute("Pilote") == joueur.UserId then
			toucheJusqua = os.clock() + 0.25
			if info.Arrachee then
				dire("Patte arrachée !", 1.5)
			elseif info.Bloque then
				dire("Bloqué !", 0.7)
			elseif info.Lourd then
				dire("Coup lourd !", 0.8)
			end
		elseif nous and info.Bloque then
			dire("Bien bloqué !", 0.7)
		end
		if nous and info.Zone == "Tete" then
			VisionController.troubler(if info.Bloque then force * 0.25 else force)
		end
	end
	evenement("ImpactVu").OnClientEvent:Connect(function(modele: Model?, n: number, position: Vector3, normale: Vector3, cible: Model?, info: Touche)
		local aMontrer = if modele then EffetsController.finir(`{modele.Name}/{n}`, position) else true
		if aMontrer then
			EffetsController.impactLaser(position, normale)
		end
		if info.Bloque then
			EffetsController.parade(position, normale)
		elseif info.Arrachee then
			EffetsController.impact(position, true)
		end
		if cible then
			touche(modele, cible, info, 0.35)
		end
	end)
	evenement("RayonVu").OnClientEvent:Connect(function(modele: Model?, point: Vector3, cible: Model?, info: Touche?)
		if not modele then
			return
		end
		-- Le nôtre est déjà dessiné, plus précisément.
		local bouche = AnimationController.bouche(modele)
		if bouche and modele:GetAttribute("Pilote") ~= joueur.UserId then
			EffetsController.rayon(modele, bouche.Position, point)
		end
		if cible and info then
			if info.Arrachee then
				EffetsController.impact(point, true)
			end
			touche(modele, cible, info, 0.15)
		end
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
			toucheJusqua = os.clock() + 0.3
			dire(if bloque then "Il a bloqué !" elseif arrachee then "Patte arrachée !" elseif direct then "Écrasé !" else "Onde de choc !", 1.2)
			if direct then
				ecrasePret, aEcrase = false, true -- il faut retoucher le sol avant de recommencer
				PilotageController.pousser(-poussee.Unit * 10, 15)
			end
		elseif cible:GetAttribute("Pilote") == joueur.UserId then
			dire(if bloque then "Bloqué !" elseif direct then "Il t'a écrasé !" else "Onde de choc !", 1.2)
			VisionController.troubler(if bloque then 0.15 elseif direct then 0.9 else 0.4)
			PilotageController.pousser(poussee)
		end
	end)
	evenement("CoupVu").OnClientEvent:Connect(function(modele: Model?, bras: number?, lacet: number, cible: Model?, position: Vector3, poussee: Vector3, info: Touche)
		local mien = modele ~= nil and modele:GetAttribute("Pilote") == joueur.UserId
		if modele and not mien then
			AnimationController.coup(modele, bras, lacet)
		end
		if not cible then
			return
		end
		-- La pince met un instant à arriver.
		task.delay(if mien then 0 else Combat.DureeCoup * 0.35, function()
			if info.Bloque then
				EffetsController.parade(position, -poussee)
			else
				EffetsController.impact(position, info.Arrachee or info.Lourd == true)
			end
			touche(modele, cible, info, if info.Lourd then 0.85 else 0.5)
		end)
		if cible:GetAttribute("Pilote") == joueur.UserId then
			PilotageController.pousser(poussee)
		end
	end)
	evenement("DetruitVu").OnClientEvent:Connect(function(auteur: Model?, cible: Model?, serie: number, gagne: boolean)
		if not cible or cible:GetAttribute("Pilote") == joueur.UserId then
			return
		end
		local titre = cible:GetAttribute("Titre") or cible.Name
		if auteur and auteur:GetAttribute("Pilote") == joueur.UserId then
			local r = auteur.PrimaryPart
			if r and (serie > 1 or gagne) then
				EffetsController.serie(r.Position - Vector3.new(0, 3, 0), gagne)
			end
			dire(if gagne then `SÉRIE DE {serie} ! Grenade gagnée !`
				elseif serie == 2 then "DOUBLE ! Encore un pour la grenade"
				elseif serie > 2 then `SÉRIE DE {serie} ! Inarrêtable !`
				elseif cible:GetAttribute("Pilote") == 0 then "Gagné ! Tu peux invoquer un autre robot"
				else `{titre} est détruit !`, 3)
		elseif auteur and serie > 1 then
			dire(`{auteur:GetAttribute("Titre") or auteur.Name} : série de {serie} !`, 2.5)
		else
			dire(`{titre} est détruit !`, 3)
		end
	end)
	task.spawn(function()
		-- Une arme rare arrive : tout le monde est prévenu.
		workspace:WaitForChild("Membres").ChildAdded:Connect(function(fiche)
			local genre = fiche:GetAttribute("Genre") :: string?
			if genre and table.find(Armes.AuSol, genre) then
				dire(`{Armes.Liste[genre].Nom} : elle tombe dans l'arène !`, 3.5)
			end
		end)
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
		elseif modele and modele:GetAttribute("Pilote") == joueur.UserId and not (info.Bloque or info.Arrachee) then
			dire("En plein dedans !", 1)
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
			if not (info.Bloque or info.Arrachee) then
				dire("Percuté !", 1)
			end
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
		elseif cible:GetAttribute("Pilote") == joueur.UserId then
			dire("Il te tient une patte : éloigne-toi !", Combat.DureePrise)
		end
	end)
	evenement("ArracheVu").OnClientEvent:Connect(function(modele: Model?, cible: Model?, position: Vector3, reussi: boolean, violent: boolean)
		if modele and cible then
			AnimationController.relacher(modele, cible, reussi)
		end
		if reussi then
			EffetsController.arrachage(position + Vector3.new(0, 2.5, 0))
		end
		if modele and modele:GetAttribute("Pilote") == joueur.UserId then
			priseDebut = nil
			dire(if violent then "Arrachée d'un coup !" elseif reussi then "Patte arrachée !" else "Prise perdue", 1.5)
		elseif cible and cible:GetAttribute("Pilote") == joueur.UserId then
			dire(if reussi then "On t'a arraché une patte !" else "Tu t'es dégagé !", 1.5)
		end
	end)
end

function CombatController.demarrer()
	rayonSol.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	interface()
	local function feu(nom: string)
		return function(_: string, etat: Enum.UserInputState)
			if not ViseeController.tir() or MenuController.ouvert() then
				appuis[nom] = nil
				return Enum.ContextActionResult.Pass
			end
			if etat == Enum.UserInputState.Begin then
				appuyer(nom)
			else
				appuis[nom] = nil
			end
			return Enum.ContextActionResult.Pass
		end
	end
	ContextActionService:BindAction("FrapperSouris", feu("souris"), false, Enum.UserInputType.MouseButton1)
	ContextActionService:BindAction("FrapperManette", feu("manette"), false, Enum.KeyCode.ButtonR2)
	ContextActionService:BindAction("Tirer", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			tirer()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2)
	ContextActionService:BindAction("ModeLaser", function(_, etat)
		if etat == Enum.UserInputState.Begin and ViseeController.tir() and not MenuController.ouvert() then
			changerMode()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.C, Enum.KeyCode.DPadRight)
	ContextActionService:BindAction("Grenade", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			grenader()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.T, Enum.KeyCode.DPadUp)
	ContextActionService:BindAction("ArracherPatte", function(_, etat)
		tensions.touche = if etat == Enum.UserInputState.Begin and ViseeController.tir() then true else nil
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	ContextActionService:BindAction("Bloquer", function(_, etat)
		gardes.touche = if etat == Enum.UserInputState.Begin and ViseeController.tir() then true else nil
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonL1)

	ContextActionService:BindAction("Reparer", function(_, etat)
		soins.touche = if etat == Enum.UserInputState.Begin and ViseeController.tir() then true else nil
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.G, Enum.KeyCode.DPadDown)

	task.spawn(ecouter)
	task.spawn(function()
		local robots = workspace:WaitForChild("Robots")
		local function suivre(modele: Instance)
			task.spawn(etiquette, modele :: Model)
			modele:GetAttributeChangedSignal("Detruit"):Connect(function()
				if modele:GetAttribute("Pilote") == joueur.UserId then
					dire("Robot détruit ! Un nouveau arrive...", Combat.Retour)
				end
			end)
		end
		robots.ChildAdded:Connect(suivre)
		for _, modele in robots:GetChildren() do
			suivre(modele)
		end
	end)
	RunService:BindToRenderStep("Combat", Enum.RenderPriority.Camera.Value + 2, rafraichir)
end

return CombatController
