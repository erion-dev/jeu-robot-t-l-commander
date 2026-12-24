--[[
	Un joueur à pied qui tombe : ses rotules plient comme un vrai corps (Poupee), et le vrai ChuteController fabrique la poupée, cache le vrai
	personnage, le fait suivre, le relève, laisse un mort par terre et verse son sang (Sang). La physique est imitée : tout tombe droit.
	  lune run dev/tests/chute.test.luau
]]

local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Avatar = require("./lib/avatar")
local ecran = require("./lib/ecran")
local load = require("./lib/load")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local V = Vector3.new
local rien = function() end

-- ---- Les rotules
local Posture, Poupee, Pilote = load("src/shared/Film/Posture.luau"), load("src/shared/Film/Poupee.luau"), load("src/shared/Robots/Pilote.luau")
local gabarit = Posture.gabarit(Avatar.liens(1), 0.15)
-- Angle et torsion, en degrés, de cette rotule quand les pièces sont là.
local function angle(r: any, porteur: any, porte: any): number
	local a, b = porteur * r.Dans, porte * r.Ici
	return math.deg(math.acos(math.clamp(a.XVector:Dot(b.XVector), -1, 1)))
end
local function rotule(g: any, nom: string): any
	for _, r in Poupee.rotules(g) do
		if r.Nom == nom then
			return r
		end
	end
	error(nom)
end
do
	assert(#Poupee.rotules(gabarit) == 14 and #Poupee.rotules(Posture.R6) == 5)
	-- Un membre tourné de `degres` autour de X (positif : son bout part devant) depuis sa pose droite : la rotule le permet-elle ?
	local function permis(nom: string, degres: number, cote: number?): boolean
		local r, l = rotule(gabarit, nom), gabarit.Liens[nom]
		local porte = CFrame.new(l.Dans) * CFrame.Angles(math.rad(degres), 0, 0) * CFrame.Angles(0, 0, math.rad(cote or 0)) * CFrame.new(-l.Ici)
		return angle(r, CFrame.identity, porte) <= r.Cone + 0.01
	end
	for _, cote in { "Left", "Right" } do
		local dehors = if cote == "Left" then -1 else 1
		for _, x in { { "UpperLeg", -20, 75 }, { "LowerLeg", -110, 0 }, { "LowerArm", 0, 110 }, { "UpperArm", -20, 90 }, { "Foot", -20, 20 }, { "Hand", -30, 30 } } do
			assert(permis(cote .. x[1], x[2]) and permis(cote .. x[1], x[3]), `{cote}{x[1]} devrait plier de {x[2]} à {x[3]}`)
		end
		assert(not permis(cote .. "LowerLeg", 15) and not permis(cote .. "LowerArm", -15), "un genou ou un coude plie à l'envers")
		assert(not permis(cote .. "UpperLeg", -60) and not permis(cote .. "Foot", 60))
		assert(permis(cote .. "UpperArm", 0, 120 * dehors) and not permis(cote .. "UpperArm", 0, -60 * dehors), "le bras se lève de côté, il ne traverse pas le corps")
	end
	assert(permis("Head", 30) and not permis("Head", 80) and permis("UpperTorso", -35) and not permis("UpperTorso", 45))
	-- Les poses d'où il part : debout, et pendu dans une pince.
	local poses = Posture.articuler(gabarit, CFrame.identity, Pilote.pendre(false, V(0, 0, 0), 1.3, 0.55))
	local pire, qui = 0, ""
	for _, r in Poupee.rotules(gabarit) do
		local trop = angle(r, poses[r.Porteur], poses[r.Nom]) - r.Cone
		if trop > pire then
			pire, qui = trop, r.Nom
		end
	end
	assert(pire < 25, `pendu : {qui} dépasse de {pire} degrés`)
	-- Il culbute vers l'avant de son trajet : la tête part plus vite que les pieds.
	local haut, bas = Poupee.elan(V(0, 5, 30), V(0, 2, 0)), Poupee.elan(V(0, 5, 30), V(0, -2, 0))
	assert(haut.Z > 34 and bas.Z < 26 and Poupee.elan(V(0, 20, 0), V(1, 1, 1)) == V(0, 20, 0))
end

-- ---- Le vrai code, sur un faux écran
local C = "src/client/Controllers/"
local sons: { [string]: number } = {}
local releves = 0
local battements: { (number) -> () } = {}
local espace = ecran.creer("Folder", { Name = "Workspace", CurrentCamera = ecran.creer("Camera"), Raycast = function(_, de, vers)
	if vers.Y < 0 and de.Y >= 0 and de.Y + vers.Y < 0 then
		return { Position = V(de.X, 0, de.Z), Normal = V(0, 1, 0) }
	end
	return nil
end })
ecran.creer("Folder", { Name = "Arene" }).Parent = espace
local robots = ecran.creer("Folder", { Name = "Robots" })
robots.Parent = espace
local moi = ecran.creer("Folder", { Name = "Moi", UserId = 1, Character = false })
local lui = ecran.creer("Folder", { Name = "Lui", UserId = 2, Character = false })
local salle = ecran.creer("Folder")
moi.Parent, lui.Parent = salle, salle
local rendu: any = nil
ecran.services = {
	Workspace = espace, Players = { LocalPlayer = moi, GetPlayers = function() return { moi, lui } end },
	RunService = { Heartbeat = { Connect = function(_, faire) table.insert(battements, faire) end }, BindToRenderStep = function(_, _, _, faire) rendu = faire end },
	TweenService = { Create = function(_, o, _, buts)
		return { Play = function()
			for cle, x in buts do
				o[cle] = x
			end
		end }
	end },
	UserInputService = { TouchEnabled = false, MouseEnabled = true },
}
ecran.horloge = 100
local carte = { Nom = "Arene", Centre = V(0, 0, 0) }
local sang = true
ecran.modules[C .. "DecorController.luau"] = { carte = function() return carte end }
ecran.modules[C .. "EffetsController.luau"] = { doubleSaut = rien }
ecran.modules[C .. "SonController.luau"] = { jouer = function(nom) sons[nom] = (sons[nom] or 0) + 1 end }
ecran.modules[C .. "PosteController.luau"] = { relever = function(_, poses) releves += 1; assert(poses.Head and poses.LowerTorso and poses.LeftFoot) end }
ecran.modules[C .. "PreferencesController.luau"] = { valeurs = function() return { Sang = sang } end }
local Rien = { mesurer = function(p) return if p:FindFirstChild("LowerTorso") then gabarit else nil end }
ecran.modules[C .. "Telecommande.luau"] = Rien
local Chute = ecran.charger(C .. "ChuteController.luau")
ecran.charger(C .. "Sang.luau").demarrer()
Chute.demarrer()
local corps, taches = espace:FindFirstChild("Chutes"), espace:FindFirstChild("Sang")

local function arriver(j: any, x: number): any
	local p = Avatar.personnage(ecran, CFrame.new(x, 3, 0))
	p.Parent = espace
	j.Character = p
	for cle, v in { Carte = "Arene", APied = true } do
		j:SetAttribute(cle, v)
	end
	for _, cle in { "Captif", "Mort" } do
		j:SetAttribute(cle, nil)
	end
	return p
end
local DT = 1 / 30
-- Chaque morceau non ancré tombe droit et s'arrête au sol.
local function images(secondes: number, chaque: (() -> ())?)
	for n = 1, math.round(secondes / DT) do
		ecran.horloge += DT
		for _, m in corps:GetChildren() do
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and not p.Anchored then
					local v = p.AssemblyLinearVelocity
					local y = p.CFrame.Position.Y
					v = if y <= 0.6 and v.Y <= 0 then v * V(0.6, 0, 0.6) else v - V(0, 196 * DT, 0)
					p.AssemblyLinearVelocity = v
					p.CFrame += V(v.X, math.max(v.Y, (0.5 - y) / DT), v.Z) * DT
				end
			end
		end
		for _, faire in battements do
			faire(DT)
		end
		rendu(DT)
		if chaque then
			chaque()
		end
		if n % 10 == 0 then
			task.wait()
		end
	end
end
local function voile(p: any): number
	return p:FindFirstChild("Head").LocalTransparencyModifier
end

-- Éjecté : la poupée prend sa place, puis il se relève où elle s'est arrêtée.
for _, j in { moi, lui } do
	local p = arriver(j, 0)
	local racine, tete = p:FindFirstChild("HumanoidRootPart"), p:FindFirstChild("Head").CFrame.Position
	racine.Anchored = false
	assert(Chute.tomber(j, V(0, 4, 0), V(0, 50, 15), false) and Chute.tombe(j))
	local m = corps:GetChildren()[1]
	assert(#ecran.tous(m, "BallSocketConstraint") == 14 and m:FindFirstChild("HumanoidRootPart") == nil and m:FindFirstChild("Chapeau"), "la poupée n'est pas entière")
	assert((m:FindFirstChild("Head").CFrame.Position - tete).Magnitude < 0.01, "elle ne part pas du corps qu'on voyait")
	for _, r in ecran.tous(m, "BallSocketConstraint") do
		assert(r.Attachment0.Parent.Parent == m and r.Attachment1.Parent.Parent == m and r.Attachment0.Parent ~= r.Attachment1.Parent)
	end
	assert(voile(p) == 1 and p:FindFirstChild("Head"):FindFirstChild("face").LocalTransparencyModifier == 1 and racine.CollisionGroup == "Fantomes")
	local avant = releves
	images(0.8, function()
		assert(voile(p) == 1 and #corps:GetChildren() == 1)
		if j == moi then
			local t = m:FindFirstChild("LowerTorso").CFrame.Position
			local r = racine.CFrame.Position
			assert(p:FindFirstChild("Humanoid").PlatformStand and (V(t.X, 0, t.Z) - V(r.X, 0, r.Z)).Magnitude < 0.01 and r.Y >= t.Y - 0.01, "son vrai corps ne suit pas")
		end
	end)
	images(3)
	assert(releves == avant + 1 and #corps:GetChildren() == 0 and voile(p) == 0 and not Chute.tombe(j), "il ne se relève pas")
	assert(racine.CollisionGroup == "Default" and not p:FindFirstChild("Humanoid").PlatformStand)
	assert(sons.Tombe, "on ne l'entend pas tomber")
	assert(j ~= moi or math.abs(racine.CFrame.Position.Y - 3) < 0.3, `relevé à {racine.CFrame.Position.Y}`)
	table.clear(sons)
end

-- Attrapé en plein vol : plus de poupée. Une place trop loin de son corps : la poupée part de là.
do
	local p = arriver(lui, 0)
	Chute.tomber(lui, V(0, 4, 0), V(0, 50, 15), false)
	images(0.2)
	lui:SetAttribute("Captif", "Robot_1")
	images(0.1)
	assert(#corps:GetChildren() == 0 and voile(p) == 0)
	lui:SetAttribute("Captif", nil)
	Chute.tomber(lui, V(40, 4, 0), V(0, 10, 0), false)
	assert(math.abs(corps:GetChildren()[1]:FindFirstChild("LowerTorso").CFrame.Position.X - 40) < 0.1)
	Chute.arreter(lui)
	assert(#corps:GetChildren() == 0 and voile(p) == 0)
	-- Un personnage inconnu : pas de poupée, et rien ne casse.
	lui.Character = ecran.creer("Model")
	assert(not Chute.tomber(lui, nil, V(0, 0, 0), true))
	-- Tombé tout seul de très haut.
	p = arriver(lui, 0)
	p:FindFirstChild("HumanoidRootPart").AssemblyLinearVelocity = V(0, -90, 0)
	images(0.1)
	assert(Chute.tombe(lui), "tomber de haut ne fait rien")
	p:FindFirstChild("HumanoidRootPart").AssemblyLinearVelocity = V(0, 0, 0)
	Chute.arreter(lui)
end

-- Tué : du sang, une flaque, et son corps reste par terre alors qu'il est déjà reparti dans un robot neuf.
for _, avecSang in { true, false } do
	sang = avecSang
	images(14)
	task.wait(1.7) -- les vieilles taches finissent de s'effacer
	assert(#corps:GetChildren() == 0 and #taches:GetChildren() == 0)
	local p = arriver(moi, 0)
	moi:SetAttribute("Mort", true)
	assert(Chute.tomber(moi, V(0, 3, 0), V(26, 30, 0), true))
	local plus = 0
	images(3.4, function()
		plus = math.max(plus, #taches:GetChildren())
		assert(voile(p) == 1 and #corps:GetChildren() == 1, "il se relève alors qu'il est mort")
	end)
	local disques, large = 0, 0
	for _, x in taches:GetChildren() do
		if x.Shape == roblox.Enum.PartType.Cylinder then
			disques += 1
			large = math.max(large, x.Size.Y)
		end
	end
	if avecSang then
		assert(plus > 20 and plus < 210 and disques > 15 and large > 3, `sang : {plus} morceaux, {disques} taches, flaque de {large}`)
		print(`sang : {plus} morceaux au plus, {disques} taches, flaque de {large} studs`)
	else
		assert(plus == 0, "le réglage n'enlève pas le sang")
	end
	moi:SetAttribute("APied", nil)
	moi:SetAttribute("Mort", nil)
	images(0.2)
	assert(voile(p) == 0 and #corps:GetChildren() == 1 and not Chute.tombe(moi) and not p:FindFirstChild("Humanoid").PlatformStand, "son corps devrait rester là")
	-- Un robot qui marche dedans le pousse.
	local robot, racine = ecran.creer("Model"), ecran.creer("Part")
	racine.Parent, robot.PrimaryPart, robot.Parent = robot, racine, robots
	local m = corps:GetChildren()[1]
	local t = m:FindFirstChild("LowerTorso")
	local la = t.CFrame.Position
	racine.CFrame = CFrame.new(la + V(-6, 4, 0))
	images(0.6, function()
		racine.CFrame += V(0.4, 0, 0)
	end)
	assert(t.CFrame.Position.X > la.X + 1, "un robot traverse le corps sans le bousculer")
	robot.Parent = nil
	images(6)
	task.wait(1.1)
	assert(#corps:GetChildren() == 0, "son corps ne disparaît jamais")
end
images(12)
task.wait(1.7)
assert(#taches:GetChildren() == 0, "les taches ne disparaissent jamais")
print("chute : OK")
