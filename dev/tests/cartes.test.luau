--[[
	Les cartes : pièces connues, hauteurs nettes (on passe ou on est arrêté), départs dégagés, et un robot peut
	aller de n'importe quel départ à toutes les places d'armes. Le robot IA contourne les obstacles pour rejoindre sa cible.
	  lune run dev/tests/cartes.test.luau [cartes.json ou -] [carte]
	cartes.json : les cartes entières, pour tools/modeles/apercu_carte.py. Une carte par commande : quatre à la fois, bien plus vite.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local load = require("./lib/load")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local Liste = load("src/shared/Cartes/Liste.luau")
local Plan = load("src/shared/Cartes/Plan.luau")
local Fiche = load("src/shared/Cartes/DecorFiche.luau")
local Forge = load("src/shared/Cartes/ForgeFiche.luau")
local Abysse = load("src/shared/Cartes/AbysseFiche.luau")
local Banquise = load("src/shared/Cartes/BanquiseFiche.luau")
local Gare = load("src/shared/Cartes/GareFiche.luau")
local Usine = load("src/shared/Cartes/UsineFiche.luau")
local Tempete = load("src/shared/Cartes/TempeteFiche.luau")
local Lune = load("src/shared/Cartes/LuneFiche.luau")
local Cerveau = load("src/shared/Robots/Cerveau.luau")
local Relief = load("src/shared/Cartes/Relief.luau")
local Nage = load("src/shared/Cartes/Nage.luau")

local connues, triangles = {}, {}
for _, fiche in { Fiche, Forge, Abysse, Banquise, Gare, Usine, Tempete, Lune } do
	for _, p in fiche.Pieces do
		connues[p.Segment] = true
		triangles[p.Segment] = (triangles[p.Segment] or 0) + p.Triangles
	end
end
local MATIERES = { Neon = true, SmoothPlastic = true }
for nom, base in Plan.Matieres do
	MATIERES[nom] = true
	local variante = serde.decode("json", fs.readFile(`assets/variantes/{nom}.model.json`))
	assert(variante.Properties.BaseMaterial == base, `{nom} : la variante remplace {variante.Properties.BaseMaterial}, pas {base}`)
end
local PAS = Relief.Pas
local TETE = 10.5

if process.args[1] and process.args[1] ~= "-" then
	local function plat(v: any): any
		local t = typeof(v)
		if t == "Vector3" then
			return { v.X, v.Y, v.Z }
		elseif t == "Vector2" then
			return { v.X, v.Y }
		elseif t == "CFrame" then
			return { v:GetComponents() }
		elseif t == "Color3" then
			return { v.R, v.G, v.B }
		elseif type(v) == "table" then
			local r = {}
			for k, x in v do
				r[k] = plat(x)
			end
			return r
		end
		return v
	end
	fs.writeFile(process.args[1], serde.encode("json", plat(Liste.Cartes)))
end

for _, nom in Liste.Ordre do
	if process.args[2] and process.args[2] ~= nom then
		continue
	end
	local c = Liste.Cartes[nom]
	assert(c.Nom == nom)
	for _, b in c.Blocs do
		assert(MATIERES[b.Matiere], `{nom} : matière inconnue {b.Matiere}`)
	end
	local total = 0
	for _, p in c.Pieces do
		assert(connues[p.Nom], `{nom} : pièce inconnue {p.Nom}`)
		total += triangles[p.Nom]
	end
	-- Ce qui nage avance le nez en avant (-Z), et sa queue reste derrière, à la même distance, même au bout d'une heure.
	for i, p in c.Pieces do
		local corps = if p.Anime == "Queue" then c.Pieces[i - 1] elseif p.Anime == "Ronde" then p else nil
		if not corps then
			continue
		end
		assert(corps.Anime == "Ronde", `{nom} : la pièce {i} est une queue sans corps`)
		local nageur = { Cadre = corps.Cadre, Centre = CFrame.new(), Phase = i, Gros = true }
		for _, t in { 0, 7.3, 61, 640, 3600 } do
			local ici = Nage.place(nageur, t)
			local vitesse = (Nage.place(nageur, t + 0.1).Position - ici.Position).Unit
			assert(vitesse:Dot(ici.LookVector) > 0.9, `{nom} : la pièce {i} nage à reculons`)
			if p ~= corps then
				local queue = Nage.queue(nageur, p.Cadre, t).Position
				local ecart = (p.Cadre.Position - corps.Cadre.Position).Magnitude
				assert(math.abs((queue - ici.Position).Magnitude - ecart) < 0.1 and (queue - ici.Position).Unit:Dot(vitesse) < -0.95, `{nom} : la queue n'est plus derrière ({t} s)`)
			end
		end
	end
	for _, r in c.Robots do
		total += if r.Genre == "Robot" then 40000 else 2600
	end

	-- Marche de proche en proche depuis le premier départ (ou la première place, dans le hangar).
	local hangar = nom == Liste.Accueil
	local relief = Relief.nouveau(c)
	local depuis = (if hangar then c.Pilotes else c.Departs)[1].Position
	if hangar then
		relief:explorer(depuis, 1, 1, 5.5)
	else
		relief:explorer(depuis)
	end
	local surface = 0
	for _ in relief.marche do
		surface += PAS * PAS
	end
	local function atteint(p: any, quoi: string)
		local i, k = relief:proche(p)
		local ok = i and math.abs(relief.marche[i * 1000 + k] - p.Y) < 0.8 and (Vector3.new(i, 0, k) * PAS - p * Vector3.new(1, 0, 1)).Magnitude < 5
		assert(ok, `{nom} : on n'arrive pas à {quoi} ({p})`)
	end
	for i, d in c.Departs do
		local p = d.Position
		assert(Plan.dedans(c, p, 6), `{nom} : départ {i} trop près d'un mur`)
		assert(relief:libre(math.round(p.X / PAS), math.round(p.Z / PAS), p.Y, 6.4, Relief.Bas, TETE), `{nom} : départ {i} encombré`)
		local vers = (p * Vector3.new(-1, 0, -1)).Unit
		assert(d.LookVector:Dot(vers) > 0.9, `{nom} : départ {i} ne regarde pas le centre`)
		atteint(p, `départ {i}`)
	end
	for i, p in c.Largages do
		assert(Plan.dedans(c, p, 6), `{nom} : largage {i} trop près d'un mur`)
		assert(relief:libre(math.round(p.X / PAS), math.round(p.Z / PAS), p.Y, 1, 0.8, (c.Plafond or 61) - p.Y - 1), `{nom} : largage {i} sous un obstacle`)
		atteint(p, `largage {i}`)
	end
	for i, p in c.Portes do
		atteint(p.Cadre.Position, `portail {i}`)
		assert(not p.Vers or Liste.Cartes[p.Vers], `portail vers {p.Vers} ?`)
		-- On le traverse en marchant, et même d'un dash qui l'enjambe ; à côté, non.
		local milieu = p.Cadre * Vector3.new(0, 3, 0)
		assert(Plan.traverse(p, Vector3.zero, nil, milieu) and Plan.traverse(p, Vector3.zero, p.Cadre * Vector3.new(0, 3, 8), p.Cadre * Vector3.new(0, 3, -4)))
		assert(not Plan.traverse(p, Vector3.zero, nil, p.Cadre * Vector3.new(0, 3, 6)) and not Plan.traverse(p, Vector3.zero, nil, p.Cadre * Vector3.new(9.2, 3, 0)))
		-- Un portail n'entre pas dans son voisin.
		local suivant = c.Portes[i + 1]
		if suivant then
			local bord = p.Cadre * Vector3.new(-13.6 * p.Taille, 0, 0)
			local ecart = (bord - suivant.Cadre * Vector3.new(13.6 * suivant.Taille, 0, 0)).Magnitude
			assert(ecart > 2, `portails {i} et {i + 1} l'un dans l'autre ({ecart})`)
		end
	end
	if hangar then
		atteint(c.Garage.Zone.Position, "garage")
		local modes = 0
		for i, p in c.Portes do
			modes += if p.Vers then 0 else 1
			assert(p.Vers or (math.abs(p.Cadre.X) < 0.1 and i >= #c.Portes // 2 and i <= #c.Portes // 2 + 1), "le portail des modes n'est pas au milieu")
		end
		assert(modes == 1 and #c.Portes == #Liste.Ordre, "il faut un portail par arène, et un seul pour les modes")
	end
	for _, p in c.Departs do
		assert(Liste.dessus(c, p.Position + c.Centre), `{nom} : un départ se croit sur une autre carte`)
	end
	for i, p in c.Pilotes do
		assert(Liste.dessus(c, p.Position + c.Centre), `{nom} : place de pilote {i} sur une autre carte`)
		local h = relief:sol(math.round(p.X / PAS), math.round(p.Z / PAS), p.Y)
		assert(h and math.abs(h - p.Y) < 0.6, `{nom} : place de pilote {i} dans le vide ({h} au lieu de {p.Y})`)
		assert(relief:libre(math.round(p.X / PAS), math.round(p.Z / PAS), p.Y, 1, 1, 6), `{nom} : place de pilote {i} encombrée`)
	end
	-- Le robot IA part de chaque départ vers chaque autre : il doit arriver au contact, sans traverser personne ni rester coincé.
	if not hangar then
		local pire = 0
		for i, d in c.Departs do
			for j, but in c.Departs do
				if i ~= j then
					local champ = relief:champ(but.Position)
					assert(champ, `{nom} : pas de chemin vers le départ {j}`)
					local moi, y, t = d.Position, d.Position.Y, 0
					while (but.Position - moi).Magnitude > 12 do
						t += 0.1
						assert(t < 90, `{nom} : le robot IA reste coincé vers {moi}, entre les départs {i} et {j}`)
						local vers = Cerveau.rejoindre(relief, champ, moi, but.Position)
						assert(vers and vers.Magnitude < 1.001, `{nom} : pas de direction en {moi}`)
						local apres = moi + vers * 1.2
						local i2, k2 = math.round(apres.X / PAS), math.round(apres.Z / PAS)
						local h = relief:sol(i2, k2, y)
						if h and relief:libre(i2, k2, h, 3, Relief.Bas, Relief.Haut) then
							moi, y = Vector3.new(apres.X, h, apres.Z), h
						end
					end
					pire = math.max(pire, t)
				end
			end
		end
		print(`{nom} : le robot IA rejoint n'importe qui en {math.ceil(pire)} s au plus`)
	end
	-- Deux plafonds : l'ordinaire, puis celui du combat de boss, bien plus haut. Sous chacun, rien ne pend dans les jambes.
	if c.Toits then
		assert(c.Plafond == c.Toits.Bas and not c.Leve and c.Toits.Haut > c.Toits.Bas * 1.5, `{nom} : plafonds`)
		for _, haut in { true, false } do
			Plan.lever(c, haut)
			local dalles, lampes = 0, 0
			for _, b in c.Blocs do
				local bas = b.Cadre.Y - b.Taille.Y / 2
				if b.Solide and not b.Casse and b.Taille.X > 400 and bas > 20 then
					dalles += 1
					assert(math.abs(bas - c.Plafond) < 0.1, `{nom} : plafond à {bas} au lieu de {c.Plafond}`)
				end
				assert(b.Toit or not b.Casse, `{nom} : un bloc manque`)
			end
			for _, l in c.Lampes do
				lampes += if l.Tube and Plan.present(c, l.Toit) then 1 else 0
				assert(not l.Tube or not Plan.present(c, l.Toit) or (l.Place.Y < c.Plafond and l.Place.Y > c.Plafond * 0.6), `{nom} : un tube à {l.Place.Y}`)
			end
			assert(dalles == 1 and lampes >= 6, `{nom} : {dalles} plafonds, {lampes} tubes`)
		end
	end
	-- Fermée : tout le tour et à toutes les hauteurs où l'on peut voler, un mur ou une barrière arrête un robot avant qu'il sorte.
	do
		local function plein(p: any): boolean
			for _, b in c.Blocs do
				if b.Solide and (b.Cadre.Position - p).Magnitude < b.Taille.Magnitude / 2 + 0.1 then
					local l, t = b.Cadre:PointToObjectSpace(p), b.Taille / 2
					if math.abs(l.Y) <= t.Y and (if b.Forme == "Cylindre" then l.X * l.X + l.Z * l.Z <= t.X * t.X else math.abs(l.X) <= t.X and math.abs(l.Z) <= t.Z) then
						return true
					end
				end
			end
			return false
		end
		for degres = 0, 359, 3 do
			local vers = Vector3.new(math.sin(math.rad(degres)), 0, math.cos(math.rad(degres)))
			local bord = Plan.ramener(c, vers * 500, 0)
			if c.Enclos.Min then
				local k = math.huge
				for _, x in { { vers.X, c.Enclos.Min.X, c.Enclos.Max.X }, { vers.Z, c.Enclos.Min.Y, c.Enclos.Max.Y } } do
					if math.abs(x[1]) > 1e-6 then
						k = math.min(k, (if x[1] > 0 then x[3] else x[2]) / x[1])
					end
				end
				bord = vers * k
			end
			for _, y in { 1.5, 4.2, 9, 14, 22, (if c.Toits then c.Toits.Haut else c.Plafond or 48) - 3 } do
				local ferme = false
				for pas = -2, 9, 0.5 do
					ferme = ferme or plein(bord + vers * pas + Vector3.new(0, y, 0))
				end
				assert(ferme, `{nom} : un trou dans l'enceinte à {degres} degrés, hauteur {y}`)
			end
		end
	end
	-- Partout où un robot peut marcher, il est entre les murs : la sécurité ne le repousse jamais par erreur.
	for cle, h in relief.marche do
		local i = math.round(cle / 1000)
		assert(hangar or Plan.dedans(c, Vector3.new(i * PAS, h, (cle - i * 1000) * PAS), 1.5), `{nom} : on marche hors de l'enceinte`)
	end
	-- Rien entre « on passe » et « c'est un abri ».
	local flous = {}
	for cle, h in relief.marche do
		local i = math.round(cle / 1000)
		for _, s in relief:colonne(i, cle - i * 1000) do
			local e = s[2] - h
			if s[1] < h + 1 and e > Plan.Marche + 0.05 and e < Plan.Couvert - 0.05 then
				flous[tostring(math.round(e * 10) / 10)] = `{i * PAS}, {(cle - i * 1000) * PAS}`
			end
		end
	end
	assert(next(flous) == nil, `{nom} : hauteurs ambiguës {serde.encode("json", flous)}`)
	print(`{nom} : {#c.Blocs} blocs, {#c.Pieces} pièces, {#c.Robots} robots, {#c.Lampes} lampes, {total // 1000}k triangles, {surface} studs² où marcher`)
	assert(total < 620000, `{nom} : trop de triangles pour un téléphone`)

end

print("cartes : OK")
