--[[
	Un faux serveur Roblox : fait tourner les vrais services du jeu hors de Roblox, sur les vraies cartes, avec un temps à nous (une partie
	de cinq minutes passe en quelques secondes). Murs, sol et robots arrêtent les rayons comme en jeu ; les moteurs font avancer les robots.
	  local serveur = require("./lib/serveur")
	  serveur.garder("Arene")                       ne garde que cette arène (et le hangar) : bien plus rapide
	  serveur.lancer()                              démarre les services
	  local j = serveur.entrer("Ana")               un joueur arrive ; serveur.sortir(j)
	  serveur.envoyer(j, "Partie", "Lancer", ...)   il appuie sur quelque chose
	  serveur.avancer(5)                            cinq secondes passent ; `serveur.image` est appelé à chaque pas
	  serveur.repond = false                        les joueurs regardent la scène d'entrée de leur robot (sinon, ils la refusent)
	  serveur.erreurs                               tout ce qui a mal tourné
	  serveur.annonce = function(evenement, ...)    ce que le serveur dit à tous les écrans
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local serveur = { erreurs = {} :: { string }, temps = 1000, image = nil :: ((number) -> ())?, annonce = nil :: any, PAS = 1 / 20, repond = true }

-- ---- Le temps

type Attente = { Quand: number, Fil: thread, Args: { any } }
local attentes: { Attente } = {}
local function reprendre(fil: thread, ...: any)
	local ok, erreur = coroutine.resume(fil, ...)
	if not ok then
		table.insert(serveur.erreurs, debug.traceback(fil, tostring(erreur)))
	end
end
local function fil(f: any): thread
	return if type(f) == "thread" then f else coroutine.create(f)
end
local tache = {
	spawn = function(f: any, ...: any)
		local t = fil(f)
		reprendre(t, ...)
		return t
	end,
	delay = function(s: number, f: any, ...: any)
		table.insert(attentes, { Quand = serveur.temps + s, Fil = fil(f), Args = { ... } })
	end,
	wait = function(s: number?): number
		if s then -- sans durée : « à la prochaine image », pour souffler pendant un long calcul
			table.insert(attentes, { Quand = serveur.temps + s, Fil = coroutine.running(), Args = { s } })
			return coroutine.yield()
		end
		return 0
	end,
}

-- ---- Les objets

local function signal(): any
	local suiveurs: { any } = {}
	return {
		Connect = function(_, faire: any)
			table.insert(suiveurs, faire)
			return { Disconnect = function()
				table.remove(suiveurs, table.find(suiveurs, faire))
			end }
		end,
		Tirer = function(_, ...: any)
			for _, faire in table.clone(suiveurs) do
				tache.spawn(faire, ...)
			end
		end,
	}
end
local SIGNAUX = { ChildAdded = true, ChildRemoved = true, Destroying = true, Heartbeat = true, OnServerEvent = true, PlayerAdded = true, PlayerRemoving = true, CharacterAdded = true, AttributeChanged = true }
local FAMILLES = { Part = { BasePart = true, PVInstance = true }, Player = { Player = true }, Model = { PVInstance = true } }

local infos: { [any]: any } = {}
local objet: any = {}
local methodes: any = {}
function methodes.GetChildren(o)
	return table.clone(infos[o].Enfants)
end
function methodes.FindFirstChild(o, nom)
	for _, e in infos[o].Enfants do
		if e.Name == nom then
			return e
		end
	end
	return nil
end
methodes.WaitForChild = function(o, nom)
	return (assert(methodes.FindFirstChild(o, nom), `rien ne s'appelle {nom}`)) -- une seule valeur
end
function methodes.FindFirstChildOfClass(o, classe)
	for _, e in infos[o].Enfants do
		if infos[e].Classe == classe then
			return e
		end
	end
	return nil
end
function methodes.FindFirstAncestorOfClass(o, classe)
	local p = infos[o].Parent
	while p and infos[p].Classe ~= classe do
		p = infos[p].Parent
	end
	return p
end
function methodes.IsA(o, classe)
	local c = infos[o].Classe
	return c == classe or classe == "Instance" or (FAMILLES[c] ~= nil and FAMILLES[c][classe] == true)
end
function methodes.IsDescendantOf(o, autre)
	local p = infos[o].Parent
	while p do
		if p == autre then
			return true
		end
		p = infos[p].Parent
	end
	return false
end
function methodes.Destroy(o)
	local i = infos[o]
	if i.Detruit then
		return
	end
	if i.Signaux.Destroying then
		i.Signaux.Destroying:Tirer()
	end
	for _, e in table.clone(i.Enfants) do
		e:Destroy()
	end
	o.Parent = nil
	i.Detruit = true
end
function methodes.GetAttribute(o, nom)
	return infos[o].Attributs[nom]
end
function methodes.GetAttributes(o)
	return table.clone(infos[o].Attributs)
end
function methodes.SetAttribute(o, nom, valeur)
	assert(nom:match("^[%w_]+$"), `attribut « {nom} » refusé par Roblox`)
	local genre = typeof(valeur)
	assert(genre == "nil" or genre == "string" or genre == "boolean" or genre == "number" or genre == "Vector3" or genre == "CFrame" or genre == "Color3", `attribut {nom} : {genre}`)
	infos[o].Attributs[nom] = valeur
end
function methodes.GetAttributeChangedSignal()
	return signal()
end
function methodes.GetMass()
	return 40
end
function methodes.GetNetworkPing()
	return 0.05
end
function methodes.SetNetworkOwner() end
function methodes.FireAllClients(o, ...)
	if serveur.annonce then
		serveur.annonce(o.Name, ...)
	end
end
function methodes.PivotTo(o, place)
	o.PrimaryPart.CFrame = place
end
function methodes.FireClient() end

local DEFAUTS = { AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero, CFrame = CFrame.identity, CanQuery = true, Anchored = false, Value = 0 }
function objet.__index(o, cle)
	local i = infos[o]
	if methodes[cle] then
		return methodes[cle]
	elseif SIGNAUX[cle] then
		i.Signaux[cle] = i.Signaux[cle] or signal()
		return i.Signaux[cle]
	elseif cle == "Parent" then
		return i.Parent
	elseif cle == "Position" and i.Valeurs.CFrame then
		return i.Valeurs.CFrame.Position
	end
	local valeur = i.Valeurs[cle]
	return if valeur == nil then DEFAUTS[cle] else valeur
end
function objet.__newindex(o, cle, valeur)
	local i = infos[o]
	if i.Classe == "WeldConstraint" then
		-- Une pièce soudée suit l'autre : on retient où elle est, vue d'elle.
		local a, b = if cle == "Part0" then valeur else i.Valeurs.Part0, if cle == "Part1" then valeur else i.Valeurs.Part1
		if a and b then
			b.Relatif = a.CFrame:ToObjectSpace(b.CFrame)
		end
	end
	if cle == "Parent" then
		assert(not (i.Detruit and valeur), "objet détruit")
		if i.Parent then
			local freres = infos[i.Parent].Enfants
			table.remove(freres, assert(table.find(freres, o)))
		end
		i.Parent = valeur
		if valeur then
			table.insert(infos[valeur].Enfants, o)
			if infos[valeur].Signaux.ChildAdded then
				infos[valeur].Signaux.ChildAdded:Tirer(o)
			end
		end
	elseif cle == "Position" then
		i.Valeurs.CFrame = CFrame.new(valeur)
	else
		i.Valeurs[cle] = valeur
	end
end
function serveur.creer(classe: string): any
	local o = setmetatable({}, objet)
	infos[o] = { Classe = classe, Valeurs = { Name = classe }, Attributs = {}, Enfants = {}, Signaux = {} }
	return o
end

-- ---- Le monde

local monde = serveur.creer("Folder")
serveur.monde = monde
monde.Gravity = 196.2
local arene = serveur.creer("Folder")
arene.Name = "Arene"
arene.Parent = monde
local bloc = serveur.creer("Part")
bloc.Parent = arene
local Liste: any, Murs: any = nil, nil
local murs: { [string]: any } = {}
local GRAIN = { Rayon = 0.2, Bas = 0, Haut = 0.3, Bord = 0 }

-- La vitre d'un pilote, et lui derrière : leurs vraies boîtes. Distance le long du rayon, ou nil.
local function boite(zone: any, racine: any, de: any, sens: any, grosseur: number): number?
	local place = racine.CFrame * zone.Relatif
	local o, d, demi = place:PointToObjectSpace(de), place:VectorToObjectSpace(sens), zone.Size / 2 + Vector3.new(1, 1, 1) * grosseur
	local entre, sort = 0, math.huge
	for _, axe in { "X", "Y", "Z" } do
		if math.abs(d[axe]) < 1e-6 then
			if math.abs(o[axe]) > demi[axe] then
				return nil
			end
		else
			local a, b = (-demi[axe] - o[axe]) / d[axe], (demi[axe] - o[axe]) / d[axe]
			entre, sort = math.max(entre, math.min(a, b)), math.min(sort, math.max(a, b))
		end
	end
	return if entre <= sort then entre else nil
end

local function lancerRayon(de: any, vers: any, params: any, grosseur: number): any
	local carte = Liste.ici(de)
	local long = vers.Magnitude
	if long < 1e-4 then
		return nil
	end
	local sens = vers / long
	local record, choix, place = long, nil, nil
	for _, x in params.FilterDescendantsInstances do
		if x == arene then
			local m = murs[carte.Nom]
			if math.abs(sens.Y) > 0.98 and sens.Y < 0 then
				local sol = m:sol(de.X - carte.Centre.X, de.Z - carte.Centre.Z, de.Y - carte.Centre.Y)
				if sol and de.Y - (sol + carte.Centre.Y) < record then
					record, choix, place = de.Y - (sol + carte.Centre.Y), bloc, Vector3.new(de.X, sol + carte.Centre.Y, de.Z)
				end
			else
				local d = 0
				while d < record do
					local p = de + sens * d - carte.Centre
					if p.Y < -0.1 or not m:libre(p, GRAIN) then
						record, choix, place = d, bloc, p + carte.Centre
						break
					end
					d += 1
				end
			end
		else
			local r = x.PrimaryPart
			local k = x:GetAttribute("Taille") or 1
			local avant = (r.Position - de):Dot(sens)
			for _, nom in { "ZoneVitre", "ZonePilote" } do
				local z = x:FindFirstChild(nom)
				local loin = if z and z.CanQuery then boite(z, r, de, sens, grosseur) else nil
				if loin and loin < record then
					record, choix, place = loin, z, de + sens * loin
				end
			end
			if avant > 0 and avant - 3 * k < record then
				local p = de + sens * avant
				local ecart = p - r.Position
				if (ecart * Vector3.new(1, 0, 1)).Magnitude < 3.4 * k + grosseur and ecart.Y > -4 * k and ecart.Y < 5.6 * k then
					record = math.max(avant - 3 * k, 0)
					place = de + sens * record
					choix = x:FindFirstChild(if ecart.Y > 1.5 * k then "ZoneTete" elseif ecart.Y < -1.5 * k then `ZonePatte{math.random(8)}` else "Racine")
					if not choix or not choix.CanQuery then
						choix = r
					end
				end
			end
		end
	end
	return if choix then { Instance = choix, Position = place, Normal = if choix == bloc and sens.Y < -0.9 then Vector3.new(0, 1, 0) else -sens, Distance = record } else nil
end
methodes.Raycast = function(_, de, vers, params)
	return lancerRayon(de, vers, params, 0)
end
methodes.Spherecast = function(_, de, rayon, vers, params)
	return lancerRayon(de, vers, params, rayon)
end
methodes.GetPartBoundsInRadius = function(_, p, rayon)
	local carte = Liste.ici(p)
	return if murs[carte.Nom]:libre(p - carte.Centre, { Rayon = rayon, Bas = -rayon, Haut = rayon, Bord = 0 }) then {} else { bloc }
end
methodes.GetServerTimeNow = function()
	return serveur.temps + 5e5
end

-- ---- Les services de Roblox

local joueurs = serveur.creer("Folder")
methodes.GetPlayers = function()
	return table.clone(infos[joueurs].Enfants)
end
local horloge = serveur.creer("Folder")
local commun = serveur.creer("Folder")
serveur.commun = commun
local services = {
	Players = joueurs, RunService = horloge, ReplicatedStorage = commun,
	PhysicsService = { RegisterCollisionGroup = function() end, CollisionGroupSetCollidable = function() end },
	DataStoreService = {},
}

local function noeud(chemin: string): any
	return setmetatable({ Chemin = chemin }, { __index = function(_, nom)
		return noeud(if nom == "Parent" then chemin:match("^(.*)/") or "." else `{chemin}/{nom}`)
	end })
end
infos[commun].Valeurs.Shared = noeud("src/shared")

local base: { [string]: any } = {
	Instance = { new = serveur.creer }, workspace = monde, task = tache,
	os = setmetatable({ clock = function()
		return serveur.temps
	end }, { __index = os }),
	Enum = roblox.Enum, Vector2 = roblox.Vector2, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, PhysicalProperties = roblox.PhysicalProperties,
	RaycastParams = { new = function()
		return { FilterDescendantsInstances = {} }
	end },
	OverlapParams = { new = function()
		return { FilterDescendantsInstances = {} }
	end },
	Random = { new = function()
		return { NextNumber = function()
			return math.random()
		end, Shuffle = function(_, liste)
			for i = #liste, 2, -1 do
				local k = math.random(i)
				liste[i], liste[k] = liste[k], liste[i]
			end
		end }
	end },
	print = function() end,
	warn = function(...)
		table.insert(serveur.erreurs, table.concat({ ... }, " "))
	end,
	game = { GetService = function(_, nom: string)
		return assert(services[nom], `service {nom} à imiter`)
	end },
}

local charges: { [string]: any } = {}
function serveur.charger(chemin: string): any
	if charges[chemin] == nil then
		local ici = table.clone(base)
		ici.script = noeud((chemin:gsub("%.luau$", "")))
		ici.require = function(module: any)
			return serveur.charger(`{module.Chemin}.luau`)
		end
		setmetatable(ici :: any, { __index = getfenv() })
		charges[chemin] = luau.load(fs.readFile(chemin), { debugName = chemin, environment = ici :: any, codegenEnabled = true })()
	end
	return charges[chemin]
end

-- ---- Ce que le test appelle

function serveur.garder(...: string)
	Liste = serveur.charger("src/shared/Cartes/Liste.luau")
	local noms = { ... }
	for i = #Liste.Ordre, 1, -1 do
		local nom = Liste.Ordre[i]
		if nom ~= Liste.Accueil and not table.find(noms, nom) then
			table.remove(Liste.Ordre, i)
			Liste.Cartes[nom] = nil
		end
	end
end

function serveur.lancer()
	Liste = serveur.charger("src/shared/Cartes/Liste.luau")
	Murs = serveur.charger("src/shared/Cartes/Murs.luau")
	for nom, carte in Liste.Cartes do
		murs[nom] = Murs.nouveau(carte)
		local dossier = serveur.creer("Folder")
		dossier.Name, dossier.Parent = nom, arene
	end
	local S = "src/server/Services/"
	serveur.charger(S .. "DemolitionService.luau").demarrer()
	serveur.charger(S .. "CombatService.luau").demarrer()
	serveur.charger(S .. "PiloteService.luau").demarrer()
	serveur.charger(S .. "RobotService.luau").demarrer()
	serveur.charger(S .. "EmoteService.luau").demarrer(serveur.charger(S .. "RobotService.luau").robotDe)
	serveur.charger(S .. "IAService.luau").demarrer()
	serveur.charger(S .. "PiegeService.luau").demarrer()
	serveur.charger(S .. "PartieService.luau").demarrer()
	serveur.charger(S .. "VoteService.luau").demarrer()
	serveur.charger(S .. "CarteService.luau").demarrer()
end

local ids = 100
function serveur.entrer(nom: string): any
	ids += 1
	local j = serveur.creer("Player")
	j.Name, j.DisplayName, j.UserId = nom, nom, ids
	j.Parent = joueurs
	joueurs.PlayerAdded:Tirer(j)
	serveur.habiller(j)
	return j
end
-- Un personnage neuf pour ce joueur, dans le hangar.
function serveur.habiller(j: any)
	if j.Character then
		j.Character:Destroy()
	end
	local personnage, racine, h = serveur.creer("Model"), serveur.creer("Part"), serveur.creer("Humanoid")
	racine.Name, racine.Size, racine.Parent = "HumanoidRootPart", Vector3.new(2, 2, 1), personnage
	h.HipHeight, h.Health, h.RigType, h.Parent = 2, 100, roblox.Enum.HumanoidRigType.R15, personnage
	local hangar = Liste.Cartes[Liste.Accueil]
	racine.CFrame = hangar.Pilotes[1] + hangar.Centre + Vector3.new(0, 3, 0)
	personnage.PrimaryPart, personnage.Parent = racine, monde
	j.Character = personnage
	j.CharacterAdded:Tirer(personnage)
end
function serveur.sortir(j: any)
	joueurs.PlayerRemoving:Tirer(j)
	j.Character:Destroy()
	j.Parent = nil
end
function serveur.envoyer(j: any, evenement: string, ...: any)
	methodes.WaitForChild(commun, evenement).OnServerEvent:Tirer(j, ...)
end
function serveur.robots(): { any }
	return methodes.GetChildren(methodes.WaitForChild(monde, "Robots"))
end

-- Les moteurs poussent les robots, comme la physique de Roblox.
local function bouger(dt: number)
	for _, modele in serveur.robots() do
		local r = modele.PrimaryPart
		if r and not r.Anchored then
			local v = methodes.FindFirstChild(r, "Moteur").VectorVelocity
			r.CFrame = methodes.FindFirstChild(r, "Cap").CFrame.Rotation + r.Position + v * dt
			r.AssemblyLinearVelocity = v
		end
	end
end

-- Ceux qui sont à pied volent, puis s'arrêtent au sol ou devant un mur.
local DEBOUT = { Rayon = 0.7, Bas = 2.4, Haut = 4.6, Bord = 0.9 }
local function tomber(dt: number)
	for _, j in methodes.GetPlayers() do
		local r = if j.Character then j.Character.PrimaryPart else nil
		if r and not r.Anchored then
			local carte = Liste.ici(r.Position)
			local m = murs[carte.Nom]
			local v = r.AssemblyLinearVelocity - Vector3.new(0, 196 * dt, 0)
			local pieds = r.Position - carte.Centre - Vector3.new(0, 3, 0)
			local apres = m:aller(pieds, pieds + v * dt, DEBOUT)
			local sol = m:sol(apres.X, apres.Z, math.max(pieds.Y, apres.Y) + 1) or 0
			if apres.Y <= sol then
				apres, v = Vector3.new(apres.X, sol, apres.Z), Vector3.zero
			end
			r.CFrame = r.CFrame.Rotation + apres + carte.Centre + Vector3.new(0, 3, 0)
			r.AssemblyLinearVelocity = v
		end
	end
end

function serveur.avancer(duree: number)
	local fin = serveur.temps + duree
	while serveur.temps < fin - 1e-6 do
		local dt = serveur.PAS
		serveur.temps += dt
		local prets = {}
		for i = #attentes, 1, -1 do
			if attentes[i].Quand <= serveur.temps then
				table.insert(prets, table.remove(attentes, i))
			end
		end
		table.sort(prets, function(a, b)
			return a.Quand < b.Quand
		end)
		for _, a in prets do
			reprendre(a.Fil, table.unpack(a.Args))
		end
		for _, j in if serveur.repond then methodes.GetPlayers() else {} do
			if j:GetAttribute("Entree") then
				serveur.envoyer(j, "Entree")
			end
		end
		if serveur.image then
			serveur.image(dt)
		end
		bouger(dt)
		tomber(dt)
		horloge.Heartbeat:Tirer(dt)
	end
end

return serveur
