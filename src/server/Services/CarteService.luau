--!strict
-- Construit toutes les cartes (Shared/Cartes), chacune loin des autres, et y emmène les joueurs : portails du hangar, retour
-- demandé par le joueur. L'attribut `Carte` du joueur dit où il est ; il n'a un robot que dans une arène.
-- Le serveur ne pose que ce qui compte pour les chocs : les pièces du décor y sont des boîtes invisibles, que chaque écran
-- habille (DecorController). Les barrières invisibles sont dans `workspace.Barrieres` : elles arrêtent les corps, pas les tirs.
-- Dans une arène, le personnage est ancré à une place du public : c'est son robot qui bouge, et chaque écran le montre assis dedans
-- (PosteController). Robot détruit, il marche dans l'arène (PiloteService) ; ici on vérifie seulement qu'il n'en sort pas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Demolition = require(ReplicatedStorage.Shared.Cartes.Demolition)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)

local CarteService = {}

local CONTROLE = 0.1 -- secondes entre deux regards sur les portails
local REPOS = 0.8 -- entre deux voyages d'un joueur
local FOND, PLAFOND = -12, 98 -- plus bas, il est tombé sous la carte ; plus haut, il passerait par-dessus les barrières
local DANS_UN_MUR = { Rayon = 0.2, Bas = 2.6, Haut = 3.6, Bord = 0.2 } -- le cœur d'un joueur

type Changement = (Player, Plan.Carte) -> ()
local changements: { Changement } = {}
local voyages: { [Player]: number } = {}
local parts: { [string]: { BasePart } } = {} -- de chaque carte, dans l'ordre de ses blocs
local bons: { [Player]: CFrame } = {} -- dernière place entre les murs de chacun de ceux qui marchent

-- Ce qu'on voit et ce qu'on touche de ce bloc. `debout` faux : le géant l'a cassé (DemolitionService).
function CarteService.afficher(p: BasePart, b: Plan.Bloc, debout: boolean)
	local cache = b.Barriere or b.Contour
	p.Transparency = if not debout or cache then 1 else b.Verre or 0
	p.CanCollide = debout and b.Solide
	p.CanQuery = debout and b.Solide
	p.CastShadow = debout and not cache and not b.Verre and (b.Solide or (b.Matiere ~= "Neon" and b.Taille.Y > 0.5))
end

local function construire(c: Plan.Carte, parent: Instance, barrieres: Instance)
	local liste: { BasePart } = {}
	parts[c.Nom] = liste
	local element: { [number]: number } = {}
	if #c.Departs > 0 then
		for i, e in Demolition.elements(c) do
			for _, k in e.Blocs do
				element[k] = i
			end
		end
	end
	local dossier = Instance.new("Folder")
	dossier.Name = c.Nom
	local invisibles = Instance.new("Folder")
	invisibles.Name = c.Nom
	for i, b in c.Blocs do
		local p = Instance.new(if b.Forme == "Coin" then "WedgePart" else "Part") :: BasePart
		p.Name = if b.Barriere then "Barriere" elseif b.Contour then "Contour" else "Bloc"
		p.Anchored = true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		local cadre = b.Cadre
		if b.Forme == "Cylindre" then
			-- Un cylindre de Roblox est couché le long de X.
			(p :: Part).Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(b.Taille.Y, b.Taille.X, b.Taille.Z)
			cadre *= CFrame.Angles(0, 0, math.pi / 2)
		else
			p.Size = b.Taille
		end
		p.CFrame = cadre + c.Centre
		p.Color = b.Teinte
		local base = Plan.Matieres[b.Matiere]
		p.Material = (Enum.Material :: any)[base or b.Matiere]
		if base then
			p.MaterialVariant = b.Matiere
		end
		p.CanTouch = false
		if b.Porte then
			p.AssemblyLinearVelocity = b.Porte -- ce qui est posé sur un tapis roulant avance avec lui
		end
		CarteService.afficher(p, b, not b.Casse)
		p.Reflectance = b.Reflet or 0
		if b.Courant then
			p:SetAttribute("Courant", b.Teinte)
		end
		if element[i] then
			p:SetAttribute("Element", element[i])
		end
		liste[i] = p
		p.Parent = if b.Barriere then invisibles else dossier
	end
	if c.Nom == Liste.Accueil then
		for _, place in c.Pilotes do
			local depart = Instance.new("SpawnLocation")
			depart.Name = "Arrivee"
			depart.Anchored = true
			depart.Neutral = true
			depart.Duration = 0
			depart.Size = Vector3.new(4, 0.2, 4)
			depart.CFrame = place + c.Centre + Vector3.new(0, 0.05, 0)
			depart.Transparency = 1
			depart.CanCollide = false
			depart.CanQuery = false
			depart.CastShadow = false
			depart.Parent = dossier
		end
	end
	dossier.Parent = parent
	invisibles.Parent = barrieres
end

-- Le plafond monte pour un combat de boss, et redescend après. Les écrans lisent l'attribut `Leve` de workspace.Arene.<carte>.
function CarteService.lever(c: Plan.Carte, haut: boolean)
	if not c.Toits or (c.Leve == true) == haut then
		return
	end
	Plan.lever(c, haut)
	local liste = parts[c.Nom]
	for i, b in c.Blocs do
		if b.Toit and liste then
			CarteService.afficher(liste[i], b, not b.Casse)
		end
	end
	((workspace:FindFirstChild("Arene") :: Instance):FindFirstChild(c.Nom) :: Instance):SetAttribute("Leve", if haut then true else nil)
end

-- Les blocs posés de cette carte, dans l'ordre de `Blocs`.
function CarteService.blocs(nom: string): { BasePart }
	return parts[nom]
end

function CarteService.carteDe(joueur: Player): Plan.Carte
	return Liste.Cartes[(joueur:GetAttribute("Carte") or Liste.Accueil) :: string]
end

-- Joueurs présents sur cette carte.
function CarteService.presents(nom: string): number
	local n = 0
	for _, joueur in Players:GetPlayers() do
		if CarteService.carteDe(joueur).Nom == nom then
			n += 1
		end
	end
	return n
end

-- Appelé chaque fois qu'un joueur arrive quelque part.
function CarteService.surChangement(faire: Changement)
	table.insert(changements, faire)
end

-- Pose le personnage à une place de la carte où personne d'autre ne se tient.
local function poser(joueur: Player, c: Plan.Carte)
	bons[joueur] = nil
	local personnage = joueur.Character
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (personnage and racine) then
		return
	end
	local choix, record = c.Pilotes[1], -1
	for _, place in c.Pilotes do
		local proche = 1e3
		for _, autre in Players:GetPlayers() do
			local r = autre ~= joueur and autre.Character and autre.Character.PrimaryPart
			if r then
				proche = math.min(proche, (r.Position - c.Centre - place.Position).Magnitude)
			end
		end
		if proche > record then
			choix, record = place, proche
		end
	end
	racine.Anchored = c.Nom ~= Liste.Accueil
	racine.AssemblyLinearVelocity = Vector3.zero
	-- Debout, les pieds au sol, quelle que soit sa taille.
	local h = personnage:FindFirstChildOfClass("Humanoid")
	local haut = if h and h.RigType == Enum.HumanoidRigType.R15 then h.HipHeight + racine.Size.Y / 2 else 3
	personnage:PivotTo(choix + c.Centre + Vector3.new(0, haut + 0.05, 0))
end

-- Retour à une place du public (ou du hangar), sans changer de carte.
function CarteService.placer(joueur: Player)
	poser(joueur, CarteService.carteDe(joueur))
end

-- Le voilà à pied dans l'arène, à cette place du monde : il peut bouger.
function CarteService.lacher(joueur: Player, place: CFrame)
	local personnage = joueur.Character
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart") :: BasePart?
	if personnage and racine then
		bons[joueur] = place
		racine.Anchored = false
		personnage:PivotTo(place)
	end
end

function CarteService.aller(joueur: Player, nom: string)
	local c = Liste.Cartes[nom]
	local maintenant = os.clock()
	if not c or CarteService.carteDe(joueur) == c or maintenant - (voyages[joueur] or -1e3) < REPOS then
		return
	end
	voyages[joueur] = maintenant
	joueur:SetAttribute("Carte", nom)
	poser(joueur, c)
	for _, faire in changements do
		task.spawn(faire, joueur, c)
	end
end

local function accueillir(joueur: Player)
	joueur:SetAttribute("Carte", Liste.Accueil)
	joueur.CharacterAdded:Connect(function(personnage)
		personnage:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.1) -- Roblox place d'abord le personnage dans le hangar
		local c = CarteService.carteDe(joueur)
		if c.Nom ~= Liste.Accueil and joueur.Character == personnage then
			poser(joueur, c)
		end
	end)
end

function CarteService.construire()
	local dossier = Instance.new("Folder")
	dossier.Name = "Arene" -- tout ce qui arrête les tirs et les robots est dedans
	local barrieres = Instance.new("Folder")
	barrieres.Name = "Barrieres"
	for _, nom in Liste.Ordre do
		construire(Liste.Cartes[nom], dossier, barrieres)
	end
	barrieres.Parent = workspace
	dossier.Parent = workspace
end

function CarteService.demarrer()
	local retour = Instance.new("RemoteEvent")
	retour.Name = "RetourHangar"
	retour.OnServerEvent:Connect(function(joueur: Player)
		CarteService.aller(joueur, Liste.Accueil)
	end)
	retour.Parent = ReplicatedStorage

	Players.PlayerAdded:Connect(accueillir)
	Players.PlayerRemoving:Connect(function(joueur)
		voyages[joueur], bons[joueur] = nil, nil
	end)
	for _, joueur in Players:GetPlayers() do
		accueillir(joueur)
	end

	local hangar = Liste.Cartes[Liste.Accueil]
	local murs: { [string]: Murs.Murs } = {}
	for nom, c in Liste.Cartes do
		murs[nom] = Murs.nouveau(c)
	end
	task.spawn(function()
		local avant: { [Player]: Vector3 } = {}
		while true do
			task.wait(CONTROLE)
			local ici: { [Player]: Vector3 } = {}
			for _, joueur in Players:GetPlayers() do
				local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local c = CarteService.carteDe(joueur)
				if racine and (c == hangar or (joueur:GetAttribute("APied") and not racine.Anchored)) then
					-- Personne ne sort, même en trichant : retour à la dernière bonne place.
					local p = racine.Position - c.Centre
					if p.Y > FOND and p.Y < PLAFOND and murs[c.Nom]:libre(p - Vector3.new(0, 3, 0), DANS_UN_MUR) then
						bons[joueur] = racine.CFrame
					else
						local personnage = joueur.Character :: Model
						racine.AssemblyLinearVelocity = Vector3.zero
						personnage:PivotTo(bons[joueur] or c.Pilotes[1] + c.Centre + Vector3.new(0, 4, 0))
						continue
					end
					ici[joueur] = racine.Position
					if c ~= hangar then
						continue
					end
					for _, porte in hangar.Portes do
						local vers = porte.Vers -- sans arène, c'est le portail des modes : l'écran du joueur ouvre le menu
						if vers and Plan.traverse(porte, hangar.Centre, avant[joueur], racine.Position) then
							CarteService.aller(joueur, vers)
							break
						end
					end
				end
			end
			avant = ici
		end
	end)
end

return CarteService
