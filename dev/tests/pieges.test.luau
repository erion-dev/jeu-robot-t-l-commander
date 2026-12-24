--[[
	Particularités des cartes : lave qui brûle, barils qui explosent, tremplins, passages, courant coupé, eau, train. Vrai serveur
	(lib/serveur) pour les dégâts ; le reste est calculé (Shared/Cartes/Pieges).
	  lune run dev/tests/pieges.test.luau
]]

local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
serveur.lancer()
local S, R, C = "src/server/Services/", "src/shared/Robots/", "src/shared/Cartes/"
local CombatService, RobotService = serveur.charger(S .. "CombatService.luau"), serveur.charger(S .. "RobotService.luau")
local Combat = serveur.charger(R .. "Combat.luau")
local Conduite, Turbo, Arachnide = serveur.charger(R .. "Conduite.luau"), serveur.charger(R .. "Turbo.luau"), serveur.charger(R .. "Arachnide.luau")
local Pieges, Murs, Relief, Plan = serveur.charger(C .. "Pieges.luau"), serveur.charger(C .. "Murs.luau"), serveur.charger(C .. "Relief.luau"), serveur.charger(C .. "Plan.luau")
local Cartes = serveur.charger(C .. "Liste.luau").Cartes
local DEBOUT = Arachnide.Racine.Hauteur
serveur.avancer(0.5)

local vus = {}
serveur.annonce = function(nom, ...)
	if nom == "PiegeVu" then
		table.insert(vus, { ... })
	end
end
local n = 0
local morts = {}
CombatService.surDestruction(function(m, tueur)
	morts[m] = tueur or true
end)
-- Un robot posé là, les pieds à cette place, protection finie.
local function robot(carte: any, place: any): any
	n += 1
	local m = RobotService.fabriquer(`R{n}`, `R{n}`, 0, CFrame.new(carte.Centre + place + Vector3.new(0, DEBOUT, 0)))
	CombatService.inscrire(m, nil, function() end)
	RobotService.placer(m)
	return m
end
local function poser(m: any, carte: any, place: any)
	m.PrimaryPart.CFrame = CFrame.new(carte.Centre + place + Vector3.new(0, DEBOUT, 0))
end
local function vie(m: any, part: string): number
	return m:GetAttribute(part) or 0
end

-- ---- Chaque carte où l'on se bat a sa particularité, écrite dans son texte ; ce qui est posé est à sa place.
for nom, c in Cartes do
	if #c.Departs == 0 then
		continue
	end
	assert(c.Eau or c.Glisse or c.Panne or c.Train or #c.Laves + #c.Tremplins + #c.Barils + #c.Passages > 0, `{nom} : rien de particulier`)
	local murs = Murs.nouveau(c)
	for _, liste in { c.Tremplins, c.Largages } do
		for _, p in liste do
			assert(math.abs((murs:sol(p.X, p.Z, p.Y + 2) or -9) - p.Y) < 1.2, `{nom} : pas de sol en {p}`)
			assert(not Pieges.lave(c, p), `{nom} : une arme tombe dans la lave en {p}`)
		end
	end
	for _, d in c.Departs do
		assert(not Pieges.lave(c, d.Position) and not Pieges.tremplin(c, d.Position), `{nom} : on arrive sur un piège`)
		assert(not c.Train or math.abs(c.Train.Cadre:PointToObjectSpace(d.Position).Z) > c.Train.Large + 4, `{nom} : on arrive sur la voie`)
	end
	for i, p in c.Passages do
		-- On peut marcher jusqu'au mur, et de l'autre côté il y a la place de ressortir.
		local sortie = c.Passages[p.Vers]
		assert(sortie.Vers == i and p.Cadre.LookVector:Dot(sortie.Cadre.LookVector) < -0.99, `{nom} : passage {i} mal tourné`)
		for _, recul in { 4.2, 9, 14 } do
			local place = (p.Cadre * CFrame.new(0, 0, -recul)).Position
			assert((murs:aller(place, place + p.Cadre.LookVector * 3, Conduite.corps(1)) - place).Magnitude > 2.5, `{nom} : passage {i} bouché à {recul}`)
		end
	end
end

-- ---- Tremplin : lancé assez haut pour écraser, et le serveur ne croit pas qu'il triche.
do
	local c = Cartes.Arene
	assert(#c.Tremplins >= 6)
	local t = Turbo.nouveau({ Vol = 3, Plafond = 12, Montee = 9, Saut = 24, Repos = 2.5, Plein = 4 })
	Turbo.lancer(t, Pieges.Tremplin.Vitesse)
	local h, haut, temps = 0, 0, 0
	repeat
		temps += 1 / 60
		h = math.max(0, h + (Turbo.avancer(t, 1 / 60, false, h, 100) or 0) / 60)
		haut = math.max(haut, h)
	until not t.Air or temps > 9
	print(`tremplin : {math.round(haut)} studs, {math.round(temps * 10) / 10} s`)
	assert(haut > 12 and haut < 26 and temps < 3.4 and Combat.ecrasement(haut), "tremplin")
	-- Il marche dessus : il part.
	local m = robot(c, c.Tremplins[1] + Vector3.new(9, 0, 0))
	serveur.avancer(Combat.Protection + 0.3)
	local conduite = Conduite.nouvelle(m.PrimaryPart)
	local rayon = { FilterType = "Include", FilterDescendantsInstances = { serveur.monde:FindFirstChild("Arene") } }
	local lieu = { Murs = Murs.nouveau(c), Rayon = rayon }
	for _ = 1, 20 do
		Conduite.avancer(conduite, m.PrimaryPart, Vector3.new(-1, 0, 0), 1 / 30, lieu)
		if conduite.Turbo.Air then
			break
		end
		m.PrimaryPart.CFrame += Vector3.new(-0.6, 0, 0)
	end
	assert(conduite.Turbo.Air and conduite.Turbo.VY > 38, "le tremplin ne lance pas")
end

-- ---- Lave : brûle vite les pattes et le corps ; sur un pont ou en l'air, rien.
do
	local c = Cartes.Fonderie
	assert(#c.Laves >= 8)
	local l = c.Laves[2]
	local pied = l.Cadre.Position
	assert(Pieges.lave(c, pied) and not Pieges.lave(c, pied + Vector3.new(0, 4, 0)) and not Pieges.lave(c, pied + l.Cadre.RightVector * (l.Large / 2 + 1)))
	local m = robot(c, pied)
	local temoin = robot(c, pied + l.Cadre.RightVector * 20)
	serveur.avancer(Combat.Protection + 0.4)
	local avant = vie(m, "Corps")
	local temps = 0
	while not morts[m] and temps < 40 do
		serveur.avancer(0.5)
		poser(m, c, pied)
		temps += 0.5
		if temps == 2 then
			assert(m:GetAttribute("Brule") == true and vie(m, "Corps") < avant, "il ne brûle pas")
			assert(vie(m, "Corps") > 70, "la lave tue trop vite")
		end
	end
	print(`lave : détruit après {temps} s dedans`)
	assert(temps > 8 and temps < 26, "durée dans la lave")
	assert(vie(temoin, "Corps") == 100 and not temoin:GetAttribute("Brule"), "le témoin brûle")
	-- Poussé dedans : ça compte pour l'autre.
	local x = robot(c, pied + l.Cadre.RightVector * 20 + Vector3.new(0, 0, 9))
	serveur.avancer(Combat.Protection + 0.4)
	assert(CombatService.subir(x, { Corps = 20 }, temoin))
	CombatService.subir(x, { Tete = 500 })
	serveur.avancer(0.2)
	assert(morts[x] and morts[x] ~= true, "personne n'a gagné")
	-- Les robots IA n'y passent pas : le relief en fait le tour.
	local relief = Relief.nouveau(c)
	for _, lave in c.Laves do
		local i, k = relief:proche(lave.Cadre.Position)
		assert(not i or not Pieges.lave(c, Vector3.new(i, 0, k) * 2 + Vector3.new(0, lave.Cadre.Position.Y, 0)), "le chemin passe dans la lave")
	end
end

-- ---- Barils : un tir à côté, et ils sautent en chaîne ; ils reviennent plus tard.
do
	local c = Cartes.Casse
	assert(#c.Barils >= 12)
	local a = c.Barils[1]
	local m = robot(c, a + Vector3.new(-7, 0, 0))
	local loin = robot(c, a + Vector3.new(-40, 0, 0))
	serveur.avancer(Combat.Protection + 0.4)
	table.clear(vus)
	local blocs = 0
	for _, b in c.Blocs do
		if b.Baril == 1 then
			blocs += 1
		end
	end
	assert(blocs > 4)
	CombatService.frapper(m, math.rad(90), 0)
	serveur.avancer(0.6)
	-- Le coup du robot peut porter trop loin d'un côté : on s'en assure par un vrai tir.
	if #vus == 0 then
		CombatService.frapper(m, math.rad(-90), 0)
		serveur.avancer(0.8)
	end
	serveur.avancer(1)
	local sautes = 0
	for _, v in vus do
		if v[1] == "Baril" then
			sautes += 1
		end
	end
	print(`barils : {sautes} sautés, corps du plus proche à {vie(m, "Corps")} %`)
	assert(sautes >= 2, "pas de réaction en chaîne")
	assert(vie(m, "Corps") < 90 and vie(m, "Corps") > 20 and vie(loin, "Corps") == 100, "souffle du baril")
	local murs = Murs.nouveau(c)
	local function barre(): boolean
		local de = a + Vector3.new(-8, 0, 0)
		return (murs:aller(de, de + Vector3.new(8, 0, 0), Conduite.corps(1)) - de).Magnitude < 6
	end
	assert(not barre(), "un baril explosé arrête encore")
	poser(m, c, a + Vector3.new(-30, 0, 20))
	serveur.avancer(Pieges.Baril.Retour + 1)
	assert(barre(), "le baril n'est pas revenu")
end

-- ---- Passages : on ressort dans le même sens, et le serveur l'accepte.
do
	local c = Cartes.Niveau0
	assert(#c.Passages >= 4)
	local p = c.Passages[1]
	local place = (p.Cadre * CFrame.new(0, 0, -4)).Position
	local vers = -p.Cadre.LookVector
	local sortie = Pieges.passage(c, place, vers)
	assert(sortie and Pieges.relie(c, place, sortie) and not Pieges.passage(c, place, -vers) and not Pieges.passage(c, sortie, vers), "passage")
	assert(not Pieges.relie(c, place, place + Vector3.new(60, 0, 60)))
	assert((sortie - c.Passages[p.Vers].Cadre.Position):Dot(vers) > 5, "il ressort dans le mur")
end

-- ---- Courant coupé : tout le monde au même moment, une dizaine de secondes par minute.
do
	local c = Cartes.Entrepot
	local sombre = 0
	for t = 0, c.Panne.Toutes * 10, 0.05 do
		sombre += Pieges.noir(c, t) * 0.05
	end
	assert(sombre / 10 > 7 and sombre / 10 < 13 and Pieges.noir(Cartes.Arene, 50) == 0, `{sombre / 10} s de noir par tour`)
end

-- ---- Train : annoncé, puis il traverse toute la carte sans s'arrêter, et il ne touche que ceux qui sont sur la voie.
for nom, c in Cartes do
	local x = c.Train
	if not x then
		continue
	end
	local passe, annonce, dehors = 0, 0, 0
	for t = 0, x.Toutes * 2, 0.05 do
		local nez, _, attente = Pieges.train(c, t)
		passe += if nez then 0.05 else 0
		annonce += if attente then 0.05 else 0
		if Pieges.fauche(c, x.Cadre.Position + x.Cadre.LookVector * (x.Large / 2 + 5), t, 2.6) then
			dehors += 1
		end
		assert(not nez or math.abs(nez) <= x.Course + x.Long + 1)
	end
	assert(annonce / 2 >= 3 and passe / 2 > 1.5 and passe / 2 < 9 and dehors == 0, `{nom} : train {passe / 2} s`)
	-- Un robot IA quitte la voie quand le train s'annonce, et n'y descend pas.
	local voie, quai = x.Cadre.Position + x.Cadre.LookVector * 2, x.Cadre.Position + x.Cadre.LookVector * (x.Large / 2 + 8)
	local versVoie = -x.Cadre.LookVector
	assert((Pieges.ecart(c, voie, versVoie, 0.5) :: Vector3):Dot(x.Cadre.LookVector) > 0.9, "il reste sur la voie")
	assert(math.abs((Pieges.ecart(c, quai, versVoie, 0.5) :: Vector3):Dot(versVoie)) < 0.01, "il descend devant le train")
	assert(not Pieges.ecart(c, quai, x.Cadre.LookVector, 0.5) and not Pieges.ecart(c, voie, versVoie, x.Toutes - 1), "il a peur pour rien")
	local m = robot(c, x.Cadre.Position)
	local cote = robot(c, x.Cadre.Position + x.Cadre.LookVector * (x.Large / 2 + 12))
	serveur.avancer(Combat.Protection + 0.4)
	table.clear(vus)
	for _ = 1, x.Toutes * 2 do
		poser(m, c, x.Cadre.Position)
		serveur.avancer(0.5)
		if #vus > 0 then
			break
		end
	end
	assert(#vus > 0 and vus[1][1] == "Train" and vie(m, "Corps") < 70 and vie(cote, "Corps") == 100, `{nom} : le train ne touche pas comme il faut`)
	print(`{nom} : train toutes les {x.Toutes} s, {math.round(passe * 5) / 10} s de passage, corps à {vie(m, "Corps")} %`)
end

print("pièges : OK")
