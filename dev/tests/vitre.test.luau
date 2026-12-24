--[[
	La vitre autour du pilote : on peut la viser, elle se fend puis éclate ; brisée, le pilote est à découvert. Un coup de ce côté le tue dans
	son siège, une pince l'en sort ; le robot reste là, vide, avec toutes ses pattes. Un robot IA n'a pas de vitre.
	  lune run dev/tests/vitre.test.luau
]]

local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
serveur.garder("Arene", "Casse")
serveur.lancer()
local S, R = "src/server/Services/", "src/shared/Robots/"
local CombatService, RobotService = serveur.charger(S .. "CombatService.luau"), serveur.charger(S .. "RobotService.luau")
local MembreService, CarteService = serveur.charger(S .. "MembreService.luau"), serveur.charger(S .. "CarteService.luau")
local Combat, Pilote = serveur.charger(R .. "Combat.luau"), serveur.charger(R .. "Pilote.luau")
local Liste = serveur.charger("src/shared/Cartes/Liste.luau")
local carte = Liste.Cartes.Arene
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
local function sain(quand: string)
	assert(#serveur.erreurs == 0, `{quand} : {table.concat(serveur.erreurs, "\n")}`)
end
local function epave(): any
	for _, f in serveur.monde:FindFirstChild("Membres"):GetChildren() do
		if f:GetAttribute("Genre") == "Epave" and not f:GetAttribute("Casse") then
			return f
		end
	end
	return nil
end

-- Un robot neuf pour Ana, et un adversaire à `loin` studs de ce côté : 1 dans son dos, -1 devant, 0 à sa droite.
local function face(cote: number, loin: number): (any, any)
	MembreService.vider(carte)
	for _, m in serveur.robots() do
		if m ~= sien() then
			m:Destroy()
		end
	end
	RobotService.refaire(ana)
	serveur.avancer(0.1)
	local m = sien()
	local cf = m.PrimaryPart.CFrame
	local vers = if cote == 0 then cf.RightVector else -cf.LookVector * cote
	local a = RobotService.fabriquer("Agresseur", "Agresseur", 0, CFrame.new(cf.Position + vers * loin))
	CombatService.inscrire(a, nil, function() end)
	RobotService.placer(a)
	serveur.avancer(Combat.Protection + 0.4)
	table.clear(vus)
	return m, a
end
local function lacet(a: any, m: any): number
	local d = m.PrimaryPart.Position - a.PrimaryPart.Position
	return math.atan2(-d.X, -d.Z)
end
local function coup(a: any, m: any, zone: string, loin: number)
	CombatService.frapper(a, lacet(a, m), Combat.site(zone, loin))
	serveur.avancer(0.85)
end
local function briser(a: any, m: any, loin: number)
	for n = 1, 9 do
		if m:GetAttribute("Vitre") == 0 then
			return
		end
		coup(a, m, "Vitre", loin)
	end
	error(`la vitre tient toujours : {m:GetAttribute("Vitre")} %`)
end

-- Un robot IA n'a pas de pilote.
do
	local m, a = face(1, 8)
	assert(m:GetAttribute("Vitre") == 100 and a:GetAttribute("Vitre") == nil and not a:FindFirstChild("ZoneVitre"))
	local z, p = m:FindFirstChild("ZoneVitre"), m:FindFirstChild("ZonePilote")
	assert(z.CanQuery and not p.CanQuery, "zones de la vitre neuve")
	-- Il regarde la tête d'Ana dans son dos : c'est la vitre qui prend. De face, c'est bien la tête.
	coup(a, m, "Tete", 8)
	assert(m:GetAttribute("Vitre") < 100 and m:GetAttribute("Tete") == 100, "dans son dos")
	m, a = face(-1, 8)
	coup(a, m, "Tete", 8)
	assert(m:GetAttribute("Vitre") == 100 and m:GetAttribute("Tete") < 100, "de face")
	coup(a, m, "Corps", 8)
	coup(a, m, "Patte", 8)
	assert(m:GetAttribute("Vitre") == 100)
	coup(a, m, "Vitre", 8)
	assert(m:GetAttribute("Vitre") < 100, "de face, en visant très haut")
	sain("visée")
end

-- Elle tient : une série de trois dans le dos ne lui en prend que la moitié, et il en faut huit, sans surchauffer. Deux salves de laser ne suffisent pas, quel que soit le canon.
do
	local m, a = face(1, 8)
	for _ = 1, 3 do
		coup(a, m, "Vitre", 8)
	end
	assert(m:GetAttribute("Vitre") >= 50, `une seule série : il reste {m:GetAttribute("Vitre")} % de la vitre`)
	local coups = 3
	while m:GetAttribute("Vitre") > 0 do
		coup(a, m, "Vitre", 8)
		coups += 1
		assert(not a:GetAttribute("Surchauffe") and coups < 10, `{coups} coups`)
	end
	assert(coups == 8, `{coups} coups pour la briser`)
	for nom, c in serveur.charger(R .. "Modifs.luau").Canons do
		assert(2 * c.Coups * c.Force * Combat.Rafale.Degats.Vitre < Combat.Vitre.Vie, `{nom} : la vitre ne tient pas deux salves`)
	end
	sain("solide")
end

-- Le coup qui brise la vitre ne tue pas le pilote, le suivant oui.
for _, cote in { 1, 0, -1 } do
	local m, a = face(cote, 8)
	briser(a, m, 8)
	assert(not m:GetAttribute("Detruit") and not ana:GetAttribute("APied"), "la vitre brisée l'a déjà tuée")
	assert(not m:FindFirstChild("ZoneVitre").CanQuery and m:FindFirstChild("ZonePilote").CanQuery, "zones de la vitre brisée")
	local tete, pattes = m:GetAttribute("Tete"), m:GetAttribute("Pattes")
	coup(a, m, "Vitre", 8)
	assert(m:GetAttribute("Detruit") and ana:GetAttribute("Mort") and ana:GetAttribute("APied"), `côté {cote} : le pilote à découvert vit encore`)
	assert(tete > 0 and vus.Meurt == 1 and not vus.Sort, "elle meurt dans son siège, sans être éjectée")
	assert(a:GetAttribute("Eliminations") == 1)
	local e = epave()
	assert(e and e:GetAttribute("Pattes") == pattes and e:GetAttribute("Vitre") == 0, "son robot vide n'est pas entier")
	serveur.avancer(Pilote.Mort + 0.5)
	assert(not ana:GetAttribute("APied") and sien() and sien():GetAttribute("Vitre") == 100, "elle n'a pas de robot neuf")
	sain("coup")
end

-- Au laser : une salve entière sur la vitre ne tue jamais, la suivante si.
for _, mode in { "Rafale", "Continu" } do
	local m, a = face(1, 20)
	local salves = 0
	while not m:GetAttribute("Detruit") and salves < 6 do
		salves += 1
		local avant = m:GetAttribute("Vitre")
		CombatService.chauffer(a, mode)
		for i = 1, 60 do
			serveur.avancer(0.05)
			local bouche = Combat.tourelle(a.PrimaryPart.Position)
			local d = (m.PrimaryPart.CFrame * Pilote.Assis - bouche).Unit
			CombatService.tirer(a, bouche + d * Combat.LongueurBouche, d, i)
		end
		assert(not m:GetAttribute("Detruit") or avant == 0, `{mode} : tuée à travers sa vitre`)
		assert(salves > 2 or m:GetAttribute("Vitre") > 0, `{mode} : brisée en {salves} salves`)
		assert(m:GetAttribute("Detruit") or m:GetAttribute("Tete") == 100, `{mode} : la tête prend à la place de la vitre`)
		repeat
			serveur.avancer(0.5)
		until a:GetAttribute("Canon") == "Pret"
	end
	assert(ana:GetAttribute("APied") or vus.Meurt == 1, `{mode} : jamais tuée`)
	print(`{mode} : tuée en {salves} salves dans la vitre`)
	serveur.avancer(4)
	sain(mode)
end

-- La garde protège le pilote à découvert, si elle fait face au coup.
do
	local m, a = face(1, 8)
	briser(a, m, 8)
	m:SetAttribute("ViseeLacet", lacet(m, a))
	serveur.envoyer(ana, "Bloquer", true)
	serveur.avancer(0.2)
	coup(a, m, "Vitre", 8)
	assert(m:GetAttribute("Bloque") and not m:GetAttribute("Detruit"), "sa garde ne la protège pas")
	serveur.envoyer(ana, "Bloquer", false)
	serveur.avancer(0.2)
	-- Percutée par-derrière pendant un élan.
	a.PrimaryPart.CFrame = CFrame.new(m.PrimaryPart.Position + (a.PrimaryPart.Position - m.PrimaryPart.Position).Unit * 9)
	CombatService.elancer(a, (m.PrimaryPart.Position - a.PrimaryPart.Position).Unit)
	serveur.avancer(0.2)
	assert(m:GetAttribute("Detruit") and ana:GetAttribute("Mort"), "un élan dans son dos ne la tue pas")
	sain("garde")
end

-- La pince : la vitre l'arrête. Brisée, elle sort le pilote de son siège, puis elle peut le lancer.
for _, cote in { 1, 0, -1 } do
	serveur.avancer(4)
	local m, a = face(cote, 8)
	a:SetAttribute("ViseeLacet", lacet(a, m))
	briser(a, m, 8)
	serveur.avancer(1)
	local pattes = m:GetAttribute("Pattes")
	CombatService.tendre(a, true)
	serveur.avancer(0.3)
	assert(m:GetAttribute("Detruit") and a:GetAttribute("Captif") == ana.UserId and ana:GetAttribute("Captif") == "Agresseur", `côté {cote} : la pince ne la sort pas`)
	assert(not ana:GetAttribute("Mort") and vus.Prend == 1 and not vus.Sort and not vus.Meurt)
	assert(epave():GetAttribute("Pattes") == pattes)
	CombatService.tendre(a, false)
	serveur.avancer(0.3)
	assert(ana:GetAttribute("Captif"), "lâcher le bouton ne l'ouvre pas")
	CombatService.jeter(a, Vector3.new(0, 10, 40))
	serveur.avancer(0.2)
	assert(not ana:GetAttribute("Captif") and vus.Lance == 1)
	sain("pince")
end

-- Une vitre entière : la pince attrape une patte, pas le pilote.
do
	serveur.avancer(4)
	local m, a = face(1, 8)
	a:SetAttribute("ViseeLacet", lacet(a, m))
	CombatService.tendre(a, true)
	serveur.avancer(0.3)
	assert(not m:GetAttribute("Detruit") and not a:GetAttribute("Captif"), "la vitre n'arrête pas la pince")
	CombatService.tendre(a, false)
end

-- Remonter dans une épave garde sa vitre ; un robot IA détruit n'en avait pas, son poste est neuf.
for _, reste in { 0, 60, 100 } do
	serveur.avancer(4)
	local m, a = face(1, 8)
	MembreService.creer("Epave", nil, m.PrimaryPart.Position + Vector3.new(0, 0, 20), Vector3.zero, { Pattes = "99999999", Robot = "Autre", Vitre = if reste < 100 then reste else nil })
	a:Destroy()
	CombatService.user(m, 500)
	serveur.avancer(2.5)
	ana.Character:PivotTo(CFrame.new(epave() and m.PrimaryPart.Position + Vector3.new(0, 0, 18) or Vector3.zero))
	serveur.envoyer(ana, "Carcasse")
	serveur.avancer(0.2)
	local c = sien()
	assert(c:GetAttribute("Carcasse") and c:GetAttribute("Vitre") == reste, `vitre de la carcasse : {c:GetAttribute("Vitre")}, voulu {reste}`)
	assert(c:FindFirstChild("ZonePilote").CanQuery == (reste == 0))
	CombatService.reparer(c)
	assert(c:GetAttribute("Vitre") == 100)
	sain("carcasse")
end
print("vitre : OK")
