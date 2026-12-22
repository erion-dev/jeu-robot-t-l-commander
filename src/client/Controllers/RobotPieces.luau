--!strict
-- Pièces qui composent l'image d'un robot, vivant (AnimationController) ou détruit (MembreController) : celles du modèle,
-- plus les turbos, le bras du canon et ses résistances. Chaque pièce a sa place dans le repère de son segment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Robots = ReplicatedStorage.Shared.Robots

local TYPES = {
	Arachnide = { Reglages = require(Robots.Arachnide), Fiche = require(Robots.ArachnideFiche) },
}

export type Piece = { Part: BasePart, Place: CFrame, Segment: string, Patte: number?, Machoire: number? }
export type Assemblage = {
	Pieces: { Piece },
	Voyants: { BasePart }, -- résistances du canon, de l'arrière vers la bouche
	Rails: { Piece }, -- bras du canon, allongé quand il vise vers le bas
}

local RobotPieces = {}

local CYAN = Color3.fromRGB(40, 190, 255)
RobotPieces.Voyants = 5
-- Où est la sortie de chaque turbo, sous le tuyau, dans le repère du corps.
RobotPieces.Turbos = { Vector3.new(-3.05, 4.6, 0), Vector3.new(3.05, 4.6, 0) }

function RobotPieces.genre(nom: string): any
	return (TYPES :: any)[nom]
end

-- Modèle envoyé par le serveur, une fois toutes ses pièces arrivées ; nil : il n'existe pas.
function RobotPieces.source(nom: string): Instance?
	local source = ReplicatedStorage:WaitForChild("ModelesRobots"):WaitForChild(nom, 120)
	local genre = RobotPieces.genre(nom)
	if not (source and genre) then
		return nil
	end
	-- Les pièces d'un dossier déjà arrivé peuvent encore être en route.
	for _, fiche in genre.Fiche.Pieces do
		local piece = source:WaitForChild(fiche.Nom, 30)
		if piece and piece:GetAttribute("Texturee") then
			piece:WaitForChild("Surface", 30)
		end
	end
	return source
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

local function copier(parent: Instance, piece: Instance, segment: string, patte: number?): Piece
	local copie = piece:Clone() :: BasePart
	copie.Parent = parent
	local place = piece:GetAttribute("Place") :: CFrame
	return {
		Part = copie,
		Place = place,
		Segment = segment,
		Patte = patte,
		Machoire = if piece.Name:match("_Int$") then -1 elseif piece.Name:match("_Ext$") then 1 else nil,
	}
end

-- Pièces de la patte `i`, ajoutées à `liste`.
function RobotPieces.patte(parent: Instance, source: Instance, nom: string, i: number, liste: { Piece })
	local cote = RobotPieces.genre(nom).Reglages.Pattes[i].Cote
	for _, piece in source:GetChildren() do
		local segment = piece:GetAttribute("Segment") :: string
		if segment:sub(-1) == cote then
			table.insert(liste, copier(parent, piece, segment:sub(1, -2), i))
		end
	end
end

-- Tout le robot, sauf les pattes absentes (texte de Combat.texte ; nil : aucune ne manque).
function RobotPieces.assembler(parent: Instance, source: Instance, nom: string, pattes: string?): Assemblage
	local reglages = RobotPieces.genre(nom).Reglages
	local pieces: { Piece } = {}
	for _, piece in source:GetChildren() do
		local segment = piece:GetAttribute("Segment") :: string
		if not segment:match("[DG]$") then
			table.insert(pieces, copier(parent, piece, segment, nil))
		end
	end
	for i in reglages.Pattes do
		if not pattes or pattes:sub(i, i) ~= "0" then
			RobotPieces.patte(parent, source, nom, i, pieces)
		end
	end

	local function poser(sorte: Enum.PartType, taille: Vector3, couleur: Color3, matiere: Enum.Material, segment: string, place: CFrame): Piece
		local piece: Piece = { Part = RobotPieces.forme(parent, sorte, taille, couleur, matiere), Place = place, Segment = segment, Patte = nil, Machoire = nil }
		table.insert(pieces, piece)
		return piece
	end
	local couleurs = reglages.Couleurs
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

-- Allonge le bras du canon.
function RobotPieces.sortir(rails: { Piece }, sortie: number)
	for _, rail in rails do
		local long = 0.3 + sortie
		rail.Part.Size = Vector3.new(rail.Part.Size.X, rail.Part.Size.Y, long)
		rail.Place = CFrame.new(rail.Place.X, 0, long / 2 - 0.15)
	end
end

return RobotPieces
