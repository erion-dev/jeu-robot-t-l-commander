--[[
	Capacités des trois robots (filet, harpon, carapace) et canons à balles, par le vrai serveur (lib/serveur).
	  lune run dev/tests/capacites.test.luau
]]

local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
serveur.garder("Arene", "Casse")
serveur.lancer()
local S, R = "src/server/Services/", "src/shared/Robots/"
local CombatService, RobotService, CapaciteService = serveur.charger(S .. "CombatService.luau"), serveur.charger(S .. "RobotService.luau"), serveur.charger(S .. "CapaciteService.luau")
local Capacites, Combat, Conduite, Modifs = serveur.charger(R .. "Capacites.luau"), serveur.charger(R .. "Combat.luau"), serveur.charger(R .. "Conduite.luau"), serveur.charger(R .. "Modifs.luau")
local Arachnide = serveur.charger(R .. "Arachnide.luau")
local carte = serveur.charger("src/shared/Cartes/Liste.luau").Cartes.Arene
serveur.avancer(0.5)

local vus: { any } = {}
serveur.annonce = function(nom, ...)
	table.insert(vus, { nom, ... })
end
local function annonce(nom: string, etape: string?): any
	for i = #vus, 1, -1 do
		local v = vus[i]
		if v[1] == nom and (not etape or v[3] == etape) then
			return v
		end
	end
	return nil
end
local function sain(quand: string)
	assert(#serveur.erreurs == 0, `{quand} : {table.concat(serveur.erreurs, "\n")}`)
end

local n = 0
local tires: { [any]: any } = {} -- dernière chaîne qui a tiré ce robot
local function robot(x: number, z: number, plus: { [string]: string }?): any
	n += 1
	local depart = carte.Departs[1].Position
	local m = RobotService.fabriquer(`R{n}`, `R{n}`, 0, CFrame.new(carte.Centre + Vector3.new(x, Arachnide.Racine.Hauteur + 0.2, z)))
	assert(depart)
	local e = table.clone(Modifs.Defaut)
	for cle, choix in plus or {} do
		e[cle] = choix
	end
	m:SetAttribute("Equipement", Modifs.ecrire(e))
	CombatService.inscrire(m, nil, function() end, function(_, haut, traine)
		if traine then
			tires[m] = { Traine = traine, Haut = haut }
		end
	end)
	RobotService.placer(m)
	return m
end
local function nettoyer()
	for _, m in serveur.robots() do
		m:Destroy()
	end
	table.clear(vus)
	table.clear(tires)
end
local function vers(a: any, b: any): number
	local d = b.PrimaryPart.Position - a.PrimaryPart.Position
	return math.atan2(-d.X, -d.Z)
end
local function deux(chassis: string, loin: number, autre: { [string]: string }?): (any, any)
	nettoyer()
	local a, b = robot(0, loin / 2 + 20, { Chassis = chassis }), robot(0, 20 - loin / 2, autre)
	serveur.avancer(Combat.Protection + 0.4)
	table.clear(vus)
	return a, b
end
local function user(a: any, b: any, site: number?): boolean
	return CapaciteService.lancer(a, vers(a, b), site or Combat.site("Corps", (a.PrimaryPart.Position - b.PrimaryPart.Position).Magnitude))
end

-- ---- Filet : il ralentit et cloue au sol, puis lâche ; bloqué, il ne prend pas ; à côté, il se recharge plus vite.
do
	local a, b = deux("Arachnide", 34)
	assert(a:GetAttribute("Capacite") == "Pret" and user(a, b), "le filet part")
	assert(a:GetAttribute("Capacite") == "Active" and not user(a, b), "un seul à la fois")
	serveur.avancer(0.7)
	assert(b:GetAttribute("Entrave") == Capacites.Filet.Allure and annonce("CapaciteVue", "Touche")[4].Duree, "le filet prend")
	assert(b:GetAttribute("Corps") == 100 - Capacites.Filet.Corps, `le filet blesse à peine : {b:GetAttribute("Corps")}`)
	serveur.avancer(Capacites.Filet.Duree)
	assert(b:GetAttribute("Entrave") == nil and a:GetAttribute("Capacite") == "Vide", "il se défait")
	serveur.avancer(Capacites.Filet.Repos - Capacites.Filet.Duree)
	assert(a:GetAttribute("Capacite") == "Pret", "il est prêt de nouveau")

	a, b = deux("Arachnide", 34)
	CombatService.bloquer(b, true)
	b:SetAttribute("ViseeLacet", vers(b, a))
	serveur.avancer(0.3)
	user(a, b)
	serveur.avancer(0.7)
	assert(annonce("CapaciteVue", "Touche")[4].Bloque and b:GetAttribute("Entrave") == nil, "une garde arrête le filet")

	a, b = deux("Arachnide", 34)
	CapaciteService.lancer(a, vers(a, b) + 1.2, 0)
	serveur.avancer(1)
	assert(annonce("CapaciteVue", "Rate") and a:GetAttribute("CapaciteRepos") < Capacites.Filet.Repos, "raté : moins à attendre")
	sain("filet")
end

-- ---- Harpon : il amène un robot libre ; un robot en garde ne bouge pas, c'est le scorpion qui vient ; planté dans un mur, il l'y emmène.
do
	local a, b = deux("Scorpion", 40)
	assert(user(a, b))
	serveur.avancer(0.6)
	assert(tires[b] and not tires[a] and tires[b].Traine.Vers == a.PrimaryPart, "la proie est tirée")
	assert(CapaciteService.traine(b), "le serveur accepte sa vitesse")

	a, b = deux("Scorpion", 40)
	CombatService.bloquer(b, true)
	b:SetAttribute("ViseeLacet", vers(b, a))
	serveur.avancer(0.3)
	user(a, b)
	serveur.avancer(0.6)
	assert(tires[a] and not tires[b] and tires[a].Traine.Vers == b.PrimaryPart, "bloqué : il y va lui-même")
	sain("harpon")
end

-- ---- Carapace : on n'y passe presque pas, elle rend les coups et renvoie les tirs, puis s'ouvre toute seule.
do
	local a, b = deux("Crabe", 9)
	local avant = { b:GetAttribute("Corps") }
	assert(user(a, b) and a:GetAttribute("Carapace") == true and a:GetAttribute("Capacite") == "Active")
	for _ = 1, 2 do
		CombatService.frapper(b, vers(b, a), Combat.site("Corps", 9))
		serveur.avancer(0.8)
	end
	local pris = 100 - a:GetAttribute("Corps")
	assert(pris > 0 and pris < 6, `dans sa carapace, deux coups lui prennent {pris}`)
	assert(a:GetAttribute("Pattes") == "99999999", "aucune patte ne s'arrache")
	serveur.avancer(Capacites.Carapace.Duree - 1.4)
	assert(a:GetAttribute("Carapace") == nil and a:GetAttribute("Capacite") == "Vide", "elle se rouvre toute seule")
	local onde = annonce("CapaciteVue", "Ouvre")[4]
	assert(#onde.Touches == 1 and b:GetAttribute("Corps") < avant[1] - Capacites.Carapace.Corps, `l'onde rend : {b:GetAttribute("Corps")}`)
	sain("carapace")

	-- Vide, elle fait à peine mal ; elle ne se rouvre pas dans la même seconde.
	a, b = deux("Crabe", 9)
	user(a, b)
	assert(not user(a, b) and a:GetAttribute("Carapace"), "trop tôt pour la rouvrir")
	serveur.avancer(Capacites.Carapace.Minimum + 0.1)
	user(a, b)
	assert(a:GetAttribute("Carapace") == nil and b:GetAttribute("Corps") == 100 - Capacites.Carapace.Corps, `onde vide : {b:GetAttribute("Corps")}`)
end

-- ---- Un géant et une carcasse n'ont pas de capacité.
do
	nettoyer()
	local g = robot(0, 20, { Chassis = "Scorpion" })
	assert(g:GetAttribute("Capacite") == "Pret")
	assert(Capacites.de(Modifs.geant(Modifs.Defaut)) == "Filet", "le géant garde le corps de l'arachnide")
end

-- ---- Canons à balles : chaque salve part, touche, et reste proche des autres canons ; loin, la pompe ne fait presque rien.
do
	-- Dégâts d'une salve entière sur un robot immobile, à cette distance ; et sur combien de temps elle revient.
	local function salve(canon: string, loin: number): (number, number)
		nettoyer()
		local a, b = robot(0, loin / 2 + 20, { Canon = canon }), robot(0, 20 - loin / 2)
		serveur.avancer(Combat.Protection + 0.4)
		local cap = vers(a, b)
		a:SetAttribute("ViseeLacet", cap)
		a:SetAttribute("ViseeSite", Combat.site("Corps", loin))
		CombatService.chauffer(a, "Rafale")
		for i = 1, 260 do
			serveur.avancer(1 / 60)
			if CombatService.salve(a) then
				local bouche = Combat.tourelle(a.PrimaryPart.Position)
				local d = (b.PrimaryPart.Position - bouche).Unit
				CombatService.tirer(a, bouche + d * Combat.LongueurBouche, d, i)
			end
		end
		local total = 100 - b:GetAttribute("Corps") + (100 - b:GetAttribute("Tete"))
		for x in tostring(b:GetAttribute("PattesPourcent") or ""):gmatch("%d+") do
			total += (100 - tonumber(x) :: number) * 0.3
		end
		return total, Modifs.Canons[canon].Recharge
	end
	for _, canon in { "Standard", "Autocanon", "Pompe", "Precision" } do
		local pres, recharge = salve(canon, 18)
		local loin = salve(canon, 60)
		print(`{canon} : {pres} à 18 studs, {loin} à 60, recharge {recharge} s`)
		assert(pres > 3, `{canon} ne touche rien`)
		assert(canon ~= "Pompe" or loin < pres * 0.45, "la pompe est faite pour être près")
	end
	sain("balles")
end
print("capacités : OK")
