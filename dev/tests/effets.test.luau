--[[
	Tous les effets, joués un par un avec le vrai code sur un faux écran (lib/ecran) : aucun ne plante, et chacun range derrière lui.
	Donne aussi ce que coûte chacun (objets, lampes, particules).
	  lune run dev/tests/effets.test.luau [telephone]
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local ecran = require("./lib/ecran")
local V, C = roblox.Vector3.new, roblox.CFrame.new
local rien = function() end
local CO = "src/client/Controllers/"
local IMAGE = 1 / 30
local TELEPHONE = process.args[1] == "telephone"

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
end }, { __index = task })

ecran.services.UserInputService = { TouchEnabled = TELEPHONE, MouseEnabled = not TELEPHONE, KeyboardEnabled = not TELEPHONE }
ecran.services.RunService = { RenderStepped = { Connect = rien } }
ecran.services.TweenService = { Create = function(_, objet, _, buts)
	return { Play = function()
		for cle, valeur in buts do
			objet[cle] = valeur -- la valeur d'arrivée existe et a le bon type
		end
	end, Cancel = rien }
end }
ecran.services.Debris = { AddItem = function(_, o, delai: number)
	plusTard(delai, function()
		o:Destroy()
	end)
end }
local sol = ecran.creer("Part", { Name = "Sol", Color = roblox.Color3.fromRGB(120, 120, 120), Material = roblox.Enum.Material.Concrete })
local arene = ecran.creer("Folder", { Name = "Arene" })
sol.Parent = arene
local robots = ecran.creer("Folder", { Name = "Robots" })
local mur = false
local monde = ecran.creer("Folder", {
	Name = "Workspace",
	Terrain = ecran.creer("Folder"),
	CurrentCamera = { CFrame = C(0, 12, 18), FieldOfView = 70, ViewportSize = roblox.Vector2.new(1280, 720) },
	Raycast = function(_, de: any, vers: any)
		return if vers.Y < -0.01 and de.Y + vers.Y <= 0 then { Position = V(de.X, 0, de.Z), Normal = V(0, 1, 0), Distance = de.Y, Instance = sol } else nil
	end,
	Spherecast = function(_, de: any)
		return if mur and de.Z < -60 then { Position = de, Normal = V(0, 0, 1), Distance = 0, Instance = sol } else nil
	end,
})
ecran.services.Workspace = monde
arene.Parent, robots.Parent = monde, monde

local secousses = 0
ecran.modules[CO .. "VisionController.luau"] = { secouer = function(force)
	assert(force == force and force >= 0)
	secousses += 1
end }
local bruits: { [string]: number } = {}
local Sons = ecran.charger("src/shared/Sons.luau")
ecran.modules[CO .. "SonController.luau"] = { jouer = function(nom, ou)
	assert(Sons[nom], `son inconnu : {nom}`)
	assert(ou, "un son sans endroit")
	bruits[nom] = (bruits[nom] or 0) + 1
end, boucle = function()
	return {}
end, doser = rien }

local E = ecran.charger(CO .. "EffetsController.luau")
local O = E.Outils
local Carte = ecran.charger(CO .. "EffetsCarte.luau")
local Modifs = ecran.charger("src/shared/Robots/Modifs.luau")
E.demarrer()

local pire, courant = 0, 0
local function compter(): number
	return #ecran.tous(monde)
end
local base = compter()
local vivants: { (number) -> () } = {}
local function avancer(duree: number)
	local fin = ecran.horloge + duree
	while ecran.horloge < fin do
		ecran.horloge += IMAGE
		local prets, reste = file, {}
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
		for _, faire in vivants do
			faire(IMAGE)
		end
		courant = compter() - base
		pire = math.max(pire, courant)
	end
end

local cout: { { Nom: string, Objets: number, Lampes: number, Jets: number } } = {}
local function essayer(nom: string, faire: () -> ())
	pire = 0
	faire()
	pire = compter() - base
	local lampes, jets = #ecran.tous(monde, "Light"), #ecran.tous(monde, "ParticleEmitter")
	avancer(12.5)
	assert(courant <= 0, `{nom} : {courant} objets restent`)
	table.insert(cout, { Nom = nom, Objets = pire, Lampes = lampes, Jets = jets })
end

local P, N, HAUT = V(0, 3, 0), V(0, 0, 1), V(0, 1, 0)
local VERT = roblox.Color3.fromRGB(60, 255, 90)
local function piece(): any
	local p = ecran.creer("Part")
	p.Size, p.CFrame, p.Color = V(2, 2, 2), C(1, 4, 1), VERT
	return p
end
essayer("impact", function() E.impact(P, false) end)
essayer("impact fort", function() E.impact(P, true) end)
essayer("choc", function() E.choc(P) end)
essayer("arrachage", function() E.arrachage(P) end)
for _, genre in { "Epee", "Hache", "Marteau", "Epave", "Patte" } do
	essayer(`arme {genre}`, function() E.coupArme(genre, P, true) end)
end
for outil in Modifs.Outils do
	if outil == "Pince" then
		continue
	end
	essayer(`outil {outil}`, function() E.coupOutil(outil, P, N, true) end)
end
essayer("tourbillon", function() E.tourbillon(P) end)
essayer("atterrir", function() E.atterrir(P, HAUT, 30, sol) end)
essayer("onde", function() E.onde(P, 1) end)
essayer("extinction", function() E.extinction(P, 1) end)
essayer("extinction du géant", function() E.extinction(P, 2.8) end)
essayer("éclater", function()
	local parts = {}
	for i = 1, 24 do
		parts[i] = piece()
	end
	E.eclater(P, parts)
end)
essayer("dissiper", function() E.dissiper(P) end)
essayer("séisme", function() E.seisme(P, true) end)
essayer("arrivée", function() E.arrivee(P, VERT) end)
essayer("coller", function() E.coller(P) end)
essayer("grenade", function() E.grenade(P) end)
essayer("série", function() E.serie(P, true) end)
essayer("apparition", function() E.apparition(P, VERT) end)
essayer("soudure", function() E.soudure(P) end)
essayer("élan", function() E.elan(P, N, 1) end)
essayer("signal", function() E.signal(P, N) end)
essayer("pas du géant", function() E.pasGeant(P, 2.8, 1) end)
essayer("asséner", function() E.assener(P, 2.8) end)
essayer("éboulement", function() E.eboulement(P, 12, 16, VERT, N, 1) end)
essayer("rugir", function() E.rugir(C(P), 2.8, true) end)
essayer("grandir", function() E.grandir(P, 2.8) end)
essayer("double saut", function() E.doubleSaut(P, 1) end)
essayer("impact laser", function() E.impactLaser(P, N, true, VERT) end)
essayer("impact laser, sans mur", function() E.impactLaser(P, nil, false) end)
essayer("impact balle", function() E.impactBalle(P, N, true, nil, 1) end)
essayer("impact grosse balle", function() E.impactBalle(P, N, false, nil, 2) end)
essayer("impact robot", function() E.impactRobot(P, N, true, VERT) end)
essayer("ronger", function() E.ronger(P, N, VERT) end)
essayer("parade", function() E.parade(P, N) end)
essayer("briser l'écran", function() E.briserEcran(C(P), 1) end)
essayer("fêler", function() E.feler(P, N) end)
essayer("briser la vitre", function() E.briserVitre(C(P), 1) end)
essayer("sonné", function() E.sonne(C(P), 1) end)
essayer("mèche", function() Carte.meche(P) end)
essayer("baril", function() Carte.baril(P, 14) end)
essayer("tremplin", function() Carte.tremplin(P, VERT) end)
essayer("passage", function() Carte.passage(C(P), VERT) end)
essayer("grésiller", function() Carte.gresiller(P) end)
essayer("train", function() Carte.train(P) end)
essayer("abattre", function() E.abattre() end)
essayer("gerbe", function() O.gerbe(P, 16, 1.9) end)

-- Les tirs : chaque canon, en l'air, contre un mur, et sous l'eau ; un tir ennemi qui nous frôle s'entend une fois.
local function robot(nom: string, canon: string, carte: string, x: number): any
	local m = ecran.creer("Model", { Name = nom })
	local racine = ecran.creer("Part")
	racine.Name, racine.CFrame = "Racine", C(x, 3, -30)
	racine.Parent = m
	m.PrimaryPart = racine
	local e = table.clone(Modifs.Defaut)
	e.Canon = canon
	m:SetAttribute("Equipement", Modifs.ecrire(e))
	m:SetAttribute("Carte", carte)
	m.Parent = robots
	return m
end
local moi = robot("Moi", "Standard", "Arene", 4)
base = compter()
table.insert(vivants, function(dt)
	E.avancer(dt, function(m)
		return m.PrimaryPart.CFrame
	end, moi)
end)
local numero = 0
for nomCanon in Modifs.Canons do
	for _, cas in { "air", "mur", "eau" } do
		mur = cas == "mur"
		local lui = robot("Lui", nomCanon, if cas == "eau" then "Abysses" else "Arene", 0)
		base = compter()
		bruits = {}
		numero += 1
		essayer(`tir {nomCanon}, {cas}`, function() E.tir(lui, numero, V(0, 3, 0), V(0, 0, -1)) end)
		assert((bruits.FroleLaser or 0) + (bruits.FroleBalle or 0) >= 1, `{nomCanon} : un tir passe tout près sans bruit`)
		bruits = {}
		numero += 1
		essayer(`le nôtre, {nomCanon}`, function() E.tir(moi, numero, V(0, 3, 0), V(0, 0, -1)) end)
		assert(not bruits.FroleLaser and not bruits.FroleBalle, "notre propre tir nous frôle")
		lui:Destroy()
		base = compter()
	end
end
mur = false
essayer("rayon continu", function()
	for i = 0, 10 do
		plusTard(i * 0.1, function()
			E.rayon(moi, V(4, 3, -30), V(20, 0, -70))
		end)
	end
	avancer(0.2)
end)

table.sort(cout, function(a: any, b: any)
	return a.Objets > b.Objets
end)
for i = 1, 14 do
	local x = cout[i]
	print(string.format("%-26s %4d objets %3d lampes %3d jets", x.Nom, x.Objets, x.Lampes, x.Jets))
end
print(`effets : OK ({#cout} effets, {secousses} secousses)`)
