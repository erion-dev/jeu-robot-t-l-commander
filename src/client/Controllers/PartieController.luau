--!strict
-- La partie en cours, à l'écran : scores et temps en haut, compte à rebours et résultat au centre, zone dessinée dans l'arène, et caméra
-- sur un autre robot quand on n'en a plus. Tout vient de la fiche ReplicatedStorage.Parties.<carte> (voir PartieService et PartieVue) ;
-- on n'annonce que ce qui change la partie, jamais chaque action.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Modes = require(ReplicatedStorage.Shared.Modes)
local DecorController = require(script.Parent.DecorController)
local EtatRobot = require(script.Parent.EtatRobot)
local Habillage = require(script.Parent.Habillage)
local PartieVue = require(script.Parent.PartieVue)
local PreferencesController = require(script.Parent.PreferencesController)
local SonController = require(script.Parent.SonController)
local ZoneController = require(script.Parent.ZoneController)

local PartieController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local BLANC, ROUGE, BLEU = C.Blanc, C.Rouge, C.Bleu
local COULEURS: { [PartieVue.Camp]: Color3 } = { Moi = BLEU, Eux = ROUGE, Neutre = BLANC }
local MENACE = Color3.fromRGB(255, 70, 50) -- le mur du battle royale
local BRAISE = Color3.fromRGB(255, 176, 60) -- la barre du géant en rage
local CADENCE = 0.1 -- secondes entre deux lectures de la fiche

type Case = { Cadre: ImageLabel, Titre: TextLabel, Valeur: TextLabel, Jauge: Habillage.Jauge }

local joueur = Players.LocalPlayer
local gui: ScreenGui
local barre: Frame
local gauche: Case
local droite: Case
local cadreBoss: ImageLabel -- la vie du géant, sous les scores : sa tête, et dessous son corps
local iconeBoss: ImageLabel
local titreBoss: TextLabel
local vieBoss: TextLabel
local jaugeBoss: Habillage.Jauge
local corpsBoss: Habillage.Jauge
local milieu: TextLabel
local sous: TextLabel
local grand: TextLabel
local petit: TextLabel
local gonfle: UIScale
local bande: Frame -- derrière un résultat, d'un bord à l'autre de l'écran
local lignes: { ImageLabel } = {} -- ses deux bandes de chantier
local boutonVoter: Habillage.Bouton
local boutonSuivant: Habillage.Bouton
local repere: BillboardGui
local but: Attachment -- où flotte le repère vers la zone
local distance: TextLabel

local fiches: Folder?
local vue: PartieVue.Vue?
local prochaine = 0
local dit = "" -- grand texte déjà montré
local sonnee = "" -- état dont le bruit est déjà parti
local dehors = false
local suivi: Model? -- robot regardé quand on n'en a plus
local suiveurs: { () -> () } = {} -- la caméra doit changer de robot
local changements: { () -> () } = {} -- le mode ou l'état change
local voter = function() end -- ouvre le menu
local cache = false -- le menu est ouvert : pas de texte au milieu

local function heure(): number
	return workspace:GetServerTimeNow()
end

-- Fiche de l'arène où l'on est ; nil dans le hangar.
function PartieController.fiche(nom: string?): Configuration?
	return if fiches then fiches:FindFirstChild(nom or DecorController.carte().Nom) :: Configuration? else nil
end

function PartieController.surChangement(faire: () -> ())
	table.insert(changements, faire)
end

function PartieController.demander(...: any)
	local evenement = ReplicatedStorage:FindFirstChild("Partie") :: RemoteEvent?
	if evenement then
		evenement:FireServer(...)
	end
end

-- Quelque chose se joue ici, ou son résultat est encore à l'écran.
function PartieController.encours(): boolean
	return vue ~= nil
end

-- Le menu est ouvert : le résultat ne s'écrit pas dessus.
function PartieController.cacher(oui: boolean)
	cache = oui
	prochaine = 0
end

function PartieController.surVoter(faire: () -> ())
	voter = faire
end

-- Notre robot est hors de la zone du battle royale.
function PartieController.dehors(): boolean
	return dehors
end

-- Couleur d'un robot pour nous : bleu avec nous, rouge contre nous ; nil sans équipes. Un spectateur voit les bleus et les rouges.
function PartieController.couleur(modele: Instance): Color3?
	local camp = (modele:GetAttribute("Equipe") or 0) :: number
	local f = PartieController.fiche()
	if camp == 0 or not f then
		return nil
	end
	return if camp == ((f:GetAttribute(Modes.cle("Camp", joueur.UserId)) or 1) :: number) then BLEU else ROUGE
end

-- ---- Regarder les autres

local function robots(): { Model }
	local liste: { Model } = {}
	local dossier = workspace:FindFirstChild("Robots")
	for _, m in if dossier then dossier:GetChildren() else {} do
		local modele = m :: Model
		if modele.PrimaryPart and not modele:GetAttribute("Detruit") and modele:GetAttribute("Carte") == DecorController.carte().Nom then
			table.insert(liste, modele)
		end
	end
	table.sort(liste, function(a: Model, b: Model): boolean
		return a.Name < b.Name
	end)
	return liste
end

local function regarder(modele: Model?)
	if modele == suivi then
		return
	end
	suivi = modele
	for _, faire in suiveurs do
		faire()
	end
end

-- Robot regardé, quand on n'a pas le sien pendant une partie.
function PartieController.vu(): BasePart?
	return if suivi then suivi.PrimaryPart else nil
end

function PartieController.surVu(faire: () -> ())
	table.insert(suiveurs, faire)
end

function PartieController.suivant()
	if suivi then
		local liste = robots()
		local i = table.find(liste, suivi) or 0
		regarder(liste[i % math.max(#liste, 1) + 1])
	end
end

local function choisir()
	local dossier = workspace:FindFirstChild("Robots")
	local mien = if dossier then dossier:FindFirstChild(`Robot_{joueur.UserId}`) else nil
	if not vue or vue.Etat == "Attente" or mien or joueur:GetAttribute("APied") or not DecorController.arene() then
		regarder(nil)
		return
	elseif suivi and suivi.Parent and not suivi:GetAttribute("Detruit") then
		return
	end
	-- D'abord un allié, puis un joueur, puis n'importe qui.
	local choix: Model?, record = nil, -1
	for _, m in robots() do
		local note = (if PartieController.couleur(m) == BLEU then 2 else 0) + (if (m:GetAttribute("Pilote") or 0) ~= 0 then 1 else 0)
		if note > record then
			choix, record = m, note
		end
	end
	regarder(choix or suivi)
end

-- ---- La zone

local function zoner(f: Configuration?)
	dehors = false
	local v = vue
	local cle = if v and f and f:GetAttribute("ZoneRayon") then v.Mode.Cle else ""
	local montre = false
	if v and f and cle == "Royale" and (v.Etat == "Jeu" or v.Etat == "Fin") then
		local base, final, r = f:GetAttribute("ZoneCentre") :: Vector3, f:GetAttribute("ZoneFinale") :: Vector3, f:GetAttribute("ZoneRayon") :: number
		local debut = (f:GetAttribute("Depuis") or heure()) :: number
		local part, _, avant, suivante = Modes.zone(heure() - debut)
		local centre, ici = Modes.cercle(base, r, final, part)
		if part < 0.999 then
			ZoneController.montrer("Royale", centre, ici, MENACE, base.Y)
		else
			ZoneController.cacher("Royale")
		end
		local dossier = workspace:FindFirstChild("Robots")
		local mien = if dossier then dossier:FindFirstChild(`Robot_{joueur.UserId}`) :: Model? else nil
		local racine = if mien and not mien:GetAttribute("Detruit") then mien.PrimaryPart else nil
		if racine and v.Etat == "Jeu" then
			-- Il est dehors, ou il le sera : on lui montre où aller.
			local apres, bientot = Modes.cercle(base, r, final, suivante)
			local function loin(c: Vector3): number
				return ((racine.Position - c) * Vector3.new(1, 0, 1)).Magnitude
			end
			dehors = loin(centre) > ici
			montre = dehors or (avant < 12 and loin(apres) > bientot)
			if montre then
				but.WorldPosition = Vector3.new(apres.X, base.Y + 9, apres.Z)
				distance.Text = `ZONE · {math.max(math.ceil(loin(apres) - bientot), 0)} m`
				distance.TextColor3 = if dehors then ROUGE:Lerp(BLANC, 0.5 + 0.5 * math.sin(os.clock() * 8)) else BLANC
			end
		end
	else
		ZoneController.cacher("Royale")
	end
	repere.Enabled = montre
	if v and f and cle == "Roi" then
		local centre = f:GetAttribute("ZoneCentre") :: Vector3
		local tient = (f:GetAttribute("Tient") or 0) :: number
		local moi = (f:GetAttribute(Modes.cle("Camp", joueur.UserId)) or 1) :: number
		local couleur = if tient == 0 then BLANC elseif tient == 3 then (if os.clock() * 3 % 1 < 0.5 then BLEU else ROUGE) elseif tient == moi then BLEU else ROUGE
		ZoneController.montrer("Roi", centre, f:GetAttribute("ZoneRayon") :: number, couleur, centre.Y)
	else
		ZoneController.cacher("Roi")
	end
end

-- ---- L'écran

local function ecrire(parent: Instance, nom: string, corps: number, police: Font, place: UDim2, taille: UDim2): TextLabel
	local e = Habillage.centrer(Habillage.texte(parent, "", corps, police, place, taille))
	e.Name = nom
	return e
end

local function case(x: number, aGauche: boolean): Case
	local cadre = Habillage.plaque(barre, "Plaque", UDim2.fromOffset(x, 0), UDim2.fromOffset(160, 46))
	cadre.Name = if aGauche then "Gauche" else "Droite"
	local titre = ecrire(cadre, "Titre", 16, P.Titre, UDim2.fromOffset(if aGauche then 16 else 66, 9), UDim2.fromOffset(78, 20))
	titre.TextXAlignment = if aGauche then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	titre.TextColor3 = C.Pale
	local valeur = ecrire(cadre, "Valeur", 30, P.Choc, UDim2.fromOffset(if aGauche then 94 else 12, 3), UDim2.fromOffset(54, 32))
	Habillage.ajuster(valeur, 30) -- « 10/10 » est long
	valeur.TextXAlignment = if aGauche then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local jauge = Habillage.jauge(cadre, UDim2.fromOffset(12, 36), UDim.new(1, -24), 4)
	jauge.Plein.AnchorPoint = Vector2.new(if aGauche then 0 else 1, 0)
	jauge.Plein.Position = UDim2.fromScale(if aGauche then 0 else 1, 0)
	return { Cadre = cadre, Titre = titre, Valeur = valeur, Jauge = jauge }
end

local function remplir(c: Case, x: PartieVue.Case?)
	c.Cadre.Visible = x ~= nil
	if x then
		c.Titre.Text, c.Valeur.Text = x.Titre, x.Valeur
		c.Valeur.TextColor3 = COULEURS[x.Camp]
		Habillage.remplir(c.Jauge, x.Part, COULEURS[x.Camp])
	end
end

local function bouton(nom: string, y: UDim, taille: UDim2, couleur: Color3, icone: string, faire: () -> ()): Habillage.Bouton
	local b = Habillage.bouton(gui, nom, " ", UDim2.new(UDim.new(0.5, 0), y), taille, couleur, icone)
	b.Objet.AnchorPoint = Vector2.new(0.5, 0)
	b.Objet.Visible = false
	b.Objet.Selectable = false -- à la manette : une touche
	b.Objet.Activated:Connect(function()
		faire()
	end)
	return b
end

-- Où commence ce qui vient sous les scores ; plus bas quand la vie du géant s'y montre.
local HAUT_BOSS = 32
function PartieController.dessous(ecran: Vector2): number
	local k, y = Habillage.scores(ecran)
	return if vue and vue.Boss then y + (HAUT_BOSS + 2) * k else y
end

-- La vie du géant. `tete`, `corps` : de 0 à 1. `rage` : sa barre bat en rouge vif, sans un mot.
function PartieController.viderBoss(v: PartieVue.Vue?, tete: number, corps: number, rage: boolean?)
	local x = if v then v.Boss else nil
	cadreBoss.Visible = x ~= nil
	if x then
		titreBoss.Text = x.Titre
		titreBoss.TextColor3 = COULEURS[x.Camp]
		vieBoss.Text = `{math.ceil(tete * 100)} %`
		local bat = if rage then 0.5 + 0.5 * math.sin(os.clock() * 7) else 0
		Habillage.remplir(jaugeBoss, tete, if rage then MENACE:Lerp(BRAISE, bat) else COULEURS[x.Camp])
		iconeBoss.ImageColor3 = if rage then MENACE:Lerp(BRAISE, bat) else C.Accent
		Habillage.remplir(corpsBoss, corps, EtatRobot.couleur(corps))
	end
end

-- Dessine une vue ; nil : rien ne se joue.
function PartieController.dessiner(v: PartieVue.Vue?)
	barre.Visible = v ~= nil
	local texte = if v and v.Grand then v.Grand else ""
	if texte ~= dit then
		dit = texte
		-- Il arrive un peu trop grand et se pose.
		gonfle.Scale = 1.35
		TweenService:Create(gonfle, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	grand.Text = texte
	grand.Visible = texte ~= "" and not cache
	petit.Text = if v and v.Petit then v.Petit else ""
	petit.Visible = petit.Text ~= "" and not cache
	bande.Visible = v ~= nil and grand.Visible and (v.Etat == "Fin" or v.Etat == "Pause")
	boutonVoter.Objet.Visible = v ~= nil and v.Voter and not cache
	boutonVoter.Texte.Text = "Voter" .. PreferencesController.indice("Invoquer")
	if not v then
		return
	end
	grand.TextColor3 = COULEURS[v.Ton]
	for _, l in lignes do
		l.ImageColor3 = if v.Ton == "Neutre" then C.Accent else COULEURS[v.Ton]
	end
	remplir(gauche, v.Gauche)
	remplir(droite, v.Droite)
	milieu.Text, sous.Text = v.Milieu, v.Sous
	milieu.TextColor3 = if v.Alerte then ROUGE:Lerp(BLANC, 0.5 + 0.5 * math.sin(os.clock() * 7)) else BLANC
end

-- Un bruit par moment important : chaque seconde du compte à rebours, le départ, la zone qui bouge, la fin.
local function sonner(v: PartieVue.Vue?)
	local cle = if not v then ""
		elseif v.Etat == "Compte" and v.Grand and tonumber(v.Grand) then `Compte{v.Grand}`
		elseif v.Etat == "Jeu" and v.Mode.Cle == "Royale" and v.Milieu == "ZONE" then "Zone"
		else v.Etat
	if cle == sonnee then
		return
	end
	local avant = sonnee
	sonnee = cle
	if cle:match("^Compte%d") then
		SonController.jouer("Compte", gui)
	elseif cle == "Zone" then
		SonController.jouer("Zone", gui)
	elseif cle == "Jeu" and avant:match("^Compte") then
		SonController.jouer("Depart", gui)
	elseif cle == "Fin" and v then
		local gagne = v.Ton == "Moi"
		SonController.jouer(if gagne then "Victoire" else "Defaite", gui)
	end
end

local etatVu = ""
local placer = function() end -- ce qui est sous les scores
local avecBoss = false
local function rafraichir()
	local f = PartieController.fiche()
	vue = if f then PartieVue.lire(f:GetAttributes(), joueur.UserId, heure()) else nil
	local cle = if vue then `{vue.Mode.Cle}/{vue.Etat}` else ""
	if cle ~= etatVu then
		etatVu = cle
		for _, faire in changements do
			faire()
		end
	end
	choisir()
	PartieController.dessiner(vue)
	local dossier = if vue and vue.Boss then workspace:FindFirstChild("Robots") else nil
	local boss = if dossier and vue and vue.Boss then dossier:FindFirstChild(vue.Boss.Robot) :: Model? else nil
	local tete, corps, rage = 0, 0, false
	if boss and not boss:GetAttribute("Detruit") then
		tete, corps = EtatRobot.vies(boss)
		rage = boss:GetAttribute("Rage") == true
	end
	PartieController.viderBoss(vue, tete, corps, rage)
	if avecBoss ~= cadreBoss.Visible then
		avecBoss = cadreBoss.Visible
		placer()
	end
	sonner(vue)
	boutonSuivant.Objet.Visible = suivi ~= nil and vue ~= nil and vue.Etat ~= "Fin"
	if suivi then
		local quoi = if vue and PartieVue.attend(vue.Mode, if f then f:GetAttributes() else {}, joueur.UserId) then (if vue.Mode.Cle == "Survie" then "Tu entres à la prochaine vague" else "Tu entres à la prochaine manche")
			else `Tu regardes {suivi:GetAttribute("Titre") or "un robot"}`
		boutonSuivant.Texte.Text = `{quoi} · suivant{PreferencesController.indice("Frapper")}`
	end
end

function PartieController.interface(parent: Instance)
	gui = Habillage.ecran("Partie", 2)

	barre = Instance.new("Frame")
	barre.Name = "Barre"
	barre.AnchorPoint = Vector2.new(0.5, 0)
	barre.Position = UDim2.new(0.5, 0, 0, 50) -- sous les boutons du haut
	barre.Size = UDim2.fromOffset(476, 52)
	barre.BackgroundTransparency = 1
	barre.Visible = false
	barre.Parent = gui
	gauche, droite = case(0, true), case(316, false)
	local centre = Habillage.plaque(barre, "Bouton", UDim2.fromOffset(164, 0), UDim2.fromOffset(148, 52), C.Sombre)
	centre.Name = "Milieu"
	milieu = ecrire(centre, "Temps", 22, P.Choc, UDim2.fromOffset(6, 5), UDim2.new(1, -12, 0, 24))
	Habillage.ajuster(milieu, 26) -- « CHACUN POUR SOI » est long
	sous = ecrire(centre, "Sous", 16, P.Gras, UDim2.fromOffset(6, 28), UDim2.new(1, -12, 0, 17))
	sous.TextColor3 = Color3.fromRGB(222, 227, 235)

	cadreBoss = Habillage.plaque(barre, "Plaque", UDim2.fromOffset(0, 56), UDim2.fromOffset(476, HAUT_BOSS))
	cadreBoss.Name = "Boss"
	cadreBoss.Visible = false
	iconeBoss = Habillage.icone(cadreBoss, "Boss", UDim2.fromOffset(22, 15), 24, C.Accent)
	titreBoss = Habillage.texte(cadreBoss, "", 17, P.Titre, UDim2.fromOffset(40, 5), UDim2.fromOffset(132, 20))
	titreBoss.Name = "Titre"
	Habillage.ajuster(titreBoss, 17) -- un nom de joueur est long
	jaugeBoss = Habillage.jauge(cadreBoss, UDim2.fromOffset(178, 7), UDim.new(1, -238), 11)
	corpsBoss = Habillage.jauge(cadreBoss, UDim2.fromOffset(178, 21), UDim.new(1, -238), 4)
	vieBoss = ecrire(cadreBoss, "Vie", 18, P.Choc, UDim2.new(1, -56, 0, 5), UDim2.fromOffset(46, 20))
	Habillage.ajuster(vieBoss, 18)

	bande = Instance.new("Frame")
	bande.Name = "Bande"
	bande.AnchorPoint = Vector2.new(0.5, 0.5)
	bande.Position = UDim2.new(0.5, 0, 0.36, 12)
	bande.Size = UDim2.new(1, 0, 0, 142)
	bande.BackgroundColor3 = C.Noir
	bande.BackgroundTransparency = 0.25
	bande.BorderSizePixel = 0
	bande.Visible = false
	bande.Parent = gui
	local bords = Instance.new("UIGradient") -- elle s'efface vers les côtés
	bords.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 1) })
	bords.Parent = bande
	for _, y in { 0, 1 } do
		local l = Habillage.danger(bande, UDim2.fromScale(0, y), UDim2.new(1, 0, 0, 9))
		l.AnchorPoint = Vector2.new(0, y)
		bords:Clone().Parent = l
		table.insert(lignes, l)
	end

	grand = ecrire(gui, "Grand", 76, P.Choc, UDim2.fromScale(0.5, 0.36), UDim2.new(0.94, 0, 0, 78))
	grand.AnchorPoint = Vector2.new(0.5, 0.5)
	Habillage.ajuster(grand, 76) -- un nom long rétrécit sur un petit écran
	gonfle = Instance.new("UIScale")
	gonfle.Parent = grand
	petit = ecrire(gui, "Petit", 23, P.Gras, UDim2.new(0.5, 0, 0.36, 34), UDim2.new(0.9, 0, 0, 52))
	petit.AnchorPoint = Vector2.new(0.5, 0)
	petit.TextWrapped = true
	petit.TextTruncate = Enum.TextTruncate.None
	petit.TextYAlignment = Enum.TextYAlignment.Top
	Habillage.cerner(grand, 3)
	Habillage.cerner(petit, 2)
	boutonVoter = bouton("Voter", UDim.new(0.36, 92), UDim2.fromOffset(210, 44), C.Accent, "Choisi", function()
		voter()
	end)
	boutonSuivant = bouton("Suivant", UDim.new(0, 108), UDim2.fromOffset(380, 32), C.Sombre, "Camera", PartieController.suivant)
	boutonSuivant.Texte.FontFace, boutonSuivant.Texte.TextSize = P.Gras, 17

	repere = Instance.new("BillboardGui")
	repere.Name = "VersLaZone"
	repere.AlwaysOnTop = true
	repere.Size = UDim2.fromOffset(150, 40)
	repere.Enabled = false
	repere.ResetOnSpawn = false
	repere.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Habillage.plaque(repere, "Plaque", UDim2.new(), UDim2.fromScale(1, 1))
	distance = ecrire(repere, "Distance", 18, P.Titre, UDim2.new(), UDim2.fromScale(1, 1))
	-- Téléphone étroit : les scores rétrécissent pour laisser la place au schéma du robot, en haut à gauche.
	local echelle = Instance.new("UIScale")
	echelle.Parent = barre
	local function ajuster()
		local ecran = gui.AbsoluteSize + Vector2.new(0, 36) -- la barre de Roblox
		local k, dessous = Habillage.scores(ecran), PartieController.dessous(ecran)
		echelle.Scale = k
		boutonSuivant.Objet.Position = UDim2.new(0.5, 0, 0, dessous)
		-- Un résultat s'écrit au tiers de l'écran, jamais sur les scores.
		local y = math.max(gui.AbsoluteSize.Y * 0.36, dessous + 64)
		grand.Position, petit.Position = UDim2.new(0.5, 0, 0, y), UDim2.new(0.5, 0, 0, y + 34)
		bande.Position, boutonVoter.Objet.Position = UDim2.new(0.5, 0, 0, y + 12), UDim2.new(0.5, 0, 0, y + 92)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
	placer = ajuster
	gui.Parent = parent
	repere.Parent = parent
	ajuster()
end

function PartieController.demarrer()
	local dossier = joueur:WaitForChild("PlayerGui")
	PartieController.interface(dossier)
	but = Instance.new("Attachment")
	but.Name = "VersLaZone"
	but.Parent = workspace.Terrain
	repere.Adornee = but
	task.spawn(function()
		fiches = ReplicatedStorage:WaitForChild("Parties") :: Folder
	end)
	joueur:GetAttributeChangedSignal("Carte"):Connect(function()
		prochaine = 0
	end)
	RunService.Heartbeat:Connect(function()
		local maintenant = os.clock()
		if maintenant >= prochaine then
			prochaine = maintenant + CADENCE
			rafraichir()
		end
		zoner(PartieController.fiche())
	end)
end

return PartieController
