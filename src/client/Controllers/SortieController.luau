--!strict
-- Notre robot est détruit : nous voilà à pied dans l'arène. Ici : l'éjection, celui qui doit nous tuer pour qu'on ait un robot neuf (ou le
-- temps qu'il reste, s'il n'y a plus personne), l'épave où remonter, et la pince qui nous tient (se débattre), nous lance et nous fait rouler
-- par terre. Et le contour du pilote qu'on doit tuer. Le serveur décide de tout (PiloteService) ; notre écran donne
-- seulement sa vitesse à notre corps, parce qu'il en est le maître. Les autres voient les mêmes effets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Pilote = require(ReplicatedStorage.Shared.Robots.Pilote)
local DecorController = require(script.Parent.DecorController)
local EffetsController = require(script.Parent.EffetsController)
local Habillage = require(script.Parent.Habillage)
local MembreController = require(script.Parent.MembreController)
local PartieController = require(script.Parent.PartieController)
local PosteController = require(script.Parent.PosteController)
local PreferencesController = require(script.Parent.PreferencesController)
local SonController = require(script.Parent.SonController)
local VisionController = require(script.Parent.VisionController)

local SortieController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local ROULE = 2.2 -- secondes au plus avant de se relever
local MONTE = Combat.Carcasse.Portee - 0.5 -- un peu moins que le serveur : quand le bouton est là, ça marche
local VUE = 60 -- on entoure l'épave la plus proche jusqu'à cette distance

local joueur = Players.LocalPlayer
local panneau: ImageLabel
local taille: UIScale
local titre: TextLabel
local sous: TextLabel
local jauge: Habillage.Jauge
local bouton: Habillage.Bouton
local boutonMonter: Habillage.Bouton
local proie: Highlight -- celui qu'on doit tuer
local efforts, dernier = 0, 0
local chute = 0 -- numéro de la dernière chute : une nouvelle annule la fin de l'ancienne

local function racineDe(j: Player): (BasePart?, Humanoid?)
	local p = j.Character
	if not p then
		return nil, nil
	end
	return p:FindFirstChild("HumanoidRootPart") :: BasePart?, p:FindFirstChildOfClass("Humanoid")
end

function SortieController.tenu(): boolean
	return joueur:GetAttribute("Captif") ~= nil
end

function SortieController.aPied(): boolean
	return joueur:GetAttribute("APied") == true
end

-- L'épave la plus proche. Vrai : on peut y monter d'ici.
function SortieController.epave(): (Instance?, boolean)
	local racine = racineDe(joueur)
	if not racine or not SortieController.aPied() or SortieController.tenu() or joueur:GetAttribute("Mort") or PreferencesController.bloque() then
		return nil, false
	end
	local fiche, loin = MembreController.epave(racine.Position)
	return if loin < VUE then fiche else nil, loin < MONTE
end

-- Aux commandes de cette épave.
function SortieController.monter()
	local _, monte = SortieController.epave()
	local evenement = ReplicatedStorage:FindFirstChild("Carcasse") :: RemoteEvent?
	if monte and evenement then
		evenement:FireServer()
	end
end

-- Un appui pour se dégager. Faux si rien ne nous tient.
function SortieController.debattre(): boolean
	if not SortieController.tenu() then
		return false
	end
	local maintenant = os.clock()
	local evenement = ReplicatedStorage:FindFirstChild("Debattre") :: RemoteEvent?
	if evenement and maintenant - dernier >= Pilote.Prise.Cadence and not PreferencesController.bloque() then
		dernier = maintenant
		efforts += 1
		evenement:FireServer()
	end
	return true
end

-- Notre corps part à cette vitesse, dès que le serveur nous l'a rendu. `roule` : comme une poupée, jusqu'au sol. `reste` : il ne se relève pas.
local function partir(place: Vector3, vitesse: Vector3, roule: boolean, reste: boolean?)
	chute += 1
	local moi = chute
	local debut = os.clock()
	local racine, h = racineDe(joueur)
	while racine and racine.Anchored and os.clock() - debut < 1 do
		task.wait()
	end
	if not (racine and h) or racine.Anchored or moi ~= chute then
		return
	end
	racine.CFrame = racine.CFrame.Rotation + place
	racine.AssemblyLinearVelocity = vitesse
	if not roule then
		return
	end
	h.PlatformStand = true
	local axe = vitesse:Cross(Vector3.yAxis)
	racine.AssemblyAngularVelocity = if axe.Magnitude > 1 then axe.Unit * -7 else Vector3.zero
	if reste then
		return
	end
	task.delay(0.35, function()
		while moi == chute and os.clock() - debut < ROULE and racine.Parent and not racine.Anchored and racine.AssemblyLinearVelocity.Magnitude > 9 do
			task.wait(0.05)
		end
		if moi == chute then
			h.PlatformStand = false
		end
	end)
end

local function voir(action: string, j: Player, modele: Model?, place: Vector3, vitesse: Vector3)
	local racine = racineDe(j)
	if not racine or j:GetAttribute("Carte") ~= DecorController.carte().Nom then
		return
	end
	local moi = j == joueur
	if action == "Sort" then
		EffetsController.doubleSaut(place)
		SonController.jouer("Dash", racine, 1.25, 0.7)
		if moi then
			partir(place, vitesse, false)
		end
	elseif action == "Prend" then
		SonController.jouer("Ferraille", racine, 1.2, 0.6)
		if moi then
			efforts = 0
			chute += 1
			local _, h = racineDe(joueur)
			if h then
				h.PlatformStand = false
			end
			VisionController.troubler(0.25)
		end
	elseif action == "Lance" then
		local fort = vitesse.Magnitude > 45
		PosteController.lancer(j)
		SonController.jouer(if fort then "Fauche" else "Geste", racine)
		if fort then
			EffetsController.elan(place, vitesse.Unit)
		end
		if moi then
			partir(place, vitesse, fort)
		end
	elseif action == "Meurt" then
		EffetsController.impact(place, false)
		SonController.jouer("Fauche", racine, 0.9)
		if moi then
			VisionController.troubler(0.6)
			partir(place, vitesse, true, true)
		end
	end
end

-- Le pilote le plus proche que notre robot doit tuer.
local function victime(): Model?
	local camera = workspace.CurrentCamera
	local choix: Model?, record = nil, math.huge
	for _, j in Players:GetPlayers() do
		local racine = racineDe(j)
		if racine and camera and j:GetAttribute("Chasseur") == `Robot_{joueur.UserId}` and not j:GetAttribute("Mort") then
			local loin = (racine.Position - camera.CFrame.Position).Magnitude
			if loin < record then
				choix, record = j.Character, loin
			end
		end
	end
	return choix
end

-- Ce que dit le panneau : grande ligne, petite ligne, jauge et sa couleur. nil : rien à dire.
local function annoncer(): (string?, string?, number, Color3)
	if SortieController.tenu() then
		return "Dégage-toi !", nil, efforts / Pilote.Prise.Efforts, C.Accent
	elseif not SortieController.aPied() or joueur:GetAttribute("Mort") then
		return nil, nil, 0, C.Bleu
	end
	local maintenant = workspace:GetServerTimeNow()
	local retour, delai = joueur:GetAttribute("Revient") :: number?, joueur:GetAttribute("Delai") :: number?
	if retour then
		local reste = math.max(retour - maintenant, 0)
		return if reste > 0 then `Robot neuf dans {math.ceil(reste)}` else "Robot neuf", nil, 1 - reste / Pilote.Retour, C.Bleu
	elseif delai then
		-- Une seule vie : il reste les épaves, tant que ça se joue.
		local fiche = PartieController.fiche()
		if not fiche or fiche:GetAttribute("Etat") ~= "Jeu" then
			return nil, nil, 0, C.Bleu
		end
		local reste = math.max(delai - maintenant, 0)
		return `Trouve une carcasse : {math.ceil(reste)}`, nil, reste / Pilote.Limite, C.Accent
	end
	local dossier = workspace:FindFirstChild("Robots")
	local chasseur = if dossier then dossier:FindFirstChild((joueur:GetAttribute("Chasseur") or "") :: string) else nil
	if not chasseur then
		return nil, nil, 0, C.Bleu
	end
	return `{chasseur:GetAttribute("Titre") or "Un robot"} te cherche`, "Robot neuf s'il te tue", 0, C.Bleu
end

local function rafraichir()
	local cible = victime()
	proie.Enabled, proie.Adornee = cible ~= nil, cible
	local grand, petit, part, couleur = annoncer()
	local montre = grand ~= nil and not PreferencesController.bloque()
	panneau.Visible = montre
	local tactile = PreferencesController.appareil() == "Tactile"
	bouton.Objet.Visible = montre and SortieController.tenu() and tactile
	boutonMonter.Objet.Visible = tactile and select(2, SortieController.epave())
	if not (montre or boutonMonter.Objet.Visible) then
		return
	end
	local camera = workspace.CurrentCamera
	local ecran = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local k, milieu = Habillage.doigt(ecran, PreferencesController.valeurs().BoutonsTactiles)
	taille.Scale = if tactile then 0.85 else Habillage.grand(ecran)
	panneau.Position = if tactile then UDim2.new(0, milieu, 1, -6) else UDim2.new(0.5, 0, 1, -10)
	for _, b in { bouton, boutonMonter } do
		b.Objet.Size = UDim2.fromOffset(110 * k, 110 * k)
		b.Objet.Position = UDim2.new(1, -90 * k, 1, -170 * k)
		b.Texte.TextSize = math.max(17 * k, 12)
	end
	titre.Text, sous.Text = grand or "", petit or ""
	sous.Visible, jauge.Fond.Visible = petit ~= nil, petit == nil
	Habillage.remplir(jauge, part, couleur)
end

local function interface()
	local gui = Habillage.ecran("Sortie")
	panneau = Habillage.plaque(gui, "Plaque", UDim2.new(0.5, 0, 1, -10), UDim2.fromOffset(270, 58))
	panneau.Name = "Retour"
	panneau.AnchorPoint = Vector2.new(0.5, 1)
	panneau.Visible = false
	taille = Instance.new("UIScale")
	taille.Parent = panneau
	titre = Habillage.centrer(Habillage.texte(panneau, "", 21, P.Titre, UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 24)))
	sous = Habillage.centrer(Habillage.texte(panneau, "", 16, P.Gras, UDim2.fromOffset(14, 32), UDim2.new(1, -28, 0, 18), C.Accent))
	jauge = Habillage.jauge(panneau, UDim2.fromOffset(18, 36), UDim.new(1, -36), 9)
	bouton = Habillage.tactile(gui, "Debattre", "Coup", "DÉGAGE-TOI", C.Accent)
	bouton.Objet.AnchorPoint = Vector2.new(0.5, 0.5)
	bouton.Objet.Visible = false
	bouton.Objet.Activated:Connect(function()
		SortieController.debattre()
	end)
	boutonMonter = Habillage.tactile(gui, "Monter", "Remettre", "PILOTER", C.Accent)
	boutonMonter.Objet.AnchorPoint = Vector2.new(0.5, 0.5)
	boutonMonter.Objet.Visible = false
	boutonMonter.Objet.Activated:Connect(SortieController.monter)
	gui.Parent = joueur:WaitForChild("PlayerGui")
	proie = Instance.new("Highlight")
	proie.Name = "Proie"
	proie.FillColor, proie.OutlineColor = C.Accent, C.Accent
	proie.FillTransparency = 0.8
	proie.Enabled = false
	proie.Parent = workspace
end

function SortieController.demarrer()
	interface()
	-- Plus à pied : son corps se redresse, où qu'il en soit.
	joueur:GetAttributeChangedSignal("APied"):Connect(function()
		local _, h = racineDe(joueur)
		if not SortieController.aPied() and h then
			chute += 1
			h.PlatformStand = false
		end
	end)
	task.spawn(function()
		local evenement = ReplicatedStorage:WaitForChild("PiloteVu") :: RemoteEvent
		evenement.OnClientEvent:Connect(voir)
	end)
	RunService:BindToRenderStep("Sortie", Enum.RenderPriority.Camera.Value + 3, rafraichir)
end

return SortieController
