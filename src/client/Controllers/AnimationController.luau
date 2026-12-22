--!strict
-- Montre et anime tous les robots sur cet écran. Le serveur ne connaît que la racine ; les pièces
-- visibles n'existent que chez chaque joueur et sont déplacées ensemble juste avant l'affichage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Robots = ReplicatedStorage.Shared.Robots
local Demarche = require(Robots.Demarche)
local Visee = require(Robots.Visee)
local ViseeController = require(script.Parent.ViseeController)

local TYPES = {
	Arachnide = { Reglages = require(Robots.Arachnide), Fiche = require(Robots.ArachnideFiche) },
}
local DISTANCE_POUSSIERE = 140

type Piece = { Part: BasePart, Place: CFrame, Segment: string, Patte: number? }
type Visuel = {
	Modele: Model,
	Racine: BasePart,
	Marche: any,
	Visee: any,
	Pieces: { Piece },
	Dossier: Folder,
	Poussiere: { ParticleEmitter },
	Tour: number,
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
	local _, lacet = racine.CFrame:ToOrientation()
	dossier.Parent = workspace:WaitForChild("Visuels")
	visuels[modele] = {
		Modele = modele,
		Racine = racine,
		Marche = Demarche.new(genre.Reglages, genre.Fiche, racine.CFrame, sol),
		Visee = Visee.new(genre.Fiche, genre.Reglages.Visee, lacet),
		Pieces = pieces,
		Dossier = dossier,
		Poussiere = poussiere,
		Tour = 0,
	}
	if not modele:IsDescendantOf(workspace) then
		visuels[modele] = nil
		dossier:Destroy()
	end
end

local function afficher(dt: number)
	local camera = workspace.CurrentCamera
	local parts: { BasePart }, places: { CFrame } = {}, {}
	for _, v in visuels do
		local s = v.Marche:avancer(v.Racine.CFrame, dt)
		-- Son propre robot suit le regard tout de suite ; les autres, la visée reçue du serveur.
		local lacet, site = ViseeController.viser(v.Racine)
		local vise = v.Visee:avancer(
			s.Tete,
			lacet or v.Modele:GetAttribute("ViseeLacet") or v.Visee.lacet,
			site or v.Modele:GetAttribute("ViseeSite") or v.Visee.site,
			dt
		)
		ViseeController.suivre(v.Racine, vise.Oeil, vise.Canon)
		for _, piece in v.Pieces do
			local repere = if piece.Patte then s.Pattes[piece.Patte][piece.Segment] else s[piece.Segment] or vise[piece.Segment]
			table.insert(parts, piece.Part)
			table.insert(places, repere * piece.Place)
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
