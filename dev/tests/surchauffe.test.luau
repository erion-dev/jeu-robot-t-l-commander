--[[
	Surchauffe : enchaîner les attaques sans s'arrêter bloque les coups et le laser un court moment, rien d'autre. Se battre normalement ne
	surchauffe jamais. Vrai serveur (lib/serveur) ; la jauge à l'écran est vérifiée dans interface.test.
	  lune run dev/tests/surchauffe.test.luau
]]

local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
serveur.garder("Arene")
serveur.lancer()
local S, R = "src/server/Services/", "src/shared/Robots/"
local CombatService, RobotService = serveur.charger(S .. "CombatService.luau"), serveur.charger(S .. "RobotService.luau")
local MembreService = serveur.charger(S .. "MembreService.luau")
local Combat, Modifs, Armes = serveur.charger(R .. "Combat.luau"), serveur.charger(R .. "Modifs.luau"), serveur.charger(R .. "Armes.luau")
local X = Combat.Surchauffe
local carte = serveur.charger("src/shared/Cartes/Liste.luau").Cartes.Arene
local PAS = 0.05
serveur.avancer(0.5)

local gestes = 0
serveur.annonce = function(nom)
	if nom == "GesteVu" then
		gestes += 1
	end
end
local n = 0
local function robot(): any
	n += 1
	local m = RobotService.fabriquer(`R{n}`, `R{n}`, 0, CFrame.new(carte.Centre + Vector3.new(0, 4, 0)))
	CombatService.inscrire(m, nil, function() end)
	RobotService.placer(m)
	serveur.avancer(Combat.Protection + 0.3)
	gestes = 0
	return m
end
-- Frappe dès que c'est permis pendant `duree` secondes ; s'arrête dès qu'il surchauffe si `arret`. Renvoie les coups partis et le temps passé.
local function marteler(m: any, duree: number, arret: boolean?): (number, number)
	local depart, temps = gestes, 0
	while temps < duree and not (arret and m:GetAttribute("Surchauffe")) do
		CombatService.frapper(m, 0, 0)
		serveur.avancer(PAS)
		temps += PAS
	end
	return gestes - depart, temps
end
local function refroidir(m: any): number
	local temps = 0
	while m:GetAttribute("Surchauffe") and temps < 9 do
		serveur.avancer(PAS)
		temps += PAS
	end
	return temps
end

-- Marteler sans s'arrêter : une dizaine de coups, puis environ deux secondes sans attaquer.
do
	local m = robot()
	local coups, temps = marteler(m, 20, true)
	assert(coups == 10 and temps > 6, `surchauffe après {coups} coups, {temps} s`)
	CombatService.frapper(m, 0, 0)
	CombatService.chauffer(m, "Rafale")
	serveur.avancer(0.2)
	assert(gestes == 10 and m:GetAttribute("Canon") == "Pret", "il attaque en surchauffe")
	-- Tout le reste marche.
	CombatService.bloquer(m, true)
	serveur.avancer(0.2)
	assert(m:GetAttribute("Bloque"), "il ne peut plus bloquer")
	CombatService.bloquer(m, false)
	CombatService.tendre(m, true)
	serveur.avancer(0.1)
	assert(m:GetAttribute("Tend"), "il ne peut plus saisir")
	CombatService.tendre(m, false)
	assert(not m:GetAttribute("Chute") and not m:GetAttribute("Etourdi") and CombatService.allure(m) == 1, "il est ralenti")
	local froid = 0.5 + refroidir(m)
	assert(froid > 1.5 and froid < 2.6, `{froid} s sans attaquer`)
	assert(marteler(m, 0.1) == 1, "il ne refrappe pas une fois refroidi")
	print(`surchauffe : après {coups} coups en {math.round(temps * 10) / 10} s, {math.round(froid * 10) / 10} s sans attaquer`)
	-- Même celui qui martèle sans jamais regarder sa jauge attaque la plupart du temps.
	local total = marteler(m, 30)
	local sans = math.floor(30 / Combat.RechargeCoup)
	print(`trente secondes à marteler : {total} coups, {sans} sans surchauffe`)
	assert(total > sans * 0.6 and total < sans * 0.95)
end

-- Se battre normalement : une série de trois, une seconde pour bouger ou bloquer, un laser dès qu'il est prêt. Jamais de surchauffe.
do
	local m = robot()
	local haut = 0
	for tour = 1, 12 do
		if tour % 3 == 1 then
			CombatService.chauffer(m, if tour % 2 == 0 then "Rafale" else "Continu")
		end
		assert(marteler(m, 1.45) == 3)
		haut = math.max(haut, m:GetAttribute("Chaleur") or 0)
		serveur.avancer(Combat.RechargeCoup + 0.95)
		assert(not m:GetAttribute("Surchauffe"), `série {tour} : surchauffe en se battant normalement`)
	end
	print(`séries de trois et lasers : {haut} % au plus chaud`)
	-- Un laser puis deux séries d'affilée passent aussi.
	m = robot()
	CombatService.chauffer(m, "Rafale")
	assert(marteler(m, 4) == 6 and not m:GetAttribute("Surchauffe"), `un laser et deux séries : {m:GetAttribute("Chaleur")} %`)
end

-- Un laser qui fait surchauffer va au bout. Un robot remis à neuf repart froid.
do
	local m = robot()
	marteler(m, 5.5)
	assert(not m:GetAttribute("Surchauffe") and m:GetAttribute("Chaleur") > 100 - X.Laser)
	CombatService.chauffer(m, "Rafale")
	assert(m:GetAttribute("Surchauffe") and m:GetAttribute("Canon") == "Chauffe", "le laser ne part pas")
	serveur.avancer(Combat.Chauffe + 0.05)
	local tirs = 0
	serveur.annonce = function(nom)
		tirs += if nom == "ImpactVu" then 1 else 0
	end
	local d = Vector3.new(0, -1, -0.2).Unit
	for i = 1, 30 do
		CombatService.tirer(m, Combat.tourelle(m.PrimaryPart.Position) + d * Combat.LongueurBouche, d, i)
		serveur.avancer(PAS)
	end
	assert(tirs == Modifs.canon(Modifs.lire(nil)).Coups, `{tirs} tirs sont partis`)
	CombatService.reparer(m)
	assert(not m:GetAttribute("Surchauffe") and not m:GetAttribute("Chaleur"), "remis à neuf, il est encore chaud")
end

-- Les armes et outils lents ne surchauffent jamais : ce ne sont pas eux qui spamment.
for _, nom in { "Marteau", "Hache", "Epee" } do
	local m = robot()
	MembreService.donner(MembreService.creer(nom, nil, m.PrimaryPart.Position, Vector3.zero), m)
	serveur.avancer(0.1)
	local _, temps = marteler(m, 12, true)
	print(`{nom} : {if temps >= 12 then "ne surchauffe pas" else `surchauffe après {math.round(temps)} s`}`)
	assert((temps >= 12) == (Armes.Liste[nom].Recharge > X.Pause + 0.15), nom)
end
assert(#serveur.erreurs == 0, table.concat(serveur.erreurs, "\n"))
print("surchauffe : OK")
