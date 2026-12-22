--!strict
-- Montre et anime tous les robots sur cet écran. Le serveur ne connaît que la racine ; les pièces
-- visibles n'existent que chez chaque joueur et sont déplacées ensemble juste avant l'affichage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Robots = ReplicatedStorage.Shared.Robots
local Demarche = require(Robots.Demarche)
local Visee = require(Robots.Visee)
local Equilibre = require(Robots.Equilibre)
local Combat = require(Robots.Combat)
local EffetsController = require(script.Parent.EffetsController)
local EtatRobot = require(script.Parent.EtatRobot)
local ViseeController = require(script.Parent.ViseeController)

local TYPES = {
	Arachnide = { Reglages = require(Robots.Arachnide), Fiche = require(Robots.ArachnideFiche) },
}
local DISTANCE_POUSSIERE = 140
local BRANDIR = 1 -- secondes pendant lesquelles une patte arrachée est brandie

type Piece = { Part: BasePart, Place: CFrame, Segment: string, Patte: number? }
-- Coup, prise ou patte brandie ; `Lacet` dans le monde.
type Geste = { Genre: "Coup" | "Prise" | "Brandir", Debut: number, Lacet: number, Cible: Model?, Patte: number? }
type Visuel = {
	Modele: Model,
	Racine: BasePart,
	Marche: any,
	Visee: any,
	Pieces: { Piece },
	Dossier: Folder,
	Poussiere: { ParticleEmitter },
	Tour: number,
	Absentes: { boolean }?, -- pattes déjà retirées de l'écran
	Recul: number,
	Frappe: number, -- 1 au moment d'arracher, puis retombe à 0
	CoteFrappe: Vector3,
	Fumee: ParticleEmitter,
	Etincelles: ParticleEmitter,
	Bulle: BasePart,
	Garde: number, -- 0 baissée, 1 levée
	BrasGarde: { number },
	Cockpit: boolean, -- tête et corps cachés : c'est notre robot, à la première personne
	Gestes: { [number]: Geste },
	Tenue: { Bras: number, Pieces: { { Part: BasePart, Place: CFrame } }, Fin: number }?, -- patte volée, dans la pince
	Saisie: { Par: Model, Bras: number, Patte: number }?, -- une pince tient notre patte
	Dernier: any, -- segments de l'image précédente
}

local AnimationController = {}
local visuels: { [Model]: Visuel } = {}
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include

local function sol(p: Vector3): number?
	local touche = workspace:Raycast(p + Vector3.new(0, 1, 0), Vector3.new(0, -12, 0), rayon)
	return if touche then touche.Position.Y else nil
end

local function emetteurs(dossier: Folder, nombre: number): { ParticleEmitter }
	local support = Instance.new("Part")
	support.Name = "Poussiere"
	support.Anchored = true
	support.CanCollide = false
	support.CanQuery = false
	support.CanTouch = false
	support.Transparency = 1
	support.Size = Vector3.one
	support.Parent = dossier
	local liste = {}
	for _ = 1, nombre do
		local attache = Instance.new("Attachment")
		attache.Parent = support
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(150, 150, 155))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.65), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.3, 0.55)
		e.Speed = NumberRange.new(1, 3)
		e.SpreadAngle = Vector2.new(75, 75)
		e.Parent = attache
		table.insert(liste, e)
	end
	return liste
end

local function bulle(dossier: Folder): BasePart
	local p = Instance.new("Part")
	p.Name = "Protection"
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.ForceField
	p.Color = Color3.fromRGB(90, 170, 255)
	p.Transparency = 1
	p.Size = Vector3.one * 17
	p.Parent = dossier
	return p
end

local exploser: (Model) -> ()

local function monter(modele: Model)
	local nom = modele:GetAttribute("Robot") :: string
	local genre = (TYPES :: any)[nom]
	local racine = modele:WaitForChild("Racine", 30) :: BasePart?
	local source = ReplicatedStorage:WaitForChild("ModelesRobots"):WaitForChild(nom, 120)
	if not (genre and racine and source and modele.Parent) then
		return
	end
	-- Les pièces d'un dossier déjà arrivé peuvent encore être en route.
	for _, fiche in genre.Fiche.Pieces do
		local piece = source:WaitForChild(fiche.Nom, 30)
		if piece and piece:GetAttribute("Texturee") then
			piece:WaitForChild("Surface", 30)
		end
	end

	local dossier = Instance.new("Folder")
	dossier.Name = modele.Name
	local pieces: { Piece } = {}
	local function ajouter(piece: Instance, segment: string, patte: number?)
		local copie = piece:Clone() :: BasePart
		copie.Parent = dossier
		table.insert(pieces, {
			Part = copie,
			Place = piece:GetAttribute("Place") :: CFrame,
			Segment = segment,
			Patte = patte,
		})
	end
	for _, piece in source:GetChildren() do
		local segment = piece:GetAttribute("Segment") :: string
		if not segment:match("[DG]$") then
			ajouter(piece, segment, nil)
		else
			for i, patte in genre.Reglages.Pattes do
				if patte.Cote == segment:sub(-1) then
					ajouter(piece, segment:sub(1, -2), i)
				end
			end
		end
	end
	local poussiere = emetteurs(dossier, 8)
	local blessure = Instance.new("Attachment")
	blessure.Name = "Blessure"
	blessure.Parent = poussiere[1].Parent and (poussiere[1].Parent :: Instance).Parent
	local fumee = EffetsController.fumee(blessure, 4)
	fumee.Rate = 14
	local etincelles = EffetsController.etincelles(blessure)
	etincelles.Rate = 7
	local _, lacet = racine.CFrame:ToOrientation()
	dossier.Parent = workspace:WaitForChild("Visuels")
	visuels[modele] = {
		Modele = modele,
		Racine = racine,
		Marche = Demarche.new(genre.Reglages, genre.Fiche, racine.CFrame, sol),
		Visee = Visee.new({
			PivotTourelle = genre.Reglages.ReduireTete(genre.Fiche.PivotTourelle),
			InclinaisonTourelle = genre.Fiche.InclinaisonTourelle,
			Tourillon = genre.Fiche.Tourillon,
		}, genre.Reglages.Visee, lacet),
		Cockpit = false,
		Garde = 0,
		BrasGarde = {},
		Pieces = pieces,
		Dossier = dossier,
		Poussiere = poussiere,
		Tour = 0,
		Absentes = nil,
		Recul = 0,
		Frappe = 0,
		CoteFrappe = Vector3.zero,
		Fumee = fumee,
		Etincelles = etincelles,
		Bulle = bulle(dossier),
		Gestes = {},
		Tenue = nil,
		Saisie = nil,
		Dernier = nil,
	}
	if not modele:IsDescendantOf(workspace) or modele:GetAttribute("Detruit") then
		visuels[modele] = nil
		dossier:Destroy()
		return
	end
	modele:GetAttributeChangedSignal("Detruit"):Connect(function()
		exploser(modele)
	end)
end

-- Retire de l'écran les pièces choisies et les laisse tomber en débris.
local function tomber(v: Visuel, choisir: (Piece) -> boolean, vitesse: Vector3, duree: number)
	local garde, tombees = {}, {}
	for _, piece in v.Pieces do
		if choisir(piece) then
			table.insert(tombees, piece.Part)
		else
			table.insert(garde, piece)
		end
	end
	v.Pieces = garde
	local tourne = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 14
	EffetsController.detacher(tombees, vitesse, tourne, duree)
end

-- Jette la patte volée.
local function lacher(v: Visuel)
	local tenue = v.Tenue
	if tenue then
		v.Tenue = nil
		local parts = {}
		for _, piece in tenue.Pieces do
			table.insert(parts, piece.Part)
		end
		local cote = v.Racine.CFrame.RightVector * (if math.random() < 0.5 then -1 else 1)
		EffetsController.detacher(parts, cote * 24 + Vector3.new(0, 16, 0), Vector3.new(6, 9, 4), 14)
	end
end

local function versDehors(v: Visuel, i: number): Vector3
	return v.Racine.CFrame:VectorToWorldSpace(Equilibre.pied(i).Unit) :: Vector3
end

-- Pattes arrachées depuis la dernière image.
local function perdre(v: Visuel, absentes: { boolean })
	local avant = v.Absentes
	if avant == absentes then
		return
	end
	v.Absentes = absentes
	for i, absente in absentes do
		if absente and not (avant and avant[i]) then
			local function patte(piece: Piece): boolean
				return piece.Patte == i
			end
			local voleur = if v.Saisie and v.Saisie.Patte == i then visuels[v.Saisie.Par] else nil
			if avant and voleur and voleur.Dernier and not voleur.Tenue then
				-- La patte reste dans la pince de celui qui l'arrache.
				local bras = (v.Saisie :: any).Bras
				local pince: CFrame = voleur.Dernier.Pattes[bras].Pince
				local garde, volees = {}, {}
				for _, piece in v.Pieces do
					if patte(piece) then
						table.insert(volees, { Part = piece.Part, Place = pince:ToObjectSpace(piece.Part.CFrame) })
						piece.Part.Parent = voleur.Dossier
					else
						table.insert(garde, piece)
					end
				end
				v.Pieces = garde
				voleur.Tenue = { Bras = bras, Pieces = volees, Fin = os.clock() + BRANDIR }
				local geste = voleur.Gestes[bras]
				voleur.Gestes[bras] =
					{ Genre = "Brandir", Debut = os.clock(), Lacet = if geste then geste.Lacet else 0, Cible = nil, Patte = nil }
			elseif avant then
				tomber(v, patte, versDehors(v, i) * 16 + Vector3.new(0, 20, 0), 14)
			else
				-- Déjà perdue avant notre arrivée : rien à montrer.
				local garde = {}
				for _, piece in v.Pieces do
					if patte(piece) then
						piece.Part:Destroy()
					else
						table.insert(garde, piece)
					end
				end
				v.Pieces = garde
			end
		end
	end
end

function exploser(modele: Model)
	local v = visuels[modele]
	if not v then
		return
	end
	visuels[modele] = nil
	lacher(v)
	local centre = v.Racine.Position + Vector3.new(0, 2, 0)
	EffetsController.explosion(centre)
	for i in v.Marche.robot.Pattes do
		tomber(v, function(piece)
			return piece.Patte == i
		end, versDehors(v, i) * (18 + math.random() * 14) + Vector3.new(0, 24 + math.random() * 14, 0), 6)
	end
	tomber(v, function(piece)
		return piece.Segment == "Canon" or piece.Segment == "Tourelle"
	end, Vector3.new(math.random() * 20 - 10, 46, math.random() * 20 - 10), 6)
	tomber(v, function(piece)
		return piece.Segment == "Tete"
	end, Vector3.new(math.random() * 16 - 8, 26, math.random() * 16 - 8), 6)
	tomber(v, function()
		return true
	end, Vector3.new(0, 6, 0), 6)
	v.Dossier:Destroy()
end

-- Recul du canon après un tir.
function AnimationController.reculer(modele: Model)
	local v = visuels[modele]
	if v then
		v.Recul = 1
	end
end

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Où va chaque pince occupée à se battre, pour cette image.
local function gestes(v: Visuel, absentes: { boolean }, dt: number): { [number]: any }
	local maintenant = os.clock()
	local resultat = {}
	local centre = v.Racine.Position
	for i, g in v.Gestes do
		local t = maintenant - g.Debut
		local avant = Combat.direction(g.Lacet, 0)
		if g.Genre == "Coup" then
			-- Armer en hauteur, frapper d'un coup sec, revenir. Assez haut pour se voir à la première personne.
			local x = t / Combat.DureeCoup
			local arme = centre + avant * 4 + Vector3.new(0, 5.2, 0)
			local touche = centre + avant * 7.8 + Vector3.new(0, 1.4, 0)
			resultat[i] = {
				Cible = arme:Lerp(touche, doux((x - 0.25) / 0.2)),
				Part = if x < 0.25 then doux(x / 0.25) else 1 - doux((x - 0.6) / 0.4),
			}
			if x >= 1 then
				v.Gestes[i] = nil
			end
		elseif g.Genre == "Prise" then
			local autre = if g.Cible then visuels[g.Cible] else nil
			local place = centre + avant * 7
			if autre and autre.Dernier and g.Patte then
				place = autre.Dernier.Pattes[g.Patte].Tibia.Position
			end
			resultat[i] = { Cible = place, Part = doux(t / 0.25) }
			if t > Combat.DureePrise + 0.6 then
				v.Gestes[i] = nil
			end
		else
			local haut = centre + avant * 4.5 + Vector3.new(0, 4.5 + math.sin(t * 22) * 0.25, 0)
			resultat[i] = { Cible = haut, Part = 1 - doux((t - BRANDIR) / 0.4) }
			if t > BRANDIR + 0.4 then
				v.Gestes[i] = nil
			end
		end
	end
	-- Garde : les deux pattes de devant se lèvent et se croisent devant la tête.
	v.Garde = math.clamp(v.Garde + (if v.Modele:GetAttribute("Bloque") then dt else -dt) / 0.14, 0, 1)
	if v.Garde > 0 then
		local lacet = (v.Modele:GetAttribute("ViseeLacet") or 0) :: number
		if #v.BrasGarde == 0 then
			local _, cap = v.Racine.CFrame:ToOrientation()
			local un = Combat.bras(Equilibre.Pieds, absentes, lacet - cap, false)
			local deux = Combat.bras(Equilibre.Pieds, absentes, lacet - cap, true)
			v.BrasGarde = if un and deux and un ~= deux then { un, deux } elseif un then { un } else {}
		end
		local avant = Combat.direction(lacet, 0)
		local droite = Vector3.new(-avant.Z, 0, avant.X)
		for _, i in v.BrasGarde do
			if not absentes[i] and not v.Gestes[i] then
				-- Chaque pince passe du côté opposé : les pattes se croisent.
				local cote = if (v.Racine.CFrame:VectorToWorldSpace(Equilibre.pied(i))):Dot(droite) > 0 then -1 else 1
				local place = centre + avant * 5.4 + droite * cote * 0.7 + Vector3.new(0, 4.4, 0)
				resultat[i] = { Cible = place, Part = doux(v.Garde) }
			end
		end
	else
		table.clear(v.BrasGarde)
	end
	-- Notre patte est tenue : elle se tend vers l'attaquant et tremble.
	local saisie = v.Saisie
	if saisie then
		local par = visuels[saisie.Par]
		if par and par.Dernier and v.Dernier then
			local pied = v.Dernier.Pattes[saisie.Patte].Pince.Position
			local vers = par.Dernier.Pattes[saisie.Bras].Pince.Position - pied
			local tremble = Vector3.new(math.sin(maintenant * 47), math.sin(maintenant * 61), math.sin(maintenant * 53)) * 0.18
			resultat[saisie.Patte] = { Cible = pied + vers * 0.25 + tremble, Part = 0.7 }
		end
	end
	return resultat
end

-- Entoure la patte ennemie qu'on peut arracher ; nil : aucune.
local designee: { Modele: Model?, Patte: number?, Contours: { Highlight } } = { Modele = nil, Patte = nil, Contours = {} }
function AnimationController.designer(modele: Model?, patte: number?)
	if modele == designee.Modele and patte == designee.Patte then
		return
	end
	for _, c in designee.Contours do
		c:Destroy()
	end
	designee = { Modele = modele, Patte = patte, Contours = {} }
	local v = if modele then visuels[modele] else nil
	for _, piece in if v and patte then v.Pieces else {} do
		if piece.Patte == patte then
			local c = Instance.new("Highlight")
			c.FillColor = Color3.fromRGB(255, 70, 50)
			c.FillTransparency = 0.55
			c.OutlineColor = Color3.new(1, 1, 1)
			c.Adornee = piece.Part
			c.Parent = piece.Part
			table.insert(designee.Contours, c)
		end
	end
end

function AnimationController.coup(modele: Model, bras: number?, lacet: number)
	local v = visuels[modele]
	if v and bras and not (v.Gestes[bras] and v.Gestes[bras].Genre ~= "Coup") then
		v.Gestes[bras] = { Genre = "Coup", Debut = os.clock(), Lacet = lacet, Cible = nil, Patte = nil }
		v.Frappe = 0.7
		v.CoteFrappe = v.Racine.CFrame:VectorToObjectSpace(Combat.direction(lacet, 0))
	end
end

function AnimationController.saisir(modele: Model, bras: number?, cible: Model, patte: number)
	local v, autre = visuels[modele], visuels[cible]
	if v and autre and bras then
		local vers = autre.Racine.Position - v.Racine.Position
		v.Gestes[bras] =
			{ Genre = "Prise", Debut = os.clock(), Lacet = math.atan2(-vers.X, -vers.Z), Cible = cible, Patte = patte }
		autre.Saisie = { Par = modele, Bras = bras, Patte = patte }
	end
end

-- Fin de la prise. Laisse le temps à l'état des pattes d'arriver avant d'oublier qui tenait quoi.
function AnimationController.relacher(modele: Model, cible: Model, reussi: boolean)
	local v, autre = visuels[modele], visuels[cible]
	if v and not reussi then
		for i, g in v.Gestes do
			if g.Genre == "Prise" then
				v.Gestes[i] = nil
			end
		end
	end
	if autre then
		local saisie = autre.Saisie
		task.delay(if reussi then 0.5 else 0, function()
			if autre.Saisie == saisie then
				autre.Saisie = nil
			end
		end)
	end
end

local function afficher(dt: number)
	local camera = workspace.CurrentCamera
	local parts: { BasePart }, places: { CFrame } = {}, {}
	for _, v in visuels do
		local etat = Equilibre.etat(v.Modele:GetAttribute("Pattes") :: string?)
		perdre(v, etat.Absentes)
		local chute = v.Modele:GetAttribute("Chute") == true
		v.Recul *= math.exp(-9 * dt)
		v.Frappe *= math.exp(-5 * dt)
		-- En tombant, il bascule plus fort du côté où il lui manque des pattes.
		local penche = etat.Penche * (if chute then 1.5 else 1) + v.CoteFrappe * 0.4 * v.Frappe
		local s = v.Marche:avancer(v.Racine.CFrame, dt, {
			Absentes = etat.Absentes,
			Penche = penche,
			Baisse = if chute or not etat.Debout then 1.9 else 0,
			Bras = gestes(v, etat.Absentes, dt),
		})
		v.Dernier = s
		local tete, coque = EtatRobot.vies(v.Modele)
		local pire = math.min(tete, coque)
		v.Fumee.Enabled = pire < 0.5 and not ViseeController.cockpit(v.Racine)
		v.Etincelles.Enabled = pire < 0.25 or etat.Restantes < 5
		;(v.Fumee.Parent :: Attachment).WorldPosition = s.Corps * Vector3.new(0, 5, 0)
		v.Bulle.Transparency = if v.Modele:GetAttribute("Protege") and not v.Cockpit then 0 else 1
		v.Bulle.CFrame = s.Corps * CFrame.new(0, 5, 0)
		-- Son propre robot suit le regard tout de suite ; les autres, la visée reçue du serveur.
		local lacet, site = ViseeController.viser(v.Racine)
		local vise = v.Visee:avancer(
			s.Tete,
			lacet or v.Modele:GetAttribute("ViseeLacet") or v.Visee.lacet,
			site or v.Modele:GetAttribute("ViseeSite") or v.Visee.site,
			dt
		)
		local cockpit = ViseeController.cockpit(v.Racine)
		if cockpit then
			local reglages = v.Marche.robot.Cockpit
			vise.Oeil = s.Corps * Vector3.new(0, reglages.Oeil, 0)
			-- L'arrière du canon reste sous l'image, comme une arme tenue.
			vise.Canon = vise.Canon.Rotation
				+ s.Corps * Vector3.new(0, reglages.Canon, 0)
				- vise.Canon.LookVector * reglages.ReculCanon
		end
		if cockpit ~= v.Cockpit then
			v.Cockpit = cockpit
			for _, piece in v.Pieces do
				local garde = piece.Patte ~= nil or piece.Segment == "Canon"
				piece.Part.LocalTransparencyModifier = if cockpit and not garde then 1 else 0
			end
		end
		ViseeController.suivre(v.Racine, vise.Oeil, vise.Canon, s.Corps, dt)
		vise.Canon *= CFrame.new(0, 0, v.Recul * 0.6)
		for _, piece in v.Pieces do
			local repere = if piece.Patte then s.Pattes[piece.Patte][piece.Segment] else s[piece.Segment] or vise[piece.Segment]
			table.insert(parts, piece.Part)
			table.insert(places, repere * piece.Place)
		end
		local tenue = v.Tenue
		if tenue then
			if os.clock() > tenue.Fin or etat.Absentes[tenue.Bras] then
				lacher(v)
			else
				for _, piece in tenue.Pieces do
					table.insert(parts, piece.Part)
					table.insert(places, s.Pattes[tenue.Bras].Pince * piece.Place)
				end
			end
		end
		if camera and (camera.CFrame.Position - v.Racine.Position).Magnitude < DISTANCE_POUSSIERE then
			for _, position in s.Poses do
				v.Tour = v.Tour % #v.Poussiere + 1
				local e = v.Poussiere[v.Tour];
				(e.Parent :: Attachment).WorldPosition = position
				e:Emit(3)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function AnimationController.demarrer()
	local dossierVisuels = Instance.new("Folder")
	dossierVisuels.Name = "Visuels"
	dossierVisuels.Parent = workspace
	task.spawn(function()
		rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
		local robots = workspace:WaitForChild("Robots")
		robots.ChildAdded:Connect(function(modele)
			monter(modele :: Model)
		end)
		robots.ChildRemoved:Connect(function(modele)
			local v = visuels[modele :: Model]
			if v then
				visuels[modele :: Model] = nil
				v.Dossier:Destroy()
			end
		end)
		for _, modele in robots:GetChildren() do
			task.spawn(monter, modele :: Model)
		end
	end)
	-- Juste après la caméra de Roblox : le canon suit le regard de cette image, sans retard.
	RunService:BindToRenderStep("AfficherRobots", Enum.RenderPriority.Camera.Value + 1, afficher)
end

return AnimationController
