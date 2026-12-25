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
local Capacites = require(ReplicatedStorage.Shared.Robots.Capacites)
local Combat = require(Robots.Combat)
local Equilibre = require(Robots.Equilibre)
local Modifs = require(Robots.Modifs)
local Pilote = require(Robots.Pilote)
local Taille = require(Robots.Taille)
local Modes = require(ReplicatedStorage.Shared.Modes)
local AideController = require(script.Parent.AideController)
local AnimationController = require(script.Parent.AnimationController)
local DecorController = require(script.Parent.DecorController)
local PartieController = require(script.Parent.PartieController)
local PilotageController = require(script.Parent.PilotageController)
local PreferencesController = require(script.Parent.PreferencesController)
local SortieController = require(script.Parent.SortieController)
local MembreController = require(script.Parent.MembreController)
local EffetsController = require(script.Parent.EffetsController)
local ViseeController = require(script.Parent.ViseeController)
local VisionController = require(script.Parent.VisionController)
local EtatRobot = require(script.Parent.EtatRobot)
local Habillage = require(script.Parent.Habillage)

local CombatController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local ORANGE, ROUGE, BLEU, MOUVEMENT = C.Accent, C.Rouge, C.Bleu, C.Mouvement
local GARDE, SOIN = Color3.fromRGB(62, 128, 215), Color3.fromRGB(66, 180, 105) -- boutons tactiles pour bloquer et se remettre une patte

local joueur = Players.LocalPlayer
local MAINTIEN = 0.22 -- secondes d'appui avant que la pince reste ouverte devant
local appuis: { [any]: boolean } = {} -- ce qui maintient l'attaque (clic, gâchette, doigt)
local appuiDebut: number? = nil
local coupVoulu = 0 -- un coup demandé pendant la recharge part dès que possible, jusqu'à cet instant
local prochainCoup, serie, dernierCoup, dernierRecharge = 0, 0, 0, 0
local tensions: { [any]: boolean } = {} -- ce qui maintient la pince tendue
local tensionEnvoyee: Model?
local armeVisee = false -- cet appui lancera ce qu'on porte
local priseDebut: number? = nil
local prochainTir, prochainArrache, numero = 0, 0, 0
local messageJusqua = 0
local mode: Combat.Mode = "Rafale"
local salve: Combat.Salve?
local barreTurbo: Habillage.Jauge
local boutonSaut: Habillage.Bouton
local boutonDash: Habillage.Bouton
local boutonSprint: Habillage.Bouton
local boutonMode: Habillage.Bouton

local panneau: ImageLabel
local taillePanneau: UIScale
local tailleSerie: UIScale
local tactiles: { { Bouton: Habillage.Bouton, Taille: number, X: number, Y: number, Texte: number } } = {}
local grosseur = 0 -- échelle des boutons tactiles
local schemaMoi: EtatRobot.Schema
local schemaEnnemi: EtatRobot.Schema
local echelles: { UIScale } = {}
local barreEquilibre: Habillage.Jauge
local barreChaleur: Habillage.Jauge
local texteChaleur: TextLabel
local barreSpecial: Habillage.Jauge
local texteSpecial: TextLabel
local iconeSpecial: ImageLabel
local boutonSpecial: Habillage.Bouton
local specialVu: string? = nil
local specialQuand, iconeVue = 0, ""
local message: TextLabel
local boutonTir: Habillage.Bouton
local boutonCoup: Habillage.Bouton
local boutonArrache: Habillage.Bouton
local ecrasePret, aEcrase = false, false
local rayonSol = RaycastParams.new()
rayonSol.FilterType = Enum.RaycastFilterType.Include
local boutonBloque: Habillage.Bouton
local boutonGrenade: Habillage.Bouton
local cadreSerie: ImageLabel
local texteSerie: TextLabel
local gardes: { [any]: boolean } = {} -- ce qui maintient la garde
local etaitSonne = false
local ondeGeant = 0
local boutonRemettre: Habillage.Bouton
local gardeEnvoyee: Model? -- robot pour lequel le serveur nous sait en garde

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
local function canonDe(modele: Model): Modifs.Canon
	return Modifs.canon(Modifs.lire(modele:GetAttribute("Equipement")))
end

-- Le mode de tir du moment : un canon à balles n'a pas de rayon continu.
local function modeDe(modele: Model): Combat.Mode
	return if canonDe(modele).Balles then "Rafale" else mode
end

local function tirer()
	local modele = ViseeController.tir()
	local maintenant = os.clock()
	if not modele or maintenant < prochainTir or modele:GetAttribute("Gele") or modele:GetAttribute("Detruit") or modele:GetAttribute("Etourdi") or modele:GetAttribute("Surchauffe") or next(gardes) or modele:GetAttribute("Carapace") or PreferencesController.bloque() then
		return
	end
	local s = Combat.salve(modeDe(modele), maintenant, canonDe(modele))
	salve = s
	prochainTir = s.Fin + canonDe(modele).Recharge
	envoyer("Charger", s.Mode)
end

-- Ce que ce robot est seul à savoir faire.
local utilisees = 0 -- combien de fois on s'en est servi : on arrête d'en parler ensuite
local function specialer()
	local modele = ViseeController.tir()
	local etat = if modele then modele:GetAttribute("Capacite") else nil
	if not (modele and modele.PrimaryPart) or not etat or etat == "Vide" or PreferencesController.bloque() then
		return
	end
	local lacet, site = ViseeController.regard(modele.PrimaryPart)
	if lacet then
		utilisees += if etat == "Pret" then 1 else 0
		envoyer("Capacite", lacet, site)
	end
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
	boutonGrenade.Objet.Visible = boutonGrenade.Objet.Visible and grenades > 0
	if not cadreSerie.Visible then
		return
	end
	local pret = grenades > 0
	texteSerie.Text = if pret then `SÉRIE {serie} · GRENADE{if grenades > 1 then ` x{grenades}` else ""}`
		else `SÉRIE {serie} · grenade dans {Combat.Grenade.Serie - serie % Combat.Grenade.Serie}`
	cadreSerie.ImageColor3 = if pret then ORANGE:Lerp(ROUGE, 0.5 + 0.5 * math.sin(os.clock() * 6)) else C.Sombre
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
	local origine = canon * Vector3.new(0, 0, -Arachnide.LongueurCanon * Taille.de(modele))
	if s.Mode == "Continu" and maintenant >= s.Debut then
		EffetsController.rayon(modele, origine, EffetsController.viser(modele, origine, direction))
	end
	if Combat.coupSuivant(s, maintenant, 0) then
		numero += 1
		if s.Mode == "Rafale" then
			EffetsController.tir(modele, numero, origine, direction)
			AnimationController.reculer(modele)
		end
		envoyer("Tirer", origine, direction, numero)
	end
end

local function ennemi(modele: Model, autre: Instance): boolean
	return autre ~= modele and not autre:GetAttribute("Detruit") and not autre:GetAttribute("Protege") and not Modes.camarades(modele, autre)
end

-- D'un robot à un autre, de pied à pied.
local function entre(modele: Model, a: BasePart, autre: Instance, b: BasePart): number
	return Taille.ecart(a.Position, Taille.de(modele), b.Position, Taille.de(autre), Arachnide.Racine.Hauteur).Magnitude
end

-- Robot ennemi le plus proche qu'on peut toucher. `portee` : entre deux robots ordinaires.
local function plusProche(modele: Model, portee: number): Model?
	local moi = modele.PrimaryPart
	local robots = workspace:FindFirstChild("Robots")
	local cible: Model?, record = nil, 0
	for _, autre in if robots and moi then robots:GetChildren() else {} do
		local r = (autre :: Model).PrimaryPart
		if r and ennemi(modele, autre) then
			local d = entre(modele, moi :: BasePart, autre, r) - Taille.portee(portee, Taille.de(modele), Taille.de(autre)) -- négatif : à portée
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
	if not (modele and camera) or maintenant < prochainCoup or modele:GetAttribute("Gele") or modele:GetAttribute("Chute") or modele:GetAttribute("Etourdi") or modele:GetAttribute("Surchauffe") or modele:GetAttribute("Prise") or next(gardes) or next(tensions) then
		return false
	end
	local etat = Equilibre.etat(modele:GetAttribute("Pattes") :: string?)
	if etat.Restantes == 0 then
		return false
	end
	local massue = MembreController.porte(modele)
	serie = if maintenant - dernierCoup <= dernierRecharge + Combat.SerieMax then serie % 3 + 1 else 1
	local regard = camera.CFrame.LookVector
	local lacet = math.atan2(-regard.X, -regard.Z)
	local _, cap = (modele.PrimaryPart :: BasePart).CFrame:ToOrientation()
	local outils = modele:GetAttribute("Outils") :: string?
	local bras = Combat.bras(Equilibre.Pieds, etat.Absentes, lacet - cap, serie % 2 == 0, outils)
	dernierRecharge = if massue then MembreController.arme(massue).Recharge else Combat.RechargeCoup * Modifs.Outils[Modifs.outil(outils, bras) or "Pince"].Recharge
	dernierRecharge *= if modele:GetAttribute("Rage") then Taille.Geant.Rage.Recharge else 1
	prochainCoup = maintenant + dernierRecharge
	dernierCoup = maintenant
	AnimationController.coup(modele, bras, lacet, serie)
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
	local k = Taille.de(modele)
	for _, autre in robots:GetChildren() do
		local r = (autre :: Model).PrimaryPart
		if r and ennemi(modele, autre) and Taille.de(autre) <= k then -- les pattes d'un géant sont trop grosses pour une pince ordinaire
			local absentes = Equilibre.etat(autre:GetAttribute("Pattes") :: string?).Absentes
			local i, ecart = Equilibre.saisissable(r.CFrame, absentes, moi.Position, lacet, k)
			if i and ecart < record and entre(modele, moi, autre, r) <= Combat.PorteeRompue * k then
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
	if modele and modele:GetAttribute("Carcasse") then
		table.clear(gardes) -- une carcasse n'a pas de bouclier
	end
	gardeEnvoyee = maintenir("Bloquer", if next(gardes) then modele else nil, gardeEnvoyee)
	local avant = tensionEnvoyee
	local lacet: number?, site: number? = nil, nil
	if modele and modele.PrimaryPart then
		lacet, site = ViseeController.regard(modele.PrimaryPart)
	end
	tensionEnvoyee = maintenir("Arracher", if next(tensions) then modele else nil, tensionEnvoyee, lacet, site)
	if tensionEnvoyee ~= avant then
		armeVisee = tensionEnvoyee ~= nil and (MembreController.porte(tensionEnvoyee) ~= nil or tensionEnvoyee:GetAttribute("Captif") ~= nil)
	end
end

-- PC et manette : en bas à gauche. Téléphone : en haut à gauche, plus petit, hors des pouces ; les jauges entre les deux pouces, rien sur le viseur.
local function placer(tactile: boolean)
	local camera = workspace.CurrentCamera
	local ecran = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local k, milieu = Habillage.doigt(ecran, PreferencesController.valeurs().BoutonsTactiles)
	if k ~= grosseur then
		grosseur = k
		for _, x in tactiles do
			x.Bouton.Objet.Size = UDim2.fromOffset(x.Taille * k, x.Taille * k)
			x.Bouton.Objet.Position = UDim2.new(1, x.X * k, 1, x.Y * k)
			Habillage.grossir(x.Bouton.Texte, math.max(x.Texte * k, 12))
		end
	end
	local cadre = schemaMoi.Cadre
	cadre.AnchorPoint = Vector2.new(0, if tactile then 0 else 1)
	cadre.Position = if tactile then UDim2.fromOffset(6, 2) else UDim2.new(0, 12, 1, -12)
	local grand = if tactile then 0.64 else Habillage.grand(ecran)
	if grand ~= echelles[1].Scale then
		for _, e in echelles do
			e.Scale = grand
		end
		EtatRobot.grossir(schemaMoi, grand)
		EtatRobot.grossir(schemaEnnemi, grand)
	end
	panneau.Position = if tactile then UDim2.new(0, milieu, 1, -6) else UDim2.new(0.5, 0, 1, -10)
	taillePanneau.Scale = Habillage.jauges(ecran, tactile, PreferencesController.valeurs().BoutonsTactiles)
	cadreSerie.Position = UDim2.new(0.5, 0, 0, PartieController.dessous(ecran)) -- sous les scores
	tailleSerie.Scale = if tactile then 0.8 else 1
	message.Position = cadreSerie.Position + UDim2.fromOffset(0, if tactile then 30 else 44)
end

-- Un pilote à pied, juste devant la pince ?
local function pilotePres(ici: Vector3, lacet: number): boolean
	for _, j in Players:GetPlayers() do
		local racine = j.Character and j.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if racine and j:GetAttribute("APied") and not j:GetAttribute("Captif") and Pilote.saisissable(racine.Position - ici, lacet) then
			return true
		end
	end
	return false
end

type Moment = { Membre: Instance?, Captif: boolean, Pieton: boolean, AuSol: Instance?, Patte: boolean, Tend: boolean, Remettre: boolean, Ecraser: boolean, Sonne: boolean, Chaud: boolean, Special: boolean }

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
	elseif x.Chaud then
		if modele:GetAttribute("Carcasse") or modele:GetAttribute("BouclierCasse") then
			dis("Dash", "surchauffe : écarte-toi", true)
		else
			dis("Bloquer", "surchauffe : bloque en attendant", true)
		end
	elseif x.Captif then
		dis("Lancer", if x.Tend and armeVisee then "lâche pour lancer le pilote !" else "lancer le pilote", true)
	elseif x.Membre and x.Tend then
		dis("Lancer", if armeVisee then "lâche pour lancer !" else "lâche, puis recommence pour lancer")
	elseif arme then
		dis("Frapper", if arme.Special then `frapper · 3e coup : {arme.Special}` else "frapper")
		dis("Lancer", if arme.Nom == "Carcasse" then "lancer : elle explose" else "lancer")
	elseif x.Ecraser then
		dis("Sauter", "lâche : retombe sur lui !", true)
	elseif x.Pieton then
		dis("Saisir", "attraper le pilote", true)
	elseif x.AuSol then
		dis("Saisir", `ramasser : {MembreController.arme(x.AuSol).Nom:lower()}`)
	elseif x.Patte then
		dis("Saisir", if x.Sonne then "il est sonné : arrache-lui la patte !" else "lui arracher la patte", x.Sonne)
	end
	if x.Remettre then
		dis("Remettre", "te remettre la patte", true)
	end
	local canon = canonDe(modele)
	local etat = modele:GetAttribute("Capacite")
	local capacite: any = if etat then (Capacites :: any)[Capacites.de(Modifs.lire(modele:GetAttribute("Equipement")))] else nil
	if modele:GetAttribute("Carapace") then
		dis("Capacite", "rouvrir et tout rendre", true)
	elseif capacite and etat == "Pret" and x.Special and utilisees < 4 and #conseils < 2 then
		dis("Capacite", capacite.Texte:lower())
	end
	AideController.montrer(true, {
		Laser = if canon.Balles then `Tirer : {canon.Nom:lower()}` elseif mode == "Rafale" then "Laser : rafale" else "Laser : rayon continu",
		Mode = if canon.Balles then "Pas de rayon avec ce canon" else "Changer de laser",
		Capacite = if capacite then capacite.Texte else "Pas de capacité",
		Saisir = if x.Membre or x.Captif then "Lancer" else "Saisir, arracher, ramasser",
		Bloquer = if modele:GetAttribute("Carcasse") then "Pas de bouclier" else "Bloquer",
		Grenade = if grenades > 0 then `Lancer la grenade{if grenades > 1 then ` (x{grenades})` else ""}` else `Grenade (après {Combat.Grenade.Serie} destructions)`,
	}, { Grenade = grenades > 0, Remettre = x.Remettre, Capacite = etat == "Pret" }, conseils)
end

-- Sorti de son robot, dans l'arène.
local function conseilsAPied(): { AideController.Conseil }
	local conseils: { AideController.Conseil } = {}
	local _, monte = SortieController.epave()
	if monte then
		table.insert(conseils, { Touche = "Remettre", Texte = "piloter cette carcasse", Vif = true })
	end
	if not joueur:GetAttribute("Mort") then
		table.insert(conseils, { Touche = "Dash", Texte = "foncer" })
	end
	return conseils
end

local function rafraichir(dt: number)
	mitrailler()
	local maintenant = os.clock()
	local modele = ViseeController.tir()
	EffetsController.avancer(dt, AnimationController.bouche, modele)
	if message.Visible and maintenant > messageJusqua then
		message.Visible = false
	end
	panneau.Visible = modele ~= nil and not Habillage.Vote
	local tactile = UserInputService.TouchEnabled and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	for _, b in { boutonTir, boutonCoup, boutonArrache, boutonBloque, boutonRemettre, boutonSaut, boutonDash, boutonSprint, boutonMode, boutonGrenade, boutonSpecial } do
		b.Objet.Visible = modele ~= nil and tactile and not Habillage.Vote
	end
	compter(modele)
	if PreferencesController.bloque() then
		table.clear(appuis)
	end
	if not modele then
		AnimationController.designer(nil, nil)
		MembreController.designer((SortieController.epave()))
		table.clear(tensions)
		AnimationController.tendre(false)
		priseDebut = nil
		table.clear(appuis)
		table.clear(gardes)
		garder(nil)
		VisionController.alerter(false)
		VisionController.avancer(nil, dt)
		-- À pied dans le hangar : les touches à connaître.
		AideController.montrer(false, {}, {}, if SortieController.tenu() and not tactile then {
			{ Touche = "Sauter", Texte = "vite, plusieurs fois : te dégager", Vif = true },
		} elseif SortieController.aPied() and not tactile and not PreferencesController.bloque() then conseilsAPied() elseif DecorController.arene() or tactile or PreferencesController.bloque() then {} else {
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
	local chaleur, chaud = (modele:GetAttribute("Chaleur") or 0) :: number, modele:GetAttribute("Surchauffe") == true
	local charge = 1 - (prochainTir - maintenant) / canonDe(modele).Recharge
	if chaud then -- la jauge sous le viseur dit quand on pourra de nouveau attaquer
		charge = math.min(charge, (Combat.Surchauffe.Max - chaleur) / (Combat.Surchauffe.Max - Combat.Surchauffe.Retour), 0.99)
	end
	Habillage.allumer(boutonTir, ORANGE, charge >= 1)
	ViseeController.etat(charge)

	local ici = (modele.PrimaryPart :: BasePart).Position
	VisionController.alerter(PartieController.dehors() or MembreController.colleeSur(modele.PrimaryPart :: BasePart) or MembreController.danger(ici, modele.Name))
	VisionController.avancer((EtatRobot.vies(modele)), dt)
	EtatRobot.montrer(schemaMoi, modele, "Ton robot")
	-- Saut en cours : est-il monté assez haut pour écraser ?
	local taille = Taille.de(modele)
	local dessous = workspace:Raycast(ici, Vector3.new(0, -40 * taille, 0), rayonSol)
	local saut = if dessous then dessous.Distance - Arachnide.Racine.Hauteur * taille else 0
	if saut < 1 then
		ecrasePret, aEcrase = false, false
	elseif saut >= Combat.ChuteMin and not aEcrase then
		ecrasePret = true
	end
	local adversaire = if tactile then nil else plusProche(modele, PORTEE_ETAT)
	EtatRobot.montrer(schemaEnnemi, adversaire, if adversaire then tostring(adversaire:GetAttribute("Titre") or "Adversaire") else "")
	placer(tactile)

	local equilibre = ((modele:GetAttribute("Equilibre") or 100) :: number) / 100
	Habillage.remplir(barreEquilibre, equilibre, if equilibre > 0.35 then BLEU else ROUGE)
	chaleur /= Combat.Surchauffe.Max
	Habillage.remplir(barreChaleur, chaleur, if chaud then ROUGE else C.Acier:Lerp(ORANGE, math.clamp(chaleur * 1.6, 0, 1)))
	texteChaleur.Text = if chaud then "Surchauffe" else "Chaleur"
	texteChaleur.TextColor3 = if chaud then ROUGE else C.Blanc
	Habillage.allumer(boutonCoup, ORANGE, not chaud)
	local carburant, elan = PilotageController.turbo()
	Habillage.remplir(barreTurbo, carburant, if carburant > 0.3 then Color3.fromRGB(40, 190, 255) else ORANGE)
	Habillage.allumer(boutonDash, MOUVEMENT, elan >= 1)
	Habillage.allumer(boutonSprint, if PilotageController.lance() then ORANGE else MOUVEMENT, true)
	local mode = modeDe(modele)
	boutonMode.Objet.Visible = boutonMode.Objet.Visible and not canonDe(modele).Balles
	-- La capacité : pleine quand elle est prête ; pendant qu'on s'en sert, la jauge de la carapace se vide.
	local special = modele:GetAttribute("Capacite") :: string?
	if special ~= specialVu then
		specialVu, specialQuand = special, maintenant
	end
	local genre = Capacites.de(Modifs.lire(modele:GetAttribute("Equipement")))
	local fiche = (Capacites :: any)[genre]
	local repos = (modele:GetAttribute("CapaciteRepos") or fiche.Repos) :: number
	local reste = if not special then 0 elseif special == "Vide" then math.clamp((maintenant - specialQuand) / repos, 0, 0.99) elseif special == "Active" and genre == "Carapace" then math.clamp(1 - (maintenant - specialQuand) / Capacites.Carapace.Duree, 0, 1) else 1
	Habillage.remplir(barreSpecial, reste, if special == "Pret" then ORANGE elseif special == "Active" then BLEU else C.Acier)
	texteSpecial.Text = fiche.Nom
	if fiche.Icone ~= iconeVue then
		iconeVue = fiche.Icone
		Habillage.dessiner(iconeSpecial, fiche.Icone)
		Habillage.dessiner(boutonSpecial.Icone :: ImageLabel, fiche.Icone)
	end
	boutonSpecial.Objet.Visible = boutonSpecial.Objet.Visible and special ~= nil
	Habillage.allumer(boutonSpecial, ORANGE, special == "Pret" or special == "Active")
	boutonMode.Texte.Text = if mode == "Rafale" then "RAFALE" else "RAYON"
	Habillage.dessiner(boutonMode.Icone :: ImageLabel, if mode == "Rafale" then "Rafale" else "Rayon")
	local bouclier, casse = EtatRobot.bouclier(modele)
	local sonne = modele:GetAttribute("Etourdi") == true
	local carcasse = modele:GetAttribute("Carcasse") == true
	ViseeController.bouclier(bouclier, if casse then Color3.fromRGB(150, 156, 168) else EffetsController.couleurBouclier(bouclier), not carcasse and (bouclier < 1 or next(gardes) ~= nil))
	Habillage.allumer(boutonBloque, GARDE, not casse)
	boutonBloque.Objet.Visible = boutonBloque.Objet.Visible and not carcasse
	if sonne and not etaitSonne then
		VisionController.troubler(0.55)
	end
	etaitSonne = sonne
	local pattes = (modele:GetAttribute("Pattes") or "99999999") :: string
	local etat = Equilibre.etat(pattes)

	local membre = MembreController.porte(modele)
	local captif = modele:GetAttribute("Captif") ~= nil
	local cible, patteVisee = aPortee(modele)
	local pince = Combat.bras(Equilibre.Pieds, etat.Absentes, 0, false, modele:GetAttribute("Outils") :: string?, true) ~= nil -- un outil ne saisit rien
	local peut = pince and not next(gardes) and not modele:GetAttribute("Chute") and not sonne
	local tend = next(tensions) ~= nil and peut
	AnimationController.tendre(tend)
	local pret = cible ~= nil and maintenant >= prochainArrache and peut and not membre and not captif
	AnimationController.designer(if pret then cible else nil, if pret then patteVisee else nil)
	local lacetVu = ViseeController.regard(modele.PrimaryPart :: BasePart)
	-- Tout ce qui traîne est trop petit pour les pinces d'un géant.
	local pieton = taille == 1 and peut and not membre and not captif and not pret and lacetVu ~= nil and pilotePres(ici, lacetVu)
	local auSol = if taille == 1 and peut and not membre and not captif and not pret and not pieton and lacetVu then MembreController.proche(ici, lacetVu) else nil
	-- Une place vide et une patte à y mettre, tenue ou au sol tout près.
	local remise = taille == 1
		and Equilibre.placeVide(etat.Absentes) ~= nil
		and not next(gardes)
		and not modele:GetAttribute("Chute")
		and not sonne
		and not modele:GetAttribute("Prise")
		and (if membre then MembreController.genre(membre) == "Patte" else MembreController.patteAutour(ici))
	Habillage.allumer(boutonRemettre, SOIN, remise)
	MembreController.designer(auSol)
	local plein = membre ~= nil or captif
	boutonArrache.Texte.Text = if plein then "LANCER" elseif pieton then "ATTRAPER" elseif auSol then "RAMASSER" else "ARRACHER"
	Habillage.dessiner(boutonArrache.Icone :: ImageLabel, if plein then "Lancer" elseif auSol then "Ramasser" else "Arracher")
	Habillage.allumer(boutonArrache, ORANGE, pret or plein or pieton or auSol ~= nil)
	conseiller(modele, {
		Membre = membre,
		Captif = captif,
		Pieton = pieton,
		AuSol = auSol,
		Patte = pret,
		Tend = tend,
		Remettre = remise,
		Ecraser = ecrasePret and adversaire ~= nil,
		Sonne = cible ~= nil and cible:GetAttribute("Etourdi") == true,
		Chaud = chaud,
		Special = adversaire ~= nil or tactile,
	})
end

local function interface()
	local gui = Habillage.ecran("Combat")
	panneau = Habillage.plaque(gui, "Plaque", UDim2.new(0.5, 0, 1, -10), UDim2.fromOffset(Habillage.Jauges.X, Habillage.Jauges.Y))
	panneau.Name = "Etat"
	panneau.AnchorPoint = Vector2.new(0.5, 1)
	panneau.Visible = false
	taillePanneau = Instance.new("UIScale")
	taillePanneau.Parent = panneau

	local function barre(nom: string, icone: string, y: number): (Habillage.Jauge, TextLabel, ImageLabel)
		local image = Habillage.icone(panneau, icone, UDim2.fromOffset(25, y), 18, C.Pale)
		local texte = Habillage.texte(panneau, nom, 17, P.Titre, UDim2.fromOffset(40, y - 10), UDim2.fromOffset(84, 20))
		return Habillage.jauge(panneau, UDim2.fromOffset(126, y - 6), UDim.new(1, -142), 12), texte, image
	end
	barreEquilibre = barre("Équilibre", "Equilibre", 19)
	barreTurbo = barre("Turbos", "Turbo", 40)
	barreChaleur, texteChaleur = barre("Chaleur", "Serie", 61)
	barreSpecial, texteSpecial, iconeSpecial = barre("Filet", "Filet", 82)
	schemaMoi = EtatRobot.nouveau(gui, "MonRobot")
	schemaEnnemi = EtatRobot.nouveau(gui, "Adversaire")
	schemaEnnemi.Cadre.AnchorPoint = Vector2.new(1, 1)
	schemaEnnemi.Cadre.Position = UDim2.new(1, -12, 1, -12)
	for _, schema in { schemaMoi, schemaEnnemi } do
		local e = Instance.new("UIScale")
		e.Parent = schema.Cadre
		table.insert(echelles, e)
	end

	cadreSerie = Habillage.plaque(gui, "Bouton", UDim2.new(0.5, 0, 0, 110), UDim2.fromOffset(300, 32), C.Sombre)
	cadreSerie.Name = "Serie"
	cadreSerie.AnchorPoint = Vector2.new(0.5, 0)
	cadreSerie.Visible = false
	tailleSerie = Instance.new("UIScale")
	tailleSerie.Parent = cadreSerie
	Habillage.icone(cadreSerie, "Serie", UDim2.fromOffset(23, 15), 20)
	texteSerie = Habillage.centrer(Habillage.texte(cadreSerie, "", 16, P.Titre, UDim2.fromOffset(36, 0), UDim2.new(1, -46, 1, -3)))
	message = Habillage.centrer(Habillage.texte(gui, "", 30, P.Choc, UDim2.new(0.5, 0, 0.2, 40), UDim2.new(0.9, 0, 0, 40)))
	message.Name = "Message"
	message.AnchorPoint = Vector2.new(0.5, 0)
	Habillage.ajuster(message, 30) -- « SÉRIE DE 12 ! Grenade gagnée ! » tient sur un petit écran
	Habillage.cerner(message, 2.5)
	message.Visible = false

	local function bouton(nom: string, icone: string, libelle: string, taille: number, x: number, y: number, couleur: Color3, corps: number?): Habillage.Bouton
		local b = Habillage.tactile(gui, nom, icone, libelle, couleur)
		b.Objet.Position = UDim2.new(1, x, 1, y)
		b.Objet.Size = UDim2.fromOffset(taille, taille)
		b.Objet.Visible = false
		table.insert(tactiles, { Bouton = b, Taille = taille, X = x, Y = y, Texte = corps or 15 })
		return b
	end
	boutonCoup = bouton("Coup", "Coup", "COUP", 96, -75, -150, ORANGE, 18)
	boutonArrache = bouton("Arracher", "Arracher", "ARRACHER", 80, -170, -95, ORANGE)
	boutonTir = bouton("Tir", "Tir", "TIR", 68, -165, -190, ORANGE)
	boutonBloque = bouton("Bloquer", "Bloquer", "BLOQUER", 76, -75, -245, GARDE)
	boutonBloque.Objet.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			gardes[entree] = true
		end
	end)
	boutonRemettre = bouton("Remettre", "Remettre", "REMETTRE", 66, -160, -264, SOIN, 13)
	boutonRemettre.Objet.Activated:Connect(remettre)
	boutonSaut = bouton("Saut", "Saut", "SAUT", 78, -258, -68, MOUVEMENT)
	boutonSaut.Objet.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			PilotageController.sauter(entree, true)
		end
	end)
	boutonDash = bouton("Dash", "Dash", "DASH", 64, -246, -156, MOUVEMENT)
	boutonDash.Objet.Activated:Connect(PilotageController.dash)
	boutonSprint = bouton("Sprint", "Sprint", "SPRINT", 64, -340, -62, MOUVEMENT, 14)
	boutonSprint.Objet.Activated:Connect(PilotageController.courir)
	boutonGrenade = bouton("Grenade", "Grenade", "GRENADE", 70, -341, -130, ROUGE, 14)
	boutonGrenade.Objet.Activated:Connect(grenader)
	boutonSpecial = bouton("Special", "Filet", "SPÉCIAL", 66, -322, -198, ORANGE, 14)
	boutonSpecial.Objet.Activated:Connect(specialer)
	boutonMode = bouton("Mode", "Rafale", "RAFALE", 58, -232, -232, C.Acier, 13)
	boutonMode.Objet.Activated:Connect(changerMode)
	boutonTir.Objet.Activated:Connect(tirer)
	boutonCoup.Objet.InputBegan:Connect(function(entree)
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
	boutonArrache.Objet.InputBegan:Connect(function(entree)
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
	panneauVie.Size = UDim2.fromOffset(180, 56)
	local taille = Taille.de(modele)
	panneauVie.StudsOffsetWorldSpace = Vector3.new(0, 11 * taille, 0)
	panneauVie.AlwaysOnTop = true
	panneauVie.MaxDistance = 160 * taille
	panneauVie.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local titre = Habillage.centrer(Habillage.texte(panneauVie, "", 16, P.Titre, UDim2.new(), UDim2.new(1, 0, 0, 20)))
	Habillage.cerner(titre, 1.5)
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
	local plein = Habillage.jauge(panneauVie, UDim2.fromOffset(10, 21), UDim.new(1, -20), 9)
	local plein2 = Habillage.jauge(panneauVie, UDim2.fromOffset(10, 32), UDim.new(1, -20), 5)
	local detail = Habillage.centrer(Habillage.texte(panneauVie, "", 15, P.Gras, UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 17)))
	Habillage.cerner(detail, 1.5)
	local function vie()
		local part, corps = EtatRobot.vies(modele)
		local ecran, casse = EtatRobot.bouclier(modele)
		EtatRobot.remplir(plein2, ecran, casse)
		detail.Text = if modele:GetAttribute("Etourdi") then "SONNÉ" elseif modele:GetAttribute("Vitre") == 0 then "PILOTE À DÉCOUVERT" elseif modele:GetAttribute("Surchauffe") then "SURCHAUFFE" else `Tête {math.ceil(part * 100)} % · Corps {math.ceil(corps * 100)} %`
		Habillage.remplir(plein, part, EtatRobot.couleur(part))
		panneauVie.Enabled = part > 0
	end
	vie()
	for _, nom in { "Tete", "Corps", "Bouclier", "BouclierCasse", "Etourdi", "Vitre", "Surchauffe" } do
		modele:GetAttributeChangedSignal(nom):Connect(vie)
	end
	panneauVie.Parent = racine
end

type Touche = { Zone: string, Arrachee: boolean, Bloque: boolean, Lourd: boolean?, Arme: string?, Outil: string?, Poussee: Vector3? }

local function ecouter()
	local function evenement(nom: string): RemoteEvent
		return ReplicatedStorage:WaitForChild(nom) :: RemoteEvent
	end
	evenement("TirVu").OnClientEvent:Connect(function(modele: Model?, n: number, origine: Vector3, direction: Vector3, source: Model?)
		if modele then
			EffetsController.tir(modele, n, origine, direction, source)
			if not source then
				AnimationController.reculer(modele)
			end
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
		VisionController.pincer(if info.Bloque then 0.1 elseif info.Arrachee or info.Lourd then 0.5 elseif tete then 0.35 else 0.15)
	end
	-- Suites d'une touche sur nous ou par nous. `force` : trouble de la vue si la tête est touchée.
	local function touche(auteur: Model?, cible: Model, info: Touche, force: number)
		if mien(auteur) and auteur ~= cible then
			porter(info)
		end
		-- D'où vient le coup.
		local de, a = if auteur then auteur.PrimaryPart else nil, cible.PrimaryPart
		if mien(cible) and auteur ~= cible and de and a then
			VisionController.indiquer(auteur, de.Position - a.Position, info.Bloque)
		end
		if mien(cible) and info.Zone == "Tete" then
			VisionController.troubler(if info.Bloque then force * 0.25 else force)
		elseif mien(cible) and info.Zone == "Vitre" and not info.Bloque then
			VisionController.secouer(force)
		end
	end
	-- La vitre du pilote est touchée ici.
	local function feler(auteur: Model?, cible: Model, position: Vector3, info: Touche)
		local r, a = cible.PrimaryPart, if auteur then auteur.PrimaryPart else nil
		if info.Zone == "Vitre" and not info.Bloque and r and a then
			local vers = (a.Position - r.Position) * Vector3.new(1, 0, 1)
			EffetsController.feler(position, if vers.Magnitude > 0.1 then vers.Unit else Vector3.yAxis)
		end
	end
	-- Un laser atteint un robot : la carrosserie s'illumine, fond et recule.
	local function bruler(auteur: Model?, cible: Model, position: Vector3, info: Touche, force: number)
		local canon = if auteur then canonDe(auteur) else nil
		local balle, teinte = canon ~= nil and canon.Balles == true, if auteur then EffetsController.teinte(auteur) else nil
		local r, a = cible.PrimaryPart, if auteur then auteur.PrimaryPart else nil
		local vers = if r and a then r.Position - a.Position else Vector3.new(0, -1, 0)
		vers = if vers.Magnitude > 0.1 then vers.Unit else Vector3.new(0, -1, 0)
		if info.Bloque then
			EffetsController.parade(position, -vers)
		else
			local gros = if canon then canon.Gros else 1
			local place = AnimationController.encaisser(cible, position, vers, if balle then force * math.clamp(gros * 0.7, 0.35, 1) else force, force > 0.5 or math.random() < 0.35)
			if balle then
				EffetsController.impactBalle(place, -vers, false, nil, gros)
			elseif force > 0.5 then
				EffetsController.impactRobot(place, -vers, info.Arrachee, teinte)
			else
				EffetsController.ronger(place, -vers, teinte)
			end
			if info.Arrachee then
				EffetsController.arrachage(place)
			end
		end
		if mien(cible) then
			PilotageController.pousser(info.Poussee or Vector3.zero)
			VisionController.secouer((if info.Bloque then 0.2 else 0.25 + 0.35 * force) / (if canon then (canon.Plombs or 1) ^ 0.6 else 1))
		end
	end
	evenement("ImpactVu").OnClientEvent:Connect(function(modele: Model?, n: number, position: Vector3, normale: Vector3, cible: Model?, info: Touche)
		local aMontrer = if modele then EffetsController.finir(`{modele.Name}/{n}`, position) else true
		if cible then
			bruler(modele, cible, position, info, 0.9)
			feler(modele, cible, position, info)
			touche(modele, cible, info, 0.35)
		elseif aMontrer then
			if modele and canonDe(modele).Balles then
				EffetsController.impactBalle(position, normale, true)
			else
				EffetsController.impactLaser(position, normale, nil, if modele then EffetsController.teinte(modele) else nil)
			end
		end
	end)
	-- Capacités : ici, ce qui arrive au joueur lui-même ; le reste est dans CapaciteController.
	evenement("CapaciteVue").OnClientEvent:Connect(function(modele: Model?, etape: string, d: any)
		if not modele then
			return
		elseif d.Traine and d.Tire and mien(d.Tire) then
			PilotageController.trainer(d.Traine, d.Haut)
			VisionController.secouer(0.6)
		elseif mien(modele) and (etape == "Ferme" or etape == "Ouvre") then
			VisionController.secouer(0.35)
		end
		for _, t in d.Touches or (if d.Cible then { d } else {}) do
			local cible: Model? = t.Cible
			local r = if cible then cible.PrimaryPart else nil
			if not (cible and r) then
				continue
			end
			local vers = if modele.PrimaryPart then (r.Position - modele.PrimaryPart.Position) * Vector3.new(1, 0, 1) else Vector3.zero
			vers = if vers.Magnitude > 0.1 then vers.Unit else Vector3.xAxis
			if t.Bloque then
				EffetsController.parade(d.Place or r.Position - vers * 4 + Vector3.yAxis * 2, -vers)
			elseif etape == "Ouvre" then
				EffetsController.impact(r.Position - vers * 2.5 + Vector3.yAxis * 1.5, t.Lourd)
			end
			touche(modele, cible, t, 0.5)
			if mien(cible) then
				PilotageController.pousser(t.Poussee or Vector3.zero)
				VisionController.secouer(if t.Bloque then 0.3 else 0.7)
			end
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
			if math.random() < 0.3 then
				feler(modele, cible, point, info)
			end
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
		local k = Taille.de(modele)
		local de = if direct and k == 1 then cible else modele
		local bas = Vector3.new(0, -Arachnide.Racine.Hauteur * Taille.de(de), 0)
		if bloque then
			local recu = if direct then Vector3.new(0, 1, 0) else -poussee.Unit
			EffetsController.parade(cible.PrimaryPart.Position + Vector3.new(0, 1, 0) + recu * 6, recu)
		end
		if not (bloque and direct) and (k == 1 or os.clock() > ondeGeant) then
			ondeGeant = os.clock() + 0.4 -- un géant en touche plusieurs d'un coup : une seule onde
			EffetsController.onde((de.PrimaryPart :: BasePart).Position + bas, k)
		end
		if (direct or arrachee) and not bloque then
			EffetsController.impact(cible.PrimaryPart.Position + Vector3.new(0, 2, 0), true)
		end
		if modele:GetAttribute("Pilote") == joueur.UserId then
			porter({ Zone = "Corps", Arrachee = arrachee, Bloque = bloque, Lourd = direct })
			if direct then
				ecrasePret, aEcrase = false, true -- il faut retoucher le sol avant de recommencer
				if k == 1 then
					PilotageController.pousser(-poussee.Unit * 10, 15)
				end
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
			elseif info.Outil then
				EffetsController.coupOutil(info.Outil, position, if poussee.Magnitude > 0.1 then poussee.Unit else Vector3.new(0, 1, 0), info.Lourd == true)
			end
			feler(modele, cible, position, info)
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
			EffetsController.abattre()
			VisionController.pincer(1)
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
			feler(modele, cible, position, info)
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
			if Taille.de(modele) == 1 then
				PilotageController.arreter(-poussee.Unit * 7) -- un géant, lui, ne s'arrête pas pour si peu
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
		EffetsController.impact((cible.PrimaryPart :: BasePart).CFrame * (Equilibre.pied(patte) * Taille.de(cible)), false)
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
			if not SortieController.debattre() then
				PartieController.suivant() -- sans robot, on passe au suivant
			end
		else
			appuis.touche = nil
		end
		return nil
	end)
	appui("Laser", tirer)
	appui("Mode", changerMode)
	appui("Grenade", grenader)
	appui("Capacite", specialer)
	PreferencesController.lier("Remettre", function(etat)
		if etat == Enum.UserInputState.Begin then
			if ViseeController.tir() then
				remettre()
			else
				SortieController.monter() -- à pied : dans une épave
			end
		end
		return nil
	end)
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
