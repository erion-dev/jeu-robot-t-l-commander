--!strict
-- Pièces qui composent l'image d'un robot, vivant (AnimationController) ou détruit (MembreController) : celles du modèle,
-- plus les turbos, le bras du canon et ses résistances, puis ses modifications, son poste de pilotage et ses couleurs (son `Habit`).
-- Chaque pièce a sa place dans le repère de son segment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Robots = ReplicatedStorage.Shared.Robots
local Modifs = require(Robots.Modifs)
local BossFiche = require(Robots.BossFiche)
local ChassisFiche = require(Robots.ChassisFiche)
local ModifsFiche = require(Robots.ModifsFiche)
local Pilote = require(Robots.Pilote)
local Taille = require(Robots.Taille)

local TYPES = {
	Arachnide = { Reglages = require(Robots.Arachnide), Fiche = require(Robots.ArachnideFiche) },
}

-- `Rotor` : pièce qui tourne sur elle-même (lame, foret, barillet).
export type Rotor = { Centre: CFrame, Dedans: CFrame, Axe: Vector3, Angle: number, Repos: number, Vif: number, Allure: number }
-- `Manche` : -1 celui de gauche, 1 celui de droite.
export type Manche = { Cote: number, Centre: CFrame, Dedans: CFrame }
-- `Volet` (pétale de la carapace du crabe) : il se dresse sur sa charnière. `Queue` (du scorpion) : elle balance et frappe.
export type Volet = { Base: CFrame, Dedans: CFrame, Ferme: number }
export type Queue = { Base: CFrame, Dedans: CFrame, Cote: number }
export type Piece = { Part: BasePart, Place: CFrame, Segment: string, Patte: number?, Machoire: number?, Rotor: Rotor?, Manche: Manche?, Volet: Volet?, Queue: Queue? }
-- `Pattes` : équipement des pattes prises à un autre robot ; elles gardent leur blindage et leurs couleurs. `Geant` : il porte son armure.
export type Habit = { Geant: boolean, Equipement: Modifs.Equipement, Outils: string, Poste: boolean, Vitre: number, Pattes: { [number]: Modifs.Equipement } }
export type Assemblage = {
	Pieces: { Piece },
	Voyants: { BasePart }, -- résistances du canon, de l'arrière vers la bouche
	Rails: { Piece }, -- bras du canon, allongé quand il vise vers le bas
}

local RobotPieces = {}

local CYAN = Color3.fromRGB(40, 190, 255)
local BRILLE = 0.3 -- reflet des pièces simples, sans peinture, quand la couleur est métallisée
RobotPieces.Voyants = 5
-- Où est la sortie de chaque turbo, sous le tuyau, dans le repère du corps.
RobotPieces.Turbos = { Vector3.new(-3.05, 4.6, 0), Vector3.new(3.05, 4.6, 0) }

function RobotPieces.genre(nom: string): any
	return (TYPES :: any)[nom]
end

-- Ce que porte ce robot, son épave ou sa patte arrachée, d'après ses attributs.
function RobotPieces.habit(x: Instance): Habit
	local equipement = Modifs.lire(x:GetAttribute("Equipement"))
	local pattes: { [number]: Modifs.Equipement } = {}
	for i = 1, 8 do
		local origine = x:GetAttribute(`Patte{i}`)
		if origine then
			pattes[i] = Modifs.lire(origine)
		end
	end
	return { Geant = Taille.de(x) > 1, Equipement = equipement, Outils = (x:GetAttribute("Outils") or Modifs.outils(equipement)) :: string, Poste = x:GetAttribute("Poste") == true, Vitre = (x:GetAttribute("Vitre") or 100) :: number, Pattes = pattes }
end

-- Modèle envoyé par le serveur, une fois toutes ses pièces arrivées ; nil : il n'existe pas.
local function arrivee(nom: string, pieces: { any }, attente: number): Instance?
	local source = ReplicatedStorage:WaitForChild("ModelesRobots"):WaitForChild(nom, attente)
	if not source then
		return nil
	end
	-- Les pièces d'un dossier déjà arrivé peuvent encore être en route.
	for _, fiche in pieces do
		local piece = source:WaitForChild(fiche.Nom, 30)
		if piece and piece:GetAttribute("Texturee") then
			piece:WaitForChild("Surface", 30)
		end
	end
	return source
end

-- `geant` : attend aussi l'armure du géant.
function RobotPieces.source(nom: string, geant: boolean?): Instance?
	local genre = RobotPieces.genre(nom)
	if not genre then
		return nil
	end
	arrivee("Modifs", ModifsFiche.Pieces, 15) -- sans elles, le robot se montre quand même, sans ses modifications
	arrivee("Chassis", ChassisFiche.Pieces, 15) -- sans elles, tous sont des arachnides
	if geant then
		arrivee("Boss", BossFiche.Pieces, 15)
	end
	return arrivee(nom, genre.Fiche.Pieces, 120)
end

-- Teinte une pièce selon sa zone. La peinture d'origine a déjà sa couleur : une autre se pose sur une version claire et sans couleur,
-- et une couleur métallisée sur une version polie qui brille.
local function peindre(part: BasePart, equipement: Modifs.Equipement)
	local nom = part.Name
	local cle = if nom:match("_Lumiere$") then "Lumiere" elseif nom:match("_Coque$") or nom:match("_Corps$") then "Coque" else "Noyau"
	local couleur, origine, brillante = Modifs.couleur(equipement, cle)
	if origine or (cle ~= "Lumiere" and nom:match("^Boss")) then -- l'armure du géant a sa propre peinture
		return
	end
	part.Color = couleur
	local surface = part:FindFirstChild("Surface")
	local peintures = ReplicatedStorage:FindFirstChild("Peintures")
	local nue = if peintures then peintures:FindFirstChild(`{part:GetAttribute("Peinture") or ""}_{if brillante then "Chrome" else "Nue"}`) else nil
	if surface and nue and cle ~= "Lumiere" then
		surface:Destroy()
		local copie = nue:Clone() :: SurfaceAppearance
		copie.Name = "Surface"
		copie.Color = couleur
		copie.Parent = part
	elseif brillante then
		part.Material, part.Reflectance = Enum.Material.Metal, BRILLE
	end
end

-- La vitre du pilote (tools/modeles/modifs.py) : le verre, deux étages de fissures, et les éclats qui restent accrochés au cadre une fois
-- brisée. Une matière lisse : le verre de Roblox (Glass) cacherait les effets transparents derrière lui.
local VERRE: { [string]: { Couleur: Color3, Voile: number, Reflet: number, Fissure: boolean? } } = {
	Vitre_Verre = { Couleur = Color3.fromRGB(150, 190, 212), Voile = 0.72, Reflet = 0.12 },
	Vitre_Fissures = { Couleur = Color3.fromRGB(240, 247, 252), Voile = 0.2, Reflet = 0, Fissure = true },
	Vitre_Casse = { Couleur = Color3.fromRGB(240, 247, 252), Voile = 0.2, Reflet = 0, Fissure = true },
	Vitre_Eclats = { Couleur = Color3.fromRGB(176, 208, 224), Voile = 0.45, Reflet = 0.2 },
}
local PETITE = 1.6 -- studs : au-dessous, l'ombre d'une pièce ne se voit pas et coûte autant qu'une grande
local FELE, CASSE = 75, 40 -- pour cent : au-dessous, le premier puis le second étage de fissures

-- Montre l'état de la vitre : `reste`, de 0 (brisée) à 100. Rien d'autre que les pièces de VERRE ne change.
function RobotPieces.vitrer(pieces: { Piece }, reste: number)
	for _, p in pieces do
		local v = VERRE[p.Part.Name]
		if v then
			local nom = p.Part.Name
			local la = if nom == "Vitre_Verre" then reste > 0 elseif nom == "Vitre_Fissures" then reste > 0 and reste < FELE elseif nom == "Vitre_Casse" then reste > 0 and reste < CASSE else reste <= 0
			p.Part.Transparency = if la then v.Voile else 1
		end
	end
end

-- Pièce simple ajoutée au modèle.
function RobotPieces.forme(parent: Instance, sorte: Enum.PartType, taille: Vector3, couleur: Color3, matiere: Enum.Material): BasePart
	local p = Instance.new("Part")
	p.Shape = sorte
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = taille
	p.Color = couleur
	p.Material = matiere
	p.Parent = parent
	return p
end

local function copier(parent: Instance, piece: Instance, segment: string, patte: number?, habit: Habit): Piece
	local copie = piece:Clone() :: BasePart
	local verre = VERRE[piece.Name]
	if verre then
		copie.Color, copie.Material, copie.Reflectance, copie.CastShadow = verre.Couleur, if verre.Fissure then Enum.Material.Neon else Enum.Material.SmoothPlastic, verre.Reflet, false
	else
		peindre(copie, habit.Equipement)
		copie.CastShadow = copie.Size.Magnitude > PETITE
	end
	copie.Parent = parent
	local place = piece:GetAttribute("Place") :: CFrame
	return {
		Part = copie,
		Place = place,
		Segment = segment,
		Patte = patte,
		Machoire = if piece.Name:match("_Int$") then -1 elseif piece.Name:match("_Ext$") then 1 else nil,
		Rotor = nil,
	}
end

-- Monte une modification (nom de tools/modeles/modifs.py) sur ce segment.
local function monterModif(parent: Instance, nom: string, segment: string, patte: number?, habit: Habit, liste: { Piece })
	local source = (ReplicatedStorage :: any).ModelesRobots:FindFirstChild(if nom:match("^Boss") then "Boss" else "Modifs")
	local axe = (ModifsFiche.Axes :: { [string]: Vector3 })[nom]
	for _, piece in if source then source:GetChildren() else {} do
		if piece:GetAttribute("Segment") ~= nom then
			continue
		end
		-- Le manche est le seul en double : un pour chaque main.
		for _, cote in if nom == "PosteManche" then { 1, -1 } else { 1 } do
			local p = copier(parent, piece, segment, patte, habit)
			if axe then
				local centre = CFrame.new(axe.X * cote, axe.Y, axe.Z)
				if nom == "PosteManche" then
					p.Manche = { Cote = cote, Centre = centre, Dedans = p.Place }
				end
				local tourne = Modifs.Tournantes[nom]
				if tourne then
					p.Rotor = { Centre = centre, Dedans = p.Place, Axe = tourne.Axe, Angle = 0, Repos = tourne.Repos, Vif = tourne.Vif, Allure = 0 }
				end
				p.Place = centre * p.Place
			end
			table.insert(liste, p)
		end
	end
end

-- Pièces d'un autre robot que l'arachnide (tools/modeles/chassis.py), posées sur ce segment. Les volets et les queues vont par plusieurs.
local function monterChassis(parent: Instance, nom: string, segment: string, patte: number?, habit: Habit, liste: { Piece })
	local source = (ReplicatedStorage :: any).ModelesRobots:FindFirstChild("Chassis")
	local axes = ChassisFiche.Axes :: { [string]: Vector3 }
	for _, piece in if source then source:GetChildren() else {} do
		if piece:GetAttribute("Segment") ~= nom then
			continue
		end
		local function poser(): Piece
			local p = copier(parent, piece, segment, patte, habit)
			p.Machoire = if nom:match("Int$") then -1 elseif nom:match("Ext$") then 1 else nil
			table.insert(liste, p)
			return p
		end
		if nom:match("Volet$") then
			for n, v in Modifs.Volets do
				local axe = axes[`Volet{n - 1}`]
				for _, cote in if v.Angle == 0 then { 1 } else { 1, -1 } do
					local p = poser()
					p.Volet = { Base = CFrame.new(axe.X * cote, axe.Y, axe.Z) * CFrame.Angles(0, -cote * math.rad(v.Angle), 0), Dedans = p.Place, Ferme = v.Ferme }
					RobotPieces.fermer(p, 0)
				end
			end
		elseif nom:match("Queue$") then
			for _, cote in { 1, -1 } do
				local p = poser()
				p.Queue = { Base = CFrame.new(axes.Queue.X * cote, axes.Queue.Y, axes.Queue.Z) * CFrame.Angles(0, 0, -cote * Modifs.Queues.Penche), Dedans = p.Place, Cote = cote }
				RobotPieces.balancer(p, 0, 0)
			end
		else
			poser()
		end
	end
end

-- Volet de la carapace : `part`, de 0 (ouvert, couché au-dessus des pattes) à 1 (dressé).
function RobotPieces.fermer(piece: Piece, part: number)
	local v = piece.Volet
	if v then
		piece.Place = v.Base * CFrame.Angles(v.Ferme * part, 0, 0) * v.Dedans
	end
end

-- Queue du scorpion : `avant` la penche vers l'avant (elle frappe), `cote` sur le côté. En radians.
function RobotPieces.balancer(piece: Piece, avant: number, cote: number)
	local q = piece.Queue
	if q then
		piece.Place = q.Base * CFrame.Angles(-avant, 0, cote) * q.Dedans
	end
end

-- Ce robot est-il autre chose qu'une arachnide, et ses pièces sont-elles arrivées ?
local function chassis(nom: string?): any
	local source = (ReplicatedStorage :: any).ModelesRobots:FindFirstChild("Chassis")
	return if source and nom then Modifs.PiecesChassis[nom] else nil
end

-- Une pièce de l'arachnide que ce robot remplace par la sienne.
local function remplacee(nom: string): boolean
	for _, motif in Modifs.Cache do
		if nom:match(motif) then
			return true
		end
	end
	return false
end

-- Un manche du poste de pilotage suit la main du pilote.
function RobotPieces.pencher(piece: Piece, gauche: Vector2, droite: Vector2)
	local m = piece.Manche
	if m then
		piece.Place = m.Centre * Pilote.manche(if m.Cote < 0 then gauche else droite) * m.Dedans
	end
end

-- Pièces qui tournent. `vif` : elle sert en ce moment.
function RobotPieces.tourner(piece: Piece, vif: boolean, dt: number)
	local r = piece.Rotor
	if r then
		r.Allure += ((if vif then r.Vif else r.Repos) - r.Allure) * (1 - math.exp(-(if vif then 20 else 3) * dt))
		r.Angle = (r.Angle + r.Allure * dt) % (2 * math.pi)
		piece.Place = r.Centre * CFrame.fromAxisAngle(r.Axe, r.Angle) * r.Dedans
	end
end

-- Modifications montées sur les segments `sur` : toute la liste de Modifs.Montages pour cet équipement.
local function montages(habit: Habit): { { string } }
	local liste = {}
	for emplacement, choix in Modifs.Montages do
		for _, m in choix[habit.Equipement[emplacement]] or {} do
			table.insert(liste, m)
		end
	end
	return liste
end

-- Pièces d'une patte de ce côté (D ou G), avec ce qu'elle porte au bout (Modifs.bout ; nil : une pince) et ce qui est monté dessus.
-- `robot` : tout ce que porte le robot.
function RobotPieces.membre(parent: Instance, source: Instance, cote: string, i: number?, bout: string?, robot: Habit, liste: { Piece })
	local habit = table.clone(robot)
	habit.Equipement = if i then robot.Pattes[i] or robot.Equipement else robot.Equipement
	local autre = chassis(habit.Equipement.Chassis)
	local griffe = chassis(Modifs.Griffes[bout or ""])
	local outil = if Modifs.Griffes[bout or ""] then nil else bout
	local leger = habit.Equipement.Blindage == "Leger"
	for _, piece in source:GetChildren() do
		local segment = piece:GetAttribute("Segment") :: string
		local cachee = ((outil or griffe) and piece.Name:match("_Pince_")) or (leger and piece.Name:match("_Cuisse_Coque$")) or (autre and remplacee(piece.Name))
		if segment:sub(-1) == cote and not cachee then
			table.insert(liste, copier(parent, piece, segment:sub(1, -2), i, habit))
		end
	end
	for _, nom in if outil then Modifs.PiecesOutil[outil] else {} do
		monterModif(parent, nom, "Pince", i, habit, liste)
	end
	for _, m in if griffe then griffe.Pince else {} do
		monterChassis(parent, m[1], m[2], i, habit, liste)
	end
	for _, m in if autre then autre.Patte else {} do
		if not (leger and m[2] == "Cuisse") then
			monterChassis(parent, m[1], m[2], i, habit, liste)
		end
	end
	if habit.Geant then
		for _, liste2 in { Modifs.Armure.Patte, if outil then {} else Modifs.Armure.Pince } do
			for _, m in liste2 do
				monterModif(parent, m[1], m[2], i, habit, liste)
			end
		end
	end
	for _, m in montages(habit) do
		if m[2] == "Cuisse" or m[2] == "Tibia" then
			monterModif(parent, m[1], m[2], i, habit, liste)
		end
	end
end

-- Pièces de la patte `i`, ajoutées à `liste`.
function RobotPieces.patte(parent: Instance, source: Instance, nom: string, i: number, habit: Habit, liste: { Piece })
	RobotPieces.membre(parent, source, RobotPieces.genre(nom).Reglages.Pattes[i].Cote, i, Modifs.bout(habit.Outils, i), habit, liste)
end

-- Tout le robot, sauf les pattes absentes (texte de Combat.texte ; nil : aucune ne manque).
function RobotPieces.assembler(parent: Instance, source: Instance, nom: string, habit: Habit, pattes: string?): Assemblage
	local reglages = RobotPieces.genre(nom).Reglages
	local pieces: { Piece } = {}
	local autre = chassis(habit.Equipement.Chassis)
	for _, piece in source:GetChildren() do
		local segment = piece:GetAttribute("Segment") :: string
		if not segment:match("[DG]$") and not (autre and remplacee(piece.Name)) then
			table.insert(pieces, copier(parent, piece, segment, nil, habit))
		end
	end
	for i in reglages.Pattes do
		if not pattes or pattes:sub(i, i) ~= "0" then
			RobotPieces.patte(parent, source, nom, i, habit, pieces)
		end
	end
	for _, m in if autre then autre.Corps else {} do
		monterChassis(parent, m[1], m[2], nil, habit, pieces)
	end
	for _, m in montages(habit) do
		if m[2] ~= "Cuisse" and m[2] ~= "Tibia" then
			monterModif(parent, m[1], m[2], nil, habit, pieces)
		end
	end
	for _, m in if habit.Geant then Modifs.Armure.Corps else {} do
		monterModif(parent, m[1], m[2], nil, habit, pieces)
	end
	if habit.Poste then
		monterModif(parent, "Poste", "Corps", nil, habit, pieces)
		monterModif(parent, "PosteManche", "Corps", nil, habit, pieces)
		monterModif(parent, "Vitre", "Corps", nil, habit, pieces)
		RobotPieces.vitrer(pieces, habit.Vitre)
	end

	local couleurs: any, brillantes: { [string]: boolean } = {}, {}
	for cle, zone in { Coque = "Coque", Noyau = "Noyau", Accent = "Lumiere" } :: { [string]: string } do
		local couleur, _, brillante = Modifs.couleur(habit.Equipement, zone)
		couleurs[cle], brillantes[cle] = couleur, brillante
	end
	local function poser(sorte: Enum.PartType, taille: Vector3, couleur: Color3, matiere: Enum.Material, segment: string, place: CFrame): Piece
		local piece: Piece = { Part = RobotPieces.forme(parent, sorte, taille, couleur, matiere), Place = place, Segment = segment, Patte = nil, Machoire = nil, Rotor = nil }
		if (brillantes.Coque and couleur == couleurs.Coque) or (brillantes.Noyau and couleur == couleurs.Noyau) then
			piece.Part.Reflectance = BRILLE
		end
		table.insert(pieces, piece)
		return piece
	end
	local metal, neon = Enum.Material.Metal, Enum.Material.Neon
	local cylindre, boule = Enum.PartType.Cylinder, Enum.PartType.Ball
	local debout = CFrame.Angles(0, 0, math.pi / 2) -- un cylindre Roblox est couché
	for _, place in RobotPieces.Turbos do
		local function tuyau(y: number, long: number, large: number, couleur: Color3, matiere: Enum.Material)
			poser(cylindre, Vector3.new(long, large, large), couleur, matiere, "Corps", CFrame.new(place + Vector3.new(0, y, 0)) * debout)
		end
		poser(boule, Vector3.one * 0.95, couleurs.Noyau, metal, "Corps", CFrame.new(place + Vector3.new(0, 0.6, 0)))
		tuyau(0, 1.2, 1, couleurs.Coque, metal)
		tuyau(0.3, 0.16, 1.06, couleurs.Accent, metal)
		tuyau(-0.7, 0.25, 0.7, couleurs.Noyau, metal)
		tuyau(-0.92, 0.25, 0.95, couleurs.Noyau, metal)
		tuyau(-1.03, 0.06, 0.7, CYAN, neon)
	end
	local voyants = {}
	for n = 1, RobotPieces.Voyants do
		-- Résistances entre les ailettes de refroidissement du tube (tools/modeles/canon.py).
		voyants[n] = poser(cylindre, Vector3.new(0.066, 0.262, 0.262), couleurs.Accent, neon, "Canon", CFrame.new(0, 0, -0.957 - n * 0.119) * CFrame.Angles(0, math.pi / 2, 0)).Part
	end
	-- Bras télescopique : deux rails et un axe qui portent le canon quand il vise vers le bas.
	local rails: { Piece } = {}
	for _, cote in { -1, 1 } do
		for _, x in { { 0.1, 0.16, 0.24, couleurs.Noyau }, { 0.03, 0.05, 0.3, couleurs.Accent } } do
			table.insert(rails, poser(Enum.PartType.Block, Vector3.new(x[1], x[2], 0.3), x[4], metal, "Bras", CFrame.new(cote * x[3], 0, 0)))
		end
		poser(cylindre, Vector3.new(0.14, 0.28, 0.28), couleurs.Coque, metal, "Bras", CFrame.new(cote * 0.27, 0, 0))
	end
	return { Pieces = pieces, Voyants = voyants, Rails = rails }
end

-- Pièces d'un robot de cette taille (Robots/Taille). Leur place, elle, reste celle d'un robot ordinaire : à agrandir en les posant.
function RobotPieces.grossir(pieces: { Piece }, taille: number)
	for _, p in if taille == 1 then {} else pieces do
		p.Part.Size *= taille
	end
end

-- Allonge le bras du canon. `taille` : celle du robot.
function RobotPieces.sortir(rails: { Piece }, sortie: number, taille: number?)
	for _, rail in rails do
		local long = 0.3 + sortie
		rail.Part.Size = Vector3.new(rail.Part.Size.X, rail.Part.Size.Y, long * (taille or 1))
		rail.Place = CFrame.new(rail.Place.X, 0, long / 2 - 0.15)
	end
end

return RobotPieces
