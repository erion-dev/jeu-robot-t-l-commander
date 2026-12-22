--!strict
-- Commandes et affichage du combat. Frapper avec les pinces : clic gauche, gâchette droite ou bouton
-- (maintenir pour enchaîner). Tirer, plus rare : clic droit, gâchette gauche ou bouton. Arracher une
-- patte de près : F, X (manette) ou bouton. Le serveur décide de tout le reste.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Robots = ReplicatedStorage.Shared.Robots
local Arachnide = require(Robots.Arachnide)
local Combat = require(Robots.Combat)
local Equilibre = require(Robots.Equilibre)
local AnimationController = require(script.Parent.AnimationController)
local PilotageController = require(script.Parent.PilotageController)
local EffetsController = require(script.Parent.EffetsController)
local ViseeController = require(script.Parent.ViseeController)

local CombatController = {}

local FOND = Color3.fromRGB(24, 27, 33)
local VERT = Color3.fromRGB(92, 214, 130)
local ORANGE = Arachnide.Couleurs.Accent
local ROUGE = Color3.fromRGB(235, 70, 60)
local BLEU = Color3.fromRGB(90, 170, 255)

local joueur = Players.LocalPlayer
local appuis: { [any]: boolean } = {} -- ce qui maintient les coups (clic, gâchette, doigt)
local prochainCoup, serie, dernierCoup = 0, 0, 0
local veutArracher, demandeArrache = false, 0
local prochainTir, prochainArrache, numero = 0, 0, 0
local toucheJusqua, messageJusqua = 0, 0

local panneau: Frame
local barreVie: Frame
local barreEquilibre: Frame
local texteAide: TextLabel
local message: TextLabel
local points: { Frame } = {}
local boutonTir: TextButton
local boutonCoup: TextButton
local boutonArrache: TextButton

local function arrondir(objet: GuiObject, rayon: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = rayon
	c.Parent = objet
end

local function dire(texte: string, duree: number)
	message.Text = texte
	message.Visible = true
	messageJusqua = os.clock() + duree
end

local function tirer()
	local modele, canon = ViseeController.tir()
	local maintenant = os.clock()
	if not (modele and canon) or maintenant < prochainTir or modele:GetAttribute("Detruit") then
		return
	end
	prochainTir = maintenant + Combat.Recharge
	numero += 1
	local direction = canon.LookVector
	local origine = canon * Vector3.new(0, 0, -Arachnide.LongueurCanon)
	EffetsController.tir(`{modele.Name}/{numero}`, origine, direction, modele)
	AnimationController.reculer(modele)
	local evenement = ReplicatedStorage:FindFirstChild("Tirer") :: RemoteEvent?
	if evenement then
		evenement:FireServer(origine, direction, numero)
	end
end

-- Le geste part tout de suite sur notre écran ; le serveur dit s'il touche.
local function frapper()
	local modele = ViseeController.tir()
	local camera = workspace.CurrentCamera
	local maintenant = os.clock()
	if not (modele and camera) or maintenant < prochainCoup or modele:GetAttribute("Chute") or modele:GetAttribute("Prise") then
		return
	end
	prochainCoup = maintenant + Combat.RechargeCoup
	serie = if maintenant - dernierCoup <= Combat.SerieMax then serie % 3 + 1 else 1
	dernierCoup = maintenant
	local regard = camera.CFrame.LookVector
	local lacet = math.atan2(-regard.X, -regard.Z)
	local _, cap = (modele.PrimaryPart :: BasePart).CFrame:ToOrientation()
	local absentes = Equilibre.etat(modele:GetAttribute("Pattes") :: string?).Absentes
	AnimationController.coup(modele, Combat.bras(Equilibre.Pieds, absentes, lacet - cap, serie % 2 == 0), lacet)
	local evenement = ReplicatedStorage:FindFirstChild("Frapper") :: RemoteEvent?
	if evenement then
		evenement:FireServer(lacet)
	end
end

local function arracher()
	local modele = ViseeController.tir()
	if modele and os.clock() >= prochainArrache and os.clock() >= demandeArrache then
		demandeArrache = os.clock() + 0.25
		local evenement = ReplicatedStorage:FindFirstChild("Arracher") :: RemoteEvent?
		if evenement then
			evenement:FireServer()
		end
	end
end

-- Robot ennemi le plus proche à portée de pinces, et la patte qui serait saisie.
local function aPortee(modele: Model): (Model?, number?)
	local moi = modele.PrimaryPart
	local robots = workspace:FindFirstChild("Robots")
	if not (moi and robots) then
		return nil, nil
	end
	local cible: Model?, record = nil, Combat.PorteeArracher
	for _, autre in robots:GetChildren() do
		local r = (autre :: Model).PrimaryPart
		if autre ~= modele and r and not autre:GetAttribute("Detruit") and not autre:GetAttribute("Protege") then
			local d = (r.Position - moi.Position).Magnitude
			if d <= record then
				cible, record = autre :: Model, d
			end
		end
	end
	if not cible then
		return nil, nil
	end
	local absentes = Equilibre.etat(cible:GetAttribute("Pattes") :: string?).Absentes
	local patte = Equilibre.plusProche((cible.PrimaryPart :: BasePart).CFrame, absentes, moi.Position)
	return cible, patte
end

local function couleurVie(part: number): Color3
	return if part > 0.6 then VERT elseif part > 0.3 then ORANGE else ROUGE
end

local function rafraichir(dt: number)
	EffetsController.avancer(dt)
	local maintenant = os.clock()
	local modele = ViseeController.tir()
	if message.Visible and maintenant > messageJusqua then
		message.Visible = false
	end
	panneau.Visible = modele ~= nil
	local tactile = UserInputService.TouchEnabled and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	boutonTir.Visible = modele ~= nil and tactile
	boutonCoup.Visible = modele ~= nil and tactile
	boutonArrache.Visible = modele ~= nil and tactile
	if not modele then
		AnimationController.designer(nil, nil)
		veutArracher = false
		table.clear(appuis)
		return
	end
	if next(appuis) then
		frapper()
	end
	local charge = 1 - (prochainTir - maintenant) / Combat.Recharge
	boutonTir.BackgroundTransparency = if charge >= 1 then 0.1 else 0.65
	ViseeController.etat(charge, maintenant < toucheJusqua)

	local vie = ((modele:GetAttribute("Vie") or Combat.Vie) :: number) / Combat.Vie
	local equilibre = ((modele:GetAttribute("Equilibre") or 100) :: number) / 100
	barreVie.Size = UDim2.fromScale(math.clamp(vie, 0, 1), 1)
	barreVie.BackgroundColor3 = couleurVie(vie)
	barreEquilibre.Size = UDim2.fromScale(math.clamp(equilibre, 0, 1), 1)
	barreEquilibre.BackgroundColor3 = if equilibre > 0.35 then BLEU else ROUGE
	local pattes = (modele:GetAttribute("Pattes") or "99999999") :: string
	for i, point in points do
		local n = tonumber(pattes:sub(i, i)) or 9
		point.BackgroundColor3 = if n == 0 then Color3.fromRGB(70, 74, 82) else couleurVie(n / 9)
		point.BackgroundTransparency = if n == 0 then 0.5 else 0
	end

	local cible, patteVisee = aPortee(modele)
	local pret = cible ~= nil and maintenant >= prochainArrache and Equilibre.etat(pattes).Debout
	AnimationController.designer(if pret then cible else nil, if pret then patteVisee else nil)
	-- Touche gardée enfoncée : la pince part dès qu'une patte est à portée.
	if veutArracher and pret then
		arracher()
	end
	boutonArrache.BackgroundTransparency = if pret then 0.1 else 0.65
	local manette = UserInputService:GetLastInputType().Name:match("^Gamepad") ~= nil
	if modele:GetAttribute("Prise") then
		texteAide.Text = "Pinces accrochées !"
	elseif modele:GetAttribute("Chute") then
		texteAide.Text = "Équilibre perdu !"
	elseif not Equilibre.etat(pattes).Debout then
		texteAide.Text = "Trop de pattes perdues : tu rampes"
	elseif pret then
		texteAide.Text = if tactile then "Arrache-lui une patte !" elseif manette then "X : arracher une patte" else "F : arracher une patte"
	else
		texteAide.Text = if tactile then "" elseif manette then "RT : frapper · LT : tirer" else "Clic gauche : coup · droit : tir"
	end
end

local function interface()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Combat"
	gui.ResetOnSpawn = false

	panneau = Instance.new("Frame")
	panneau.Name = "Etat"
	panneau.AnchorPoint = Vector2.new(0.5, 1)
	panneau.Position = UDim2.new(0.5, 0, 1, -10)
	panneau.Size = UDim2.fromOffset(270, 74)
	panneau.BackgroundColor3 = FOND
	panneau.BackgroundTransparency = 0.25
	panneau.Visible = false
	panneau.Parent = gui
	arrondir(panneau, UDim.new(0, 12))

	local function barre(nom: string, y: number): Frame
		local titre = Instance.new("TextLabel")
		titre.BackgroundTransparency = 1
		titre.Position = UDim2.fromOffset(74, y)
		titre.Size = UDim2.fromOffset(66, 14)
		titre.Font = Enum.Font.GothamBold
		titre.TextSize = 12
		titre.TextColor3 = Color3.new(1, 1, 1)
		titre.TextXAlignment = Enum.TextXAlignment.Left
		titre.Text = nom
		titre.Parent = panneau
		local fond = Instance.new("Frame")
		fond.Position = UDim2.fromOffset(142, y)
		fond.Size = UDim2.fromOffset(116, 14)
		fond.BackgroundColor3 = Color3.fromRGB(55, 60, 70)
		fond.BorderSizePixel = 0
		fond.Parent = panneau
		arrondir(fond, UDim.new(0, 5))
		local plein = Instance.new("Frame")
		plein.Size = UDim2.fromScale(1, 1)
		plein.BorderSizePixel = 0
		plein.Parent = fond
		arrondir(plein, UDim.new(0, 5))
		return plein
	end
	barreVie = barre("Vie", 10)
	barreEquilibre = barre("Équilibre", 30)

	-- Schéma du robot vu de dessus : un point par patte.
	local corps = Instance.new("Frame")
	corps.AnchorPoint = Vector2.new(0.5, 0.5)
	corps.Position = UDim2.fromOffset(37, 37)
	corps.Size = UDim2.fromOffset(18, 18)
	corps.BackgroundColor3 = Color3.fromRGB(215, 218, 224)
	corps.Parent = panneau
	arrondir(corps, UDim.new(1, 0))
	for i in Arachnide.Pattes do
		local pied = Equilibre.pied(i)
		local point = Instance.new("Frame")
		point.AnchorPoint = Vector2.new(0.5, 0.5)
		point.Position = UDim2.fromOffset(37 + pied.X * 4.4, 37 + pied.Z * 4.4)
		point.Size = UDim2.fromOffset(10, 10)
		point.BorderSizePixel = 0
		point.Parent = panneau
		arrondir(point, UDim.new(1, 0))
		points[i] = point
	end

	local function texte(taille: number): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextSize = taille
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeTransparency = 0.6
		return t
	end
	texteAide = texte(12)
	texteAide.Position = UDim2.fromOffset(74, 50)
	texteAide.Size = UDim2.fromOffset(188, 16)
	texteAide.TextXAlignment = Enum.TextXAlignment.Left
	texteAide.TextScaled = false
	texteAide.Parent = panneau
	message = texte(24)
	message.AnchorPoint = Vector2.new(0.5, 0)
	message.Position = UDim2.new(0.5, 0, 0.2, 0)
	message.Size = UDim2.new(0.9, 0, 0, 34)
	message.Visible = false
	message.Parent = gui

	local function bouton(nom: string, libelle: string, taille: number, x: number, y: number): TextButton
		local b = Instance.new("TextButton")
		b.Name = nom
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(1, x, 1, y)
		b.Size = UDim2.fromOffset(taille, taille)
		b.BackgroundColor3 = ORANGE
		b.BackgroundTransparency = 0.15
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 14
		b.Text = libelle
		b.Visible = false
		b.Selectable = false
		b.Parent = gui
		arrondir(b, UDim.new(1, 0))
		return b
	end
	boutonCoup = bouton("Coup", "COUP", 92, -75, -150)
	boutonArrache = bouton("Arracher", "ARRACHER", 78, -170, -95)
	boutonTir = bouton("Tir", "TIR", 66, -165, -190)
	boutonTir.Activated:Connect(tirer)
	boutonCoup.InputBegan:Connect(function(entree)
		if entree.UserInputType == Enum.UserInputType.Touch then
			appuis[entree] = true
		end
	end)
	UserInputService.InputEnded:Connect(function(entree)
		appuis[entree] = nil
	end)
	boutonArrache.Activated:Connect(arracher)
	gui.Parent = joueur:WaitForChild("PlayerGui")
end

-- Nom et vie au-dessus des autres robots.
local function etiquette(modele: Model)
	local racine = modele:WaitForChild("Racine", 30) :: BasePart?
	if not racine or modele:GetAttribute("Pilote") == joueur.UserId then
		return
	end
	local panneauVie = Instance.new("BillboardGui")
	panneauVie.Name = "Etiquette"
	panneauVie.Size = UDim2.fromOffset(120, 32)
	panneauVie.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
	panneauVie.AlwaysOnTop = true
	panneauVie.MaxDistance = 160
	local titre = Instance.new("TextLabel")
	titre.BackgroundTransparency = 1
	titre.Size = UDim2.new(1, 0, 0, 18)
	titre.Font = Enum.Font.GothamBold
	titre.TextSize = 14
	titre.TextColor3 = Color3.new(1, 1, 1)
	titre.TextStrokeTransparency = 0.5
	titre.Text = (modele:GetAttribute("Titre") or modele.Name) :: string
	titre.Parent = panneauVie
	local fond = Instance.new("Frame")
	fond.Position = UDim2.fromOffset(10, 20)
	fond.Size = UDim2.new(1, -20, 0, 8)
	fond.BackgroundColor3 = FOND
	fond.BorderSizePixel = 0
	fond.Parent = panneauVie
	arrondir(fond, UDim.new(0, 4))
	local plein = Instance.new("Frame")
	plein.BorderSizePixel = 0
	plein.Parent = fond
	arrondir(plein, UDim.new(0, 4))
	local function vie()
		local part = ((modele:GetAttribute("Vie") or Combat.Vie) :: number) / Combat.Vie
		plein.Size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
		plein.BackgroundColor3 = couleurVie(part)
		panneauVie.Enabled = part > 0
	end
	vie()
	modele:GetAttributeChangedSignal("Vie"):Connect(vie)
	panneauVie.Parent = racine
end

local function ecouter()
	local function evenement(nom: string): RemoteEvent
		return ReplicatedStorage:WaitForChild(nom) :: RemoteEvent
	end
	evenement("TirVu").OnClientEvent:Connect(function(modele: Model?, n: number, origine: Vector3, direction: Vector3)
		if modele then
			EffetsController.tir(`{modele.Name}/{n}`, origine, direction, modele)
			AnimationController.reculer(modele)
		end
	end)
	evenement("ImpactVu").OnClientEvent:Connect(function(modele: Model?, n: number, position: Vector3, _, cible: Model?, arrachee: boolean)
		local aMontrer = if modele then EffetsController.finir(`{modele.Name}/{n}`) else true
		if aMontrer or arrachee then
			EffetsController.impact(position, arrachee)
		end
		if modele and cible and modele:GetAttribute("Pilote") == joueur.UserId then
			toucheJusqua = os.clock() + 0.25
			if arrachee then
				dire("Patte arrachée !", 1.5)
			end
		end
	end)
	evenement("CoupVu").OnClientEvent:Connect(function(modele: Model?, bras: number?, lacet: number, cible: Model?, position: Vector3, poussee: Vector3, lourd: boolean, arrachee: boolean)
		local mien = modele ~= nil and modele:GetAttribute("Pilote") == joueur.UserId
		if modele and not mien then
			AnimationController.coup(modele, bras, lacet)
		end
		if not cible then
			return
		end
		-- La pince met un instant à arriver.
		task.delay(if mien then 0 else Combat.DureeCoup * 0.35, function()
			EffetsController.impact(position + Vector3.new(0, 2.5, 0), arrachee or lourd)
		end)
		if mien then
			toucheJusqua = os.clock() + 0.25
			if arrachee then
				dire("Patte arrachée !", 1.5)
			elseif lourd then
				dire("Coup lourd !", 0.8)
			end
		end
		if cible:GetAttribute("Pilote") == joueur.UserId then
			PilotageController.pousser(poussee)
		end
	end)
	evenement("PriseVue").OnClientEvent:Connect(function(modele: Model?, bras: number?, cible: Model?, patte: number, elan: Vector3)
		if not (modele and cible) then
			return
		end
		AnimationController.saisir(modele, bras, cible, patte)
		if modele:GetAttribute("Pilote") == joueur.UserId then
			prochainArrache = os.clock() + Combat.RechargeArracher
			PilotageController.pousser(elan)
		elseif cible:GetAttribute("Pilote") == joueur.UserId then
			dire("Il te tient une patte : éloigne-toi !", Combat.DureePrise)
		end
	end)
	evenement("ArracheVu").OnClientEvent:Connect(function(modele: Model?, cible: Model?, position: Vector3, reussi: boolean)
		if modele and cible then
			AnimationController.relacher(modele, cible, reussi)
		end
		if reussi then
			EffetsController.impact(position + Vector3.new(0, 2.5, 0), true)
		end
		if modele and modele:GetAttribute("Pilote") == joueur.UserId then
			dire(if reussi then "Patte arrachée !" else "Prise perdue", 1.5)
		elseif cible and cible:GetAttribute("Pilote") == joueur.UserId then
			dire(if reussi then "On t'a arraché une patte !" else "Tu t'es dégagé !", 1.5)
		end
	end)
end

function CombatController.demarrer()
	interface()
	local function feu(nom: string)
		return function(_: string, etat: Enum.UserInputState)
			if not ViseeController.tir() then
				appuis[nom] = nil
				return Enum.ContextActionResult.Pass
			end
			appuis[nom] = if etat == Enum.UserInputState.Begin then true else nil
			return Enum.ContextActionResult.Pass
		end
	end
	ContextActionService:BindAction("FrapperSouris", feu("souris"), false, Enum.UserInputType.MouseButton1)
	ContextActionService:BindAction("FrapperManette", feu("manette"), false, Enum.KeyCode.ButtonR2)
	ContextActionService:BindAction("Tirer", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			tirer()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2)
	ContextActionService:BindAction("ArracherPatte", function(_, etat)
		veutArracher = etat == Enum.UserInputState.Begin
		if veutArracher and ViseeController.tir() then
			if os.clock() < prochainArrache then
				dire("Pinces pas encore prêtes", 0.7)
			elseif not aPortee(ViseeController.tir() :: Model) then
				dire("Approche-toi et garde la touche enfoncée", 1)
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonX)

	task.spawn(ecouter)
	task.spawn(function()
		local robots = workspace:WaitForChild("Robots")
		local function suivre(modele: Instance)
			task.spawn(etiquette, modele :: Model)
			modele:GetAttributeChangedSignal("Detruit"):Connect(function()
				if modele:GetAttribute("Pilote") == joueur.UserId then
					dire("Robot détruit ! Un nouveau arrive...", Combat.Retour)
				else
					dire(`{modele:GetAttribute("Titre")} est détruit !`, 2.5)
				end
			end)
		end
		robots.ChildAdded:Connect(suivre)
		for _, modele in robots:GetChildren() do
			suivre(modele)
		end
	end)
	RunService:BindToRenderStep("Combat", Enum.RenderPriority.Camera.Value + 2, rafraichir)
end

return CombatController
