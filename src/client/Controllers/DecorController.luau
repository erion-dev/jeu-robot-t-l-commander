--!strict
-- Habille la carte où se trouve le joueur : pièces du décor, robots géants, lampes, ciel, poussière, portails. Les autres cartes
-- sont cachées. Le serveur n'a posé que les boîtes solides (CarteService) ; rien ici ne compte pour les chocs.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Assets = require(Shared.Assets)
local AbysseFiche = require(Shared.Cartes.AbysseFiche)
local BanquiseFiche = require(Shared.Cartes.BanquiseFiche)
local Demolition = require(Shared.Cartes.Demolition)
local DecorFiche = require(Shared.Cartes.DecorFiche)
local ForgeFiche = require(Shared.Cartes.ForgeFiche)
local GareFiche = require(Shared.Cartes.GareFiche)
local LuneFiche = require(Shared.Cartes.LuneFiche)
local TempeteFiche = require(Shared.Cartes.TempeteFiche)
local UsineFiche = require(Shared.Cartes.UsineFiche)
local Liste = require(Shared.Cartes.Liste)
local Modes = require(Shared.Modes)
local Nage = require(Shared.Cartes.Nage)
local Pieges = require(Shared.Cartes.Pieges)
local Plan = require(Shared.Cartes.Plan)
local Accent = require(Shared.Robots.Arachnide).Couleurs.Accent
local Annonce = require(script.Parent.Annonce)
local Appareil = require(script.Parent.Appareil)
local CielCarte = require(script.Parent.CielCarte)
local Habillage = require(script.Parent.Habillage)
local Modeles = require(script.Parent.Modeles)
local PartieVue = require(script.Parent.PartieVue)
local PreferencesController = require(script.Parent.PreferencesController)
local SonController = require(script.Parent.SonController)
local Ecran = require(ReplicatedFirst.Premier.Ecran)

local DecorController = {}

local ATTENTE = { Debut = 25, Voyage = 12 } -- secondes au plus derrière l'écran de chargement, le temps que tout se télécharge
local MODELES = { Debut = 20, Voyage = 8 } -- dont, au plus, à attendre les modèles du serveur : après, le décor se monte sans, puis se refait
local PEINDRE = 0.2 -- secondes laissées à l'écran pour dessiner un décor neuf avant de le montrer
local MOTS = 0.35 -- secondes avant d'y écrire quelque chose : plus court, on ne voit qu'un fondu
local LEGER = Appareil.leger()
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local PILON = 5.6 -- secondes entre deux coups du marteau-pilon
local BLANC = Color3.new(1, 1, 1)
local NOIR = Color3.fromRGB(12, 13, 16)
local NUIT = Color3.fromRGB(10, 11, 14)

type Anime = { Rang: number, Haut: number, Parts: { { Part: BasePart, Place: CFrame } }, Cadre: CFrame, Genre: string, Phase: number, Pose: boolean?, Nageur: Nage.Nageur, Piece: Plan.Piece }
type Panneau = { Carte: string, Texte: TextLabel }
type Tube = { Lumiere: Light, Force: number, Part: BasePart?, Couleur: Color3, Phase: number, Vu: number? }
type Prete = {
	Carte: Plan.Carte,
	Dossier: Folder,
	Tubes: { Tube },
	Animes: { Anime },
	Ondes: { { Part: BasePart, Cadre: CFrame, Haut: number, Phase: number } },
	Panneaux: { Panneau },
	Jouer: TextLabel?, -- le panneau du portail du milieu
	Coulees: { { Texture: Texture, Vitesse: number, Travers: number? } }, -- motifs du métal en fusion ou de l'eau, qui défilent
	Rais: { { Rayon: Beam, Phase: number } }, -- lumière qui descend de la surface
	Aurore: { { Rayon: Beam, Phase: number, Force: number } }, -- les voiles du ciel polaire
	Voile: number, -- le dernier voile mis à jour
	Air: BasePart?, -- poussière, neige ou pluie : elle suit la caméra, on n'en dessine que là où on regarde
	Gouttes: BasePart?, -- la pluie qui rebondit par terre
	Coups: { { Place: Vector3, Jet: ParticleEmitter } }, -- étincelles des marteaux-pilons
	Bruits: { SonController.Boucle }, -- fond de la carte, métal qui coule
	-- Ce qui montre chaque chose de la carte, dans l'ordre de sa fiche ; les robots : leur numéro, puis celui du segment.
	Rangs: { Pieces: Rang, Robots: { [number]: Rang }, Lampes: Rang, Coulees: Rang, Gerbes: Rang },
	Train: { { Part: BasePart, Place: CFrame } },
	Feux: { BasePart },
	Vue: boolean?, -- déjà montré une fois
	Manque: string?, -- un modèle que le serveur n'a pas encore : le décor sera refait quand il arrivera
	Casses: { [number]: boolean }, -- pièces que le boss a cassées : elles ne bougent plus toutes seules
}
type Rang = { [number]: { BasePart } }

local joueur = Players.LocalPlayer
local parent: Folder
local pretes: { [string]: Prete } = {}
local chantiers: { [string]: boolean } = {} -- décors en train d'être montés
local tranquille: { [string]: boolean } = {} -- ceux qu'on monte d'avance, un peu à chaque image, pour ne pas saccader
local PAQUET = 12 -- pièces de décor par image, dans ce cas
local actuelle: Prete?
local numero = 0 -- voyage en cours : un plus récent l'annule
local rideau: Frame
local avantOuverture: ((Folder) -> ())? -- la cinématique, avant d'ouvrir le rideau la première fois
local entrer: (() -> boolean)? -- l'entrée du robot dans une arène
local premiere = true
local noir = 0 -- panne de courant : 0 à 1
local image = 0
local suites: { (string) -> () } = {} -- à prévenir quand un décor vient d'être monté

function DecorController.carte(): Plan.Carte
	return Liste.Cartes[(joueur:GetAttribute("Carte") or Liste.Accueil) :: string]
end

-- Appelé une fois, écran noir, quand le joueur arrive au hangar en entrant dans le jeu. Le rideau s'ouvre quand `faire` a fini.
function DecorController.surArrivee(faire: (Folder) -> ())
	avantOuverture = faire
end

-- Appelé à chaque arrivée dans une arène, le décor prêt et l'écran noir. S'il rend vrai, il a montré l'arène et ouvert le rideau (`lever`).
function DecorController.surEntree(faire: () -> boolean)
	entrer = faire
end

-- Le rideau disparaît d'un coup : une scène met son propre noir devant.
function DecorController.lever()
	rideau.BackgroundTransparency = 1
	Ecran.cacher(0.25)
end

-- Décor de la carte où l'on est ; nil : pas encore construit.
function DecorController.dossier(): Folder?
	return if actuelle then actuelle.Dossier else nil
end

-- Appelé chaque fois que le décor d'une carte vient d'être monté.
function DecorController.surMonte(faire: (string) -> ())
	table.insert(suites, faire)
end

-- Ce qu'on voit d'un élément de cette carte (Cartes/Demolition) : ses pièces, puis ce qui va avec (lampes, métal qui coule, étincelles).
-- nil : décor pas encore monté.
function DecorController.morceaux(nom: string, e: Demolition.Element): ({ BasePart }?, { BasePart }?)
	local prete = pretes[nom]
	if not prete then
		return nil, nil
	end
	local r = prete.Rangs
	local pieces: { BasePart }, reste: { BasePart } = {}, {}
	local function prendre(dans: { BasePart }, rang: Rang?, numeros: { number })
		for _, i in if rang then numeros else {} do
			for _, p in (rang :: Rang)[i] or {} do
				table.insert(dans, p)
			end
		end
	end
	prendre(pieces, r.Pieces, e.Pieces)
	prendre(pieces, if e.Robot then r.Robots[e.Robot] else nil, e.Segments)
	prendre(reste, r.Lampes, e.Lampes)
	prendre(reste, r.Coulees, e.Coulees)
	prendre(reste, r.Gerbes, e.Gerbes)
	return pieces, reste
end

-- Le train de cette carte et ses feux : les pièces de genre `Train` (vues de son nez, posé au bout de la voie) et `Feu`.
function DecorController.train(nom: string): ({ { Part: BasePart, Place: CFrame } }?, { BasePart }?)
	local prete = pretes[nom]
	if not prete then
		return nil, nil
	end
	return prete.Train, prete.Feux
end

-- Le courant saute : `part` va de 0 (tout est allumé) à 1. Les lampes et les tubes s'éteignent ; il reste les veilleuses orange.
function DecorController.assombrir(part: number)
	local prete = actuelle
	local c = DecorController.carte()
	if not prete or not c.Panne then
		return
	end
	noir = part
	local a = c.Ambiance
	Lighting.Ambient = a.Ambiant:Lerp(NUIT, 0.86 * part)
	Lighting.OutdoorAmbient = a.Dehors:Lerp(NUIT, 0.86 * part)
	Lighting.ExposureCompensation = a.Exposition - 0.35 * part
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Color = a.Air.Couleur:Lerp(NUIT, 0.85 * part)
		air.Decay = a.Air.Fond:Lerp(NUIT, 0.85 * part)
	end
	for i, l in c.Lampes do
		for _, p in if l.Tube then prete.Rangs.Lampes[i] or {} else {} do
			local lampe = p:FindFirstChildWhichIsA("Light")
			if lampe then
				lampe.Brightness = l.Force * (1 - part)
			else
				p.Color = l.Couleur:Lerp(NOIR, part)
			end
		end
	end
	local arene = workspace:FindFirstChild("Arene")
	local source = if arene then arene:FindFirstChild(c.Nom) else nil
	for _, p in if source then source:GetChildren() else {} do
		local couleur = p:GetAttribute("Courant")
		if couleur and p:IsA("BasePart") then
			p.Color = (couleur :: Color3):Lerp(NOIR, 0.94 * part)
		end
	end
end

-- Les pièces animées d'un élément cassé s'arrêtent ; réparé, elles repartent.
function DecorController.figer(nom: string, e: Demolition.Element, oui: boolean)
	local prete = pretes[nom]
	for _, i in if prete then e.Pieces else {} do
		(prete :: Prete).Casses[i] = if oui then true else nil
	end
end

-- Le joueur est-il là où l'on se bat ?
function DecorController.arene(): boolean
	return DecorController.carte().Nom ~= Liste.Accueil
end

-- Les modèles 3D dont cette carte a besoin : le décor commun, les grandes pièces de certaines arènes, les robots géants.
local modeles: { [string]: { string } } = {}
local function modelesDe(c: Plan.Carte): { string }
	local liste = modeles[c.Nom]
	if not liste then
		liste = { "Decor" }
		local voulus: { [string]: boolean } = {}
		for _, p in c.Pieces do
			voulus[p.Nom] = true
		end
		for nom, fiche in { Forge = ForgeFiche, Abysse = AbysseFiche, Banquise = BanquiseFiche, Gare = GareFiche, Usine = UsineFiche, Tempete = TempeteFiche, Lune = LuneFiche } :: { [string]: any } do
			for _, x in fiche.Pieces do
				if voulus[x.Segment] then
					table.insert(liste, nom)
					break
				end
			end
		end
		if #c.Robots > 0 then
			table.insert(liste, "Arachnide")
		end
		modeles[c.Nom] = liste
	end
	return liste
end

-- Ce qu'il faut avoir téléchargé avant de montrer cette carte : son décor, et les robots qu'on y croise.
local function contenu(c: Plan.Carte): { string }
	local liste = table.clone(modelesDe(c))
	for _, nom in if c.Nom == Liste.Accueil then { "Arachnide" } else { "Arachnide", "Chassis", "Modifs" } do
		if not table.find(liste, nom) then
			table.insert(liste, nom)
		end
	end
	return liste
end

-- Part de cette carte déjà téléchargée, de 0 à 1. Ce que le serveur n'a pas n'empêche pas d'ouvrir.
local function telechargee(c: Plan.Carte): number
	local fait, liste = 0, contenu(c)
	for _, nom in liste do
		Modeles.telecharger(nom, true)
		fait += if Modeles.perdu(nom) then 1 else Modeles.part(nom)
	end
	return fait / #liste
end

-- Copie d'une pièce, agrandie de `k` dans le repère `cadre`.
local function copier(piece: Instance, cadre: CFrame, k: Vector3, dans: Instance): (BasePart, CFrame)
	local copie = piece:Clone() :: BasePart
	local place = piece:GetAttribute("Place") :: CFrame
	local tourne = place.Rotation:VectorToObjectSpace(k)
	copie.Size *= Vector3.new(math.abs(tourne.X), math.abs(tourne.Y), math.abs(tourne.Z))
	local ici = CFrame.new(place.Position * k) * place.Rotation
	copie.CFrame = cadre * ici
	copie.CastShadow = copie.Material ~= Enum.Material.Neon and copie.Size.Magnitude > 3
	copie.Parent = dans
	return copie, ici
end

local function forme(taille: Vector3, cadre: CFrame, couleur: Color3, matiere: Enum.Material, dans: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = taille
	p.CFrame = cadre
	p.Color = couleur
	p.Material = matiere
	p.Parent = dans
	return p
end

local DESCENTE = 46 -- studs entre le sol et la lumière d'un tube, au plus
local function eclairer(c: Plan.Carte, dossier: Folder, tubes: { Tube }, rangs: Rang)
	for i, l in c.Lampes do
		local place = l.Place + c.Centre
		local vers = l.Vers
		local p = forme(Vector3.one * 0.2, CFrame.new(place), BLANC, Enum.Material.SmoothPlastic, dossier)
		p.Name = "Lampe"
		p.Transparency = 1
		local lampe: Light
		if vers then
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Front
			spot.Angle = l.Angle or 80
			spot.Range = math.min(l.Portee, 60)
			-- Roblox n'éclaire pas plus loin que 60 studs : sous un haut plafond, la lumière part de plus bas que son tube.
			local loin = (vers - l.Place).Magnitude
			local depart = place + (vers - l.Place).Unit * (if l.Tube then math.max(loin - DESCENTE, 0) else 0)
			p.CFrame = CFrame.lookAt(depart, vers + c.Centre, if (vers - l.Place).Unit:Dot(Vector3.yAxis) < -0.99 then Vector3.xAxis else Vector3.yAxis)
			lampe = spot
		else
			local point = Instance.new("PointLight")
			point.Range = math.min(l.Portee, 60)
			lampe = point
		end
		lampe.Color = l.Couleur
		lampe.Brightness = l.Force
		lampe.Shadows = l.Ombre == true and not LEGER
		lampe.Parent = p
		local tube = if l.Tube then forme(l.Tube, CFrame.new(place), l.Couleur, Enum.Material.Neon, dossier) else nil
		rangs[i] = { p, tube :: BasePart }
		if not Plan.present(c, l.Toit) then
			lampe.Enabled = false
			if tube then
				tube.Transparency = 1
			end
		end
		if l.Clignote then
			table.insert(tubes, { Lumiere = lampe, Force = l.Force, Part = tube, Couleur = l.Couleur, Phase = i * 7.3 })
		end
	end
end

local function bulle(dans: Instance, debit: number, taille: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = `rbxassetid://{Assets.Effets.Bulle}`
	e.Rate = debit * (if LEGER then 0.5 else 1)
	e.Lifetime = NumberRange.new(5, 9)
	e.Speed = NumberRange.new(3, 6)
	e.SpreadAngle = Vector2.new(10, 10)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0.2, 0.5, 0)
	e.Drag = 0.2
	e.Color = ColorSequence.new(Color3.fromRGB(210, 246, 255))
	e.LightEmission = 0.5
	e.LightInfluence = 0.2
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, taille * 0.5, taille * 0.3), NumberSequenceKeypoint.new(1, taille, taille * 0.5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.2), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = dans
	return e
end

-- Sous l'eau : les reflets de la surface dansent sur le sable, et des rayons de lumière descendent en travers.
local function noyer(c: Plan.Carte, prete: Prete)
	local nombre: number? = c.Ambiance.Rais
	if not nombre then
		return
	end
	local sol = forme(Vector3.new(250, 0.1, 250), CFrame.new(c.Centre + Vector3.new(0, 0.12, 0)), BLANC, Enum.Material.SmoothPlastic, prete.Dossier)
	sol.Name = "Reflets"
	sol.Transparency = 1
	for i = 1, if LEGER then 1 else 2 do
		local t = Instance.new("Texture")
		t.Texture = `rbxassetid://{Assets.Effets.Caustique}`
		t.Face = Enum.NormalId.Top
		t.StudsPerTileU, t.StudsPerTileV = if i == 1 then 44 else 61, if i == 1 then 44 else 61
		t.Color3 = Color3.fromRGB(190, 250, 255)
		t.Transparency = if i == 1 then 0.45 else 0.6
		t.ZIndex = i
		t.Parent = sol
		table.insert(prete.Coulees, { Texture = t, Vitesse = if i == 1 then 1.5 else -1.1, Travers = if i == 1 then 0.9 else 1.7 })
	end
	for i = 1, nombre do
		local a, d = i * 2.4, 26 * math.sqrt(i)
		local pied = c.Centre + Vector3.new(math.sin(a) * d, 0, math.cos(a) * d)
		local bas = forme(Vector3.one * 0.2, CFrame.new(pied), BLANC, Enum.Material.SmoothPlastic, prete.Dossier)
		bas.Transparency = 1
		local haut, fin = Instance.new("Attachment"), Instance.new("Attachment")
		haut.Position = Vector3.new(22, 90, 14)
		haut.Parent, fin.Parent = bas, bas
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = haut, fin
		b.Texture = `rbxassetid://{Assets.Effets.Faisceau}`
		b.TextureMode = Enum.TextureMode.Stretch
		b.Width0, b.Width1 = 5 + i % 3 * 3, 13 + i % 4 * 5
		b.Color = ColorSequence.new(Color3.fromRGB(150, 236, 255))
		b.Transparency = NumberSequence.new(0.78, 1)
		b.LightEmission, b.LightInfluence = 1, 0
		b.FaceCamera = true
		b.Segments = 1
		b.Parent = bas
		table.insert(prete.Rais, { Rayon = b, Phase = i * 1.7 })
	end
end

-- Aurore : trois rideaux de lumière très haut, faits de voiles debout qui se recouvrent ; verts en bas, violets en haut.
local VOILES = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 255, 176)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(60, 226, 214)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(116, 120, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 90, 236)),
})
local function voiler(c: Plan.Carte, prete: Prete)
	if not c.Ambiance.Aurore then
		return
	end
	local support = forme(Vector3.one, CFrame.new(c.Centre), BLANC, Enum.Material.SmoothPlastic, prete.Dossier)
	support.Name = "Aurore"
	support.Transparency = 1
	local n = if LEGER then 9 else 18
	for rideau, r in { { 205, 520, 150, 170 }, { 20, 610, 210, 230 }, { 110, 700, 250, 200 } } do
		for i = 1, n do
			local u = (i - 0.5) / n
			local a = math.rad(r[1] + (u - 0.5) * 118)
			local loin = r[2] + math.sin(u * 9 + rideau) * 60
			local bas = Vector3.new(math.sin(a) * loin, r[3] + math.sin(u * 6 + rideau * 2) * 26, math.cos(a) * loin)
			local pied, tete = Instance.new("Attachment"), Instance.new("Attachment")
			pied.Position, tete.Position = bas, bas * Vector3.new(1.06, 1, 1.06) + Vector3.new(0, r[4] * (0.8 + 0.3 * math.sin(i * 1.9)), 0)
			pied.Parent, tete.Parent = support, support
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = pied, tete
			b.Texture = `rbxassetid://{Assets.Effets.Faisceau}`
			b.TextureMode = Enum.TextureMode.Stretch
			b.Width0 = 2.3 * loin * math.rad(118) / n
			b.Width1 = b.Width0 * 1.1
			b.Color = VOILES
			b.Transparency = NumberSequence.new(1)
			b.LightEmission, b.LightInfluence = 1, 0
			b.FaceCamera = true
			b.Segments = 1
			b.Parent = support
			-- Le rideau s'efface à ses deux bouts.
			table.insert(prete.Aurore, { Rayon = b, Phase = i * 0.7 + rideau * 2.6, Force = math.sin(u * math.pi) ^ 0.7 })
		end
	end
end

-- Poussière ou neige qui flotte autour de la caméra ; bulles ou braises qui montent dans toute la carte.
local PRES = 130
local function flotter(c: Plan.Carte, prete: Prete)
	local dossier = prete.Dossier
	local genre = c.Ambiance.Poussiere
	if not genre then
		return
	end
	if genre == "Bulles" then
		local fond = forme(Vector3.new(c.Bord * 2, 1, c.Bord * 2), CFrame.new(c.Centre + Vector3.new(0, 1, 0)), BLANC, Enum.Material.SmoothPlastic, dossier)
		fond.Name = "Bulles"
		fond.Transparency = 1
		bulle(fond, 26, 0.55)
	end
	local braises, neige = genre == "Braises", genre == "Neige"
	local large = if braises then c.Bord * 2 else PRES
	local p = forme(Vector3.new(large, if braises then 1 elseif neige then 2 else 40, large), CFrame.new(c.Centre + Vector3.new(0, if braises then 1 else 12, 0)), BLANC, Enum.Material.SmoothPlastic, dossier)
	p.Name = "Air"
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = `rbxassetid://{Assets.Effets.Halo}`
	e.Rate = (if braises then 34 else 28) * (if LEGER then 0.5 else 1)
	e.Lifetime = if braises then NumberRange.new(4, 7) else NumberRange.new(7, 11)
	e.Speed = if braises then NumberRange.new(2.5, 5) else NumberRange.new(0.2, 0.7)
	e.SpreadAngle = if braises then Vector2.new(18, 18) else Vector2.new(180, 180)
	e.EmissionDirection = Enum.NormalId.Top
	e.Color = ColorSequence.new(if braises then Color3.fromRGB(255, 130, 45) else Color3.fromRGB(255, 226, 196))
	e.LightEmission = 1
	e.LightInfluence = if braises then 0 else 0.4
	e.Size = NumberSequence.new(if braises then 0.16 else 0.13)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, if braises then 0.1 else 0.55),
		NumberSequenceKeypoint.new(0.7, if braises then 0.3 else 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Drag = 0.3
	e.Acceleration = if braises then Vector3.new(0.4, 0.3, 0) else Vector3.zero
	if neige then
		-- Des flocons fins, poussés par le vent.
		e.Rate = if LEGER then 60 else 150
		e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(24, 24)
		e.Speed, e.Lifetime = NumberRange.new(7, 11), NumberRange.new(5, 7)
		e.Acceleration, e.Drag = Vector3.new(2.2, -0.4, 1), 0.1
		e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(Color3.fromRGB(232, 242, 255)), 0.4, 0.6
		e.Size = NumberSequence.new(0.15, 0.2)
	end
	if genre == "Pluie" then
		-- Des traits fins qui tombent en biais, et de petits ronds là où ils touchent le pont.
		e.Texture = `rbxassetid://{Assets.Effets.Trait}`
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Rate = if LEGER then 170 else 420
		e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(3, 3)
		e.Speed, e.Lifetime = NumberRange.new(92, 116), NumberRange.new(0.75, 0.9)
		e.Acceleration, e.Drag = Vector3.new(26, 0, 9), 0
		e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(Color3.fromRGB(188, 210, 236)), 0.35, 0.5
		e.Size = NumberSequence.new(1.5)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.62), NumberSequenceKeypoint.new(1, 0.7) })
		local sol = forme(Vector3.new(90, 0.1, 90), CFrame.new(c.Centre), BLANC, Enum.Material.SmoothPlastic, dossier)
		sol.Name = "Gouttes"
		sol.Transparency = 1
		local g = Instance.new("ParticleEmitter")
		g.Texture = `rbxassetid://{Assets.Effets.Anneau}`
		g.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		g.EmissionDirection = Enum.NormalId.Top
		g.SpreadAngle = Vector2.zero
		g.Speed, g.Lifetime = NumberRange.new(0.02), NumberRange.new(0.28, 0.42)
		g.Rate = if LEGER then 60 else 170
		g.Color, g.LightEmission, g.LightInfluence = ColorSequence.new(Color3.fromRGB(190, 212, 236)), 0.3, 0.6
		g.Size = NumberSequence.new(0.1, 0.9)
		g.Transparency = NumberSequence.new(0.35, 1)
		g.Parent = sol
		prete.Gouttes = sol
	end
	e.Parent = p
	if not braises then
		prete.Air = p
	end
end

-- La torchère : une grande flamme que le vent couche, et la lumière qu'elle jette sur le pont.
local function bruler(c: Plan.Carte, prete: Prete)
	local x = c.Flamme
	if not x then
		return
	end
	local p = forme(Vector3.new(x.Taille * 0.2, 0.2, x.Taille * 0.2), CFrame.new(c.Centre + x.Place), BLANC, Enum.Material.SmoothPlastic, prete.Dossier)
	p.Name = "Flamme"
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = `rbxassetid://{Assets.Effets.Feu}`
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.EmissionDirection = Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(9, 9)
	e.Speed, e.Lifetime = NumberRange.new(x.Taille * 1.1, x.Taille * 1.6), NumberRange.new(0.8, 1.2)
	e.Acceleration = Vector3.new(x.Taille * 0.9, 0, x.Taille * 0.3)
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-30, 30)
	e.Color = ColorSequence.new(BLANC, Color3.fromRGB(255, 150, 70))
	e.LightEmission, e.LightInfluence = 0.8, 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, x.Taille * 0.4), NumberSequenceKeypoint.new(0.4, x.Taille * 0.75), NumberSequenceKeypoint.new(1, x.Taille * 0.5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Rate = if LEGER then 10 else 20
	e.Parent = p
	table.insert(prete.Bruits, SonController.boucle("Torchere", p))
end

-- Métal en fusion : une croûte sombre qui dérive sur le néon, des filets brillants sur ce qui tombe, et des étincelles.
local function fondre(c: Plan.Carte, prete: Prete)
	for i, k in c.Coulees do
		local p = forme(k.Taille + Vector3.new(0.06, 0.06, 0.06), k.Cadre + c.Centre, BLANC, Enum.Material.SmoothPlastic, prete.Dossier)
		p.Name = "Coulee"
		prete.Rangs.Coulees[i] = { p }
		p.Transparency = 1
		for _, face in if k.Chute then { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } else { Enum.NormalId.Top } do
			local t = Instance.new("Texture")
			t.Texture = `rbxassetid://{if k.Chute then Assets.Effets.Coulee else Assets.Effets.Croute}`
			t.Face = face
			t.StudsPerTileU = if k.Chute then 5 else 16
			t.StudsPerTileV = if k.Chute then 9 else 16
			t.ZIndex = 2
			t.Parent = p
			table.insert(prete.Coulees, { Texture = t, Vitesse = k.Vitesse })
		end
	end
	for i, g in c.Gerbes do
		local p = forme(Vector3.new(g.Large, 0.2, g.Large), CFrame.new(c.Centre + g.Place), BLANC, Enum.Material.SmoothPlastic, prete.Dossier)
		p.Name = "Gerbe"
		prete.Rangs.Gerbes[i] = { p }
		p.Transparency = 1
		if g.Bulles then
			bulle(p, 12 * g.Force, 1.1)
			continue
		end
		local e = Instance.new("ParticleEmitter")
		e.Texture = `rbxassetid://{Assets.Effets.Trait}`
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(58, 58)
		e.Speed = NumberRange.new(9, if g.Coup then 34 else 24)
		e.Lifetime = NumberRange.new(0.35, 1.1)
		e.Acceleration = Vector3.new(0, -34, 0)
		e.Drag = 0.6
		e.Color = ColorSequence.new(Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 104, 24))
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) })
		e.Rate = if g.Coup then 0 else 34 * g.Force * (if LEGER then 0.4 else 1)
		e.Parent = p
		if g.Coup then
			table.insert(prete.Coups, { Place = p.Position, Jet = e })
		else
			table.insert(prete.Bruits, SonController.boucle("Coulee", p))
		end
	end
end

local function ecrire(dans: Instance, texte: string, place: UDim2, taille: UDim2, couleur: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = place
	t.Size = taille
	t.FontFace = Habillage.Polices.Choc
	t.TextScaled = true
	t.TextColor3 = couleur
	t.Text = texte
	t.Parent = dans
	return t
end

-- Portail : un voile de lumière à traverser, et au-dessus un panneau. Pour une arène : son nom et le nombre de joueurs. Pour les modes
-- de jeu, tout est bleu, et le panneau montre leurs icônes.
local function ouvrir(porte: Plan.Porte, centre: Vector3, prete: Prete)
	local cadre = porte.Cadre + centre
	local k = porte.Taille
	local but = if porte.Vers then Liste.Cartes[porte.Vers] else nil
	local couleur = if but then Accent else Plan.Bleu
	local voile = forme(Vector3.new(13.6 * k, 13.4 * k, 0.15), cadre * CFrame.new(0, 6.9 * k, 0), couleur, Enum.Material.Neon, prete.Dossier)
	voile.Name = "Voile"
	voile.Transparency = 0.86
	for i = 1, 3 do
		local onde = forme(Vector3.new(13.6 * k, 0.1, 0.2), cadre, couleur, Enum.Material.Neon, prete.Dossier)
		onde.Name = "Onde"
		table.insert(prete.Ondes, { Part = onde, Cadre = cadre, Haut = 13.2 * k, Phase = i / 3 })
	end
	local panneau = forme(Vector3.new(19 * k, 5.4 * k, 0.6), cadre * CFrame.new(0, 25.6 * k, 0.7), NOIR, Enum.Material.Metal, prete.Dossier)
	panneau.Name = "Panneau"
	panneau.CastShadow = true
	for _, y in { 28.4, 22.8 } do
		forme(Vector3.new(19.6 * k, 0.3, 0.8), cadre * CFrame.new(0, y * k, 0.7), couleur, Enum.Material.Neon, prete.Dossier)
	end
	-- L'avant d'un portail (-Z) donne sur le mur : le texte est sur l'autre face, côté salle.
	local ecran = Instance.new("SurfaceGui")
	ecran.Face = Enum.NormalId.Back
	ecran.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	ecran.PixelsPerStud = 30
	ecran.LightInfluence = 0
	ecran.Brightness = 1.4
	ecran.Parent = panneau
	Habillage.filet(ecran, UDim2.fromScale(0.06, 0.62), UDim2.new(0.88, 0, 0, 3), true, couleur)
	if not but then
		prete.Jouer = ecrire(ecran, "MODES DE JEU", UDim2.fromScale(0.04, 0.08), UDim2.fromScale(0.92, 0.5), couleur)
		for i, mode in Modes.Liste do
			Habillage.icone(ecran, mode.Cle, UDim2.fromScale(0.5 + (i - (#Modes.Liste + 1) / 2) * 0.115, 0.77), 58, BLANC)
		end
		return
	end
	ecrire(ecran, but.Titre, UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.54), BLANC)
	local compte = ecrire(ecran, "", UDim2.fromScale(0.04, 0.68), UDim2.fromScale(0.92, 0.24), couleur)
	compte.FontFace = Habillage.Polices.Gras
	table.insert(prete.Panneaux, { Carte = but.Nom, Texte = compte })
end

-- L'enseigne du garage, au fond, et sa plaque au sol : on marche dessus pour l'ouvrir (GarageController).
local function garage(g: { Cadre: CFrame, Zone: CFrame }, centre: Vector3, prete: Prete)
	local cadre = g.Cadre + centre
	local panneau = forme(Vector3.new(20, 4.6, 0.6), cadre * CFrame.new(0, 21, 15.2), NOIR, Enum.Material.Metal, prete.Dossier)
	panneau.Name = "Enseigne"
	local plaque = forme(Vector3.new(10, 0.05, 5.6), g.Zone + centre + Vector3.new(0, 0.19, 0), NOIR, Enum.Material.Metal, prete.Dossier)
	plaque.Name = "Plaque"
	for i, support in { panneau, plaque } do
		local ecran = Instance.new("SurfaceGui")
		ecran.Face = if i == 1 then Enum.NormalId.Front else Enum.NormalId.Top
		ecran.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		ecran.PixelsPerStud = 30
		ecran.LightInfluence = 0
		ecran.Brightness = 1.4
		ecran.Parent = support
		Habillage.icone(ecran, "Garage", UDim2.fromScale(0.17, 0.54), 92, Accent)
		ecrire(ecran, "GARAGE", UDim2.fromScale(0.3, 0.2), UDim2.fromScale(0.64, 0.66), Accent)
	end
end

-- Le plafond d'une carte monte ou redescend (CarteService.lever) : ses blocs suivent le serveur, ses lampes changent ici.
local function lever(nom: string, haut: boolean)
	local c = Liste.Cartes[nom]
	Plan.lever(c, haut)
	local prete = pretes[nom]
	for i, l in if prete then c.Lampes else {} do
		if l.Toit then
			local la = Plan.present(c, l.Toit)
			for _, p in prete.Rangs.Lampes[i] or {} do
				local lampe = p:FindFirstChildWhichIsA("Light")
				if lampe then
					lampe.Enabled = la
				else
					p.Transparency = if la then 0 else 1
				end
			end
		end
	end
end

-- Les traces au sol : un dessin éclairé comme le reste, sur un support invisible.
local function marquer(c: Plan.Carte, dossier: Folder)
	for _, m in c.Marques do
		local p = forme(Vector3.new(m.Large, 0.05, m.Long), m.Cadre + c.Centre, BLANC, Enum.Material.SmoothPlastic, dossier)
		p.Name = "Marque"
		p.Transparency = 1
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Top
		d.Texture = `rbxassetid://{(Assets.Effets :: any)[m.Image]}`
		d.Color3 = m.Teinte or BLANC
		d.Transparency = m.Voile or 0
		d.Parent = p
	end
end

local function construire(c: Plan.Carte): Prete
	local dossier = Instance.new("Folder")
	dossier.Name = c.Nom
	local prete: Prete = { Carte = c, Dossier = dossier, Tubes = {}, Animes = {}, Ondes = {}, Panneaux = {}, Coulees = {}, Rais = {}, Aurore = {}, Voile = 0, Air = nil :: BasePart?, Gouttes = nil :: BasePart?, Coups = {}, Bruits = {}, Train = {}, Feux = {}, Casses = {}, Rangs = { Pieces = {}, Robots = {}, Lampes = {}, Coulees = {}, Gerbes = {} } }
	local rangs = prete.Rangs
	local faites = 0
	local function souffler()
		faites += 1
		if tranquille[c.Nom] and faites % PAQUET == 0 then
			task.wait()
		end
	end
	local sources: { Instance } = {}
	Modeles.attendreTous(modelesDe(c), if premiere then MODELES.Debut else MODELES.Voyage)
	for _, nom in modelesDe(c) do
		local modele = Modeles.la(nom)
		if not modele then
			prete.Manque = nom
		elseif nom ~= "Arachnide" then
			table.insert(sources, modele)
		end
	end
	if #sources > 0 then
		local parNom: { [string]: { Instance } } = {}
		for _, modele in sources do
			for _, piece in modele:GetChildren() do
				local segment = piece:GetAttribute("Segment") :: string
				parNom[segment] = parNom[segment] or {}
				table.insert(parNom[segment], piece)
			end
		end
		for i, p in c.Pieces do
			souffler()
			local cadre = p.Cadre + c.Centre
			rangs.Pieces[i] = {}
			local anime: Anime? = if p.Anime and p.Anime ~= "Train" and p.Anime ~= "Feu" then {
				Rang = i,
				Haut = p.Taille.Y / 1.1, -- course du marteau-pilon
				Parts = {},
				Cadre = cadre,
				Genre = p.Anime,
				Phase = i,
				-- Une queue suit le corps posé juste avant elle.
				Nageur = if p.Anime == "Queue" and #prete.Animes > 0 then prete.Animes[#prete.Animes].Nageur else { Cadre = cadre, Centre = CFrame.new(c.Centre), Phase = i, Gros = p.Nom == "Baleine" },
				Piece = p,
			} else nil
			for _, piece in parNom[p.Nom] or {} do
				local copie, ici = copier(piece, cadre, p.Taille, dossier)
				table.insert(rangs.Pieces[i], copie)
				if p.Anime == "Train" and c.Train then
					table.insert(prete.Train, { Part = copie, Place = (c.Train.Cadre + c.Centre):ToObjectSpace(copie.CFrame) })
				elseif p.Anime == "Feu" and copie.Material == Enum.Material.Neon then
					table.insert(prete.Feux, copie)
				end
				if copie.Material == Enum.Material.Neon then
					copie.Color = p.Lueur or Accent
				elseif p.Teinte then
					local surface = copie:FindFirstChildOfClass("SurfaceAppearance")
					if surface then
						surface.Color = p.Teinte
					end
				end
				if anime then
					table.insert(anime.Parts, { Part = copie, Place = ici })
				end
			end
			if anime then
				table.insert(prete.Animes, anime)
			end
		end
	else
		-- Décor introuvable : on montre au moins les boîtes solides.
		warn("[DecorController] décor introuvable")
		for _, p in workspace:WaitForChild("Arene"):WaitForChild(c.Nom):GetChildren() do
			if p:IsA("BasePart") and p.Name == "Contour" then
				p.Transparency = 0
			end
		end
	end
	local robot = if #c.Robots > 0 then Modeles.la("Arachnide") else nil
	if robot then
		for n, r in c.Robots do
			local k = Vector3.one * r.Echelle
			rangs.Robots[n] = {}
			for s, x in r.Segments do
				souffler()
				rangs.Robots[n][s] = {}
				local cadre = (r.Cadre + c.Centre) * (x.Cadre.Rotation + x.Cadre.Position * r.Echelle)
				for _, piece in robot:GetChildren() do
					if piece:GetAttribute("Segment") == x.Segment then
						local copie = copier(piece, cadre, k, dossier)
						copie:SetAttribute("Geant", r.Echelle > 2)
						table.insert(rangs.Robots[n][s], copie)
					end
				end
			end
		end
	end
	eclairer(c, dossier, prete.Tubes, rangs.Lampes)
	marquer(c, dossier)
	if c.Ambiance.Son then
		table.insert(prete.Bruits, SonController.boucle(c.Ambiance.Son, dossier))
	end
	flotter(c, prete)
	voiler(c, prete)
	noyer(c, prete)
	fondre(c, prete)
	bruler(c, prete)
	for _, porte in c.Portes do
		ouvrir(porte, c.Centre, prete)
	end
	if c.Garage then
		garage(c.Garage, c.Centre, prete)
	end
	if #c.Departs > 0 then
		Demolition.elements(c) -- calculé d'avance : le premier mur cassé ne fait pas attendre
	end
	return prete
end

local function ciel(a: any)
	noir = 0
	Lighting.ClockTime = a.Heure
	Lighting.GeographicLatitude = a.Latitude
	Lighting.Brightness = a.Force
	Lighting.Ambient = a.Ambiant
	Lighting.OutdoorAmbient = a.Dehors
	Lighting.ColorShift_Top = a.Soleil
	Lighting.ExposureCompensation = a.Exposition
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density, air.Offset = a.Air.Densite, a.Air.Decalage
		air.Color, air.Decay = a.Air.Couleur, a.Air.Fond
		air.Glare, air.Haze = a.Air.Eclat, a.Air.Brume
	end
	local teinte = Lighting:FindFirstChild("Teinte") :: ColorCorrectionEffect?
	if teinte then
		teinte.Contrast, teinte.Saturation, teinte.TintColor = a.Teinte.Contraste, a.Teinte.Saturation, a.Teinte.Couleur
	end
	local rayons = Lighting:FindFirstChild("Rayons") :: SunRaysEffect?
	if rayons then
		rayons.Enabled, rayons.Intensity = a.Rayons ~= nil, a.Rayons or 0
	end
	SonController.ambiance(a.Echo, a.Echo == "UnderWater")
	local eclat = Lighting:FindFirstChild("Eclat") :: BloomEffect?
	if eclat then
		eclat.Intensity = a.Eclat
	end
end

-- Remet la lumière de la carte, changée par la cinématique.
function DecorController.eclairer()
	ciel(DecorController.carte().Ambiance)
	CielCarte.mettre(DecorController.carte())
end

-- Les autres cartes sont loin, mais on les verrait au-dessus des murs.
local function cacher(nom: string)
	for _, dossier in workspace:WaitForChild("Arene"):GetChildren() do
		local voile = if dossier.Name == nom then 0 else 1
		for _, p in dossier:GetChildren() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = voile
			end
		end
	end
end

local function compter()
	if not actuelle then
		return
	end
	if actuelle.Jouer then
		-- Le portail du milieu mène à la partie en cours, s'il y en a une.
		local scrutin = ReplicatedStorage:FindFirstChild("Scrutin")
		local mode = if scrutin and scrutin:GetAttribute("Etat") == "Partie" then Modes.ParCle[(scrutin:GetAttribute("Mode") or "") :: string] else nil
		actuelle.Jouer.Text = if mode then `REJOINDRE : {PartieVue.majuscules(mode.Nom)}` else "MODES DE JEU"
	end
	for _, p in actuelle.Panneaux do
		local n = 0
		for _, autre in Players:GetPlayers() do
			if autre:GetAttribute("Carte") == p.Carte then
				n += 1
			end
		end
		local parties = ReplicatedStorage:FindFirstChild("Parties")
		local fiche = if parties then parties:FindFirstChild(p.Carte) else nil
		local mode = if fiche then Modes.ParCle[(fiche:GetAttribute("Mode") or "") :: string] else nil
		p.Texte.Text = if mode then `{PartieVue.majuscules(mode.Nom)} · {n} JOUEUR{if n > 1 then "S" else ""}` elseif n == 0 then Liste.Cartes[p.Carte].Texte elseif n == 1 then "1 JOUEUR DEDANS" else `{n} JOUEURS DEDANS`
	end
end

local function sonner(prete: Prete, oui: boolean)
	for _, x in prete.Bruits do
		SonController.doser(x, if oui then 1 else 0)
	end
end

local refaire: (Plan.Carte) -> ()

-- Le décor de cette carte, monté une seule fois même si on le demande deux fois en même temps.
local function monter(c: Plan.Carte): Prete
	while chantiers[c.Nom] do
		task.wait()
	end
	local prete = pretes[c.Nom]
	if not prete then
		chantiers[c.Nom] = true
		local ok, resultat = pcall(construire, c)
		chantiers[c.Nom] = nil
		if not ok then
			error(resultat, 0)
		end
		prete = resultat
		pretes[c.Nom] = prete
		for _, faire in suites do
			faire(c.Nom)
		end
		if prete.Manque then
			Modeles.guetter(prete.Manque, function()
				refaire(c)
			end)
		end
	end
	return prete
end

-- Le modèle qui manquait est arrivé : le décor est remonté en entier, sans écran noir.
function refaire(c: Plan.Carte)
	local vieux = pretes[c.Nom]
	pretes[c.Nom] = nil
	local ok, prete = pcall(monter, c)
	if not ok then
		warn(`[DecorController] {prete}`)
		pretes[c.Nom] = vieux
		return
	end
	for _, p in workspace:WaitForChild("Arene"):WaitForChild(c.Nom):GetChildren() do
		if p:IsA("BasePart") and p.Name == "Contour" then
			p.Transparency = 1 -- montrées faute de décor
		end
	end
	if actuelle == vieux then
		sonner(vieux, false)
		prete.Dossier.Parent = parent
		actuelle = prete
		sonner(prete, true)
	end
	vieux.Dossier:Destroy()
end

local annoncees: { [string]: boolean } = {} -- dont on a déjà demandé les modèles

-- On va sans doute partir pour cette carte : son décor se monte d'avance, l'écran noir dure d'autant moins.
function DecorController.preparer(nom: string)
	local c = Liste.Cartes[nom]
	if c and not pretes[nom] and not chantiers[nom] then
		tranquille[nom] = true
		task.spawn(monter, c)
	end
	if c and not annoncees[nom] then
		annoncees[nom] = true
		for _, x in contenu(c) do
			Modeles.quand(x, function()
				Modeles.telecharger(x, true)
			end)
		end
	end
end

-- Le hangar est ouvert : le reste se télécharge pendant qu'on s'y promène. D'abord ce que montre le garage.
local function devancer()
	local liste = { "Modifs", "Chassis", Modeles.Peintures, "Armes" }
	if not LEGER then
		for _, nom in { "Forge", "Abysse", "Banquise", "Gare", "Usine", "Tempete", "Lune", "Boss" } do
			table.insert(liste, nom)
		end
	end
	task.spawn(Modeles.attendreTous, { "Modifs", "Chassis" }, MODELES.Voyage)
	for _, nom in liste do
		if nom == Modeles.Peintures then
			Modeles.telecharger(nom)
		else
			Modeles.quand(nom, function()
				Modeles.telecharger(nom)
			end)
		end
	end
end

local function voyager()
	numero += 1
	local ici = numero
	Appareil.attendre()
	local c = DecorController.carte()
	rideau.BackgroundTransparency = 0
	Annonce.cacher()
	local debut = os.clock()
	if not premiere then -- au début du jeu, il est déjà là (premier/Debut)
		Ecran.montrer(c.Titre, c.Texte, MOTS)
	end
	local attente = if premiere then ATTENTE.Debut else ATTENTE.Voyage
	ciel(c.Ambiance)
	CielCarte.mettre(c)
	cacher(c.Nom)
	if actuelle then
		sonner(actuelle, false)
		actuelle.Dossier.Parent = nil
		actuelle = nil
	end
	-- Le compte à rebours de ce qui manque part maintenant, si personne ne l'avait encore demandé.
	task.spawn(Modeles.attendreTous, contenu(c), if premiere then MODELES.Debut else MODELES.Voyage)
	local fini = false
	tranquille[c.Nom] = nil -- s'il se montait sans se presser, il finit tout de suite
	task.spawn(function()
		local ok, resultat = pcall(monter, c)
		if not ok then
			warn(`[DecorController] {resultat}`) -- sans décor, on joue quand même : jamais de noir pour ça
		elseif numero == ici then
			local prete: Prete = resultat
			prete.Dossier.Parent = parent
			actuelle = prete
			sonner(prete, true)
			compter()
		end
		fini = true
	end)
	-- On ouvre quand le décor est monté et téléchargé, et que le personnage est arrivé.
	while numero == ici and os.clock() - debut < attente do
		local personnage = joueur.Character
		local racine = if personnage then personnage:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local part = telechargee(c)
		if fini and racine and Liste.dessus(c, racine.Position) and part >= 1 then
			break
		end
		Ecran.avancer(0.08 + 0.12 * (if fini then 1 else 0) + 0.75 * part)
		task.wait()
	end
	if numero ~= ici then
		return
	end
	if actuelle and not actuelle.Vue then
		actuelle.Vue = true
		task.wait(PEINDRE)
	end
	-- Le reste du jeu finit peut-être de démarrer.
	while premiere and not avantOuverture and os.clock() - debut < 3 do
		task.wait()
	end
	Ecran.avancer(0.96)
	if premiere then
		premiere = false
		task.spawn(devancer)
	end
	local film = avantOuverture
	avantOuverture = nil
	if film and numero == ici and c.Nom == Liste.Accueil and actuelle then
		film(actuelle.Dossier)
	end
	if entrer and numero == ici and DecorController.arene() and entrer() then
		return -- la scène a déjà dit où l'on est
	end
	if numero == ici then
		Ecran.cacher(0.5)
		TweenService:Create(rideau, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		Annonce.montrer(c.Titre, c.Texte)
	end
end

local function interface()
	local gui = Habillage.ecran("Voyage", 20)
	gui.IgnoreGuiInset = true
	rideau = Instance.new("Frame")
	rideau.Size = UDim2.fromScale(1, 1)
	rideau.BackgroundColor3 = NOIR
	rideau.BorderSizePixel = 0
	rideau.Parent = gui
	Annonce.preparer(gui)
	gui.Parent = joueur:WaitForChild("PlayerGui")
end

-- Le marteau-pilon touche son lingot.
local function frapper(prete: Prete, place: Vector3)
	for _, x in prete.Coups do
		if (x.Place - place).Magnitude < 6 and (x.Jet.Parent :: Instance).Parent then
			x.Jet:Emit(if LEGER then 14 else 34)
			SonController.jouer("Pilon", x.Jet.Parent :: Instance)
		end
	end
end

-- Place d'une latte sur son tapis, ou d'un robot à moitié monté qui en fait le tour ; `u` : où il en est, de 0 à 1.
local LARGE_COIN = 9 -- à cette distance d'un angle, il commence à tourner
local function defiler(c: Plan.Carte, p: Plan.Piece, t: number): CFrame
	local avance = p.Avance or 0
	local bande = if p.Tapis then c.Tapis[p.Tapis] else nil
	if bande then
		local u = (avance + t * Pieges.Tapis.Vitesse / bande.Long) % 1
		return (bande.Cadre + c.Centre) * CFrame.new(0, 0, (0.5 - u) * (bande.Long - 5))
	end
	local tour = c.Convoi or { Vector3.zero, Vector3.new(0, 0, 1) }
	local total = 0
	for i, a in tour do
		total += (tour[i % #tour + 1] - a).Magnitude
	end
	local reste = (avance * total + t * Pieges.Tapis.Vitesse) % total
	for i, a in tour do
		local b = tour[i % #tour + 1]
		local long = (b - a).Magnitude
		if reste <= long then
			local vers = (b - a).Unit
			-- Il pivote en passant l'angle, la moitié avant, la moitié après.
			local autre, part = vers, 0
			if long - reste < LARGE_COIN then
				local d = tour[(i + 1) % #tour + 1]
				autre, part = (d - b).Unit, 0.5 * (1 - (long - reste) / LARGE_COIN)
			elseif reste < LARGE_COIN then
				local z = tour[(i - 2) % #tour + 1]
				autre, part = (a - z).Unit, 0.5 * (1 - reste / LARGE_COIN)
			end
			return CFrame.lookAlong(c.Centre + a + vers * reste, vers:Lerp(autre, part))
		end
		reste -= long
	end
	return CFrame.new(c.Centre + tour[1])
end

-- Le bélier d'une presse : il tremble, ses feux passent au rouge, il tombe, il remonte.
local ROUGE = Color3.fromRGB(255, 40, 24)
local function presser(c: Plan.Carte, a: Anime, t: number): CFrame
	local haut, attente = Pieges.presse(c.Presses[a.Piece.Presse or 1], t)
	local arme = attente ~= nil
	if arme ~= a.Pose then
		a.Pose = arme
		for _, x in a.Parts do
			if x.Part.Material == Enum.Material.Neon then
				x.Part.Color = if arme then ROUGE else a.Piece.Lueur or Accent
			end
		end
	end
	local tremble = if arme and haut == 1 then math.sin(t * 70) * 0.14 else 0
	return CFrame.new(tremble, haut * Pieges.Presse.Course + 1, tremble * 0.6)
end

-- Hélices, engrenages, marteaux-pilons, bras qui se balancent, métal qui coule, ondes des portails.
local function animer()
	local prete = actuelle
	if not prete then
		return
	end
	local t = os.clock()
	local serveur = workspace:GetServerTimeNow() -- ce qui fait mal, et ce qui le porte : pareil sur tous les écrans
	image += 1
	local camera = workspace.CurrentCamera
	local vue = if camera then camera.CFrame else CFrame.identity
	local parts: { BasePart }, places: { CFrame } = {}, {}
	for i, a in prete.Animes do
		if prete.Casses[a.Rang] or not a.Parts[1] then
			continue
		end
		-- Loin, ou dans le dos : pas à chaque image.
		local vers = a.Parts[1].Part.Position - vue.Position
		local loin = vers.Magnitude
		local pas = if loin > 80 and vers:Dot(vue.LookVector) < 0 then 4 elseif loin > (if LEGER then 90 else 260) then 2 else 1
		if (image + i) % pas ~= 0 then
			continue
		end
		local tour
		if a.Genre == "Ronde" or a.Genre == "Queue" then
			local cadre = if a.Genre == "Queue" then Nage.queue(a.Nageur, a.Cadre, t) else Nage.place(a.Nageur, t)
			for _, x in a.Parts do
				table.insert(parts, x.Part)
				table.insert(places, cadre * x.Place)
			end
			continue
		end
		if a.Genre == "Tapis" or a.Genre == "Convoi" then
			local cadre = defiler(prete.Carte, a.Piece, serveur)
			for _, x in a.Parts do
				table.insert(parts, x.Part)
				table.insert(places, cadre * x.Place)
			end
			continue
		end
		if a.Genre == "Presse" then
			tour = presser(prete.Carte, a, serveur)
		elseif a.Genre == "Tourne" then
			tour = CFrame.Angles(0, 0, t * 1.6 + a.Phase)
		elseif a.Genre == "Radar" then
			tour = CFrame.Angles(0, t * 0.7, 0)
		elseif a.Genre == "Engrenage" or a.Genre == "Contraire" then
			tour = CFrame.Angles(0, 0, t * (if a.Genre == "Engrenage" then 0.22 else -0.22))
		elseif a.Genre == "Frappe" then
			-- Il monte lentement, attend, et tombe d'un coup.
			local u = (t + a.Phase * 1.9) % PILON
			local haut = if u < 0.5 then 0 elseif u < 3.6 then ((u - 0.5) / 3.1) ^ 1.3 elseif u < PILON - 0.24 then 1 else 1 - ((u - PILON + 0.24) / 0.24) ^ 2
			tour = CFrame.new(0, haut * 10 * a.Haut, 0)
			if u < 0.5 and not a.Pose then
				frapper(prete, a.Cadre.Position)
			end
			a.Pose = u < 0.5
		elseif a.Genre == "Onde" then
			tour = CFrame.Angles(math.sin(t * 0.7 + a.Phase) * 0.06, math.sin(t * 0.4 + a.Phase) * 0.12, math.cos(t * 0.55 + a.Phase * 1.3) * 0.07)
		elseif a.Genre == "Meduse" then
			-- Une poussée, puis elle redescend doucement.
			local u = t * 0.5 + a.Phase
			tour = CFrame.new(math.sin(u * 0.37) * 4, math.sin(u) * 2.4 + math.sin(u * 2) * 0.5, math.cos(u * 0.29) * 4) * CFrame.Angles(math.sin(u * 0.6) * 0.16, u * 0.1, math.cos(u * 0.5) * 0.16)
		else
			tour = CFrame.Angles(0, math.sin(t * 0.35 + a.Phase) * 0.5, 0)
		end
		for _, x in a.Parts do
			table.insert(parts, x.Part)
			table.insert(places, a.Cadre * tour * x.Place)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- Tubes en fin de vie : allumés, avec par moments une rafale de coupures. Jamais un vrai clignotement régulier.
	for _, x in prete.Tubes do
		local u = (t + x.Phase) % 6.1
		local allume = if u < 0.7 then 0.45 + math.abs(math.noise(t * 5, x.Phase)) else 1
		allume = math.clamp(allume, 0.45, 1)
		allume = math.min(allume, 1 - noir)
		if allume == x.Vu then
			continue
		end
		x.Vu = allume
		x.Lumiere.Brightness = x.Force * allume
		if x.Part then
			x.Part.Color = x.Couleur:Lerp(NOIR, 0.75 * (1 - allume))
		end
	end
	for _, k in prete.Coulees do
		k.Texture.OffsetStudsV = (t * k.Vitesse) % k.Texture.StudsPerTileV
		if k.Travers then
			k.Texture.OffsetStudsU = (t * k.Travers) % k.Texture.StudsPerTileU
		end
	end
	for i, r in prete.Rais do
		if (image + i) % 4 ~= 0 then
			continue -- ils changent lentement
		end
		local force = 0.5 + 0.5 * math.sin(t * 0.33 + r.Phase)
		r.Rayon.Transparency = NumberSequence.new(0.94 - 0.2 * force, 1)
	end
	-- Deux voiles par image suffisent : ils changent lentement.
	local voiles = #prete.Aurore
	if voiles > 0 then
		for _ = 1, 2 do
			prete.Voile = prete.Voile % voiles + 1
			local v = prete.Aurore[prete.Voile]
			local force = v.Force * (0.3 + 0.7 * math.noise(t * 0.12 + v.Phase, v.Phase * 0.37, 0.5) ^ 2 * 4 + 0.25 * math.sin(t * 0.5 + v.Phase))
			force = math.clamp(force, 0, 1)
			v.Rayon.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.12, 1 - 0.5 * force),
				NumberSequenceKeypoint.new(0.4, 1 - 0.28 * force),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
	end
	if prete.Air and camera then
		local devant = vue.Position + vue.LookVector * Vector3.new(1, 0, 1) * (PRES * 0.3)
		local genre = prete.Carte.Ambiance.Poussiere
		prete.Air.CFrame = CFrame.new(devant + Vector3.new(0, if genre == "Neige" then 26 elseif genre == "Pluie" then 44 else 6, 0))
		if prete.Gouttes then
			prete.Gouttes.CFrame = CFrame.new(devant.X, prete.Carte.Centre.Y + 0.1, devant.Z)
		end
	end
	for _, onde in prete.Ondes do
		local haut = (t * 0.28 + onde.Phase) % 1
		onde.Part.CFrame = onde.Cadre * CFrame.new(0, 0.2 + haut * onde.Haut, 0)
		onde.Part.Transparency = 0.25 + 0.75 * math.abs(haut * 2 - 1) ^ 3
	end
end

function DecorController.demarrer()
	parent = Instance.new("Folder")
	parent.Name = "Decor"
	parent.Parent = workspace
	interface()
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		while not joueur:GetAttribute("Carte") do
			task.wait()
		end
		joueur:GetAttributeChangedSignal("Carte"):Connect(voyager)
		voyager()
	end)
	RunService.RenderStepped:Connect(animer)
	CielCarte.demarrer()
	-- Le plafond monte pour un combat de boss.
	task.spawn(function()
		local arene = workspace:WaitForChild("Arene")
		for nom, c in Liste.Cartes do
			if c.Toits then
				task.spawn(function()
					local source = arene:WaitForChild(nom)
					source:GetAttributeChangedSignal("Leve"):Connect(function()
						lever(nom, source:GetAttribute("Leve") == true)
					end)
					lever(nom, source:GetAttribute("Leve") == true)
				end)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			compter()
		end
	end)
end

return DecorController
