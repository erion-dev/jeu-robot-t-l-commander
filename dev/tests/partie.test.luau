--[[
	Modes de jeu : les règles d'abord, puis des parties entières sur un faux serveur (lib/serveur) avec les vrais services, un joueur qui
	se bat vraiment et des robots IA. Chaque partie doit commencer, se jouer sans erreur, donner un gagnant, puis rendre l'arène libre.
	  lune run dev/tests/partie.test.luau                     les règles, puis tous les modes sur l'arène
	  lune run dev/tests/partie.test.luau Royale Abysses 2    un mode, une carte, deux joueurs ; Passages : arrivées, départs, demandes absurdes ;
	                                                       Elans : le dash d'un joueur, vu par le serveur
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local Vector3 = roblox.Vector3
math.randomseed(tonumber(process.args[4] or "") or 3)

local PLAT = Vector3.new(1, 0, 1)
local choisi, nomCarte, combien = process.args[1], process.args[2] or "Arene", tonumber(process.args[3] or "") or 1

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
			local n = Modes.effectif(mode, math.min(joueurs, Modes.joueurs(mode)))
			assert(n <= Modes.Maximum, `{mode.Nom} : {n} robots`)
			local camps = { [0] = 0, 0, 0 }
			for i = 1, n do
				camps[Modes.camp(mode, i)] += 1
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
			Vies = x.Vies or table.create(n, 200), Humains = x.Humains or table.create(n, true),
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
	assert(juger("Royale", { Vivants = { false, true, true }, Humains = { true, false, false }, Vies = { 0, 50, 90 } }) == 3)
	assert(juger("Chacun", { Vivants = { true, true }, Points = { 6, 2 } }) == 1)
	assert(juger("Survie", { Vivants = { true, false }, Camps = { 1, 2 } }) == 1)
	assert(juger("Survie", { Vivants = { false, true }, Camps = { 1, 2 } }) == 2)
	print("règles : OK")
end

-- ---- Des parties entières
serveur.lancer()
serveur.avancer(1)
local Conduite = serveur.charger("src/shared/Robots/Conduite.luau")
local CombatService = serveur.charger("src/server/Services/CombatService.luau")
local carte = Liste.Cartes[nomCarte]
local lieu = { Murs = Murs.nouveau(carte), Rayon = { FilterDescendantsInstances = { serveur.monde:FindFirstChild("Arene") } } }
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
-- Le joueur du test : il va vers l'adversaire le plus proche et le frappe, avec les mêmes demandes qu'un vrai écran.
serveur.image = function(dt: number)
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
			if proche and record > 14 then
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
			Conduite.avancer(conduites[modele], r, if record > 10 and vers.Magnitude > 0.5 then vers.Unit else Vector3.zero, dt, lieu, false)
			if proche and record < 11 and serveur.temps > (coups[j] or 0) then
				coups[j] = serveur.temps + 0.75
				serveur.envoyer(j, "Frapper", math.atan2(-vers.X, -vers.Z), 0)
			end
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
	serveur.envoyer(joueurs[1], "Partie", "Lancer", mode.Cle, 2)
	serveur.avancer(0.2)
	sain(mode.Nom)
	assert(etat() == "Attente" and fiche:GetAttribute("Mode") == mode.Cle, `{mode.Nom} : {etat()}`)
	serveur.avancer(3.4)
	sain(mode.Nom)
	assert(etat() == "Compte", `{mode.Nom} : pas de compte à rebours ({etat()})`)
	local attendus = if mode.Cle == "Survie" then combien + #Modes.vague(1, 2, combien) else Modes.effectif(mode, math.min(combien, Modes.joueurs(mode)))
	assert(#serveur.robots() == attendus, `{mode.Nom} : {#serveur.robots()} robots au lieu de {attendus}`)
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
	while etat() ~= "Fin" and serveur.temps - depart < 900 do
		serveur.avancer(0.5)
		sain(`{mode.Nom} à {math.round(serveur.temps - depart)} s`)
		etats[etat() or "rien"] = true
		regarder()
		plus = math.max(plus, #serveur.robots())
		for _, m in serveur.robots() do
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
	serveur.avancer(Modes.Fin + 1)
	sain(`après {mode.Nom}`)
	assert(etat() == nil and next(fiche:GetAttributes()) == nil, `la fiche n'est pas vide : {etat()}`)
	assert(#serveur.robots() == combien, `{mode.Nom} : {#serveur.robots()} robots dans l'arène libre`)
	for _, m in serveur.robots() do
		assert(m:GetAttribute("Equipe") == 0 and not m:GetAttribute("Gele"), "un camp reste après la partie")
	end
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
					local arrive = lieu.Murs:aller(de, de + vers * 27, Murs.Robot)
					if (arrive - de):Dot(vers) > 26.9 then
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
					assert(loin > 10 and loin < 20, `{cas} : dash de {loin} studs`)
					longs += loin
					nombre += 1
				else
					assert(recul < 4 and loin < 17 - 6, `{cas} : {loin} studs, {recul} en arrière`)
					assert((perdu > 0) == (devant == "adversaire"), `{cas} : l'autre perd {perdu}`)
				end
				-- Tricheur : il annonce sans arrêt, ou n'importe quoi. Rien de plus.
				if cible then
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
	assert(math.abs(courses["marche"] - 11) < 0.6 and math.abs(courses["course"] - 16.5) < 0.6, `marche {courses["marche"]}, course {courses["course"]}`)
	assert(courses["course en sautant"] > 16 and courses["course, 2 pattes en moins"] < courses["course"] and courses["garde"] < 6 and courses["à terre"] < 4, "il court quand il ne peut pas")
	serveur.image = memoire
	RobotService.refaire(un)
	print(`élans : OK, {math.round(longs / nombre * 10) / 10} studs en moyenne ; course : {math.round(courses["course"] * 10) / 10} studs/s`)
end

-- Ceux qui arrivent, partent, arrêtent, ou demandent n'importe quoi.
if not choisi or choisi == "Tous" or choisi == "Passages" then
	solide = false
	local Cartes = serveur.charger("src/server/Services/CarteService.luau")
	local function mien(j: any): any
		return serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{j.UserId}`)
	end
	local un = joueurs[1]
	-- Demandes absurdes : rien ne se lance, rien ne casse.
	for _, x in { { "Rien" }, { 4 }, { {} }, { "Lancer", "Rien", 2 }, { "Lancer", {}, {}, {} }, { "Lancer", "Duel", 0 / 0, "Hangar" }, { "Rejouer" }, { "Commencer" }, { "Arreter" } } do
		serveur.envoyer(un, "Partie", table.unpack(x))
		serveur.avancer(0.7)
		if etat() then
			assert(x[2] == "Duel" and fiche:GetAttribute("Niveau") == 2, "une demande absurde lance une partie")
			serveur.envoyer(un, "Partie", "Arreter")
			serveur.avancer(0.7)
		end
	end
	sain("demandes")
	assert(etat() == nil)

	-- Équipes : quelqu'un arrive, il prend la place d'un robot IA et le camp opposé ; il repart, un robot IA revient.
	serveur.envoyer(un, "Partie", "Lancer", "Equipes", 1)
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
	-- Il ne peut pas arrêter la partie de l'autre ; le meneur, si.
	serveur.envoyer(deux, "Partie", "Arreter")
	serveur.avancer(0.7)
	assert(etat() == "Jeu", "n'importe qui arrête la partie")
	Cartes.aller(deux, Liste.Accueil)
	serveur.avancer(1)
	assert(not mien(deux) and fiche:GetAttribute("Total") == 6 and fiche:GetAttribute(`Camp_{deux.UserId}`) == nil)
	serveur.envoyer(un, "Partie", "Arreter")
	serveur.avancer(1)
	sain("arrêt")
	assert(etat() == nil and #serveur.robots() == #joueurs - 1, `{#serveur.robots()} robots après l'arrêt`)

	-- Battle royale : arriver trop tard, c'est regarder.
	serveur.envoyer(un, "Partie", "Lancer", "Royale", 1)
	serveur.avancer(0.7)
	serveur.envoyer(un, "Partie", "Commencer")
	serveur.avancer(5)
	assert(etat() == "Jeu", etat())
	Cartes.aller(deux, nomCarte)
	serveur.avancer(1)
	assert(not mien(deux), "il ne devait pas avoir de robot")
	serveur.envoyer(un, "Partie", "Arreter")
	serveur.avancer(1)
	assert(mien(deux) and mien(un), "l'arène libre rend un robot à chacun")

	-- Duel entre deux joueurs : l'un s'en va, l'autre gagne ; puis la revanche ; puis plus personne.
	for _, j in table.clone(joueurs) do
		if j ~= un and j ~= deux then
			serveur.sortir(table.remove(joueurs, table.find(joueurs, j)))
		end
	end
	serveur.envoyer(un, "Partie", "Lancer", "Duel", 1)
	serveur.avancer(4)
	assert(#serveur.robots() == 2 and mien(un) and mien(deux), "duel entre joueurs")
	serveur.avancer(5)
	assert(etat() == "Jeu", etat())
	Cartes.aller(deux, Liste.Accueil)
	serveur.avancer(0.5)
	assert(etat() == "Fin" and fiche:GetAttribute("Gagnant") == "1" and un:FindFirstChild("leaderstats"):FindFirstChild("Victoires").Value > 0, "abandon")
	serveur.envoyer(un, "Partie", "Rejouer")
	serveur.avancer(4)
	sain("revanche")
	assert(etat() == "Compte" and #serveur.robots() == 2, `revanche : {etat()}`)
	serveur.sortir(un)
	table.remove(joueurs, table.find(joueurs, un))
	serveur.avancer(3)
	sain("départ")
	assert(etat() == nil and #serveur.robots() == 0, `{#serveur.robots()} robots seuls dans l'arène`)
	print("passages : OK")
end
print("parties : OK")
