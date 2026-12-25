--[[
	Modes de jeu : les règles d'abord, puis des parties entières sur un faux serveur (lib/serveur) avec les vrais services, un joueur qui
	se bat vraiment et des robots IA. Chaque partie doit commencer, se jouer sans erreur, donner un gagnant, puis rendre l'arène libre.
	  lune run dev/tests/partie.test.luau                     les règles, puis tous les modes sur l'arène
	  lune run dev/tests/partie.test.luau Royale Abysses 2    un mode, une carte, deux joueurs (puis, au choix : graine, niveau des robots IA, 0 sans) ; Passages : arrivées, départs, demandes absurdes ;
	                                                       Elans : le dash d'un joueur, vu par le serveur ; Pilotes : éjectés, attrapés, lancés
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local Vector3 = roblox.Vector3
math.randomseed(tonumber(process.args[4] or "") or 3)

local PLAT = Vector3.new(1, 0, 1)
local choisi, nomCarte, combien = process.args[1], process.args[2] or "Arene", tonumber(process.args[3] or "") or 1
local force = tonumber(process.args[5] or "") or 2 -- des robots IA ; 0 : sans

serveur.garder(nomCarte)
local Modes = serveur.charger("src/shared/Modes.luau")
local Liste = serveur.charger("src/shared/Cartes/Liste.luau")
local Plan = serveur.charger("src/shared/Cartes/Plan.luau")
local Murs = serveur.charger("src/shared/Cartes/Murs.luau")

-- ---- Les règles
do
	for _, mode in Modes.Liste do
		assert(#mode.Resume <= 40 and #mode.Texte <= 110, mode.Nom)
		for joueurs = 1, 12 do
			assert(Modes.effectif(mode, joueurs, 0) == joueurs, "des robots IA que personne n'a demandés")
			assert(Modes.possible(mode, joueurs, 0) == (joueurs > 1 or mode.Cle == "Survie") and Modes.possible(mode, joueurs, 1))
			local n = Modes.effectif(mode, math.min(joueurs, Modes.joueurs(mode)), 2)
			assert(n <= Modes.Maximum, `{mode.Nom} : {n} robots`)
			local camps = { [0] = 0, 0, 0 }
			for i = 1, n do
				camps[Modes.camp(mode, i)] += 1
			end
			if mode.Cle == "Boss" then
				assert(camps[2] == 1 and camps[1] == math.max(n, 1) - 1, `combat de boss : {camps[1]} contre {camps[2]}`)
				continue
			end
			assert(mode.Cle == "Survie" or camps[1] == camps[2], `{mode.Nom} : camps {camps[1]} et {camps[2]}`)
		end
	end
	assert(Modes.allies(1, 1) and not Modes.allies(0, 0) and not Modes.allies(1, 2) and not Modes.allies(nil, nil))
	-- La zone : elle ne grandit jamais, chaque cercle tient dans le précédent, et elle finit fermée.
	local centre, final = Vector3.new(500, 0, 200), Vector3.new(540, 0, 130)
	local avantC, avantR = centre, 116
	local fermee = nil
	for t = 0, 200, 0.25 do
		local part, degats, attente, suivant = Modes.zone(t)
		local c, r = Modes.cercle(centre, 116, final, part)
		assert(r <= avantR + 1e-6 and (c - avantC).Magnitude + r <= avantR + 1e-4, `la zone sort d'elle-même à {t} s`)
		assert(degats > 0 and attente >= 0 and suivant <= part + 1e-9)
		avantC, avantR = c, r
		if r <= 0.01 and not fermee then
			fermee = t
		end
	end
	assert(fermee and fermee < 160 and (avantC - final).Magnitude < 0.01, "la zone ne se ferme pas")
	-- Places de départ : jamais deux robots au même endroit, les deux camps chacun de son côté.
	for _, nom in Liste.Ordre do
		local c = Liste.Cartes[nom]
		if #c.Departs == 0 then
			continue
		end
		local places = {}
		for _, d in c.Departs do
			table.insert(places, d.Position)
		end
		for _, camps in { { 1, 2 }, { 1, 2, 1, 2, 1, 2 } } do
			local choix = Modes.placer(places, camps)
			local vus, meme, autre = {}, 0, math.huge
			for i, k in choix do
				assert(not vus[k], "deux robots à la même place")
				vus[k] = true
				for j, l in choix do
					local loin = (places[k] - places[l]).Magnitude
					if camps[i] == camps[j] then
						meme = math.max(meme, loin)
					else
						autre = math.min(autre, loin)
					end
				end
			end
			assert(autre > 40, `{nom} : adversaires à {autre} studs au départ`)
		end
		for _, l in c.Largages do
			if (l * PLAT).Magnitude > 20 then
				table.insert(places, l)
			end
		end
		assert(#places >= Modes.Maximum, `{nom} : {#places} places pour {Modes.Maximum} robots`)
		local solo = table.create(8, 0)
		local proche = math.huge
		local choix = Modes.placer(places, solo)
		for i, k in choix do
			for j = i + 1, #choix do
				proche = math.min(proche, (places[k] - places[choix[j]]).Magnitude)
			end
		end
		assert(proche > 24, `{nom} : deux robots à {proche} studs au départ`)
		print(`{nom} : 8 robots partent à {math.round(proche)} studs les uns des autres au moins`)
		assert(Plan.dedans(c, c.Zone, Modes.RayonRoi + 6), `{nom} : zone à tenir trop près d'un mur`)
		-- Un robot tient debout partout dans la zone à tenir.
		local m, libres, total = Murs.nouveau(c), 0, 0
		for r = 0, Modes.RayonRoi, 2 do
			for a = 0, 5.9, 0.4 do
				local p = c.Zone + Vector3.new(math.sin(a) * r, 0, math.cos(a) * r)
				total += 1
				libres += if m:libre(Vector3.new(p.X, m:sol(p.X, p.Z, 12) or 0, p.Z), Murs.Robot) then 1 else 0
			end
		end
		assert(libres > total * 0.95, `{nom} : zone à tenir encombrée ({libres}/{total})`)
	end
	-- La survie devient toujours plus dure.
	local avant = 0
	for numero = 1, 10 do
		local force = 0
		for _, n in Modes.vague(numero, 2, 1) do
			force += n
		end
		assert(force >= avant, `vague {numero} plus facile`)
		avant = force
	end
	local function juger(cle: string, x: any): number?
		local n = #x.Vivants
		return Modes.juger(Modes.ParCle[cle], {
			Temps = x.Temps or 10, Scores = x.Scores or { 0, 0 }, Points = x.Points or table.create(n, 0), Vivants = x.Vivants, Camps = x.Camps or table.create(n, 0),
			Vies = x.Vies or table.create(n, 200), Humains = x.Humains or table.create(n, true), Pietons = x.Pietons or {}, Morts = x.Morts or table.create(n, 0),
		})
	end
	assert(juger("Duel", { Vivants = { true, true }, Camps = { 1, 2 } }) == nil)
	assert(juger("Duel", { Vivants = { false, true }, Camps = { 1, 2 } }) == 2)
	assert(juger("Duel", { Vivants = { false, false }, Camps = { 1, 2 } }) == 0)
	assert(juger("Duel", { Vivants = { true, true }, Camps = { 1, 2 }, Temps = 1e3, Vies = { 90, 40 } }) == 1)
	assert(juger("Equipes", { Vivants = { true, true }, Camps = { 1, 2 }, Scores = { 3, 10 } }) == 2)
	assert(juger("Equipes", { Vivants = { true, true }, Camps = { 1, 2 }, Scores = { 3, 3 }, Temps = 1e3 }) == 0)
	assert(juger("Royale", { Vivants = { true, true, false } }) == nil)
	assert(juger("Royale", { Vivants = { false, true, false } }) == 2)
	assert(juger("Royale", { Vivants = { false, false, false }, Morts = { 2, 3, 1 } }) == 2)
	assert(juger("Royale", { Vivants = { false, true, true }, Humains = { true, false, false }, Vies = { 0, 50, 90 } }) == 3)
	assert(juger("Chacun", { Vivants = { true, true }, Points = { 6, 2 } }) == 1)
	-- Le géant : détruit, il perd ; il gagne avec assez de destructions, ou au bout du temps. Ses adversaires reviennent.
	local cinq = { 2, 1, 1, 1, 1, 1 }
	assert(juger("Boss", { Vivants = { true, false, false, false, false, false }, Camps = cinq }) == nil)
	assert(juger("Boss", { Vivants = { false, true, false, false, false, false }, Camps = cinq, Scores = { 0, 9 } }) == 1)
	assert(juger("Boss", { Vivants = { true, true, true, true, true, true }, Camps = cinq, Scores = { 0, 10 } }) == 2)
	assert(juger("Boss", { Vivants = { true, true }, Camps = { 2, 1 }, Scores = { 0, 2 } }) == 2)
	assert(juger("Boss", { Vivants = { true, true, true, true, true, true }, Camps = cinq, Temps = 1e3 }) == 2)
	assert(Modes.resistance(5) > Modes.resistance(1) * 2)
	do
		-- Chacun son tour : jamais deux fois de suite à trois ou plus, et tous ont leur chance.
		local tires = {}
		for h = 0, 0.999, 0.01 do
			local i = Modes.tirerBoss(6, h, 3)
			assert(i >= 1 and i <= 6 and i ~= 3, `géant {i}`)
			tires[i] = true
			assert(Modes.tirerBoss(2, h, 1) == (if h < 0.5 then 1 else 2) and Modes.tirerBoss(1, h, 1) == 1)
		end
		for _, i in { 1, 2, 4, 5, 6 } do
			assert(tires[i], `le joueur {i} n'est jamais géant`)
		end
	end
	assert(juger("Survie", { Vivants = { true, false }, Camps = { 1, 2 } }) == 1)
	assert(juger("Survie", { Vivants = { false, true }, Camps = { 1, 2 } }) == 2)
	-- Un joueur à pied peut encore remonter dans une épave : ce n'est pas fini. Sauf en duel, et si la vague est vaincue.
	assert(juger("Survie", { Vivants = { false, true }, Camps = { 1, 2 }, Pietons = { true, false } }) == nil)
	assert(juger("Survie", { Vivants = { false, false }, Camps = { 1, 2 }, Pietons = { true, false } }) == 1)
	assert(juger("Royale", { Vivants = { false, true }, Pietons = { true, false } }) == nil)
	assert(juger("Duel", { Vivants = { false, true }, Camps = { 1, 2 }, Pietons = { true, false } }) == 2)
	print("règles : OK")
end

-- ---- Des parties entières
serveur.lancer()
serveur.avancer(1)
local Conduite = serveur.charger("src/shared/Robots/Conduite.luau")
local CombatService = serveur.charger("src/server/Services/CombatService.luau")
local fins: ((any) -> ())? = nil -- prévenue à chaque destruction : celui qui l'a eu, ou personne
CombatService.surDestruction(function(_, auteur)
	if fins then
		fins(auteur)
	end
end)
local PartieService = serveur.charger("src/server/Services/PartieService.luau")
-- Chaque robot de joueur a des modifications tirées au hasard, comme au garage.
local Modifs = serveur.charger("src/shared/Robots/Modifs.luau")
serveur.charger("src/server/Services/PreferencesService.luau").robot = function()
	return Modifs.ecrire(Modifs.hasard(0.7, math.random))
end
local carte = Liste.Cartes[nomCarte]
local lieu = { Murs = Murs.nouveau(carte), Rayon = { FilterDescendantsInstances = { serveur.monde:FindFirstChild("Arene") } } }
local Taille = serveur.charger("src/shared/Robots/Taille.luau")
local Demolition = serveur.charger("src/shared/Cartes/Demolition.luau")
local DemolitionService = serveur.charger("src/server/Services/DemolitionService.luau")
local lieuGeant = { Murs = Murs.nouveau(carte, Conduite.corps(Taille.Boss), Demolition.fragiles(carte)), Rayon = lieu.Rayon }
local Relief = serveur.charger("src/shared/Cartes/Relief.luau")
local Cerveau = serveur.charger("src/shared/Robots/Cerveau.luau")
local relief = Relief.nouveau(carte)
relief:explorer(carte.Departs[1].Position)
local PartieVue = serveur.charger("src/client/Controllers/PartieVue.luau")
local fiche = serveur.commun:FindFirstChild("Parties"):FindFirstChild(nomCarte)

local joueurs = {}
for i = 1, combien do
	joueurs[i] = serveur.entrer(`Joueur{i}`)
end
local conduites: { [any]: any } = {}
local coups: { [any]: number } = {}
local chemins: { [any]: any } = {}
local actifs, solide = true, false
-- À pied, une fois sur deux il court vers l'épave la plus proche et y remonte ; sinon il s'enfuit un peu, puis attend son chasseur.
local apied: { [any]: any } = {}
local morts, montees, attente = 0, 0, 0 -- `attente` : au plus, quand son chasseur est un robot IA
local delaisse = 0 -- et quand c'est un joueur
local function marcher(j: any, dt: number)
	local x = apied[j]
	if not j:GetAttribute("APied") then
		if x then
			if x.Chasseur and x.Chasseur:match("^Robot_%d+$") then
				delaisse = math.max(delaisse, serveur.temps - x.Depuis)
			else
				attente = math.max(attente, serveur.temps - x.Depuis)
			end
			local robot = serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{j.UserId}`)
			montees += if robot and robot:GetAttribute("Carcasse") then 1 else 0
			morts += if x.Mort then 1 else 0
		end
		apied[j] = nil
		return
	end
	x = x or { Depuis = serveur.temps, Monte = math.random() < 0.5, Fuite = roblox.CFrame.Angles(0, math.random() * 6.28, 0).LookVector, Mort = false, Chasseur = j:GetAttribute("Chasseur") }
	apied[j] = x
	x.Mort = x.Mort or j:GetAttribute("Mort") == true
	if j:GetAttribute("Captif") or x.Mort or not actifs then
		return
	end
	local r = j.Character.PrimaryPart
	local vers = if serveur.temps - x.Depuis < 6 then x.Fuite else Vector3.zero
	if x.Monte then
		local but, record = nil, 70
		for _, f in serveur.monde:FindFirstChild("Membres"):GetChildren() do
			local place = f:GetAttribute("Place")
			if f:GetAttribute("Genre") == "Epave" and f:GetAttribute("Etat") == "Sol" and place and (place.Position - r.Position).Magnitude < record then
				but, record = place.Position, (place.Position - r.Position).Magnitude
			end
		end
		if but and record < 8 then
			serveur.envoyer(j, "Carcasse")
		elseif but then
			vers = ((but - r.Position) * PLAT).Unit
		end
	end
	local pieds = r.Position - carte.Centre - Vector3.new(0, 3, 0)
	r.CFrame += lieu.Murs:aller(pieds, pieds + vers * 16 * dt, Murs.Pied) - pieds
end
-- Le joueur du test : il va vers l'adversaire le plus proche et le frappe, avec les mêmes demandes qu'un vrai écran.
serveur.image = function(dt: number)
	for _, j in joueurs do
		marcher(j, dt)
	end
	for _, modele in serveur.robots() do
		local id = modele:GetAttribute("Pilote")
		local j = nil
		for _, x in joueurs do
			j = if x.UserId == id then x else j
		end
		if j and actifs and not modele:GetAttribute("Detruit") then
			local r = modele.PrimaryPart
			conduites[modele] = conduites[modele] or Conduite.nouvelle(r)
			local proche, record = nil, math.huge
			for _, autre in serveur.robots() do
				if autre ~= modele and not autre:GetAttribute("Detruit") and not Modes.camarades(modele, autre) then
					local d = (autre.PrimaryPart.Position - r.Position).Magnitude
					if d < record then
						proche, record = autre, d
					end
				end
			end
			local vers = if proche then (proche.PrimaryPart.Position - r.Position) * PLAT else Vector3.zero
			local k, kp = Taille.de(modele), Taille.de(proche)
			local portee = if k == 1 and kp == 1 then 10 else Taille.portee(10, k, kp)
			record = if k == 1 and kp == 1 then record else vers.Magnitude
			if proche and record > 14 and k == 1 then
				-- Un mur entre eux : il en fait le tour.
				local x = chemins[j] or { Quand = 0 }
				chemins[j] = x
				if serveur.temps > x.Quand then
					x.Quand, x.Champ = serveur.temps + 1, relief:champ(proche.PrimaryPart.Position - carte.Centre)
				end
				vers = (if x.Champ then Cerveau.rejoindre(relief, x.Champ, r.Position - carte.Centre, proche.PrimaryPart.Position - carte.Centre) else nil) or vers
			end
			if solide then
				CombatService.reparer(modele) -- pour voir toutes les vagues de la survie
			end
			Conduite.avancer(conduites[modele], r, if record > portee and vers.Magnitude > 0.5 then vers.Unit else Vector3.zero, dt, if k > 1 then lieuGeant else lieu, false, k > 1)
			if proche and record < portee + 1 and serveur.temps > (coups[j] or 0) then
				coups[j] = serveur.temps + 0.75
				serveur.envoyer(j, "Frapper", math.atan2(-vers.X, -vers.Z), 0)
			end
		end
	end
end

-- Chaque joueur : dans son robot (son personnage attend, ancré, dans le public), à pied entre les murs, ou dans une seule pince.
local function pilotes(quand: string)
	local tenus = {}
	for _, m in serveur.robots() do
		local id = m:GetAttribute("Captif")
		if id then
			assert(not tenus[id] and not m:GetAttribute("Detruit"), `{quand} : captif de deux robots, ou d'une épave`)
			tenus[id] = m.Name
		end
	end
	for _, j in joueurs do
		local r = j.Character.PrimaryPart
		local carte2 = Liste.Cartes[j:GetAttribute("Carte") or Liste.Accueil]
		local robot = serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{j.UserId}`)
		assert(j:GetAttribute("Captif") == tenus[j.UserId], `{quand} : {j.Name} captif de {j:GetAttribute("Captif")}, mais {tenus[j.UserId]} le tient`)
		if carte2.Nom == Liste.Accueil then
			assert(not r.Anchored and not j:GetAttribute("APied"), `{quand} : bloqué dans le hangar`)
		elseif j:GetAttribute("APied") then
			assert(not robot or robot:GetAttribute("Detruit"), `{quand} : à pied avec un robot`)
			assert(r.Anchored == (j:GetAttribute("Captif") ~= nil), `{quand} : ancré à pied`)
			assert(Plan.dedans(carte2, r.Position - carte2.Centre, 0), `{quand} : {j.Name} à pied hors de la carte`)
		else
			assert(r.Anchored and (not robot or not robot:GetAttribute("Detruit")), `{quand} : toujours aux commandes d'une épave`)
		end
	end
end

local function etat(): string?
	return fiche:GetAttribute("Etat")
end
local function sain(quand: string)
	assert(#serveur.erreurs == 0, `{quand} : {table.concat(serveur.erreurs, "\n")}`)
end

-- Le combat libre marche comme avant : un robot chacun, un robot IA invoqué.
for _, j in joueurs do
	serveur.charger("src/server/Services/CarteService.luau").aller(j, nomCarte)
end
serveur.avancer(1)
sain("arrivée")
assert(#serveur.robots() == combien, `{#serveur.robots()} robots en arrivant`)
serveur.envoyer(joueurs[1], "Invoquer", 2)
serveur.avancer(4)
sain("combat libre")
assert(#serveur.robots() == combien + 1 and serveur.commun:FindFirstChild("Invoquer"):GetAttribute(`Niveau_{nomCarte}`) == 2, "le robot IA n'est pas venu")

for _, mode in Modes.Liste do
	if mode.Cle == "Libre" or (choisi and choisi ~= mode.Cle and choisi ~= "Tous") then
		continue
	end
	local depart = serveur.temps
	solide = mode.Cle == "Survie"
	assert(PartieService.lancer(mode.Cle, nomCarte, force))
	serveur.avancer(0.2)
	sain(mode.Nom)
	assert(etat() == "Attente" and fiche:GetAttribute("Mode") == mode.Cle, `{mode.Nom} : {etat()}`)
	serveur.avancer(3.4)
	sain(mode.Nom)
	assert(etat() == "Compte", `{mode.Nom} : pas de compte à rebours ({etat()})`)
	local attendus = if mode.Cle == "Survie" then combien + #Modes.vague(1, 2, combien) else Modes.effectif(mode, math.min(combien, Modes.joueurs(mode)), force)
	assert(#serveur.robots() == attendus, `{mode.Nom} : {#serveur.robots()} robots au lieu de {attendus}`)
	if mode.Cle == "Boss" then
		local geants = 0
		for _, m in serveur.robots() do
			local geant = Taille.de(m) > 1
			geants += if geant then 1 else 0
			assert((m:GetAttribute("Equipe") == 2) == geant and (not geant or m:GetAttribute("Pilote") ~= 0), "le géant est un joueur, seul dans son camp")
			assert(not geant or (m:GetAttribute("Resistance") == Modes.resistance(attendus - 1) and fiche:GetAttribute("Boss") == m.Name), "résistance du géant")
		end
		assert(not carte.Toits or carte.Plafond == carte.Toits.Haut, "le plafond n'est pas monté")
		assert(geants == 1 and fiche:GetAttribute("But") == Modes.butBoss(attendus - 1), `{geants} géants`)
	end
	-- Immobiles et intouchables avant le départ.
	local places = {}
	for _, m in serveur.robots() do
		places[m] = m.PrimaryPart.Position
		assert(m:GetAttribute("Gele") and m:GetAttribute("Protege"), "pas immobile")
	end
	serveur.avancer(1.5)
	for m, p in places do
		assert(((m.PrimaryPart.Position - p) * PLAT).Magnitude < 0.5, `{m.Name} a bougé avant le départ`)
	end
	local plus, etats, destructions, zones = 0, {}, 0, 0
	local avant: { [any]: number } = {}
	-- Ce que disent les écrans : celui du joueur, et celui de quelqu'un qui regarde.
	local grands: { string } = {}
	local casses = 0
	local debout, brule = 0, 0 -- secondes de tous les robots, et celles passées dans la lave
	local touches: { [string]: number } = {} -- robots touchés par les pièges de la carte
	local seuls, tues = 0, 0 -- détruits sans que personne y soit pour rien, et les autres
	fins = function(auteur)
		seuls, tues = seuls + (if auteur then 0 else 1), tues + (if auteur then 1 else 0)
	end
	local annoncer = serveur.annonce
	serveur.annonce = function(nom, genre, ou, cibles, ...)
		if nom == "PiegeVu" and ou == nomCarte and (genre == "Train" or genre == "Presse" or genre == "Frappe") then
			touches[genre] = (touches[genre] or 0) + #cibles
		end
		if annoncer then
			annoncer(nom, genre, ou, cibles, ...)
		end
	end
	local rage: number?, reste = nil, "" -- du géant : quand il enrage, ce qui lui reste
	local function regarder()
		for _, id in { joueurs[1].UserId, 999 } do
			local v = PartieVue.lire(fiche:GetAttributes(), id, serveur.monde:GetServerTimeNow())
			assert(v and v.Milieu ~= "" and #v.Milieu <= 16 and #v.Sous <= 26, `{mode.Nom} : milieu « {v and v.Milieu} / {v and v.Sous} »`)
			for _, c in { v.Gauche, v.Droite } do
				assert(c.Titre ~= "" and c.Valeur ~= "nil" and c.Part >= 0, `{mode.Nom} : case {c.Titre} {c.Valeur}`)
			end
			local texte = `{v.Grand}{if v.Petit then ` ({v.Petit})` else ""}`
			assert(not texte:find("nil") or not v.Grand, texte)
			if v.Grand and id ~= 999 and grands[#grands] ~= texte then
				table.insert(grands, texte)
			elseif v.Grand and id == 999 and v.Etat == "Fin" then
				table.insert(grands, `vu du public : {texte}`)
			end
		end
	end
	regarder()
	while etat() ~= "Fin" and serveur.temps - depart < 1300 do
		serveur.avancer(0.5)
		for _, m in serveur.robots() do
			debout += if m:GetAttribute("Detruit") then 0 else 0.5
			brule += if m:GetAttribute("Brule") then 0.5 else 0
		end
		sain(`{mode.Nom} à {math.round(serveur.temps - depart)} s`)
		etats[etat() or "rien"] = true
		pilotes(mode.Nom)
		regarder()
		plus = math.max(plus, #serveur.robots())
		casses = math.max(casses, DemolitionService.casses(nomCarte))
		for _, m in serveur.robots() do
			if Taille.de(m) > 1 then
				reste = if m:GetAttribute("Detruit") then "détruit" else `tête {m:GetAttribute("Tete")}, corps {m:GetAttribute("Corps")}`
				rage = rage or if m:GetAttribute("Rage") then math.round(serveur.temps - depart) else nil
			end
			if m:GetAttribute("Detruit") and not avant[m] then
				avant[m] = 1
				destructions += 1
			end
			assert(Plan.dedans(carte, m.PrimaryPart.Position - carte.Centre, 1), `{m.Name} est sorti de la carte`)
		end
	end
	local duree = math.round(serveur.temps - depart)
	assert(etat() == "Fin", `{mode.Nom} : toujours pas finie après {duree} s, {fiche:GetAttribute("Score1")} à {fiche:GetAttribute("Score2")}, {destructions} destructions`)
	assert(plus <= Modes.Maximum, `{plus} robots`)
	print(`{mode.Nom} sur {nomCarte}, {combien} joueur(s) : {duree} s, {destructions} destructions, manche {fiche:GetAttribute("Manche")}, {fiche:GetAttribute("Score1")} à {fiche:GetAttribute("Score2")}, gagnant « {fiche:GetAttribute("GagnantTitre") or fiche:GetAttribute("Gagnant")} », rang du joueur {fiche:GetAttribute(`Rang_{joueurs[1].UserId}`)}`)
	print(`   {table.concat(grands, " | ")}`)
	if mode.Cle == "Boss" then
		print(`   décor : {casses} éléments cassés sur {#Demolition.elements(carte)}`)
		print(`   géant : {reste}, {if rage then `en rage à {rage} s` else "jamais en rage"}`)
		assert(casses > 0, "le géant n'a rien cassé")
		assert(rage or reste ~= "détruit", "le géant est tombé sans enrager")
	else
		assert(casses == 0, "le décor s'est cassé sans géant")
	end
	if #Liste.Cartes[nomCarte].Laves > 0 then
		print(`   dans la lave : {math.round(brule / debout * 1000) / 10} % du temps`)
	end
	if Liste.Cartes[nomCarte].Train then
		print(`   le train : {touches.Train or 0} touchés, {math.round(duree / Liste.Cartes[nomCarte].Train.Toutes)} passages`)
	end
	if touches.Presse or touches.Frappe then
		print(`   presses : {touches.Presse or 0} touchés, foudre : {touches.Frappe or 0} touchés`)
	end
	print(`   détruits : {tues} par un autre, {seuls} tout seuls`)
	serveur.annonce = annoncer
	print(`   à pied : {morts} fois tué, {montees} carcasses, {math.round(attente)} s au plus, {math.round(delaisse)} s avec un joueur pour chasseur`)
	assert(attente < 60, `{mode.Nom} : {attente} s à pied`)
	morts, montees, attente, delaisse = 0, 0, 0, 0
	serveur.avancer(Modes.Fin + 1)
	sain(`après {mode.Nom}`)
	assert(etat() == nil and next(fiche:GetAttributes()) == nil, `la fiche n'est pas vide : {etat()}`)
	assert(#serveur.robots() == combien, `{mode.Nom} : {#serveur.robots()} robots dans l'arène libre`)
	for _, m in serveur.robots() do
		assert(m:GetAttribute("Equipe") == 0 and not m:GetAttribute("Gele") and Taille.de(m) == 1, "un camp reste après la partie")
	end
	for _, b in carte.Blocs do
		assert(b.Casse == (if b.Toit == "Haut" then true else nil), "le décor n'est pas réparé")
	end
	assert(serveur.monde:FindFirstChild("Arene"):FindFirstChild(nomCarte):GetAttribute("Casse") == nil, "les écrans voient encore le décor cassé")
end

-- Le dash d'un joueur, avec un réseau qui retarde l'annonce : le serveur ne ramène jamais un robot honnête, percute celui qui est devant,
-- épargne un allié, et ignore les annonces absurdes ou trop rapprochées.
if not choisi or choisi == "Tous" or choisi == "Elans" then
	local CFrame = roblox.CFrame
	local RobotService = serveur.charger("src/server/Services/RobotService.luau")
	local memoire = serveur.image
	local un = joueurs[1]
	serveur.envoyer(un, "Invoquer", 0)
	serveur.avancer(1)
	assert(#serveur.robots() == combien, "le robot IA est encore là")
	local HAUT = Vector3.new(0, 4.2, 0)
	local longs, nombre = 0, 0
	local portee = if carte.Glisse then 32 else 20 -- sur la glace, il glisse encore après l'élan
	for _, pattes in { "99999999", "90909000" } do
		for _, retard in { 0, 0.1, 0.25, 0.4 } do
			for _, devant in { "personne", "adversaire", "allié" } do
				serveur.image = nil
				RobotService.refaire(un)
				local modele = serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{un.UserId}`)
				local r = modele.PrimaryPart
				modele:SetAttribute("Equipe", 1)
				CombatService.inscrire(modele, un, function() end) -- son camp se décide à l'inscription
				local de = r.Position - carte.Centre - HAUT
				-- Une direction libre assez loin.
				local sens = nil
				for a = 0, 6.2, 0.1 do
					local vers = Vector3.new(math.sin(a), 0, math.cos(a))
					local arrive = lieu.Murs:aller(de, de + vers * (portee + 7), Murs.Robot)
					if (arrive - de):Dot(vers) > portee + 6.9 then
						sens = vers
						break
					end
				end
				assert(sens, `pas de place pour s'élancer en {de}`)
				local cible = nil
				if devant ~= "personne" then
					local place = CFrame.new(de + sens * 17 + carte.Centre + HAUT)
					cible = RobotService.fabriquer("Cible", "Cible", 0, place, if devant == "allié" then 1 else 2)
					CombatService.inscrire(cible, nil, function() end)
					RobotService.placer(cible)
				end
				modele:SetAttribute("Pattes", pattes)
				local conduite = Conduite.nouvelle(r)
				serveur.image = function(dt)
					Conduite.avancer(conduite, r, Vector3.zero, dt, lieu, false)
				end
				serveur.avancer(4 + math.random()) -- la protection du départ passe
				local avant = if cible then cible:GetAttribute("Corps") else 0
				assert(not conduite.Turbo.Air and Conduite.dash(conduite, r, sens, lieu), "dash refusé")
				local debut, annonce, loin, recul = r.Position, false, 0, 0
				local quand = serveur.temps
				while serveur.temps < quand + 1.3 do
					if not annonce and serveur.temps >= quand + retard then
						annonce = true
						serveur.envoyer(un, "Dash", sens)
					end
					serveur.avancer(serveur.PAS)
					local fait = (r.Position - debut):Dot(sens)
					loin = math.max(loin, fait)
					recul = math.max(recul, loin - fait)
				end
				local cas = `annonce après {retard} s, pattes {pattes}, {devant} devant`
				local perdu = avant - (if cible then cible:GetAttribute("Corps") else 0)
				if devant == "personne" then
					assert(recul < 0.5, `{cas} : le serveur le ramène de {recul} studs`)
					assert(loin > 10 and loin < portee, `{cas} : dash de {loin} studs`)
					longs += loin
					nombre += 1
				else
					assert(recul < 4 and loin < 17 - 6, `{cas} : {loin} studs, {recul} en arrière`)
					assert((perdu > 0) == (devant == "adversaire"), `{cas} : l'autre perd {perdu}`)
				end
				-- Tricheur : il annonce sans arrêt, ou n'importe quoi. Rien de plus. (Avec les fusées, un deuxième élan est déjà permis.)
				if cible and modele:GetAttribute("Equipement"):find("Propulseurs") then
					cible:Destroy()
				elseif cible then
					local reste = cible:GetAttribute("Corps")
					for _, x in { sens, sens, Vector3.new(0 / 0, 0, 0), Vector3.zero, sens * 1e9, "Rien", {} } do
						serveur.envoyer(un, "Dash", x)
						serveur.avancer(0.02)
					end
					assert(cible:GetAttribute("Corps") == reste, `{cas} : percuté deux fois`)
					cible:Destroy()
				end
				sain(cas)
			end
		end
	end
	-- La course : plus vite que la marche, le serveur la laisse faire ; en garde ou à terre il ne court pas ; un tricheur est ramené.
	local courses = {}
	serveur.charger("src/server/Services/PreferencesService.luau").robot = function()
		return Modifs.ecrire({}) -- sans modification : son blindage changerait sa vitesse d'un cas à l'autre
	end
	for _, cas in { "marche", "course", "course en sautant", "course, 2 pattes en moins", "garde", "à terre", "triche" } do
		serveur.image = nil
		RobotService.refaire(un)
		local modele = serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{un.UserId}`)
		local r = modele.PrimaryPart
		local de = r.Position - carte.Centre - HAUT
		local sens, place = Vector3.zAxis, 0
		for a = 0, 6.2, 0.1 do
			local vers = Vector3.new(math.sin(a), 0, math.cos(a))
			local loin = (lieu.Murs:aller(de, de + vers * 34, Murs.Robot) - de):Dot(vers)
			if loin > place then
				sens, place = vers, loin
			end
		end
		assert(place > 26, `pas de place pour courir en {de}`)
		local conduite = Conduite.nouvelle(r)
		local part = false
		serveur.image = function(dt)
			if cas == "garde" then
				modele:SetAttribute("Bloque", true)
			elseif cas == "à terre" then
				modele:SetAttribute("Pattes", "99000000")
			elseif cas:find("2 pattes") then
				modele:SetAttribute("Pattes", "09990999")
			end
			if cas == "triche" and part then
				r.CFrame += sens * 45 * dt
			else
				Conduite.avancer(conduite, r, if part then sens else Vector3.zero, dt, lieu, false, cas ~= "marche")
			end
		end
		serveur.avancer(4)
		part = true
		if cas == "course en sautant" then
			assert(Conduite.sauter(conduite, r))
		end
		local debut, loin, recul, quand = r.Position, 0, 0, serveur.temps
		local vite = 0
		while serveur.temps < quand + (if cas == "triche" then 2 else 10) and (cas == "triche" or loin < place - 6) do
			local avant = r.Position
			serveur.avancer(serveur.PAS)
			local fait = (r.Position - debut):Dot(sens)
			loin = math.max(loin, fait)
			recul = math.max(recul, loin - fait)
			vite = math.max(vite, (r.Position - avant):Dot(sens) / serveur.PAS)
		end
		assert((recul > 0.5) == (cas == "triche"), `{cas} : ramené de {recul} studs`)
		courses[cas] = vite
		sain(cas)
	end
	local Allures = serveur.charger("src/shared/Robots/Arachnide.luau")
	assert(math.abs(courses["marche"] - Allures.Vitesse) < 0.6 and math.abs(courses["course"] - Allures.Vitesse * Allures.Course) < 0.6, `marche {courses["marche"]}, course {courses["course"]}`)
	assert(courses["course en sautant"] > 16 and courses["course, 2 pattes en moins"] < courses["course"] and courses["garde"] < 6 and courses["à terre"] < 4, "il court quand il ne peut pas")
	serveur.image = memoire
	RobotService.refaire(un)
	print(`élans : OK, {math.round(longs / nombre * 10) / 10} studs en moyenne ; course : {math.round(courses["course"] * 10) / 10} studs/s`)
end

-- Le pilote d'un robot détruit : éjecté, attrapé par une pince, secoué, lancé, qui se débat, qui s'en va, puis de retour aux commandes.
if not choisi or choisi == "Tous" or choisi == "Pilotes" then
	local CFrame = roblox.CFrame
	local RobotService = serveur.charger("src/server/Services/RobotService.luau")
	local PiloteService = serveur.charger("src/server/Services/PiloteService.luau")
	local Cartes = serveur.charger("src/server/Services/CarteService.luau")
	local Pilote = serveur.charger("src/shared/Robots/Pilote.luau")
	local memoire = serveur.image
	serveur.image = nil
	serveur.envoyer(joueurs[1], "Invoquer", 0)
	local un = joueurs[1]
	local deux = serveur.entrer("Costaud")
	table.insert(joueurs, deux)
	serveur.avancer(0.5)
	Cartes.aller(deux, nomCarte)
	serveur.avancer(1)
	local vus = {}
	serveur.annonce = function(nom, action)
		if nom == "PiloteVu" then
			vus[action] = (vus[action] or 0) + 1
		end
	end
	local function robotDe(j: any): any
		return serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{j.UserId}`)
	end
	-- Détruit le robot de `un`, le met devant celui de `deux`, qui referme sa pince dessus.
	local function prendre(): (any, any)
		RobotService.refaire(un)
		RobotService.refaire(deux)
		serveur.avancer(3.5)
		pilotes("aux commandes")
		CombatService.user(robotDe(un), 1e4)
		assert(un:GetAttribute("APied") and not un.Character.PrimaryPart.Anchored and un:GetAttribute("Revient"), "il n'est pas sorti de son robot")
		pilotes("éjecté")
		serveur.avancer(0.2)
		assert((un.Character.PrimaryPart.Position - robotDe(un).PrimaryPart.Position).Magnitude < 20, "il est sorti loin de son robot")
		serveur.avancer(Pilote.Prise.Repit)
		local modele = robotDe(deux)
		local r = modele.PrimaryPart
		un.Character:PivotTo(CFrame.new(r.Position + Vector3.new(6, 0, 1)))
		modele:SetAttribute("ViseeLacet", -math.pi / 2 % (2 * math.pi)) -- il regarde vers +X
		serveur.envoyer(deux, "Arracher", true, 0, 0)
		serveur.avancer(0.15)
		assert(un:GetAttribute("Captif") == modele.Name and modele:GetAttribute("Captif") == un.UserId, "la pince ne l'a pas attrapé")
		serveur.envoyer(deux, "Arracher", false, 0, 0)
		serveur.avancer(0.3)
		assert(un:GetAttribute("Captif"), "lâcher la touche après l'avoir pris ne le lance pas")
		pilotes("pris")
		return modele, r
	end
	-- Émotes : le serveur les donne à un robot tranquille, et les arrête dès qu'il bouge, agit ou est touché.
	RobotService.refaire(un)
	RobotService.refaire(deux)
	serveur.avancer(3.5)
	local danseur = robotDe(un)
	local function demander(cle: any): string?
		serveur.envoyer(un, "Emote", cle)
		serveur.avancer(0.7)
		return danseur:GetAttribute("Emote")
	end
	for _, x in { "Rien", 3, {}, 0 / 0, "", true } :: { any } do
		assert(not demander(x), "une émote qui n'existe pas")
	end
	assert(demander("Danse"):match("^Danse#%d+$") and danseur:GetAttribute("Emote"), "il ne danse pas")
	serveur.avancer(8)
	assert(danseur:GetAttribute("Emote"), "la danse s'arrête toute seule")
	assert(demander("Salut"):match("^Salut#"), "il ne passe pas à une autre émote")
	serveur.avancer(3)
	assert(not danseur:GetAttribute("Emote"), "le salut ne finit pas")
	for cas, faire in {
		coup = function()
			serveur.envoyer(un, "Frapper", 0, 0)
		end,
		garde = function()
			serveur.envoyer(un, "Bloquer", true)
		end,
		blessure = function()
			CombatService.user(danseur, 3)
		end,
		marche = function()
			for _ = 1, 20 do
				danseur.PrimaryPart.CFrame += Vector3.new(0, 0, 11 * serveur.PAS)
				serveur.avancer(serveur.PAS)
			end
		end,
	} do
		assert(demander("Pompes"), `{cas} : l'émote ne part pas`)
		faire()
		serveur.avancer(0.1)
		assert(not danseur:GetAttribute("Emote"), `{cas} n'arrête pas l'émote`)
		serveur.envoyer(un, "Bloquer", false)
		serveur.avancer(1.5)
	end
	print("émotes : OK")
	-- Lancé.
	local modele, r = prendre()
	local ancien = robotDe(un)
	serveur.envoyer(deux, "Arracher", true, 0, 0)
	serveur.avancer(0.2)
	assert(modele:GetAttribute("CaptifArme"), "le bras ne se prépare pas")
	serveur.envoyer(deux, "Arracher", false, -math.pi / 2, 0.4)
	serveur.avancer(0.1)
	assert(not un:GetAttribute("Captif") and not modele:GetAttribute("Captif") and not modele:GetAttribute("CaptifArme"), "toujours tenu")
	serveur.avancer(1)
	pilotes("lancé")
	assert((un.Character.PrimaryPart.Position - r.Position).Magnitude > 9, "il n'est pas parti")
	assert(robotDe(un) == ancien, "son robot neuf arrive trop tôt")
	serveur.avancer(Pilote.Retour)
	pilotes("de retour")
	assert(robotDe(un) ~= ancien and not un:GetAttribute("APied") and not un:GetAttribute("Revient"), "pas de robot neuf")
	-- Il se débat ; la même pince ne le reprend pas aussitôt.
	prendre()
	for i = 1, 40 do
		serveur.envoyer(un, "Debattre") -- deux fois d'un coup : une seule compte
		serveur.envoyer(un, "Debattre")
		if i < Pilote.Prise.Efforts then
			assert(un:GetAttribute("Captif"), `dégagé après {i} appuis`)
		end
		serveur.avancer(0.1)
	end
	assert(not un:GetAttribute("Captif"), "il ne se dégage pas")
	pilotes("dégagé")
	-- Tenu longtemps : son robot neuf attend, puis vient.
	modele = prendre()
	serveur.avancer(Pilote.Retour - Pilote.Prise.Repit + 0.6)
	assert(un:GetAttribute("Captif") and robotDe(un):GetAttribute("Detruit"), "le robot neuf n'a pas attendu")
	serveur.avancer(Pilote.Prise.Duree)
	pilotes("relâché")
	assert(not un:GetAttribute("APied") and not robotDe(un):GetAttribute("Detruit"), "le robot neuf n'est pas venu")
	-- Celui qui le tient est détruit ; il s'en va ; il réinitialise son personnage ; l'autre s'en va.
	prendre()
	CombatService.user(robotDe(deux), 1e4)
	serveur.avancer(0.2)
	assert(not un:GetAttribute("Captif") and un:GetAttribute("APied"), "tenu par une épave")
	pilotes("porteur détruit")
	modele = prendre()
	Cartes.aller(un, Liste.Accueil)
	serveur.avancer(0.3)
	assert(not modele:GetAttribute("Captif"), "il tient quelqu'un qui est au hangar")
	pilotes("parti")
	serveur.avancer(1) -- entre deux voyages
	Cartes.aller(un, nomCarte)
	serveur.avancer(1)
	assert(robotDe(un), "pas de robot en revenant")
	pilotes("revenu")
	modele = prendre()
	serveur.habiller(un)
	serveur.avancer(0.3)
	assert(not modele:GetAttribute("Captif") and not un:GetAttribute("APied") and un.Character.PrimaryPart.Anchored, "personnage neuf mal placé")
	prendre()
	serveur.sortir(deux)
	table.remove(joueurs, table.find(joueurs, deux))
	serveur.avancer(0.3)
	assert(un:GetAttribute("APied") and not un:GetAttribute("Captif"), "tenu par un joueur parti")
	-- Tricheur : hors de la carte, il est ramené. Et quelqu'un qui n'est pas pris ne se débat de rien.
	un.Character:PivotTo(CFrame.new(carte.Centre + Vector3.new(0, 5, 900)))
	serveur.envoyer(un, "Debattre")
	serveur.avancer(0.2)
	pilotes("ramené")
	-- Un robot IA l'attrape et le lance, tout seul.
	RobotService.refaire(un)
	serveur.avancer(3.5)
	serveur.envoyer(un, "Invoquer", 4)
	serveur.avancer(5)
	local pris, lances = vus.Prend, vus.Lance
	for _ = 1, 400 do
		if vus.Lance > lances then
			break
		end
		local ia = nil
		for _, m in serveur.robots() do
			ia = if m:GetAttribute("Pilote") == 0 then m else ia
		end
		if not un:GetAttribute("APied") and robotDe(un) then
			CombatService.user(robotDe(un), 1e4)
		elseif ia and not un:GetAttribute("Captif") then
			un.Character:PivotTo(ia.PrimaryPart.CFrame * CFrame.new(0, 0, -6))
		end
		serveur.avancer(0.25)
		pilotes("avec un robot IA")
	end
	assert(vus.Prend > pris and vus.Lance > lances, "le robot IA ne l'attrape jamais, ou ne le lance pas")
	assert(vus.Sort >= 8, `{vus.Sort} éjections annoncées`)
	serveur.envoyer(un, "Invoquer", 0)
	serveur.annonce = nil
	serveur.image = memoire
	RobotService.refaire(un)
	serveur.avancer(1)
	sain("pilotes")
	assert(PiloteService.captif(robotDe(un)) == nil)
	print(`pilotes : OK, {vus.Sort} éjections, {vus.Prend} prises, {vus.Lance} fois relâchés`)
end

-- Ceux qui arrivent, partent, arrêtent, ou demandent n'importe quoi.
if not choisi or choisi == "Tous" or choisi == "Passages" then
	solide = false
	local Cartes = serveur.charger("src/server/Services/CarteService.luau")
	local function mien(j: any): any
		return serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{j.UserId}`)
	end
	local un = joueurs[1]
	local function lancer(cle: string, niveau: number)
		assert(PartieService.lancer(cle, nomCarte, niveau), `{cle} refusé`)
	end
	-- Demandes absurdes : rien ne se lance, rien ne casse. Seul le vote lance une partie.
	for _, x in { { "Rien" }, { 4 }, { {} }, { "Lancer", "Duel", 2 }, { "Lancer", {}, {}, {} }, { "Rejouer" }, { "Commencer" }, { "Arreter" } } do
		serveur.envoyer(un, "Partie", table.unpack(x))
		serveur.avancer(0.7)
		assert(etat() == nil, "une demande absurde lance une partie")
	end
	sain("demandes")
	assert(not PartieService.lancer("Libre", nomCarte, 2) and not PartieService.lancer("Duel", "Hangar", 2) and not PartieService.lancer("Rien", nomCarte, 2))

	-- Équipes : quelqu'un arrive, il prend la place d'un robot IA et le camp opposé ; il repart, un robot IA revient.
	lancer("Equipes", 1)
	serveur.avancer(9)
	assert(etat() == "Jeu", etat())
	assert(#serveur.robots() <= 6 and mien(un))
	local deux = serveur.entrer("Tardif")
	table.insert(joueurs, deux)
	serveur.avancer(0.5)
	Cartes.aller(deux, nomCarte)
	serveur.avancer(1)
	sain("arrivée en pleine partie")
	assert(mien(deux) and (combien > 1 or mien(deux):GetAttribute("Equipe") == 3 - mien(un):GetAttribute("Equipe")), "il devait aller en face")
	assert(fiche:GetAttribute("Total") == 6 and fiche:GetAttribute(`Camp_{deux.UserId}`) ~= nil)
	-- Il ne peut pas arrêter la partie de l'autre ; celui qui est seul, si.
	serveur.envoyer(deux, "Partie", "Arreter")
	serveur.avancer(0.7)
	assert(etat() == "Jeu", "n'importe qui arrête la partie")
	Cartes.aller(deux, Liste.Accueil)
	serveur.avancer(1)
	assert(not mien(deux) and fiche:GetAttribute("Total") == 6 and fiche:GetAttribute(`Camp_{deux.UserId}`) == nil)
	local function arreter(quand: string)
		for _, j in joueurs do
			if j ~= un and j:GetAttribute("Carte") == nomCarte then
				Cartes.aller(j, Liste.Accueil)
			end
		end
		serveur.avancer(0.7)
		serveur.envoyer(un, "Partie", "Arreter")
		serveur.avancer(1)
		sain(quand)
		assert(etat() == nil, `{quand} : {etat()}`)
	end
	for _, j in joueurs do
		if j ~= un and j ~= deux then
			Cartes.aller(j, Liste.Accueil)
		end
	end
	arreter("arrêt")
	assert(#serveur.robots() == 1, `{#serveur.robots()} robots après l'arrêt`)

	-- Battle royale : au début on prend une place ; après, on regarde. Qui a quitté la partie ne revient pas avec une autre vie.
	lancer("Royale", 1)
	serveur.avancer(0.7)
	serveur.envoyer(un, "Partie", "Commencer")
	serveur.avancer(5)
	assert(etat() == "Jeu", etat())
	Cartes.aller(deux, nomCarte)
	serveur.avancer(1)
	sain("arrivée au début du battle royale")
	assert(mien(deux) and fiche:GetAttribute(`Camp_{deux.UserId}`) == 0 and fiche:GetAttribute("Total") == 8, "il devait entrer dans la partie")
	Cartes.aller(deux, Liste.Accueil)
	serveur.avancer(1)
	Cartes.aller(deux, nomCarte)
	serveur.avancer(1)
	assert(not mien(deux), "il revient avec une autre vie")
	arreter("arrêt du battle royale")
	lancer("Royale", 1)
	serveur.avancer(0.7)
	serveur.envoyer(un, "Partie", "Commencer")
	serveur.avancer(4 + Modes.Etapes[1].Attente)
	if etat() == "Jeu" then
		Cartes.aller(deux, nomCarte)
		serveur.avancer(1)
		assert(not mien(deux), "il ne devait pas avoir de robot : la zone bouge déjà")
	end
	arreter("arrêt du battle royale en route")
	Cartes.aller(deux, nomCarte)
	serveur.avancer(1)
	assert(mien(deux) and mien(un), "l'arène libre rend un robot à chacun")

	-- Duel entre deux joueurs : l'un s'en va, l'autre gagne ; puis la revanche.
	for _, j in table.clone(joueurs) do
		if j ~= un and j ~= deux then
			serveur.sortir(table.remove(joueurs, table.find(joueurs, j)))
		end
	end
	lancer("Duel", 0)
	serveur.avancer(4)
	assert(#serveur.robots() == 2 and mien(un) and mien(deux), "duel entre joueurs")
	serveur.avancer(5)
	assert(etat() == "Jeu", etat())
	Cartes.aller(deux, Liste.Accueil)
	serveur.avancer(0.5)
	assert(etat() == "Fin" and fiche:GetAttribute("Gagnant") == "1" and un:FindFirstChild("leaderstats"):FindFirstChild("Victoires").Value > 0, "abandon")

	-- Sans robots IA, seul : on attend quelqu'un, la partie part quand il arrive. S'il s'en va, elle s'arrête d'elle-même.
	lancer("Chacun", 0)
	serveur.avancer(Modes.Attente + 6)
	assert(etat() == "Attente" and fiche:GetAttribute("Manque") and #serveur.robots() == 1, `seul : {etat()}`)
	Cartes.aller(deux, nomCarte)
	serveur.avancer(0.5)
	assert(etat() == "Attente" and not fiche:GetAttribute("Manque"), "il ne manque plus personne")
	serveur.avancer(8)
	sain("partie sans robots")
	assert(etat() == "Jeu" and #serveur.robots() == 2 and fiche:GetAttribute("Total") == 2, `{etat()}, {#serveur.robots()} robots`)
	Cartes.aller(deux, Liste.Accueil)
	serveur.avancer(1)
	assert(etat() == "Jeu" and fiche:GetAttribute("Manque") and #serveur.robots() == 1, "un robot IA a pris sa place, ou la partie s'arrête sans attendre")
	Cartes.aller(deux, nomCarte)
	serveur.avancer(1)
	assert(etat() == "Jeu" and not fiche:GetAttribute("Manque") and mien(deux), "il ne peut pas revenir")
	Cartes.aller(deux, Liste.Accueil)
	serveur.avancer(Modes.Desert + 1)
	sain("plus d'adversaire")
	assert(etat() == "Fin" and fiche:GetAttribute("Gagnant") == `Robot_{un.UserId}`, `{etat()} {fiche:GetAttribute("Gagnant")}`)
	-- Personne ne vient jamais : la partie s'en va, l'arène se libère.
	lancer("Equipes", 0)
	serveur.avancer(Modes.Attente + Modes.Patience + 2)
	assert(etat() == nil and mien(un), `toujours là : {etat()}`)

	-- Seul en duel contre un robot IA : quelqu'un arrive, il prend sa place à la manche suivante.
	lancer("Duel", 1)
	serveur.avancer(Modes.Attente + 5)
	assert(etat() == "Jeu" and #serveur.robots() == 2, etat())
	Cartes.aller(deux, nomCarte)
	serveur.avancer(1)
	assert(not mien(deux), "il coupe la manche")
	local devant = nil
	for _, m in serveur.robots() do
		devant = if m ~= mien(un) then m else devant
	end
	CombatService.user(devant, 1e4)
	serveur.avancer(Modes.Pause + 1.5)
	sain("relève")
	assert(etat() == "Compte" and mien(deux) and #serveur.robots() == 2 and fiche:GetAttribute("Titre2") == "Tardif", `{etat()}, {fiche:GetAttribute("Titre2")}`)
	Cartes.aller(deux, Liste.Accueil)
	serveur.avancer(Modes.Fin + 2)

	-- Personne dans l'arène : la partie attend un peu, puis ne reste pas pour rien.
	Cartes.aller(un, Liste.Accueil)
	serveur.avancer(1)
	lancer("Survie", 0)
	serveur.avancer(Modes.Attente + 5)
	assert(etat() == "Attente", "elle n'attend personne")
	Cartes.aller(un, nomCarte)
	serveur.avancer(1)
	assert(etat() == "Attente", "elle part avant qu'il soit installé")
	serveur.avancer(8)
	assert(etat() == "Jeu" and #serveur.robots() == 1 + #Modes.vague(1, 2, 1), `survie : {etat()}, {#serveur.robots()} robots`)
	arreter("survie")
	Cartes.aller(un, Liste.Accueil)
	serveur.avancer(1)
	lancer("Duel", 2)
	serveur.avancer(60)
	assert(etat() == nil, "une partie vide reste ouverte")
	Cartes.aller(un, nomCarte)
	serveur.avancer(1)

	serveur.sortir(un)
	table.remove(joueurs, table.find(joueurs, un))
	serveur.avancer(3)
	sain("départ")
	assert(etat() == nil and #serveur.robots() == 0, `{#serveur.robots()} robots seuls dans l'arène`)
	print("passages : OK")
end
print("parties : OK")
