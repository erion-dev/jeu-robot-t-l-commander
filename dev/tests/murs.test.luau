--[[
	Les murs tiennent : des milliers de dashs dans tous les sens, sur toutes les cartes, à pied et en robot, puis des courses folles avec des
	images qui saccadent, des coups reçus et des sauts. Personne ne sort de la carte, n'entre dans un mur ni ne le traverse.
	  lune run dev/tests/murs.test.luau [carte] [départs]
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local load = require("./lib/load")
local faux = require("./lib/faux")
local Vector3 = roblox.Vector3
local Liste = load("src/shared/Cartes/Liste.luau")
local Murs = load("src/shared/Cartes/Murs.luau")
local Plan = load("src/shared/Cartes/Plan.luau")
local Relief = load("src/shared/Cartes/Relief.luau")
local Eclair = load("src/shared/Robots/Eclair.luau")

local alea = Random and Random.new(7) or nil
math.randomseed(7)
local function hasard(a: number, b: number): number
	return a + (b - a) * (alea and alea:NextNumber() or math.random())
end

local PLAT = Vector3.new(1, 0, 1)
local ELANS = tonumber(process.args[2]) or 500
for _, nom in Liste.Ordre do
	if process.args[1] and process.args[1] ~= nom then
		continue
	end
	local c = Liste.Cartes[nom]
	local murs = Murs.nouveau(c)
	local relief = Relief.nouveau(c)
	local hangar = nom == Liste.Accueil
	local corps = if hangar then Murs.Pied else Murs.Robot
	-- Un robot normal (force 700 par unité de masse) met plusieurs images à freiner : c'est ce qui le faisait entrer dans les murs.
	local allure, force = if hangar then 54 else 34, if hangar then 900 else 700
	local departs = {}
	for _ = 1, 40000 do
		if #departs >= ELANS then
			break
		end
		local p = Vector3.new(hasard(-c.Limite, c.Limite), 0, hasard(-c.Limite, c.Limite))
		local h = relief:sol(math.round(p.X / 2), math.round(p.Z / 2), 0)
		if h and h > -0.5 and murs:libre(p + Vector3.new(0, h, 0), corps) then
			table.insert(departs, p + Vector3.new(0, h, 0))
		end
	end
	assert(#departs >= ELANS * 0.9, `{nom} : trop peu de places libres ({#departs})`)
	-- Le dash : chaque pas est une place libre, entre les murs, tout près du pas d'avant. L'arrivée se rejoint à pied.
	do
		local regle = if hangar then Eclair.Pied else Eclair.Robot
		local n, refuses, courts, total = 0, 0, 0, 0
		relief:explorer((if hangar then c.Pilotes else c.Departs)[1].Position, 1, corps.Bas, corps.Haut)
		for _, depart in departs do
			for _ = 1, 6 do
				local angle = hasard(0, 2 * math.pi)
				local vers = Vector3.new(math.sin(angle), 0, math.cos(angle))
				local de = depart + Vector3.new(0, if n % 4 == 0 then hasard(0, 12) else 0, 0) -- parfois en vol
				if not murs:libre(de, corps) then
					continue
				end
				local places, percute = Eclair.tracer(murs, de, vers, regle)
				n += 1
				assert((places[1] - de).Magnitude < 1e-6 and not percute, `{places[1]} {de} {percute}`)
				for i = 2, #places do
					local p, q = places[i - 1], places[i]
					assert(murs:libre(q, corps), `{nom} : dash dans un mur en {q}`)
					assert(Plan.dedans(c, q, corps.Bord - 0.05), `{nom} : dash dehors en {q}`)
					assert(((q - p) * PLAT).Magnitude <= 0.61, `{nom} : saut de {(q - p).Magnitude} en {q}`)
					local h = murs:sol(q.X, q.Z, q.Y + 0.6)
					assert(h, `{nom} : dash sans sol dessous en {q}`)
				end
				local a = places[#places]
				local long = ((a - de) * PLAT).Magnitude
				assert(((a - de) * PLAT).Magnitude <= regle.Portee + 0.2, `portée {long}`)
				total += long
				if not Eclair.utile(places) then
					refuses += 1
				elseif long < regle.Portee * 0.6 then
					courts += 1
				end
				if relief:proche(depart) then
					assert(relief:proche(a) or a.Y > depart.Y + 2, `{nom} : dash jusqu'à {a}, où l'on ne va pas à pied`)
				end
				-- Un robot sur le chemin : on s'arrête contre lui, jamais dedans.
				if not hangar then
					local loin = hasard(9.5, 20)
					local ennemi = de + vers * loin
					local vers2 = Eclair.tracer(murs, de, vers, regle, { ennemi })
					local fin = vers2[#vers2]
					assert(((fin - ennemi) * PLAT).Magnitude > Eclair.Contact - 0.5, `{nom} : dans l'autre robot`)
					for i, p in vers2 do
						assert((p - places[i]).Magnitude < 1e-6, "le serveur ne retrouverait pas le même trajet")
					end
				end
			end
		end
		print(`{nom} : {n} dashs, {math.round(total / n * 10) / 10} studs en moyenne, {courts} raccourcis par un mur, {refuses} refusés faute de place`)
		table.clear(relief.marche)
	end
	local pire, bloques = 0, 0
	for numero, depart in departs do
		local vers = hasard(0, 2 * math.pi)
		local sens = Vector3.new(math.sin(vers), 0, math.cos(vers))
		local ici, bon, v = depart, depart, Vector3.zero
		local vole = numero % 3 == 0
		local vy = if vole then 24 else 0
		local heurte = false
		for image = 1, 70 do
			local dt = if hasard(0, 1) < 0.04 then hasard(0.1, 0.35) else hasard(1 / 120, 1 / 25)
			-- Nouvel élan toutes les 20 images, sans attendre, contre le même mur : le pire des joueurs.
			local voulu = sens * (if image % 20 < 14 then allure else 11)
			if image == 35 then
				voulu += Vector3.new(hasard(-40, 40), 0, hasard(-40, 40)) -- repoussé par un coup
			end
			local place, permis, gene = murs:conduire(bon, ici, voulu, dt, corps)
			-- Personne n'est déplacé d'un coup : il ressort en douceur.
			bon, ici = place, place
			heurte = heurte or gene
			if gene then
				v = permis
			end
			assert(Plan.dedans(c, place, corps.Bord - 0.05), `{nom} : dehors, en {place}`)
			local _, libre = murs:degager(place, corps)
			local q = murs:degager(place, corps)
			local creux = (q - place).Magnitude
			if not vole then
				pire = math.max(pire, creux)
				assert(creux < 0.05, `{nom} : dans un mur de {creux} en {place} ({libre})`)
			end
			-- La physique de Roblox, en pire : la vitesse change lentement, et rien n'arrête le corps.
			local ecart = permis - v
			local maximum = force * dt
			local avant = v
			v = if ecart.Magnitude > maximum then v + ecart.Unit * maximum else permis
			vy = if vole then math.max(vy - 55 * dt, -50) else 0
			local y = ici.Y
			if vole then
				y = math.max(ici.Y + vy * dt, depart.Y)
			end
			ici = Vector3.new(ici.X + (avant.X + v.X) / 2 * dt, y, ici.Z + (avant.Z + v.Z) / 2 * dt)
		end
		bloques += if heurte then 1 else 0
		-- Rien traversé : du départ à l'arrivée, il existe un chemin (la case d'arrivée est atteinte en marchant).
		if numero % 6 == 1 and not vole then
			if not next(relief.marche) then
				relief:explorer((if hangar then c.Pilotes else c.Departs)[1].Position, 1, corps.Bas, corps.Haut)
			end
			local i, k = relief:proche(depart)
			local i2, k2 = relief:proche(bon)
			assert(not i or i2, `{nom} : arrivé en {bon}, où l'on ne peut pas aller à pied`)
		end
	end
	print(`{nom} : {#departs} élans, {bloques} contre un mur, aucun ne passe (au pire {math.floor(pire * 1000) / 1000} stud)`)
end

-- Le vrai code du robot (Conduite), avec un faux Roblox autour : on dashe, on saute, on vole et on se fait pousser partout, pendant que
-- la physique est aussi molle qu'en vrai. Son corps ne sort jamais, n'entre dans aucun mur, et ne tombe pas à travers le sol.
local Conduite = load("src/shared/Robots/Conduite.luau")
local Arachnide = load("src/shared/Robots/Arachnide.luau")
local CFrame = roblox.CFrame
for _, nom in Liste.Ordre do
	if nom == Liste.Accueil or (process.args[1] and process.args[1] ~= nom) then
		continue
	end
	local c = Liste.Cartes[nom]
	local murs = Murs.nouveau(c)
	local relief = Relief.nouveau(c)
	local solides = {}
	for _, b in c.Blocs do
		if b.Solide and not b.Barriere then
			table.insert(solides, { b, b.Taille.Magnitude / 2 })
		end
	end
	local proches, autour = {}, Vector3.new(1e6, 0, 0)
	faux.workspace = {
		Raycast = function(_, origine, vers)
			local p = origine - c.Centre
			if ((p - autour) * PLAT).Magnitude > 8 then
				proches, autour = {}, p
				for _, s in solides do
					if ((s[1].Cadre.Position - p) * PLAT).Magnitude < s[2] + 14 then
						table.insert(proches, s[1])
					end
				end
			end
			local haut = nil
			for _, b in proches do
				local bas, h = Relief.traverse(b, p.X, p.Z)
				if bas and h and h <= p.Y and h >= p.Y + vers.Y and h > (haut or -1e9) then
					haut = h
				end
			end
			return if haut then { Position = Vector3.new(origine.X, c.Centre.Y + haut, origine.Z) } else nil
		end,
	}
	local lieu = { Murs = murs, Rayon = nil }
	local sauts, dashs, hautMax, pousses = 0, 0, 0, 0
	for essai = 1, 26 do
		local d = c.Departs[(essai - 1) % #c.Departs + 1]
		local modele = {}
		local moteur = { VectorVelocity = Vector3.zero, MaxAxesForce = Vector3.zero }
		local cap = { CFrame = CFrame.new() }
		local etat = { CFrame = d + c.Centre + Vector3.new(0, 4.2, 0) }
		local r = setmetatable({ Parent = modele, AssemblyLinearVelocity = Vector3.zero }, {
			__index = function(_, k)
				if k == "Position" then
					return etat.CFrame.Position
				elseif k == "CFrame" then
					return etat.CFrame
				elseif k == "FindFirstChild" then
					return function(_, n)
						return if n == "Moteur" then moteur else cap
					end
				elseif k == "GetMass" then
					return function()
						return 1
					end
				end
				return nil
			end,
			__newindex = function(_, k, v)
				assert(k == "CFrame", k)
				etat.CFrame = v
			end,
		})
		modele.Parent = { GetChildren = function() return {} end }
		modele.GetAttribute = function(_, k)
			return if k == "Pattes" then "99999999" else nil
		end
		local conduite = Conduite.nouvelle(r)
		local cap2 = hasard(0, 6.28)
		for image = 1, 500 do
			local dt = if hasard(0, 1) < 0.02 then hasard(0.1, 0.3) else hasard(1 / 120, 1 / 30)
			if image % 40 == 0 then
				cap2 = hasard(0, 6.28)
			end
			local voulu = Vector3.new(math.sin(cap2), 0, math.cos(cap2))
			local avantDash = conduite.Bon
			local places = if hasard(0, 1) < 0.05 then Conduite.dash(conduite, r, voulu, lieu) else nil
			if places then
				dashs += 1
				assert(not avantDash or (places[1] - avantDash).Magnitude < 1e-6, `{nom} : le dash ne part pas de la dernière place sûre`)
				local fin = places[#places] + c.Centre + Vector3.new(0, 4.2, 0)
				assert((r.Position - fin).Magnitude < 0.01 and murs:libre(places[#places], Murs.Robot), `{nom} : pas à l'arrivée du dash`)
			end
			conduite.Turbo.Repos = math.min(conduite.Turbo.Repos, 0.5)
			if essai % 2 == 0 and hasard(0, 1) < 0.03 and Conduite.sauter(conduite, r) then
				sauts += 1
			end
			if hasard(0, 1) < 0.01 then
				Conduite.pousser(conduite, Vector3.new(hasard(-45, 45), 0, hasard(-45, 45)))
				pousses += 1
			end
			Conduite.avancer(conduite, r, voulu, dt, lieu, essai % 2 == 0 and image % 90 < 60)
			local p = r.Position - c.Centre
			hautMax = math.max(hautMax, p.Y)
			assert(Plan.dedans(c, p, Murs.Robot.Bord - 0.1), `{nom} : robot dehors, en {p}`)
			assert(p.Y > 2 and p.Y < 48, `{nom} : robot à la hauteur {p.Y}, en {p}`)
			assert(murs:libre(p - Vector3.new(0, 4.2, 0), { Rayon = 1.6, Bas = 4.4, Haut = 5.6, Bord = 0 }), `{nom} : robot dans un mur en {p}`)
			-- Physique : le moteur accélère de 700 studs/s² au plus.
			local v = r.AssemblyLinearVelocity
			local ecart = moteur.VectorVelocity - v
			local apres = if ecart.Magnitude > 700 * dt then v + ecart.Unit * 700 * dt else moteur.VectorVelocity
			r.AssemblyLinearVelocity = apres
			local delta = (v + apres) / 2 * dt
			etat.CFrame = cap.CFrame + etat.CFrame.Position + delta
		end
	end
	faux.workspace = nil
	print(`{nom} : 26 parties, {dashs} élans, {sauts} sauts, {pousses} coups, jusqu'à {math.floor(hautMax)} studs de haut : toujours dans la carte`)
end
print("murs : OK")
