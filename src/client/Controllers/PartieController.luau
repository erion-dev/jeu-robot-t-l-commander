--!strict
-- La partie en cours, à l'écran : scores et temps en haut, compte à rebours et résultat au centre, zone dessinée dans l'arène, et caméra
-- sur un autre robot quand on n'en a plus. Tout vient de la fiche ReplicatedStorage.Parties.<carte> (voir PartieService et PartieVue) ;
-- on n'annonce que ce qui change la partie, jamais chaque action.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Accent = require(ReplicatedStorage.Shared.Robots.Arachnide).Couleurs.Accent
local Modes = require(ReplicatedStorage.Shared.Modes)
local DecorController = require(script.Parent.DecorController)
local PartieVue = require(script.Parent.PartieVue)
local PreferencesController = require(script.Parent.PreferencesController)
local SonController = require(script.Parent.SonController)
local ZoneController = require(script.Parent.ZoneController)

local PartieController = {}

local FOND = Color3.fromRGB(24, 27, 33)
local BLANC = Color3.new(1, 1, 1)
local ROUGE = Color3.fromRGB(235, 70, 60)
local BLEU = Color3.fromRGB(90, 170, 255)
local COULEURS: { [PartieVue.Camp]: Color3 } = { Moi = BLEU, Eux = ROUGE, Neutre = BLANC }
local MENACE = Color3.fromRGB(255, 70, 50) -- le mur du battle royale
local CADENCE = 0.1 -- secondes entre deux lectures de la fiche

type Case = { Cadre: Frame, Titre: TextLabel, Valeur: TextLabel, Plein: Frame }

local joueur = Players.LocalPlayer
local gui: ScreenGui
local barre: Frame
local gauche: Case
local droite: Case
local milieu: TextLabel
local sous: TextLabel
local grand: TextLabel
local petit: TextLabel
local gonfle: UIScale
local boutonRejouer: TextButton
local boutonSuivant: TextButton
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

-- La partie est finie et son résultat est à l'écran.
function PartieController.finie(): boolean
	return vue ~= nil and vue.Etat == "Fin"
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
	if not vue or vue.Etat == "Attente" or mien or not DecorController.arene() then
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

local function ecrire(parent: Instance, nom: string, corps: number, place: UDim2, taille: UDim2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = nom
	t.BackgroundTransparency = 1
	t.Position = place
	t.Size = taille
	t.Font = Enum.Font.GothamBold
	t.TextSize = corps
	t.TextColor3 = BLANC
	t.Text = ""
	t.Parent = parent
	return t
end

local function arrondir(objet: Instance, rayon: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, rayon)
	c.Parent = objet
end

local function case(x: number, aGauche: boolean): Case
	local cadre = Instance.new("Frame")
	cadre.Name = if aGauche then "Gauche" else "Droite"
	cadre.Position = UDim2.fromOffset(x, 0)
	cadre.Size = UDim2.fromOffset(118, 40)
	cadre.BackgroundColor3 = FOND
	cadre.BackgroundTransparency = 0.2
	cadre.BorderSizePixel = 0
	cadre.Parent = barre
	arrondir(cadre, 10)
	local titre = ecrire(cadre, "Titre", 12, UDim2.fromOffset(if aGauche then 10 else 44, 4), UDim2.fromOffset(64, 28))
	titre.TextXAlignment = if aGauche then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	titre.TextTruncate = Enum.TextTruncate.AtEnd
	local valeur = ecrire(cadre, "Valeur", 22, UDim2.fromOffset(if aGauche then 62 else 6, 3), UDim2.fromOffset(50, 30))
	valeur.TextXAlignment = if aGauche then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local plein = Instance.new("Frame")
	plein.Name = "Plein"
	plein.AnchorPoint = Vector2.new(if aGauche then 0 else 1, 0)
	plein.Position = UDim2.fromOffset(if aGauche then 10 else 108, 34)
	plein.Size = UDim2.fromOffset(0, 3)
	plein.BorderSizePixel = 0
	plein.Parent = cadre
	return { Cadre = cadre, Titre = titre, Valeur = valeur, Plein = plein }
end

local function remplir(c: Case, x: PartieVue.Case?)
	c.Cadre.Visible = x ~= nil
	if x then
		c.Titre.Text, c.Valeur.Text = x.Titre, x.Valeur
		c.Valeur.TextColor3, c.Plein.BackgroundColor3 = COULEURS[x.Camp], COULEURS[x.Camp]
		c.Plein.Size = UDim2.fromOffset(98 * math.clamp(x.Part, 0, 1), 3)
	end
end

local function bouton(nom: string, y: UDim, taille: UDim2, couleur: Color3, faire: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Name = nom
	b.AnchorPoint = Vector2.new(0.5, 0)
	b.Position = UDim2.new(UDim.new(0.5, 0), y)
	b.Size = taille
	b.BackgroundColor3 = couleur
	b.BorderSizePixel = 0
	b.TextColor3 = BLANC
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.Visible = false
	b.Selectable = false -- à la manette : une touche
	b.Parent = gui
	arrondir(b, 10)
	b.Activated:Connect(function()
		faire()
	end)
	return b
end

function PartieController.rejouer()
	if PartieController.finie() then
		PartieController.demander("Rejouer")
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
	grand.Visible = texte ~= ""
	petit.Text = if v and v.Petit then v.Petit else ""
	petit.Visible = petit.Text ~= ""
	boutonRejouer.Visible = v ~= nil and v.Rejouer
	boutonRejouer.Text = "Rejouer" .. PreferencesController.indice("Invoquer")
	if not v then
		return
	end
	grand.TextColor3 = COULEURS[v.Ton]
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
	sonner(vue)
	boutonSuivant.Visible = suivi ~= nil and vue ~= nil and vue.Etat ~= "Fin"
	if suivi then
		boutonSuivant.Text = `Tu regardes {suivi:GetAttribute("Titre") or "un robot"} · suivant{PreferencesController.indice("Frapper")}`
	end
end

function PartieController.interface(parent: Instance)
	gui = Instance.new("ScreenGui")
	gui.Name = "Partie"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2

	barre = Instance.new("Frame")
	barre.Name = "Barre"
	barre.AnchorPoint = Vector2.new(0.5, 0)
	barre.Position = UDim2.new(0.5, 0, 0, 46) -- sous les deux boutons du haut
	barre.Size = UDim2.fromOffset(376, 40)
	barre.BackgroundTransparency = 1
	barre.Visible = false
	barre.Parent = gui
	gauche, droite = case(0, true), case(258, false)
	local centre = Instance.new("Frame")
	centre.Name = "Milieu"
	centre.Position = UDim2.fromOffset(122, 0)
	centre.Size = UDim2.fromOffset(132, 40)
	centre.BackgroundColor3 = FOND
	centre.BackgroundTransparency = 0.2
	centre.BorderSizePixel = 0
	centre.Parent = barre
	arrondir(centre, 10)
	milieu = ecrire(centre, "Temps", 15, UDim2.fromOffset(0, 3), UDim2.new(1, 0, 0, 20))
	sous = ecrire(centre, "Sous", 11, UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 14))
	sous.TextColor3 = Color3.fromRGB(200, 205, 214)

	grand = ecrire(gui, "Grand", 58, UDim2.fromScale(0.5, 0.36), UDim2.new(0.94, 0, 0, 64))
	grand.AnchorPoint = Vector2.new(0.5, 0.5)
	grand.Font = Enum.Font.GothamBlack
	grand.TextScaled = true -- un nom long rétrécit sur un petit écran
	local borne = Instance.new("UITextSizeConstraint")
	borne.MaxTextSize = 58
	borne.Parent = grand
	gonfle = Instance.new("UIScale")
	gonfle.Parent = grand
	petit = ecrire(gui, "Petit", 18, UDim2.new(0.5, 0, 0.36, 36), UDim2.new(0.9, 0, 0, 46))
	petit.AnchorPoint = Vector2.new(0.5, 0)
	petit.TextWrapped = true
	petit.TextYAlignment = Enum.TextYAlignment.Top
	for _, t in { grand, petit } do
		local bord = Instance.new("UIStroke")
		bord.Color = FOND
		bord.Thickness = 2
		bord.Transparency = 0.35
		bord.Parent = t
	end
	boutonRejouer = bouton("Rejouer", UDim.new(0.36, 86), UDim2.fromOffset(190, 40), Accent, PartieController.rejouer)
	boutonSuivant = bouton("Suivant", UDim.new(0, 92), UDim2.fromOffset(340, 30), FOND, PartieController.suivant)
	boutonSuivant.BackgroundTransparency = 0.2
	boutonSuivant.TextSize = 13

	repere = Instance.new("BillboardGui")
	repere.Name = "VersLaZone"
	repere.AlwaysOnTop = true
	repere.Size = UDim2.fromOffset(130, 26)
	repere.Enabled = false
	repere.ResetOnSpawn = false
	distance = ecrire(repere, "Distance", 15, UDim2.new(), UDim2.fromScale(1, 1))
	distance.BackgroundTransparency = 0.25
	distance.BackgroundColor3 = FOND
	arrondir(distance, 8)
	-- Téléphone étroit : les scores rétrécissent pour laisser la place au schéma du robot, en haut à gauche.
	local echelle = Instance.new("UIScale")
	echelle.Parent = barre
	local function ajuster()
		echelle.Scale = math.clamp(gui.AbsoluteSize.X / 800, 0.72, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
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
