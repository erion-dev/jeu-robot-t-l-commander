--[[
	Combat de boss, le décor : ce qui se casse sur chaque carte, ce qui tient toujours (sol, enceinte, plafond), ce qui tombe quand on casse ce qui
	est dessous, le géant qui marche partout sans jamais sortir, et les chemins des robots IA une fois le décor cassé.
	  lune run dev/tests/demolition.test.luau [carte]
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local load = require("./lib/load")
local Vector3 = roblox.Vector3
local Liste = load("src/shared/Cartes/Liste.luau")
local Demolition = load("src/shared/Cartes/Demolition.luau")
local Murs = load("src/shared/Cartes/Murs.luau")
local Plan = load("src/shared/Cartes/Plan.luau")
local Relief = load("src/shared/Cartes/Relief.luau")
local Taille = load("src/shared/Robots/Taille.luau")
local PLAT = Vector3.new(1, 0, 1)

-- Le texte qui dit aux écrans ce qui est cassé.
for _, n in { 1, 4, 7, 130 } do
	local casses = {}
	for i = 1, n do
		casses[i] = if math.random() < 0.4 then true else nil
	end
	casses[n] = true
	local lu = Demolition.lire(Demolition.ecrire(casses, n))
	for i = 1, n + 8 do
		assert((lu[i] == true) == (casses[i] == true), `élément {i} sur {n}`)
	end
end
assert(next(Demolition.lire(nil)) == nil and next(Demolition.lire("00")) == nil)

local K = Taille.Boss
local CORPS = { Rayon = Murs.Robot.Rayon * K, Bas = Murs.Robot.Bas * K, Haut = Murs.Robot.Haut * K, Bord = Murs.Robot.Bord * K }
for _, nom in Liste.Ordre do
	local c = Liste.Cartes[nom]
	if nom == Liste.Accueil or (process.args[1] and process.args[1] ~= nom) then
		continue
	end
	local liste = Demolition.elements(c)
	Plan.lever(c, true)
	-- Ce qui est entre deux points : comparé à un point qui suit le trait.
	for _ = 1, 30 do
		local a = Vector3.new(math.random(-150, 150), math.random(3, 60), math.random(-150, 150))
		local b = a + Vector3.new(math.random(-70, 70), math.random(-20, 20), math.random(-70, 70))
		local vus = {}
		for _, i in Demolition.entre(liste, { [3] = true }, a, b, 2) do
			vus[i] = true
		end
		assert(not vus[3], "un élément cassé ne cache rien")
		for i, e in liste do
			local dedans = false
			for pas = 0, 200 do
				for _, x in e.Vue do
					local q, t = x.Cadre:PointToObjectSpace(a:Lerp(b, pas / 200)), x.Taille / 2 + Vector3.one * 2
					dedans = dedans or (math.abs(q.X) <= t.X and math.abs(q.Y) <= t.Y and math.abs(q.Z) <= t.Z)
				end
			end
			assert(i == 3 or not dedans or vus[i], `{nom} : l'élément {i} cache quelque chose`)
		end
	end
	assert(#liste >= 30, `{nom} : {#liste} éléments seulement`)
	local pris: { [number]: number } = {}
	local pieces: { [number]: number } = {}
	for i, e in liste do
		assert(e.Haut > Plan.Marche and e.Loin > 0 and e.Centre == e.Centre, `{nom} : élément {i} vide`)
		assert(#e.Corps > 0 or #e.Voisins > 0 or e.Tient, `{nom} : élément {i} impossible à casser`)
		for _, b in e.Blocs do
			local bloc = c.Blocs[b]
			assert(not bloc.Barriere, "une barrière se casse")
			-- Un bloc solide est à un seul élément.
			assert(not (bloc.Solide and pris[b]), `{nom} : bloc {b} dans deux éléments`)
			pris[b] = i
			assert(bloc.Cadre.Position.Y + bloc.Taille.Y / 2 > 0.05, "le sol se casse")
		end
		for _, p in e.Pieces do
			assert(not pieces[p], `{nom} : pièce {p} dans deux éléments`)
			pieces[p] = i
		end
	end
	-- Le sol tient partout, et le géant peut se poser à chaque départ.
	local geant = Murs.nouveau(c, CORPS, Demolition.fragiles(c))
	local surface = Murs.nouveau(c)
	for _, d in c.Departs do
		local y = geant:sol(d.Position.X, d.Position.Z, d.Position.Y + 1)
		assert(y and math.abs(y - d.Position.Y) < 0.2, `{nom} : le sol du départ {d.Position} se casse`)
		assert(geant:libre(d.Position, CORPS), `{nom} : pas de place pour le géant au départ {d.Position}`)
	end
	-- Tout casser : plus rien n'arrête un robot, sauf l'enceinte ; et personne ne reste sans sol.
	local tous = {}
	for i in liste do
		tous[i] = true
		Demolition.marquer(c, i, true)
	end
	assert(#Demolition.perdus(liste, tous) == 0)
	local limite = c.Limite
	local vus = 0
	for x = -limite, limite, 9 do
		for z = -limite, limite, 9 do
			local p = Vector3.new(x, 0, z)
			if Plan.dedans(c, p, 14) then
				vus += 1
				local y = surface:sol(x, z, 12)
				assert(y, `{nom} : trou dans le sol en {p}`)
				assert(y <= 7.3, `{nom} : il reste quelque chose de {y} studs en {p}`)
			end
		end
	end
	assert(vus > 100, "pas assez de places regardées")
	for i in liste do
		Demolition.marquer(c, i, false)
	end
	-- Rien ne tombe tout seul ; une pile s'écroule si on casse le bas.
	assert(#Demolition.perdus(liste, {}) == 0, `{nom} : le décor tombe avant qu'on y touche`)
	local suites = 0
	for i in liste do
		suites = math.max(suites, #Demolition.perdus(liste, { [i] = true }))
	end
	-- Le géant se promène : tout ce qu'il touche se casse, et il ne sort jamais.
	local casses, nombre = {}, 0
	local ici = c.Departs[1].Position
	local cap = 0
	local bloque = 0
	for pas = 1, 2400 do
		if pas % 40 == 1 then
			cap = math.random() * 6.283
		end
		local vers = Vector3.new(math.sin(cap), 0, math.cos(cap))
		local apres, gene = geant:aller(ici, ici + vers * 17 * 0.1, CORPS)
		if gene then
			cap += 2
			bloque += 1
		end
		ici = Vector3.new(apres.X, geant:sol(apres.X, apres.Z, apres.Y + CORPS.Bas) or error(`{nom} : le géant n'a plus de sol en {apres}`), apres.Z)
		assert(Plan.dedans(c, ici, 12), `{nom} : le géant sort en {ici}`)
		for _, x in { { 4 * K, 7.3, 9.2 * K }, { 6 * K, 2.65, 3.6 * K } } do
			for _, i in Demolition.touches(liste, casses, ici, x[1], x[2], x[3]) do
				casses[i] = true
				nombre += 1
				Demolition.marquer(c, i, true)
			end
		end
		for _, i in Demolition.perdus(liste, casses) do
			casses[i] = true
			nombre += 1
			Demolition.marquer(c, i, true)
		end
	end
	assert(nombre > 8, `{nom} : le géant n'a cassé que {nombre} éléments en 4 minutes`)
	-- Les chemins des robots IA suivent : là où c'était bouché, on passe ; et tout redevient comme avant.
	for i in casses do
		Demolition.marquer(c, i, false)
	end
	local relief = Relief.nouveau(c)
	relief:explorer(c.Departs[1].Position)
	relief:garder()
	local function compter(): number
		local n = 0
		for _ in relief.marche do
			n += 1
		end
		return n
	end
	local avant = compter()
	local quand, pire = os.clock(), 0
	for i in casses do
		Demolition.marquer(c, i, true)
	end
	for i in casses do
		local t = os.clock()
		relief:rouvrir(liste[i].Centre, liste[i].Loin)
		pire = math.max(pire, os.clock() - t)
	end
	local neuf = Relief.nouveau(c)
	neuf:explorer(c.Departs[1].Position)
	local manque = 0
	for k, h in neuf.marche do
		manque += if relief.marche[k] == h then 0 else 1
	end
	assert(manque == 0 and compter() > avant, `{nom} : {manque} cases oubliées après la casse`)
	for i in casses do
		Demolition.marquer(c, i, false)
	end
	relief:reprendre()
	assert(compter() == avant, "les chemins ne reviennent pas")
	print(`{nom} : {#liste} éléments, {nombre} cassés en marchant 4 minutes, jusqu'à {suites} tombent avec un seul, chemins : +{math.round((#liste > 0 and (function()
		local n = 0
		for _ in neuf.marche do
			n += 1
		end
		return n
	end)() / avant - 1) * 100)} % de place, {math.round(pire * 1000)} ms au pire`)
end
print("démolition : OK")
