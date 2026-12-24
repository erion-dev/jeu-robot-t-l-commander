--[[
	À pied : seul le robot qui a fait sortir un pilote peut le tuer, de toutes les façons dont un robot blesse, et c'est ce qui lui rend un
	robot neuf. Et la carcasse : on remonte dans une épave, la même, avec peu de vie ; détruite, elle explose pour de bon et ne rapporte rien.
	  lune run dev/tests/carcasse.test.luau
]]

local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
serveur.garder("Arene", "Casse")
serveur.lancer()
local S, R = "src/server/Services/", "src/shared/Robots/"
local CombatService, RobotService = serveur.charger(S .. "CombatService.luau"), serveur.charger(S .. "RobotService.luau")
local MembreService, CarteService = serveur.charger(S .. "MembreService.luau"), serveur.charger(S .. "CarteService.luau")
local Combat, Pilote, Modifs = serveur.charger(R .. "Combat.luau"), serveur.charger(R .. "Pilote.luau"), serveur.charger(R .. "Modifs.luau")
local Membre = serveur.charger(R .. "Membre.luau")
local Equilibre = serveur.charger(R .. "Equilibre.luau")
local Liste = serveur.charger("src/shared/Cartes/Liste.luau")
local carte = Liste.Cartes.Arene
local tenue = Modifs.ecrire({ Droite = "Marteau", Gauche = "Scie", Blindage = "Pointes", Coque = "Bleu", Lumiere = "Vert" })
serveur.charger(S .. "PreferencesService.luau").robot = function()
	return tenue
end
local ana = serveur.entrer("Ana")
serveur.avancer(0.5)
CarteService.aller(ana, "Arene")
serveur.avancer(4)
local vus: { [string]: number } = {}
serveur.annonce = function(nom, action)
	if nom == "PiloteVu" then
		vus[action] = (vus[action] or 0) + 1
	end
end

local function sien(): any
	return serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{ana.UserId}`)
end
local function aPied(): any
	return ana.Character.PrimaryPart
end
local function sain(quand: string)
	assert(#serveur.erreurs == 0, `{quand} : {table.concat(serveur.erreurs, "\n")}`)
end
-- Un robot que le test commande, à cette place du monde.
local function robot(nom: string, place: Vector3): any
	local m = RobotService.fabriquer(nom, nom, 0, CFrame.new(place))
	CombatService.inscrire(m, nil, function() end)
	RobotService.placer(m)
	return m
end
local function objets(genre: string): { any }
	local liste = {}
	for _, f in serveur.monde:FindFirstChild("Membres"):GetChildren() do
		if f:GetAttribute("Genre") == genre and not f:GetAttribute("Casse") then
			table.insert(liste, f)
		end
	end
	return liste
end
-- `chasseur` achève le robot d'Ana d'un coup de pince à la tête. Il est à 8 studs, elle aussi, de l'autre côté.
local function chasser(): (any, any)
	MembreService.vider(carte)
	for _, m in serveur.robots() do
		if m ~= sien() then
			m:Destroy()
		end
	end
	RobotService.refaire(ana)
	serveur.avancer(0.1)
	local place = sien().PrimaryPart.Position
	local vers = ((carte.Centre - place) * Vector3.new(1, 0, 1)).Unit
	-- L'autre est à côté du chasseur, jamais face à lui (-Z) : une pince préfère la patte d'un ennemi à un joueur à pied.
	local cote = vers:Cross(Vector3.yAxis)
	cote = if cote.Z > 0 then -cote else cote
	local chasseur, autre = robot("Chasseur", place + vers * 8), robot("Autre", place + vers * 8 + cote * 14)
	serveur.avancer(Combat.Protection + 0.4)
	CombatService.user(sien(), 98)
	assert(not sien():GetAttribute("Detruit"))
	for _ = 1, 6 do
		if not ana:GetAttribute("APied") then
			CombatService.frapper(chasseur, math.atan2(vers.X, vers.Z), Combat.site("Tete", 8))
			serveur.avancer(0.8)
		end
	end
	assert(ana:GetAttribute("APied") and sien():GetAttribute("Detruit"), "son robot tient toujours")
	assert(ana:GetAttribute("Chasseur") == "Chasseur" and not ana:GetAttribute("Revient"), "elle a un chasseur : aucun robot neuf ne vient tout seul")
	return chasseur, autre
end
-- Elle se tient à `loin` studs devant ce robot.
local function devant(m: any, loin: number)
	local r = m.PrimaryPart
	ana.Character:PivotTo(CFrame.new(r.Position + Vector3.new(0, -1.2, -loin)))
	aPied().AssemblyLinearVelocity = Vector3.zero
end

local FACONS: { [string]: (any) -> () } = {
	coup = function(m)
		devant(m, 7)
		CombatService.frapper(m, 0, 0)
		serveur.avancer(0.4)
	end,
	rafale = function(m)
		devant(m, 26)
		CombatService.chauffer(m, "Rafale")
		local d = (aPied().Position - Combat.tourelle(m.PrimaryPart.Position)).Unit
		for i = 1, 30 do
			serveur.avancer(0.05)
			CombatService.tirer(m, Combat.tourelle(m.PrimaryPart.Position) + d * Combat.LongueurBouche, d, i)
		end
	end,
	rayon = function(m)
		devant(m, 30)
		CombatService.chauffer(m, "Continu")
		local d = (aPied().Position - Combat.tourelle(m.PrimaryPart.Position)).Unit
		for i = 1, 40 do
			serveur.avancer(0.05)
			CombatService.tirer(m, Combat.tourelle(m.PrimaryPart.Position) + d * Combat.LongueurBouche, d, i)
		end
	end,
	dash = function(m)
		devant(m, 9)
		CombatService.elancer(m, Vector3.new(0, 0, -1))
		for _ = 1, 8 do
			m.PrimaryPart.CFrame += Vector3.new(0, 0, -1)
			serveur.avancer(0.05)
		end
	end,
	["retombée"] = function(m)
		devant(m, 6)
		local r = m.PrimaryPart
		local sol = r.CFrame
		for i = 0, 20 do
			r.CFrame = sol + Vector3.new(0, 12 * (1 - math.abs(i - 10) / 10), 0)
			serveur.avancer(0.1)
		end
	end,
	marteau = function(m)
		devant(m, 9)
		MembreService.donner(MembreService.creer("Marteau", nil, m.PrimaryPart.Position, Vector3.zero), m)
		CombatService.frapper(m, 0, 0)
		serveur.avancer(1)
	end,
	hache = function(m)
		MembreService.donner(MembreService.creer("Hache", nil, m.PrimaryPart.Position, Vector3.zero), m)
		devant(m, -8) -- derrière lui : seul le tour complet du troisième coup l'atteint
		for _ = 1, 3 do
			CombatService.frapper(m, 0, 0)
			serveur.avancer(1.25)
		end
	end,
	["patte lancée"] = function(m)
		MembreService.donner(MembreService.creer("Patte", "D", m.PrimaryPart.Position, Vector3.zero), m)
		devant(m, 24)
		CombatService.jeter(m, ((aPied().Position - m.PrimaryPart.Position - Vector3.new(0, 3, 0)).Unit) * 95)
		serveur.avancer(1)
	end,
	["épave lancée"] = function(m)
		MembreService.donner(MembreService.creer("Epave", nil, m.PrimaryPart.Position, Vector3.zero, { Pattes = "99999999" }), m)
		devant(m, 20)
		CombatService.jeter(m, ((aPied().Position - m.PrimaryPart.Position - Vector3.new(0, 3, 0)).Unit) * 95)
		serveur.avancer(1)
	end,
	["piétinée"] = function(m) -- il lui marche dessus, sans rien faire d'autre
		devant(m, 9)
		for _ = 1, 10 do
			m.PrimaryPart.CFrame += Vector3.new(0, 0, -1)
			serveur.avancer(0.1)
		end
	end,
	["fracassée"] = function(m) -- attrapée, puis lancée contre le sol ou un mur
		devant(m, 6)
		m:SetAttribute("ViseeLacet", 0)
		CombatService.tendre(m, true)
		serveur.avancer(0.2)
		assert(ana:GetAttribute("Captif") == m.Name, "il ne l'attrape pas")
		CombatService.tendre(m, false)
		serveur.avancer(0.2)
		CombatService.jeter(m, Vector3.new(0, 20, -60))
		serveur.avancer(0.1)
		assert(not ana:GetAttribute("Captif") and not ana:GetAttribute("Mort"), "elle meurt avant de toucher quoi que ce soit")
		serveur.avancer(3)
	end,
	["dans sa pince"] = function(m)
		devant(m, 6)
		m:SetAttribute("ViseeLacet", 0)
		CombatService.tendre(m, true)
		serveur.avancer(0.2)
		assert(ana:GetAttribute("Captif") == m.Name, "il ne l'attrape pas")
		CombatService.tendre(m, false)
		serveur.avancer(0.2)
		assert(not ana:GetAttribute("Mort"), "l'attraper ne la tue pas")
		CombatService.frapper(m, 0, 0)
		serveur.avancer(0.4)
	end,
}
local faites = 0
for facon, faire in FACONS do
	local chasseur, autre = chasser()
	local epave = sien()
	-- Elle vient de sortir : rien ne lui arrive tout de suite. Et personne d'autre que son chasseur ne la tue, quoi qu'il fasse.
	devant(chasseur, 7)
	CombatService.frapper(chasseur, 0, 0)
	serveur.avancer(0.3)
	assert(not ana:GetAttribute("Mort"), `{facon} : tuée à peine sortie`)
	serveur.avancer(Pilote.Prise.Repit)
	-- Immobile tout contre elle, il ne la tue pas ; la poser par terre non plus.
	devant(chasseur, 3)
	serveur.avancer(0.5)
	assert(not ana:GetAttribute("Mort"), "un robot qui ne bouge pas la tue")
	if facon ~= "dans sa pince" then
		faire(autre)
		assert(ana:GetAttribute("APied") and not ana:GetAttribute("Mort"), `{facon} : tuée par un autre`)
		MembreService.vider(carte)
		serveur.avancer(0.5)
	end
	chasseur.PrimaryPart.CFrame = CFrame.new(chasseur.PrimaryPart.Position)
	autre:Destroy()
	while chasseur:GetAttribute("Chute") or chasseur:GetAttribute("Etourdi") do
		serveur.avancer(0.2) -- l'autre a pu le renverser
	end
	assert(sien() == epave and not ana:GetAttribute("Revient"), "un robot neuf est venu avant qu'elle soit tuée")
	local avant = vus.Meurt or 0
	faire(chasseur)
	assert(ana:GetAttribute("Mort"), `{facon} : son chasseur ne la tue pas`)
	assert(vus.Meurt == avant + 1 and not ana:GetAttribute("Captif"), `{facon} : {vus.Meurt - avant} morts annoncées`)
	serveur.avancer(Pilote.Mort + 0.2)
	assert(sien() ~= epave and not sien():GetAttribute("Detruit") and sien():GetAttribute("Tete") == Combat.Tete, `{facon} : pas de robot neuf`)
	assert(not ana:GetAttribute("APied") and not ana:GetAttribute("Mort") and not ana:GetAttribute("Chasseur") and aPied().Anchored, `{facon} : elle n'est pas aux commandes`)
	sain(facon)
	faites += 1
end
print(`à pied : tuée de {faites} façons, par son chasseur seulement`)

-- Personne ne la tue : elle attend, longtemps s'il le faut. Son chasseur détruit, ou parti : le robot neuf vient tout seul.
for _, cas in { "détruit", "parti", "personnage neuf" } do
	local chasseur = chasser()
	local epave = sien()
	devant(chasseur, 60)
	serveur.avancer(Membre.Epave.Duree + 5)
	assert(sien() == epave and ana:GetAttribute("APied"), "un robot neuf est venu tout seul")
	assert(#objets("Epave") == 1, "sa propre épave a disparu alors qu'elle est à pied")
	if cas == "détruit" then
		CombatService.user(chasseur, 1e4)
	elseif cas == "parti" then
		chasseur:Destroy()
	else
		serveur.habiller(ana)
	end
	serveur.avancer(0.3)
	if cas ~= "personnage neuf" then
		assert(ana:GetAttribute("Revient") and sien() == epave, `{cas} : pas de compte à rebours`)
		serveur.avancer(Pilote.Retour)
	end
	assert(sien() ~= epave and not ana:GetAttribute("APied") and aPied().Anchored, `{cas} : toujours à pied`)
	serveur.avancer(0.4)
	for _, f in objets("Epave") do
		assert(f:GetAttribute("Robot") ~= sien().Name, "une vieille épave que personne n'attend est encore là")
	end
	sain(cas)
end
print("à pied : robot neuf quand plus personne ne peut la tuer")

-- ---- La carcasse
local function monter(): any
	serveur.envoyer(ana, "Carcasse")
	serveur.avancer(0.3)
	return sien()
end
for tour = 1, 12 do
	local chasseur = chasser()
	local ancien = sien()
	serveur.avancer(1.5)
	local epave = objets("Epave")[1]
	assert(epave and epave:GetAttribute("Etat") == "Sol", "pas d'épave au sol")
	local place = epave:GetAttribute("Place").Position
	-- Trop loin, prise dans une pince, ou aux commandes : rien.
	ana.Character:PivotTo(CFrame.new(place + (place - chasseur.PrimaryPart.Position).Unit * Vector3.new(1, 0, 1) * (Combat.Carcasse.Portee + 3)))
	assert(monter() == ancien, "elle monte de trop loin")
	ana.Character:PivotTo(CFrame.new(place + Vector3.new(3, 0, 3)))
	-- C'est la sienne : elle attend 7 secondes depuis qu'elle en est sortie.
	assert(ana:GetAttribute("Sienne") and monter() == ancien, "elle reprend sa propre épave tout de suite")
	repeat
		serveur.avancer(0.5)
	until ana:GetAttribute("Sienne") - (serveur.temps + 5e5) < 0.6
	assert(monter() == ancien, "elle reprend sa propre épave avant les 7 secondes")
	serveur.avancer(0.6)
	local pattes, outils = epave:GetAttribute("Pattes"), epave:GetAttribute("Outils")
	local restantes = Equilibre.etat(pattes).Restantes
	local m = monter()
	assert(m ~= ancien and m:GetAttribute("Carcasse") and #objets("Epave") == 0, "elle n'est pas montée")
	assert((m.PrimaryPart.Position - place).Magnitude < 8, "la carcasse se relève ailleurs")
	assert(not ana:GetAttribute("APied") and aPied().Anchored and not ana:GetAttribute("Chasseur"), "elle n'est pas aux commandes")
	-- C'est la même : mêmes pièces, mêmes couleurs.
	assert(m:GetAttribute("Equipement") == epave:GetAttribute("Equipement") and m:GetAttribute("Equipement") == tenue, "elle a changé")
	local siennes = Equilibre.etat(m:GetAttribute("Pattes"))
	for i = 1, 8 do
		if pattes:sub(i, i) ~= "0" then
			assert(m:GetAttribute("Pattes"):sub(i, i) ~= "0" and m:GetAttribute("Outils"):sub(i, i) == outils:sub(i, i), `la patte {i} a changé`)
		end
	end
	assert(siennes.Restantes >= math.max(restantes, Combat.Carcasse.Pattes) and siennes.Debout, `{siennes.Restantes} pattes : elle ne tient pas debout`)
	assert(m:GetAttribute("Tete") == Combat.Carcasse.Tete and m:GetAttribute("Corps") == Combat.Carcasse.Corps and m:GetAttribute("Chute"), "sa vie")
	assert(monter() == m, "elle remonte dans une épave alors qu'elle pilote")
	assert(not ana:GetAttribute("Sienne"))
	serveur.avancer(3)
	-- Pas de bouclier, quoi qu'elle demande et même en attendant.
	serveur.envoyer(ana, "Bloquer", true)
	serveur.avancer(0.3)
	assert(not m:GetAttribute("Bloque") and m:GetAttribute("Bouclier") == 0, "la carcasse a un bouclier")
	serveur.envoyer(ana, "Bloquer", false)
	assert(not m:GetAttribute("Chute") and not m:GetAttribute("Protege") and not m:GetAttribute("Gele"), "elle ne se relève pas")
	-- Elle frappe et blesse comme un autre robot.
	local avant = m.PrimaryPart.CFrame.LookVector -- face à face : dans son dos, le coup irait sur sa vitre
	chasseur.PrimaryPart.CFrame = CFrame.new(m.PrimaryPart.Position + avant * 8)
	local vie = chasseur:GetAttribute("Corps")
	serveur.envoyer(ana, "Frapper", math.atan2(-avant.X, -avant.Z), Combat.site("Corps", 8))
	serveur.avancer(0.6)
	assert(chasseur:GetAttribute("Corps") < vie, "la carcasse ne frappe pas")
	-- Deux coups lourds suffisent presque : bien plus fragile qu'un robot neuf. Détruite, elle explose, et Ana est à pied.
	CombatService.user(m, Combat.Carcasse.Tete - 1)
	assert(not m:GetAttribute("Detruit"))
	if tour % 2 == 0 then
		CombatService.user(m, 5)
	else
		CombatService.frapper(chasseur, math.atan2(avant.X, avant.Z), Combat.site("Tete", 8))
		serveur.avancer(0.3)
	end
	assert(m:GetAttribute("Detruit") and ana:GetAttribute("APied"), "la carcasse tient toujours")
	assert(chasseur:GetAttribute("Eliminations") == 1, `série de {chasseur:GetAttribute("Eliminations")} : une carcasse compte`)
	assert(ana:GetAttribute("Chasseur") == (if tour % 2 == 0 then nil else "Chasseur"))
	serveur.avancer(1.2)
	assert(#objets("Epave") == 0, "l'épave de la carcasse est encore là")
	sain("carcasse")
end
print("carcasse : OK")

-- Une épave sans presque plus de pattes reprend celles qui traînent autour, telles quelles.
do
	chasser()
	MembreService.vider(carte)
	local r = aPied()
	local place = r.Position * Vector3.new(1, 0, 1) + Vector3.new(0, 4, 0)
	local rouge = Modifs.ecrire({ Coque = "Rouge", Blindage = "Leger" })
	MembreService.creer("Epave", nil, place, Vector3.zero, { Pattes = "90000000", Outils = Modifs.Pinces, Equipement = tenue, Robot = "Un autre" })
	MembreService.creer("Patte", "D", place + Vector3.new(4, 0, 0), Vector3.zero, { Outil = "Foreuse", Equipement = rouge })
	serveur.avancer(3)
	ana.Character:PivotTo(CFrame.new(place + Vector3.new(2, 0, 2)))
	local m = monter()
	assert(m:GetAttribute("Carcasse"), "elle ne monte pas")
	local reprises, foreuses = 0, 0
	for i = 1, 8 do
		reprises += if m:GetAttribute(`Patte{i}`) == rouge then 1 else 0
		foreuses += if Modifs.outil(m:GetAttribute("Outils"), i) == "Foreuse" then 1 else 0
	end
	assert(reprises == 1 and foreuses == 1 and #objets("Patte") == 0, `{reprises} pattes rouges, {foreuses} foreuses`)
	assert(Equilibre.etat(m:GetAttribute("Pattes")).Restantes == Combat.Carcasse.Pattes)
	-- Remise à neuf, elle retrouve ses pattes à elle.
	CombatService.reparer(m)
	assert(m:GetAttribute("Pattes") == "99999999")
	for i = 1, 8 do
		assert(m:GetAttribute(`Patte{i}`) == nil)
	end
	sain("pattes reprises")
end
print("carcasse, pattes reprises : OK")
