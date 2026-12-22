--!strict
-- Dessine les pattes arrachées, les armes et les grenades d'après les fiches de workspace.Membres (voir MembreService) : dans une pince, en vol
-- ou au sol. AnimationController donne la place de celles qui sont tenues et déplace tout en une fois.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Robots = ReplicatedStorage.Shared.Robots
local Arachnide = require(Robots.Arachnide)
local Armes = require(Robots.Armes)
local Combat = require(Robots.Combat)
local Fiche = require(Robots.ArachnideFiche)
local Membre = require(Robots.Membre)
local EffetsController = require(script.Parent.EffetsController)

local MembreController = {}

type Vue = {
	Pieces: { { Part: BasePart, Place: CFrame } },
	Dossier: Model,
	Ruban: BasePart,
	Genre: string,
	Balise: EffetsController.Balise?, -- lumière d'une arme à ramasser ou d'une grenade
	Etat: string,
	Debut: number, -- début de vol connu : un rebond en commence un autre
	Ancienne: CFrame?, -- place au dernier changement, pour enchaîner sans saut
	Depuis: number,
	Place: CFrame?,
}

local PASSAGE = 0.14 -- secondes pour passer d'un état à l'autre
local segments = Membre.segments(Fiche)
local vues: { [Instance]: Vue } = {}
local contour: Highlight

local TEINTES = {
	Coque = { Arachnide.Couleurs.Coque, Enum.Material.Metal },
	Accent = { Arachnide.Couleurs.Accent, Enum.Material.Metal },
	Sombre = { Color3.fromRGB(38, 41, 48), Enum.Material.Metal },
}

-- Pièces d'une arme, d'après ses formes (voir Armes).
local function forger(arme: Armes.Arme, dossier: Model): { { Part: BasePart, Place: CFrame } }
	local pieces = {}
	for _, p in arme.Pieces do
		local part: BasePart
		if p.Forme == "Coin" then
			part = Instance.new("WedgePart")
		else
			local simple = Instance.new("Part")
			simple.Shape = if p.Forme == "Cylindre" then Enum.PartType.Cylinder elseif p.Forme == "Boule" then Enum.PartType.Ball else Enum.PartType.Block
			simple.TopSurface, simple.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			part = simple
		end
		local teinte = (TEINTES :: any)[p.Teinte]
		part.Size = p.Taille
		part.Color = if teinte then teinte[1] else arme.Couleur
		part.Material = if teinte then teinte[2] else Enum.Material.Neon
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CFrame = CFrame.new(0, -100, 0)
		part.Parent = dossier
		table.insert(pieces, { Part = part, Place = p.Place })
	end
	return pieces
end

local function dessiner(fiche: Instance)
	local genre = (fiche:GetAttribute("Genre") or "Patte") :: string
	local arme = Armes.Liste[genre]
	if not arme then
		return
	end
	local dossier = Instance.new("Model") -- un Highlight entoure un Model, pas un Folder
	dossier.Name = "Membre"
	local pieces = forger(arme, dossier)
	local source = ReplicatedStorage:WaitForChild("ModelesRobots"):WaitForChild("Arachnide", 120)
	local cote = fiche:GetAttribute("Cote") :: string?
	if not (source and fiche.Parent) then
		return
	end
	for _, piece in if cote then source:GetChildren() else {} do
		local segment = piece:GetAttribute("Segment") :: string
		local repere = segments[segment:sub(1, -2)]
		if repere and segment:sub(-1) == cote then
			local copie = piece:Clone() :: BasePart
			copie.Parent = dossier
			table.insert(pieces, { Part = copie, Place = repere * (piece:GetAttribute("Place") :: CFrame) })
		end
	end
	local ruban = EffetsController.ruban(dossier, CFrame.new(0, -100, 0), math.huge)
	;(ruban:FindFirstChildOfClass("Trail") :: Trail).Enabled = false
	dossier.Parent = workspace:WaitForChild("Visuels")
	vues[fiche] = { Pieces = pieces, Dossier = dossier, Ruban = ruban, Genre = genre, Balise = if genre == "Patte" then nil else EffetsController.balise(dossier, arme.Couleur, genre ~= "Grenade"), Etat = "", Debut = 0, Ancienne = nil, Depuis = 0, Place = nil }
end

-- Ce que porte cette fiche : patte ou arme.
function MembreController.arme(fiche: Instance): Armes.Arme
	return Armes.Liste[(fiche:GetAttribute("Genre") or "Patte") :: string]
end

-- Une grenade va sauter trop près de ce point.
function MembreController.danger(moi: Vector3, sauf: string): boolean
	for fiche, vue in vues do
		if vue.Genre == "Grenade" and vue.Place and fiche:GetAttribute("Lanceur") ~= sauf and (vue.Place.Position - moi).Magnitude < Combat.Grenade.Rayon then
			return true
		end
	end
	return false
end

-- Patte que tient ce robot.
function MembreController.porte(modele: Model): Instance?
	for fiche in vues do
		if fiche:GetAttribute("Etat") == "Main" and fiche:GetAttribute("Porteur") == modele.Name then
			return fiche
		end
	end
	return nil
end

-- Patte au sol que la pince toucherait.
function MembreController.proche(moi: Vector3, lacet: number): Instance?
	local choix, record = nil, Combat.RayonRamasser
	for fiche, vue in vues do
		if vue.Place and vue.Genre ~= "Grenade" and fiche:GetAttribute("Etat") == "Sol" and math.abs(vue.Place.Position.Y - moi.Y) < 7 then
			local ecart = Combat.ecartPince(moi, lacet, vue.Place.Position)
			if ecart < record then
				choix, record = fiche, ecart
			end
		end
	end
	return choix
end

-- Entoure la patte qu'on peut ramasser ; nil : aucune.
function MembreController.designer(fiche: Instance?)
	local vue = if fiche then vues[fiche] else nil
	local dossier = if vue then vue.Dossier else nil
	contour.Enabled = dossier ~= nil
	contour.Adornee = dossier
end

local function placeDe(fiche: Instance, vue: Vue, etat: string, mains: { [string]: CFrame }): CFrame?
	if etat == "Main" then
		return mains[(fiche:GetAttribute("Porteur") or "") :: string] or vue.Place
	elseif etat == "Sol" then
		local place = fiche:GetAttribute("Place") :: CFrame?
		if place and vue.Genre ~= "Patte" and vue.Genre ~= "Grenade" then
			-- Une arme flotte debout et tourne : on la voit de loin.
			local t = os.clock()
			return CFrame.new(place.Position + Vector3.new(0, 6.2 + 0.35 * math.sin(t * 2), 0)) * CFrame.Angles(0, t * 1.2, 0) * CFrame.Angles(math.pi / 2 - 0.2, 0, 0)
		end
		return place
	end
	local depart, vitesse = fiche:GetAttribute("Depart") :: Vector3?, fiche:GetAttribute("Vitesse") :: Vector3?
	if not (depart and vitesse) then
		return vue.Place
	end
	local t = math.max(workspace:GetServerTimeNow() - vue.Debut, 0)
	local position, v = Membre.vol(depart, vitesse, t)
	if fiche:GetAttribute("Lance") then
		return CFrame.lookAlong(position, v) * CFrame.Angles(0, 0, t * 14) -- comme un javelot qui vrille
	end
	local cap = math.atan2(-vitesse.X, -vitesse.Z)
	return CFrame.new(position) * CFrame.Angles(0, cap, 0) * CFrame.Angles(-t * 6, 0, t * 2)
end

-- `mains` : place de la patte tenue par chaque robot, par nom. Ajoute à `parts` et `places` ce qu'il faut déplacer.
function MembreController.avancer(parts: { BasePart }, places: { CFrame }, mains: { [string]: CFrame }, frappe: { [string]: boolean })
	local maintenant = os.clock()
	for fiche, vue in vues do
		local etat = (fiche:GetAttribute("Etat") or "Sol") :: string
		local debut = (fiche:GetAttribute("Debut") or 0) :: number
		if etat ~= vue.Etat or (etat == "Vol" and debut ~= vue.Debut) then
			if vue.Place and etat == "Vol" and fiche:GetAttribute("Lance") then
				EffetsController.son("Dash", vue.Ruban)
			elseif vue.Place and (etat == "Sol" or vue.Etat == "Vol") then
				EffetsController.choc(vue.Place.Position)
			end
			vue.Etat, vue.Debut, vue.Ancienne, vue.Depuis = etat, debut, vue.Place, maintenant
		end
		local place = placeDe(fiche, vue, etat, mains)
		if place then
			local ancienne = vue.Ancienne
			if ancienne then
				local x = math.clamp((maintenant - vue.Depuis) / PASSAGE, 0, 1)
				place = ancienne:Lerp(place, x * x * (3 - 2 * x))
				if x >= 1 then
					vue.Ancienne = nil
				end
			end
			vue.Place = place
			for _, piece in vue.Pieces do
				table.insert(parts, piece.Part)
				table.insert(places, place * piece.Place)
			end
			local trace = vue.Ruban:FindFirstChildOfClass("Trail")
			if trace then
				trace.Enabled = (etat == "Vol" and fiche:GetAttribute("Lance") == true)
					or (etat == "Main" and frappe[(fiche:GetAttribute("Porteur") or "") :: string] == true)
			end
			table.insert(parts, vue.Ruban)
			table.insert(places, place * CFrame.new(0, 0, Armes.Liste[vue.Genre].Bout))
			if vue.Balise then
				local sol = fiche:GetAttribute("Place") :: CFrame?
				EffetsController.baliser(vue.Balise, place.Position, if etat == "Sol" and sol then sol.Position else nil)
			end
		end
	end
end

function MembreController.demarrer()
	contour = Instance.new("Highlight")
	contour.FillColor = Color3.fromRGB(255, 122, 24)
	contour.FillTransparency = 0.6
	contour.OutlineColor = Color3.new(1, 1, 1)
	contour.Enabled = false
	contour.Parent = workspace
	task.spawn(function()
		local dossier = workspace:WaitForChild("Membres")
		dossier.ChildAdded:Connect(dessiner)
		dossier.ChildRemoved:Connect(function(fiche)
			local vue = vues[fiche]
			if vue then
				vues[fiche] = nil
				if contour.Adornee == vue.Dossier then
					MembreController.designer(nil)
				end
				if vue.Place and fiche:GetAttribute("Casse") then
					EffetsController.impact(vue.Place.Position, true)
				end
				vue.Dossier:Destroy()
			end
		end)
		for _, fiche in dossier:GetChildren() do
			task.spawn(dessiner, fiche)
		end
	end)
end

return MembreController
