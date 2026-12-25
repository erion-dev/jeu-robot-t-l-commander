--[[
	Le géant du combat de boss, sur l'écran : son image (AnimationController, à côté d'un robot ordinaire), puis le décor qui s'écroule
	(EboulementController). Le vrai code tourne sur un faux écran (lib/ecran) ; le temps avance image par image.
	  lune run dev/tests/geant.test.luau [carte]
	  lune run dev/tests/geant.test.luau echange      changer de robot au garage quand son modèle arrive en retard ou se télécharge lentement
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local ecran = require("./lib/ecran")
local V, C = roblox.Vector3.new, roblox.CFrame.new
local rien = function() end
local CO = "src/client/Controllers/"
local IMAGE = 1 / 30

-- ---- Le temps : une file de ce qui doit se faire plus tard
ecran.horloge = 100
local file: { { Quand: number, Faire: () -> () } } = {}
local function plusTard(delai: number, faire: () -> ())
	table.insert(file, { Quand = ecran.horloge + delai, Faire = faire })
end
ecran.taches = setmetatable({ delay = function(delai: number, faire: any, ...)
	local args = { ... }
	plusTard(delai, function()
		faire(table.unpack(args))
	end)
end, wait = function(delai: number?)
	-- La suite de ce qui attend se fera dans la même file.
	local fil = coroutine.running()
	plusTard(delai or 0, function()
		task.spawn(fil)
	end)
	coroutine.yield()
end }, { __index = task })
local images: { (number) -> () } = {}
local function avancer(duree: number, chaque: ((number) -> ())?)
	local fin = ecran.horloge + duree
	while ecran.horloge < fin do
		ecran.horloge += IMAGE
		local reste = {}
		local prets = file
		file = {}
		for _, x in prets do
			if x.Quand <= ecran.horloge then
				x.Faire()
			else
				table.insert(reste, x)
			end
		end
		for _, x in reste do
			table.insert(file, x)
		end
		if chaque then
			chaque(IMAGE)
		end
		for _, faire in images do
			faire(IMAGE)
		end
		ecran.tirer(ecran.services.Battements, "RenderStepped", IMAGE)
	end
end

-- ---- Le jeu autour
local joueur = ecran.creer("Folder", { Name = "Moi", UserId = 42 })
ecran.services.Players = { LocalPlayer = joueur, GetPlayers = function()
	return { joueur }
end }
local battements = ecran.creer("Folder")
ecran.services.Battements = battements
ecran.services.RunService = setmetatable({ BindToRenderStep = function(_, _, _, faire)
	table.insert(images, faire)
end }, { __index = battements })
ecran.services.UserInputService = { TouchEnabled = false, MouseEnabled = true, KeyboardEnabled = true }
ecran.services.TweenService = { Create = function()
	return { Play = rien, Cancel = rien, Completed = { Connect = rien, Once = rien } }
end }
ecran.services.Debris = { AddItem = function(_, o, delai: number)
	plusTard(delai, function()
		o:Destroy()
	end)
end }
ecran.services.Lighting = ecran.creer("Folder")
ecran.services.SoundService = ecran.creer("Folder")

local Liste = ecran.charger("src/shared/Cartes/Liste.luau")
local Demolition = ecran.charger("src/shared/Cartes/Demolition.luau")
local Murs = ecran.charger("src/shared/Cartes/Murs.luau")
local Taille = ecran.charger("src/shared/Robots/Taille.luau")
local Arachnide = ecran.charger("src/shared/Robots/Arachnide.luau")
local K = Taille.Boss
local ECHANGE = process.args[1] == "echange"
local nomCarte = if ECHANGE then "Arene" else process.args[1] or "Arene"
local carte = assert(Liste.Cartes[nomCarte], "carte inconnue")
joueur:SetAttribute("Carte", nomCarte)

local dossiers = ecran.creer("Folder", { Name = "Arene" })
local source = ecran.creer("Folder", { Name = nomCarte })
source.Parent = dossiers
local robots = ecran.creer("Folder", { Name = "Robots" })
local bloc = ecran.creer("Part")
local sols = Murs.nouveau(carte, nil, Demolition.fragiles(carte)) -- ce qui tient toujours : le géant casse le reste
local bouges = 0
local monde = ecran.creer("Folder", {
	Name = "Workspace",
	Terrain = ecran.creer("Folder"),
	CurrentCamera = { CFrame = C(carte.Centre + V(0, 30, 60)), FieldOfView = 70, ViewportSize = roblox.Vector2.new(1280, 720) },
	GetServerTimeNow = function()
		return ecran.horloge
	end,
	-- Seuls les sols comptent ici.
	Raycast = function(_, de: any, vers: any)
		if vers.Y >= -0.01 or math.abs(vers.X) + math.abs(vers.Z) > 0.01 then
			return nil
		end
		local q = de - carte.Centre
		local y = sols:sol(q.X, q.Z, q.Y)
		if not y or q.Y - y > -vers.Y then
			return nil
		end
		return { Position = carte.Centre + V(q.X, y, q.Z), Normal = V(0, 1, 0), Distance = q.Y - y, Instance = bloc }
	end,
	Spherecast = rien,
	BulkMoveTo = function(_, parts, places)
		assert(#parts == #places, "autant de places que de pièces")
		for i, p in parts do
			local cf = places[i]
			local t = cf.Position + cf.XVector + cf.YVector
			assert(t.X == t.X and t.Y == t.Y and t.Z == t.Z and t.Magnitude < 1e5, `{p.Name} n'est nulle part`)
			p.CFrame = cf
		end
		bouges += #parts
	end,
})
ecran.services.Workspace = monde
dossiers.Parent, robots.Parent = monde, monde

-- Les modèles, comme ModeleService les range.
local modeles = ecran.creer("Folder", { Name = "ModelesRobots" })
for nom, chemin in { Arachnide = "Robots/ArachnideFiche", Modifs = "Robots/ModifsFiche", Boss = "Robots/BossFiche", Chassis = "Robots/ChassisFiche", Decor = "Cartes/DecorFiche", Forge = "Cartes/ForgeFiche", Abysse = "Cartes/AbysseFiche", Banquise = "Cartes/BanquiseFiche", Gare = "Cartes/GareFiche", Usine = "Cartes/UsineFiche", Tempete = "Cartes/TempeteFiche", Lune = "Cartes/LuneFiche" } do
	local dossier = ecran.creer("Folder", { Name = nom })
	for _, x in ecran.charger(`src/shared/{chemin}.luau`).Pieces do
		local p = ecran.creer("Part")
		local centre, taille = x.Centre, x.Taille
		if nom == "Arachnide" and x.Segment == "Tete" then
			centre, taille = Arachnide.ReduireTete(centre), taille * Arachnide.EchelleTete
		elseif nom == "Arachnide" and x.Segment:match("^Pince") then
			centre, taille = centre * Arachnide.EchellePince, taille * Arachnide.EchellePince
		end
		p.Name, p.Size = x.Nom, taille
		p:SetAttribute("Place", C(centre))
		p:SetAttribute("Segment", x.Segment)
		p.Parent = dossier
	end
	if not (ECHANGE and nom == "Chassis") then
		dossier.Parent = modeles
	else
		ecran.communs.Retard = dossier
	end
end
ecran.communs.ModelesRobots = modeles
ecran.communs.Peintures = ecran.creer("Folder")
local casseVue = ecran.creer("Folder", { Name = "CasseVue" })
local ecouteurs = {}
casseVue = { OnClientEvent = { Connect = function(_, faire)
	table.insert(ecouteurs, faire)
end } }
ecran.communs.CasseVue = casseVue

local bruits: { [string]: number } = {}
ecran.modules[CO .. "SonController.luau"] = { jouer = function(nom)
	bruits[nom] = (bruits[nom] or 0) + 1
end, boucle = function()
	return {}
end, doser = rien }
local muet = { __index = function()
	return rien
end }
for _, nom in { "PartieController", "MembreController", "VisionController", "ViseeController", "PreferencesController", "Annonce" } do
	ecran.modules[`{CO}{nom}.luau`] = setmetatable({}, muet)
end
ecran.charger(CO .. "EffetsController.luau").demarrer()
local Animation = ecran.charger(CO .. "AnimationController.luau")
Animation.demarrer()

-- ---- 1. Un robot et le géant, côte à côte
local HAUTEUR = Arachnide.Racine.Hauteur
local function sol(x: number, z: number): number
	return sols:sol(x, z, 60) or 0
end
local function robot(nom: string, x: number, z: number, taille: number): any
	local m = ecran.creer("Model")
	m.Name = nom
	local r = ecran.creer("Part")
	r.Name = "Racine"
	r.CFrame = C(carte.Centre + V(x, sol(x, z) + HAUTEUR * taille, z))
	r.Parent = m
	m.PrimaryPart = r
	for cle, valeur in { Robot = "Arachnide", Carte = nomCarte, Pattes = "99999999", Tete = 100, Corps = 100, Poste = true, Pilote = 42 } :: any do
		m:SetAttribute(cle, valeur)
	end
	if taille ~= 1 then
		m:SetAttribute("Taille", taille)
	end
	m.Parent = robots
	ecran.tirer(robots, "ChildAdded", m)
	return m
end
-- Ce que ce robot occupe, coins compris.
local function boite(m: any, motif: string?, sans: string?): (any, any)
	local bas, haut = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
	for _, p in monde:WaitForChild("Visuels"):WaitForChild(m.Name):WaitForChild("Coque"):GetChildren() do
		if p:IsA("BasePart") and (not motif or p.Name:match(motif)) and not (sans and p.Name:match(sans)) then
			local cf, t = p.CFrame, p.Size / 2
			local r = V(
				math.abs(cf.XVector.X) * t.X + math.abs(cf.YVector.X) * t.Y + math.abs(cf.ZVector.X) * t.Z,
				math.abs(cf.XVector.Y) * t.X + math.abs(cf.YVector.Y) * t.Y + math.abs(cf.ZVector.Y) * t.Z,
				math.abs(cf.XVector.Z) * t.X + math.abs(cf.YVector.Z) * t.Y + math.abs(cf.ZVector.Z) * t.Z
			)
			bas, haut = bas:Min(cf.Position - r), haut:Max(cf.Position + r)
		end
	end
	return bas, haut
end
local depart = carte.Departs[1].Position
local place = V(depart.X, 0, depart.Z)
-- ---- Changer de robot : à chaque image, une seule image de lui, entière, jamais un mélange de deux robots.
if ECHANGE then
	local Modifs = ecran.charger("src/shared/Robots/Modifs.luau")
	-- À part : son image attend les modèles, le temps, lui, doit continuer.
	local m: any
	task.spawn(function()
		m = robot("Garage", place.X, place.Z, 1)
	end)
	m = robots:FindFirstChild("Garage")
	local PROPRES = { Scorpion = "^Scorpion", Crabe = "^Crabe" }
	local voulu = "Arachnide"
	local vu: string? = nil
	local changements, absences = 0, 0
	local function regarder()
		local images = {}
		for _, d in monde:WaitForChild("Visuels"):GetChildren() do
			if d.Name == "Garage" then
				table.insert(images, d)
			end
		end
		assert(#images <= 1, `{#images} robots l'un dans l'autre`)
		if not images[1] then
			assert(not vu, "il a disparu")
			absences += 1
			return
		end
		local la: { [string]: boolean } = {}
		local tete = false
		for _, p in images[1]:WaitForChild("Coque"):GetChildren() do
			for nom, motif in PROPRES do
				la[nom] = la[nom] or p.Name:match(motif) ~= nil
			end
			tete = tete or p.Name == "Tete_Coque"
		end
		local ici = if la.Scorpion then "Scorpion" elseif la.Crabe then "Crabe" else "Arachnide"
		assert(not (la.Scorpion and la.Crabe) and tete == (ici == "Arachnide"), "deux robots mélangés")
		-- Il n'est jamais figé : sa pièce suit son corps.
		changements += if ici ~= vu then 1 else 0
		vu = ici
	end
	local function choisir(chassis: string, coque: string)
		local e = table.clone(Modifs.Defaut)
		e.Chassis, e.Coque = chassis, coque
		voulu = chassis
		m:SetAttribute("Equipement", Modifs.ecrire(e))
		ecran.taches.spawn(Animation.rhabiller, m)
	end
	-- Le modèle n'est pas là : il se montre quand même, et on peut cliquer partout.
	for i = 1, 24 do
		choisir(({ "Scorpion", "Crabe", "Arachnide" })[i % 3 + 1], if i % 2 == 0 then "Or" else "Rouge")
		avancer(0.7, regarder)
	end
	choisir("Scorpion", "Or")
	avancer(0.2, regarder)
	assert(vu == "Arachnide", `sans modèle : {vu}`)
	assert(absences * IMAGE < 8.2, `{absences * IMAGE} s sans robot`)
	-- Il arrive : le robot choisi apparaît tout seul.
	ecran.communs.Retard.Parent = modeles
	avancer(1, regarder)
	assert(vu == "Scorpion", `le modèle est là, mais on voit : {vu}`)
	-- Ses formes sont longues à télécharger : l'ancien reste, puis le neuf le remplace d'un coup.
	for _, nom in { "Crabe", "Arachnide", "Scorpion", "Crabe" } do
		choisir(nom, "Bleu")
		avancer(0.1, regarder)
		assert(vu == nom, `on a choisi {nom}, on voit {vu}`)
	end
	changements = 0
	for i = 1, 30 do -- il clique comme un fou
		choisir(({ "Scorpion", "Crabe", "Arachnide" })[i % 3 + 1], "Or")
		avancer(IMAGE, regarder)
	end
	avancer(0.2, regarder)
	assert(vu == voulu and changements >= 25, `il a choisi {voulu}, on voit {vu}`)
	print(`échange : OK, {math.round(absences * IMAGE * 10) / 10} s sans robot quand le modèle manque`)
	process.exit(0)
end
local petit = robot("Petit", place.X + 30, place.Z, 1)
local geant = robot("Geant", place.X, place.Z, K)
avancer(0.4)
local function mesures(m: any): (any, number)
	local bas, haut = boite(m, nil, "^Boss") -- sans l'armure du géant
	return haut - bas, bas.Y - (m.PrimaryPart.Position.Y - HAUTEUR * Taille.de(m))
end
local t1, sous1 = mesures(petit)
local g1, sousG1 = mesures(geant)
assert((g1 - t1).Magnitude < 1.5 and math.abs(sousG1) < 0.8, `il devait arriver à la taille d'un robot : {g1} au lieu de {t1}, pieds à {sousG1}`)
avancer(0.7)
local milieu = mesures(geant)
assert(milieu.Y > t1.Y * 1.3 and milieu.Y < t1.Y * K, `il devait être en train de grandir : {milieu.Y}`)
avancer(2)
t1, sous1 = mesures(petit)
g1, sousG1 = mesures(geant)
print(`robot {t1}, pieds à {sous1} ; géant {g1}, pieds à {sousG1}`)
for _, axe in { "X", "Y", "Z" } do
	local fois = g1[axe] / t1[axe]
	assert(math.abs(fois - K) < K * 0.12, `{axe} : le géant fait {fois} fois un robot, au lieu de {K}`)
end
assert(math.abs(sousG1) < 0.35 * K and math.abs(sous1) < 0.35, `pieds : {sous1}, {sousG1}`)
assert((bruits.PasGeant or 0) >= 3 and bruits.Rugit == 1, "il grandit sans bruit")

-- Son armure : toutes ses pièces, à sa taille, ses cornes au-dessus de tout, rien sous le sol. Un robot ordinaire n'en a pas.
local cornes = 0
for _, x in ecran.charger("src/shared/Robots/BossFiche.luau").Pieces do
	cornes = math.max(cornes, if x.Segment == "BossCrane" then x.Centre.Y + x.Taille.Y / 2 else 0)
end
local function armure(m: any): { [string]: number }
	local combien = {}
	for _, p in monde:WaitForChild("Visuels"):WaitForChild(m.Name):WaitForChild("Coque"):GetChildren() do
		if p.Name:match("^Boss") then
			combien[p.Name] = (combien[p.Name] or 0) + 1
		end
	end
	return combien
end
local porte = armure(geant)
assert(next(armure(petit)) == nil, "un robot ordinaire porte l'armure du géant")
for nom, nombre in { BossCrane_Corps = 1, BossCrane_Lumiere = 1, BossCouronne_Corps = 1, BossCouronne_Lumiere = 1, BossGueule_Corps = 1, BossGueule_Lumiere = 1, BossEpaule_Corps = 8, BossTibia_Corps = 8, BossTibia_Lumiere = 8, BossGriffe_Corps = 8 } do
	assert(porte[nom] == nombre, `{nom} : {porte[nom]} au lieu de {nombre}`)
end
local basse, haute = boite(geant, "^Boss")
local pieds = geant.PrimaryPart.Position.Y - HAUTEUR * K
print(`armure : de {basse.Y - pieds} à {haute.Y - pieds} studs du sol, {haute.X - basse.X} de large`)
assert(math.abs(haute.Y - pieds - cornes * K) < 1.5 * K and basse.Y > pieds - 0.5 * K, "l'armure n'est pas à sa place")

-- Blessé, il enrage : il rugit une fois, son feu s'attise, et tout le monde le voit à ses yeux.
local function yeux(): any
	return monde:WaitForChild("Visuels"):WaitForChild("Geant"):WaitForChild("Coque"):FindFirstChild("BossCrane_Lumiere").Color
end
local calme = yeux()
geant:SetAttribute("Rage", true)
local change = 0
avancer(1.5, function()
	change = math.max(change, math.abs(yeux().G - calme.G))
end)
assert(bruits.Rugit == 2 and change > 0.05, `la rage ne se voit pas : {bruits.Rugit} cris, {change}`)

-- Il marche, puis court : ses pieds restent au sol, son corps au-dessus de sa vraie place.
local racine = geant.PrimaryPart
local pas = bruits.PasGeant
for _, allure in { 14, 24 } do
	local vers = (V(0, 0, 0) - place).Unit
	local pire = 0
	avancer(2, function(dt)
		local p = racine.Position + vers * allure * dt - carte.Centre
		racine.CFrame = roblox.CFrame.lookAt(V(), vers).Rotation + carte.Centre + V(p.X, sol(p.X, p.Z) + HAUTEUR * K, p.Z)
		racine.AssemblyLinearVelocity = vers * allure
		local bas, haut = boite(geant, nil, "^Boss")
		pire = math.max(pire, (((bas + haut) / 2 - racine.Position) * V(1, 0, 1)).Magnitude)
	end)
	racine.AssemblyLinearVelocity = V()
	assert(pire < 6 * K, `son image s'écarte de lui de {pire} studs`)
end
avancer(1)
_, sousG1 = mesures(geant) -- une patte peut être au pied d'une marche
assert(sousG1 > -2.7 and sousG1 < 0.6 * K, `après la marche, ses pieds sont à {sousG1}`)
assert(bruits.PasGeant - pas > 6, "ses pas ne s'entendent pas")

-- Il frappe : la patte se lève au-dessus de sa tête, puis la pince s'abat devant lui, à hauteur de robot.
local Combat = ecran.charger("src/shared/Robots/Combat.luau")
local Equilibre = ecran.charger("src/shared/Robots/Equilibre.luau")
local _, lacet = racine.CFrame:ToOrientation()
local avant = roblox.CFrame.Angles(0, lacet, 0).LookVector
local COTES = { "D", "G" }
for rang = 1, 2 do
	local bras = Combat.bras(Equilibre.Pieds, table.create(8, false), 0, rang == 2)
	local pinces = {}
	local leve, plusLoin, bas = 0, 0, math.huge
	Animation.coup(geant, bras, lacet, rang)
	avancer(0.9, function()
		if #pinces == 0 then
			-- Celles qui bougent, pas les autres pattes : la plus haute à cet instant.
			for _, p in monde:WaitForChild("Visuels"):WaitForChild("Geant"):WaitForChild("Coque"):GetChildren() do
				if p.Name:match(`^[{table.concat(COTES)}]_Pince_`) then
					table.insert(pinces, p)
				end
			end
		end
		for _, p in pinces do
			local ecart = p.Position - racine.Position
			leve = math.max(leve, ecart.Y + HAUTEUR * K)
			if ecart:Dot(avant) > plusLoin then
				plusLoin, bas = ecart:Dot(avant), ecart.Y + HAUTEUR * K
			end
		end
	end)
	print(`coup {rang}, patte {bras} : la pince monte à {leve} studs, puis va à {plusLoin} studs devant et {bas} du sol`)
	assert(leve > 5 * K and plusLoin > 7 * K and plusLoin < 12 * K and bas < 9, "le coup du géant")
end

-- Une patte de moins, un saut, sa mort : rien ne casse.
geant:SetAttribute("Pattes", "99990999")
racine.CFrame += V(0, 12, 0)
racine.AssemblyLinearVelocity = V(0, 25, 0)
avancer(0.4)
racine.CFrame -= V(0, 12, 0)
racine.AssemblyLinearVelocity = V()
avancer(0.6)
assert(armure(geant).BossEpaule_Corps == 7 and armure(geant).BossGriffe_Corps == 7, "l'armure d'une patte arrachée reste en l'air")
geant:SetAttribute("Detruit", true)
avancer(0.5)
geant.Parent = nil
ecran.tirer(robots, "ChildRemoved", geant)
petit.Parent = nil
ecran.tirer(robots, "ChildRemoved", petit)
avancer(3)
assert(#monde:WaitForChild("Visuels"):GetChildren() == 0, "l'image d'un robot reste après lui")

-- ---- 2. Le décor
local murs: { [any]: { any } } = {} -- blocs du serveur
for i, e in Demolition.elements(carte) do
	murs[e] = {}
	for _ in e.Blocs do
		local p = ecran.creer("Part")
		p:SetAttribute("Element", i)
		p.Parent = source
		table.insert(murs[e], p)
	end
end
local Decor = ecran.charger(CO .. "DecorController.luau")
local Eboulement = ecran.charger(CO .. "EboulementController.luau")
Eboulement.demarrer()
Decor.preparer(nomCarte)
local elements = Demolition.elements(carte)
for _ = 1, 200 do -- il se monte un peu à chaque image
	if not Decor.morceaux(nomCarte, elements[1]) then
		avancer(0.5)
	end
end
assert(Decor.morceaux(nomCarte, elements[1]), "le décor n'est pas monté")
Decor.dossier = function()
	return monde
end
-- Tout ce qu'on voit, et sa place.
local debout: { [any]: any } = {}
local vus = 0
for _, e in elements do
	local pieces, reste = Decor.morceaux(nomCarte, e)
	for _, liste in { pieces, reste } do
		for _, p in liste do
			debout[p] = p.CFrame
		end
	end
	vus += if #pieces > 0 then 1 else 0
end
local avantTout = #ecran.tous(monde)
-- La caméra du géant est derrière chaque élément à son tour : il devient transparent, puis redevient plein. Rien ne change sans géant.
do
	local rien2 = ecran.creer("Model")
	local r = ecran.creer("Part")
	r.Parent = rien2
	rien2.PrimaryPart = r
	local pilote: any = rien2
	ecran.modules[CO .. "ViseeController.luau"].tir = function()
		return pilote
	end
	-- Tout ce qui le montre est aussi transparent : ses pièces, et les blocs posés par le serveur.
	local function voile(e: any): number
		local n = nil
		for _, liste in { Decor.morceaux(nomCarte, e), murs[e] } do
			for _, p in liste do
				assert(n == nil or n == p.LocalTransparencyModifier, "une partie de l'élément reste pleine")
				n = p.LocalTransparencyModifier
			end
		end
		return n or 0
	end
	local function viser(e: any)
		local milieu = V(e.Centre.X, (e.Bas + e.Haut) / 2, e.Centre.Z) + carte.Centre
		r.CFrame = C(milieu + V(25, 0, 0))
		monde.CurrentCamera.CFrame = C(milieu - V(25, 0, 0))
	end
	local essais = 0
	for i, e in elements do
		if i % 9 == 1 then
			essais += 1
			viser(e)
			avancer(0.4)
			assert(voile(e) == 0, "un robot ordinaire rend le décor transparent")
			rien2:SetAttribute("Taille", K)
			avancer(0.6)
			assert(voile(e) > 0.7, `l'élément {i} cache le géant : {voile(e)}`)
			rien2:SetAttribute("Taille", nil)
			avancer(0.6)
			assert(voile(e) == 0, "le décor reste transparent")
		end
	end
	pilote = nil
	assert(essais > 1)
end
local gravats = monde:WaitForChild("Gravats")
local plus, casses = 0, {}
local function ecrire()
	source:SetAttribute("Casse", if next(casses) then Demolition.ecrire(casses, #elements) else nil)
end
-- Il casse tout, de proche en proche, sans attendre.
for i, e in elements do
	casses[i] = true
	ecrire()
	local force = if i % 7 == 0 then 0 else 1
	for _, faire in ecouteurs do
		faire(nomCarte, { i }, e.Centre + carte.Centre + V(e.Loin, 0, 0), V(-1, 0, 0), force)
	end
	avancer(0.1)
	plus = math.max(plus, #gravats:GetChildren())
	for _, p in Decor.morceaux(nomCarte, e) do
		assert(p.Position.Y < 400, "une pièce s'envole")
	end
end
avancer(6)
for p in debout do
	assert(p.Parent == nil, `{p.Name} est encore là`)
end
assert(#gravats:GetChildren() == 0, "des morceaux restent au sol")
assert(plus > 0 and plus <= 120, `{plus} morceaux en même temps`)
-- La partie est finie : tout revient à sa place.
casses = {}
ecrire()
avancer(0.5)
for p, cadre in debout do
	assert(p.Parent and (p.CFrame.Position - cadre.Position).Magnitude < 1e-3, `{p.Name} n'est pas revenu`)
end
-- Quelqu'un arrive en cours de route : ce qui est cassé n'est pas là ; et une réparation pendant une chute remet tout.
casses = { [1] = true, [2] = true }
ecrire()
avancer(1)
for i = 1, 2 do
	for _, p in Decor.morceaux(nomCarte, elements[i]) do
		assert(p.Parent == nil, "un élément cassé se voit encore")
	end
end
casses[3] = true
ecrire()
for _, faire in ecouteurs do
	faire(nomCarte, { 3 }, elements[3].Centre + carte.Centre, V(1, 0, 0), 1)
end
avancer(0.3)
casses = {}
ecrire()
avancer(6)
for p, cadre in debout do
	assert(p.Parent and (p.CFrame.Position - cadre.Position).Magnitude < 1e-3, `{p.Name} n'est pas revenu`)
end
assert(#ecran.tous(monde) <= avantTout + 40, `des objets restent : {#ecran.tous(monde) - avantTout}`)
-- ---- Les trois robots, leurs capacités et les canons à balles, à l'écran : tout se montre, rien ne reste.
do
	local Modifs = ecran.charger("src/shared/Robots/Modifs.luau")
	local Capacites = ecran.charger("src/shared/Robots/Capacites.luau")
	local Effets = ecran.charger(CO .. "EffetsController.luau")
	local entendre
	ecran.communs.CapaciteVue = { OnClientEvent = { Connect = function(_, faire)
		entendre = faire
	end } }
	ecran.charger(CO .. "CapaciteController.luau").demarrer()
	ecran.charger(CO .. "EclatController.luau").demarrer()
	monde.CurrentCamera.CFrame = C(carte.Centre + V(place.X + 48, 20, place.Z))
	local faits: { [string]: any } = {}
	local x = 0
	for chassis, canon in { Arachnide = "Autocanon", Scorpion = "Pompe", Crabe = "Precision" } do
		x += 24
		local e = table.clone(Modifs.Defaut)
		e.Chassis, e.Canon, e.Coque, e.Laser = chassis, canon, "Or", if chassis == "Crabe" then "Azur" else "Vert"
		local m = robot(chassis, place.X + x, place.Z - 24, 1)
		m:SetAttribute("Equipement", Modifs.ecrire(e))
		Animation.rhabiller(m)
		faits[chassis] = m
	end
	avancer(1)
	local function pieces(m: any, motif: string): { any }
		local t = {}
		for _, p in monde.Visuels:WaitForChild(m.Name):WaitForChild("Coque"):GetChildren() do
			if p.Name:match(motif) then
				table.insert(t, p)
			end
		end
		return t
	end
	local ara, sco, cra = faits.Arachnide, faits.Scorpion, faits.Crabe
	assert(#Animation.dards(sco) == 2 and #Animation.dards(ara) == 0, "deux queues au scorpion")
	assert(#pieces(cra, "Volet") > 0 and #pieces(ara, "Volet") == 0, "des volets au crabe")
	local eclaires = 0
	for _, p in monde:GetChildren() do
		local lampe = if p.Name == "Eclat" then p:FindFirstChildWhichIsA("PointLight") else nil
		eclaires += if lampe and lampe.Enabled then 1 else 0
	end
	assert(eclaires == 3, `trois robots en or, {eclaires} éclairés`)
	local avant = #ecran.tous(monde)
	local reposVolet, reposDard = pieces(cra, "Volet")[1].CFrame, Animation.dards(sco)[1]
	local ici = ara.PrimaryPart.Position

	entendre(ara, "Part", { Genre = "Filet", Numero = 1, Depart = ici, Vers = V(1, 0, 0) })
	avancer(0.2)
	assert(#monde.Capacites:GetChildren() == 1, "le filet vole")
	sco:SetAttribute("Entrave", Capacites.Filet.Allure)
	entendre(ara, "Touche", { Genre = "Filet", Numero = 1, Place = ici + V(20, 0, 0), Cible = sco, Zone = "Corps", Arrachee = false, Bloque = false, Poussee = V(0, 0, 0), Lourd = false, Duree = 1 })
	avancer(0.5)
	local filet = monde.Capacites:GetChildren()[1]
	assert((filet.Position - sco.PrimaryPart.Position).Magnitude < 1, "il enveloppe sa proie")
	sco:SetAttribute("Entrave", nil)
	avancer(1)
	assert(#monde.Capacites:GetChildren() == 0, "le filet est parti")

	entendre(sco, "Part", { Genre = "Harpon", Numero = 2, Depart = sco.PrimaryPart.Position, Vers = V(1, 0, 0) })
	avancer(0.12)
	assert((Animation.dards(sco)[1] - reposDard).Magnitude > 1.5, "les queues frappent")
	assert(#monde.Capacites:GetChildren() == 2, "deux dards")
	entendre(sco, "Touche", { Genre = "Harpon", Numero = 2, Place = cra.PrimaryPart.Position, Cible = cra, Zone = "Corps", Arrachee = false, Bloque = false, Poussee = V(0, 0, 0), Lourd = false, Tire = cra, Traine = { Reste = 0.5 } })
	avancer(3)
	assert(#monde.Capacites:GetChildren() == 0, "les dards sont rentrés")
	entendre(sco, "Part", { Genre = "Harpon", Numero = 3, Depart = sco.PrimaryPart.Position, Vers = V(1, 0, 0) })
	avancer(0.3)
	entendre(sco, "Rate", { Genre = "Harpon", Numero = 3, Place = sco.PrimaryPart.Position + V(50, 0, 0) })
	avancer(2.5)
	assert(#monde.Capacites:GetChildren() == 0, "raté : les dards rentrent aussi")

	cra:SetAttribute("Carapace", true)
	entendre(cra, "Ferme", { Genre = "Carapace" })
	avancer(0.4)
	local ferme = pieces(cra, "Volet")[1].CFrame
	assert((ferme.LookVector - reposVolet.LookVector).Magnitude > 0.2, "les volets se dressent")
	cra:SetAttribute("Carapace", nil)
	entendre(cra, "Ouvre", { Genre = "Carapace", Part = 0.8, Touches = {} })
	avancer(1)
	assert((pieces(cra, "Volet")[1].CFrame.LookVector - reposVolet.LookVector).Magnitude < 0.1, "ils se rouvrent")

	-- Chaque canon tire ses balles, ses plombs ; un tir renvoyé garde l'allure du tireur.
	for _, m in { ara, sco, cra, petit } do
		Effets.tir(m, 1, m.PrimaryPart.Position + V(0, 4, 0), V(0, 0, 1))
	end
	Effets.tir(cra, -1, cra.PrimaryPart.Position + V(0, 4, 0), V(0, 0, 1), ara)
	avancer(0.05)
	Effets.impactBalle(ici, V(0, 1, 0), true)
	Effets.impactBalle(ici, V(0, 1, 0), false, nil, 2)
	for nom, son in { Autocanon = 1, Pompe = 1, Precision = 1, Ricochet = 1, Filet = 1, FiletPrend = 1, FiletRompt = 1, Harpon = 2, HarponPrend = 1, HarponRetour = 1, CarapaceFerme = 1, CarapaceOuvre = 1 } do
		assert((bruits[nom] or 0) >= son, `{nom} : pas entendu`)
	end
	avancer(9)
	assert(#ecran.tous(monde) <= avant + 40, `des effets restent : {#ecran.tous(monde) - avant}`)
end
print(`géant : OK, {nomCarte} : {#elements} éléments ({vus} avec un modèle), {plus} morceaux au plus en même temps`)
process.exit(0)
