--!strict
-- Notre robot est détruit : nous voilà à pied dans l'arène. Ici : l'éjection, le temps avant le robot suivant, et la pince qui nous
-- tient (se débattre), nous lance et nous fait rouler par terre. Le serveur décide de tout (PiloteService) ; notre écran donne
-- seulement sa vitesse à notre corps, parce qu'il en est le maître. Les autres voient les mêmes effets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Pilote = require(ReplicatedStorage.Shared.Robots.Pilote)
local DecorController = require(script.Parent.DecorController)
local EffetsController = require(script.Parent.EffetsController)
local Habillage = require(script.Parent.Habillage)
local PosteController = require(script.Parent.PosteController)
local PreferencesController = require(script.Parent.PreferencesController)
local SonController = require(script.Parent.SonController)
local VisionController = require(script.Parent.VisionController)

local SortieController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local ROULE = 2.2 -- secondes au plus avant de se relever

local joueur = Players.LocalPlayer
local panneau: ImageLabel
local taille: UIScale
local titre: TextLabel
local jauge: Habillage.Jauge
local bouton: Habillage.Bouton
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

-- Notre corps part à cette vitesse, dès que le serveur nous l'a rendu. `roule` : comme une poupée, jusqu'au sol.
local function partir(place: Vector3, vitesse: Vector3, roule: boolean)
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
	end
end

local function rafraichir()
	local tenu, retour = SortieController.tenu(), joueur:GetAttribute("Revient") :: number?
	local montre = SortieController.aPied() and (tenu or retour ~= nil) and not PreferencesController.bloque()
	panneau.Visible = montre
	local tactile = PreferencesController.appareil() == "Tactile"
	bouton.Objet.Visible = montre and tenu and tactile
	if not montre then
		return
	end
	local camera = workspace.CurrentCamera
	local ecran = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local k, milieu = Habillage.doigt(ecran, PreferencesController.valeurs().BoutonsTactiles)
	taille.Scale = if tactile then 0.85 else Habillage.grand(ecran)
	panneau.Position = if tactile then UDim2.new(0, milieu, 1, -6) else UDim2.new(0.5, 0, 1, -10)
	bouton.Objet.Size = UDim2.fromOffset(110 * k, 110 * k)
	bouton.Objet.Position = UDim2.new(1, -90 * k, 1, -170 * k)
	bouton.Texte.TextSize = math.max(17 * k, 12)
	if tenu then
		titre.Text = "Dégage-toi !"
		Habillage.remplir(jauge, efforts / Pilote.Prise.Efforts, C.Accent)
	elseif retour then
		local reste = math.max(retour - workspace:GetServerTimeNow(), 0)
		titre.Text = if reste > 0 then `Robot neuf dans {math.ceil(reste)}` else "Robot neuf"
		Habillage.remplir(jauge, 1 - reste / Pilote.Retour, C.Bleu)
	end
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
	jauge = Habillage.jauge(panneau, UDim2.fromOffset(18, 36), UDim.new(1, -36), 9)
	bouton = Habillage.tactile(gui, "Debattre", "Coup", "DÉGAGE-TOI", C.Accent)
	bouton.Objet.AnchorPoint = Vector2.new(0.5, 0.5)
	bouton.Objet.Visible = false
	bouton.Objet.Activated:Connect(function()
		SortieController.debattre()
	end)
	gui.Parent = joueur:WaitForChild("PlayerGui")
end

function SortieController.demarrer()
	interface()
	task.spawn(function()
		local evenement = ReplicatedStorage:WaitForChild("PiloteVu") :: RemoteEvent
		evenement.OnClientEvent:Connect(voir)
	end)
	RunService:BindToRenderStep("Sortie", Enum.RenderPriority.Camera.Value + 3, rafraichir)
end

return SortieController
