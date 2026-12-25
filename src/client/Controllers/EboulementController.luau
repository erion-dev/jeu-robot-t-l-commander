--!strict
-- Combat de boss : le décor que le géant casse s'écroule sur cet écran. Le serveur décide (DemolitionService) : l'attribut `Casse` de
-- workspace.Arene.<carte> dit ce qui est cassé, et `CasseVue` d'où vient le choc. Ici, chaque élément tombe à sa façon : haut et mince, il
-- bascule ; petit, il est projeté ; suspendu, il chute ; gros, il s'enfonce en penchant. Ce qui n'est fait que de blocs éclate en morceaux ;
-- un modèle tombe entier et perd quelques bouts.
-- Chez le géant, ce qui se met entre sa caméra et lui devient transparent. Rien ne compte pour les chocs : les murs calculés (Murs) oublient l'élément dès qu'il est cassé.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Demolition = require(ReplicatedStorage.Shared.Cartes.Demolition)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local Appareil = require(script.Parent.Appareil)
local DecorController = require(script.Parent.DecorController)
local EffetsController = require(script.Parent.EffetsController)
local ViseeController = require(script.Parent.ViseeController)

local EboulementController = {}

local LEGER = Appareil.leger() -- téléphone : moins de morceaux
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local PAR_ELEMENT = 14 -- morceaux d'un élément fait de blocs
local BOUTS = 6 -- ceux que perd un modèle
local MORCEAUX = 120 -- en même temps
local CHUTES = 14 -- éléments qui tombent en même temps ; les suivants disparaissent dans la poussière
local ATTENTE = 0.35 -- secondes laissées à `CasseVue` avant de cacher ce qui est cassé
local VOILE = 0.82 -- transparence de ce qui cache le géant à son pilote
local PETIT = 9 -- studs : au-dessous, il est projeté
local PESANTEUR = 95
local HAUT = Vector3.new(0, 1, 0)
local PLAT = Vector3.new(1, 0, 1)
local hasard = Random.new()

type Piece = { Part: BasePart, Cadre: CFrame, Parent: Instance? }
type Etat = { Pieces: { Piece } } -- ce qu'on a enlevé du décor, à remettre
type Chute = {
	Genre: "Bascule" | "Vol" | "Chute" | "Affaisse",
	Debut: number,
	Pieces: { Piece },
	Pivot: Vector3, -- dans le monde
	Vers: Vector3, -- où il part, à plat
	Axe: Vector3,
	Angle: number,
	Duree: number,
	Haut: number, -- sa hauteur
	Vitesse: Vector3,
	Sol: number,
	Pose: boolean, -- il a touché le sol
	Large: number,
	Couleur: Color3,
}

local etats: { [string]: { [number]: Etat } } = {}
local chutes: { Chute } = {}
local vivants = 0 -- morceaux
local dossier: Folder
local rayon = RaycastParams.new()

local function gris(c: Color3): Color3
	return c:Lerp(Color3.fromRGB(150, 150, 156), 0.6)
end

local function solSous(p: Vector3): number
	local touche = workspace:Raycast(p + HAUT * 2, -HAUT * 220, rayon)
	return if touche then touche.Position.Y else p.Y
end

-- Un morceau, vraiment lâché dans le monde. `bloc` : ce dont il vient ; nil : un bout de modèle, en métal.
local function lacher(taille: Vector3, cadre: CFrame, bloc: Plan.Bloc?, vitesse: Vector3, couleur: Color3)
	if vivants >= (if LEGER then MORCEAUX // 3 else MORCEAUX) then
		return
	end
	local p = Instance.new("Part")
	p.Name = "Gravat"
	p.Size = taille
	p.CFrame = cadre
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Color = couleur
	if bloc then
		local base = Plan.Matieres[bloc.Matiere]
		local neon = bloc.Matiere == "Neon"
		p.Material = if neon then Enum.Material.Glass else (Enum.Material :: any)[base or bloc.Matiere]
		if base then
			p.MaterialVariant = bloc.Matiere
		end
		p.Color = if neon then bloc.Teinte:Lerp(Color3.new(), 0.6) else bloc.Teinte
		p.Transparency = bloc.Verre or 0
	else
		p.Material = Enum.Material.Metal
	end
	p.CastShadow = taille.Magnitude > 4
	p.CanTouch, p.CanQuery = false, false
	p.CollisionGroup = "Debris"
	p.AssemblyLinearVelocity = vitesse
	p.AssemblyAngularVelocity = hasard:NextUnitVector() * hasard:NextNumber(1, 5)
	p.Parent = dossier
	vivants += 1
	p.Destroying:Once(function()
		vivants -= 1
	end)
	local reste = hasard:NextNumber(2.4, 3.8)
	TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, reste), { Transparency = 1, Size = taille * 0.35 }):Play()
	Debris:AddItem(p, reste + 0.75)
end

-- Vitesse d'un morceau : près du choc, ça vole ; plus loin, ça s'écroule sur place.
local function elan(ou: Vector3, place: Vector3, vers: Vector3, force: number): Vector3
	local dehors = ou - place
	local loin = math.max(dehors.Magnitude, 1)
	local pousse = force * 34 * math.clamp(1.3 - loin / 26, 0.12, 1)
	return ((vers * 1.1 + dehors / loin * 0.6) * PLAT + hasard:NextUnitVector() * 0.25) * pousse + HAUT * pousse * 0.35
end

-- Les blocs visibles d'un élément, coupés en morceaux ; pour un modèle, des bouts pris au hasard dans ses boîtes.
local function eclater(carte: Plan.Carte, e: Demolition.Element, place: Vector3, vers: Vector3, force: number, couleur: Color3)
	local vus: { Plan.Bloc }, total = {}, 0
	for _, i in e.Blocs do
		local b = carte.Blocs[i]
		if not b.Contour and not b.Barriere then
			table.insert(vus, b)
			total += b.Taille.X * b.Taille.Y * b.Taille.Z
		end
	end
	table.sort(vus, function(a: Plan.Bloc, b: Plan.Bloc)
		return a.Taille.X * a.Taille.Y * a.Taille.Z > b.Taille.X * b.Taille.Y * b.Taille.Z
	end)
	for _ = 1, if #vus == 0 and #e.Blocs > 0 and force > 0 then (if LEGER then BOUTS // 2 else BOUTS) else 0 do
		local b = carte.Blocs[e.Blocs[hasard:NextInteger(1, #e.Blocs)]]
		local t = b.Taille
		local cote = math.clamp(math.min(t.X, t.Y, t.Z) * 0.3, 0.7, 2.2)
		local ou = b.Cadre * Vector3.new(hasard:NextNumber(-0.5, 0.5) * t.X, hasard:NextNumber(-0.5, 0.5) * t.Y, hasard:NextNumber(-0.5, 0.5) * t.Z) + carte.Centre
		lacher(Vector3.new(hasard:NextNumber(0.6, 1.4), hasard:NextNumber(0.2, 0.5), hasard:NextNumber(0.5, 1)) * cote, CFrame.lookAlong(ou, hasard:NextUnitVector()), nil, elan(ou, place, vers, force), couleur)
	end
	local plein = if LEGER then PAR_ELEMENT // 2 else PAR_ELEMENT
	local reste = plein
	for _, b in vus do
		if reste <= 0 then
			break
		end
		local t = b.Taille
		local part = if b.Solide then math.clamp(math.round(plein * t.X * t.Y * t.Z / total), 1, reste) else 1
		-- On coupe toujours le plus long côté, tant qu'il reste des morceaux à faire.
		local nx, ny, nz = 1, 1, 1
		while true do
			local cx, cy, cz = t.X / nx, t.Y / ny, t.Z / nz
			local x, y, z = nx, ny, nz
			if cx >= cy and cx >= cz then
				x += 1
			elseif cy >= cz then
				y += 1
			else
				z += 1
			end
			if x * y * z > part or math.max(cx, cy, cz) < 2 then
				break
			end
			nx, ny, nz = x, y, z
		end
		reste -= nx * ny * nz
		local coupe = Vector3.new(t.X / nx, t.Y / ny, t.Z / nz)
		for x = 1, nx do
			for y = 1, ny do
				for z = 1, nz do
					local cadre = b.Cadre * CFrame.new((x - 0.5) * coupe.X - t.X / 2, (y - 0.5) * coupe.Y - t.Y / 2, (z - 0.5) * coupe.Z - t.Z / 2) + carte.Centre
					lacher(coupe * hasard:NextNumber(0.86, 0.97), cadre, b, elan(cadre.Position, place, vers, force), couleur)
				end
			end
		end
	end
end

local function cacher(etat: Etat)
	for _, x in etat.Pieces do
		x.Part.Parent = nil
	end
end

-- Retire un élément du décor ; ses pièces, à faire tomber ou à cacher.
local function retirer(carte: Plan.Carte, i: number): Etat?
	local e = Demolition.elements(carte)[i]
	local ici = etats[carte.Nom]
	if not e or ici[i] then
		return nil
	end
	Demolition.marquer(carte, i, true)
	local etat: Etat = { Pieces = {} }
	ici[i] = etat
	local pieces, reste = DecorController.morceaux(carte.Nom, e)
	DecorController.figer(carte.Nom, e, true)
	for _, p in pieces or {} do
		table.insert(etat.Pieces, { Part = p, Cadre = p.CFrame, Parent = p.Parent })
	end
	for _, p in reste or {} do
		-- Une lampe s'éteint, le métal s'arrête de couler : tout de suite. Tenue par deux éléments, le premier cassé s'en charge.
		if p.Parent then
			table.insert(etat.Pieces, { Part = p, Cadre = p.CFrame, Parent = p.Parent })
			p.Parent = nil
		end
	end
	return etat
end

local function remettre(nom: string, i: number)
	local carte = Liste.Cartes[nom]
	local etat = etats[nom][i]
	etats[nom][i] = nil
	Demolition.marquer(carte, i, false)
	DecorController.figer(nom, Demolition.elements(carte)[i], false)
	local pieces: { [BasePart]: boolean } = {}
	for _, x in etat.Pieces do
		pieces[x.Part] = true
		x.Part.CFrame = x.Cadre
		x.Part.Parent = x.Parent
	end
	for n = #chutes, 1, -1 do
		if #chutes[n].Pieces > 0 and pieces[chutes[n].Pieces[1].Part] then
			table.remove(chutes, n)
		end
	end
end

-- Il tombe. `place` : d'où vient le choc ; `sens` : où va le géant ; `force` 0 : il a seulement perdu son appui.
local function tomber(carte: Plan.Carte, i: number, place: Vector3, sens: Vector3, force: number)
	local e = Demolition.elements(carte)[i]
	local etat = retirer(carte, i)
	if not etat then
		return
	end
	local centre = e.Centre + carte.Centre
	local bas, haut = e.Bas + carte.Centre.Y, e.Haut - e.Bas
	local vers = sens * PLAT
	if vers.Magnitude < 0.1 then
		vers = (centre - place) * PLAT
	end
	vers = if force > 0 and vers.Magnitude > 0.1 then vers.Unit else (hasard:NextUnitVector() * PLAT + Vector3.new(0.01, 0, 0)).Unit
	local piece = carte.Pieces[e.Pieces[1] or 0]
	local peinture = if piece and piece.Teinte then piece.Teinte else Color3.fromRGB(118, 125, 136)
	local couleur = gris(peinture)
	for _, k in e.Blocs do
		if not carte.Blocs[k].Contour and carte.Blocs[k].Matiere ~= "Neon" then
			couleur = gris(carte.Blocs[k].Teinte)
			break
		end
	end
	eclater(carte, e, if force > 0 then place else centre, vers, force, peinture)
	local sol = solSous(Vector3.new(centre.X, bas + math.min(haut, 4), centre.Z))
	EffetsController.eboulement(Vector3.new(centre.X, math.max(sol, bas), centre.Z), e.Loin, haut, couleur, vers, force)
	local solides: { Piece } = {}
	for _, x: any in etat.Pieces do
		if x.Part.Parent then
			table.insert(solides, x)
		end
	end
	if #solides == 0 then
		return
	end
	if #chutes >= (if LEGER then CHUTES // 2 else CHUTES) then
		cacher(etat)
		return
	end
	local large = e.Loin
	local suspendu = bas > sol + 3
	local petit = math.max(haut, large * 1.4) < PETIT
	local genre: any = if petit then "Vol" elseif suspendu then "Chute" elseif haut > large * 2.2 then "Bascule" else "Affaisse"
	table.insert(chutes, {
		Genre = genre,
		Debut = os.clock(),
		Pieces = solides,
		-- Il bascule sur le bord du côté où il part.
		Pivot = if genre == "Bascule" then Vector3.new(centre.X, bas, centre.Z) + vers * large * 0.6 else centre,
		Vers = vers,
		Axe = HAUT:Cross(vers).Unit,
		Angle = if genre == "Affaisse" then hasard:NextNumber(0.1, 0.22) else hasard:NextNumber(2, 5),
		Duree = if genre == "Bascule" then math.clamp(0.75 + haut / 70, 0.9, 1.7) else math.clamp(0.8 + haut / 40, 1, 2.2),
		Haut = haut,
		Vitesse = if petit then vers * (12 + 26 * force) + HAUT * (8 + 16 * force) else Vector3.zero,
		Sol = sol,
		Pose = false,
		Large = large,
		Couleur = couleur,
	})
end

-- Où en est cette chute ; vrai : elle est finie.
local function placer(c: Chute, maintenant: number): (CFrame, boolean)
	local t = maintenant - c.Debut
	local autour = CFrame.new(c.Pivot)
	if c.Genre == "Bascule" then
		local u = math.min(t / c.Duree, 1)
		-- Lent au départ, puis il s'abat, rebondit à peine et s'enfonce.
		local angle = math.pi / 2 * (0.12 * u + 0.88 * u ^ 3)
		local apres = t - c.Duree
		if apres > 0 then
			if not c.Pose then
				c.Pose = true
				EffetsController.eboulement(c.Pivot + c.Vers * c.Haut * 0.5, c.Haut * 0.5, 4, c.Couleur, c.Vers, 0.6)
			end
			angle -= 0.05 * math.exp(-apres * 6) * math.abs(math.sin(apres * 13))
		end
		local fond = math.max(apres - 0.9, 0)
		return CFrame.new(-HAUT * (c.Large * 1.6 + 2) * fond ^ 2 * 1.4) * autour * CFrame.fromAxisAngle(c.Axe, angle) * autour:Inverse(), fond > 0.9
	elseif c.Genre == "Affaisse" then
		local u = math.min(t / c.Duree, 1)
		local tremble = hasard:NextUnitVector() * 0.12 * (1 - u)
		return CFrame.new(-HAUT * (c.Haut * 1.15 + 1) * u ^ 2.2 + c.Vers * c.Large * 0.2 * u + tremble) * autour * CFrame.fromAxisAngle(c.Axe, c.Angle * u) * autour:Inverse(), u >= 1
	end
	-- Projeté ou lâché : une vraie chute, un rebond, puis il s'enfonce.
	local demi = if c.Genre == "Vol" then math.min(c.Haut, c.Large) * 0.5 else c.Haut * 0.5
	local depart = c.Pivot.Y
	local function duree(y: number, v: number): number
		return (v + math.sqrt(math.max(v * v + 2 * PESANTEUR * math.max(y - c.Sol - demi, 0), 0))) / PESANTEUR
	end
	local fin = duree(depart, c.Vitesse.Y)
	local v2 = (PESANTEUR * fin - c.Vitesse.Y) * 0.28
	local bond = 2 * v2 / PESANTEUR
	local plat = c.Vitesse * PLAT
	local ecart: Vector3, tour: number
	if t < fin then
		ecart = plat * t + HAUT * (c.Vitesse.Y * t - PESANTEUR * t * t / 2)
		tour = c.Angle * t * (if c.Genre == "Vol" then 1 else 0.15)
	else
		if not c.Pose then
			c.Pose = true
			if c.Genre == "Chute" then
				EffetsController.eboulement(Vector3.new(c.Pivot.X, c.Sol, c.Pivot.Z), c.Large, c.Haut, c.Couleur, c.Vers, 0.6)
			end
		end
		local s = math.min(t - fin, bond)
		local sol = c.Sol + demi - depart
		ecart = plat * (fin + s * 0.5) + HAUT * (sol + v2 * s - PESANTEUR * s * s / 2)
		tour = c.Angle * (fin + s * 0.5) * (if c.Genre == "Vol" then 1 else 0.15)
	end
	local fond = math.max(t - fin - bond - 0.8, 0)
	return CFrame.new(ecart - HAUT * (demi * 2 + 1) * fond ^ 2 * 2) * autour * CFrame.fromAxisAngle(c.Axe, tour) * autour:Inverse(), fond > 0.8
end

local function animer()
	if #chutes == 0 then
		return
	end
	local maintenant = os.clock()
	local parts: { BasePart }, cadres: { CFrame } = {}, {}
	for n = #chutes, 1, -1 do
		local c = chutes[n]
		local cadre, finie = placer(c, maintenant)
		for _, x in c.Pieces do
			if finie then
				x.Part.Parent = nil
			else
				table.insert(parts, x.Part)
				table.insert(cadres, cadre * x.Cadre)
			end
		end
		if finie then
			table.remove(chutes, n)
		end
	end
	workspace:BulkMoveTo(parts, cadres, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Ce qui cache le géant à son pilote, et la transparence déjà donnée. Personne d'autre ne le voit changer.
local voiles: { [number]: number } = {}
local genants: { [number]: boolean } = {}
local voilee = "" -- carte où ils sont
local blocs: { [number]: { BasePart } } = {} -- boîtes du serveur, par élément de cette carte
local prochainVoile = 0

local function teinter(i: number, part: number, ici: boolean)
	local pieces = DecorController.morceaux(voilee, Demolition.elements(Liste.Cartes[voilee])[i])
	for _, liste in { pieces or {}, if ici then blocs[i] or {} else {} } do -- ailleurs, DecorController a déjà caché les boîtes
		for _, p in liste do
			p.LocalTransparencyModifier = part
		end
	end
end

local function voiler(dt: number)
	local modele = ViseeController.tir()
	local k = Taille.de(modele)
	if k == 1 and next(voiles) == nil then
		return
	end
	local carte = DecorController.carte()
	if voilee ~= carte.Nom then
		for i in voiles do
			teinter(i, 0, false)
		end
		table.clear(voiles)
		table.clear(genants)
		table.clear(blocs)
		voilee = carte.Nom
		local source = workspace:WaitForChild("Arene"):FindFirstChild(voilee)
		for _, p in if source then source:GetChildren() else {} do
			local i = p:GetAttribute("Element") :: number?
			if i and p:IsA("BasePart") then
				blocs[i] = blocs[i] or {}
				table.insert(blocs[i], p)
			end
		end
	end
	local camera, racine = workspace.CurrentCamera, if modele then modele.PrimaryPart else nil
	if os.clock() >= prochainVoile then
		prochainVoile = os.clock() + 0.1
		table.clear(genants)
		if k > 1 and camera and racine and #carte.Departs > 0 then
			local de = camera.CFrame.Position - carte.Centre
			for _, but in { Combat.tourelle(racine.Position, k), racine.Position } do
				for _, i in Demolition.entre(Demolition.elements(carte), etats[voilee] or {}, de, but - carte.Centre, 2) do
					genants[i] = true
					voiles[i] = voiles[i] or 0
				end
			end
		end
	end
	for i, avant in voiles do
		local but = if genants[i] then VOILE else 0
		local part = avant + math.clamp(but - avant, -4 * dt, 4 * dt)
		if part ~= avant then
			teinter(i, part, true)
		end
		voiles[i] = if part == 0 and but == 0 then nil :: any else part
	end
end

-- Ce que dit le serveur : cassé ou debout. Ce qui n'est pas en train de tomber disparaît sans bruit.
local function lire(nom: string, source: Instance)
	local carte = Liste.Cartes[nom]
	local casses = Demolition.lire(source:GetAttribute("Casse"))
	for i in etats[nom] do
		if not casses[i] then
			remettre(nom, i)
		end
	end
	for i in casses do
		if not etats[nom][i] then
			-- Il n'arrête déjà plus personne ; `CasseVue` arrive, ou bien on vient d'entrer.
			Demolition.marquer(carte, i, true)
			task.delay(ATTENTE, function()
				if not etats[nom][i] and Demolition.lire(source:GetAttribute("Casse"))[i] then
					local etat = retirer(carte, i)
					if etat then
						cacher(etat)
					end
				end
			end)
		end
	end
end

local function suivre(source: Instance)
	local nom = source.Name
	local carte = Liste.Cartes[nom]
	if not carte or etats[nom] then
		return
	end
	etats[nom] = {}
	source:GetAttributeChangedSignal("Casse"):Connect(function()
		lire(nom, source)
	end)
	lire(nom, source)
end

function EboulementController.demarrer()
	dossier = Instance.new("Folder")
	dossier.Name = "Gravats"
	dossier.Parent = workspace
	local arene = workspace:WaitForChild("Arene")
	rayon.FilterType = Enum.RaycastFilterType.Include
	rayon.FilterDescendantsInstances = { arene }
	arene.ChildAdded:Connect(suivre)
	for _, source in arene:GetChildren() do
		suivre(source)
	end
	-- Un décor monté après coup : on enlève ce qui était déjà cassé.
	DecorController.surMonte(function(nom: string)
		local ici = etats[nom]
		for i in if ici then table.clone(ici) else {} do
			ici[i] = nil
			local etat = retirer(Liste.Cartes[nom], i)
			if etat then
				cacher(etat)
			end
		end
	end)
	local evenement = ReplicatedStorage:WaitForChild("CasseVue") :: RemoteEvent
	evenement.OnClientEvent:Connect(function(nom: string, numeros: { number }, place: Vector3, sens: Vector3, force: number)
		if DecorController.carte().Nom == nom and etats[nom] and DecorController.dossier() then
			for _, i in numeros do
				tomber(Liste.Cartes[nom], i, place, sens, force)
			end
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		animer()
		voiler(dt)
	end)
end

return EboulementController
