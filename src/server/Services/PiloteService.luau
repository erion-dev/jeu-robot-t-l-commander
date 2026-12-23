--!strict
-- Le pilote sorti de son robot détruit : il est à pied dans l'arène jusqu'au robot suivant, et n'importe quel robot peut l'attraper avec
-- sa pince, le bouger dans tous les sens et le lancer. Rien de tout cela ne le blesse. Les écrans montrent d'après ces attributs :
--   du joueur : APied (il marche dans l'arène), Captif (nom du robot qui le tient), Revient (heure du serveur de son robot neuf) ;
--   du robot : Captif (UserId de celui qu'il tient), CaptifArme (bras en arrière, prêt à lancer).
-- L'événement `PiloteVu` dit ce qui se passe : Sort, Prend, Lance (action, joueur, robot, place, vitesse) ; l'écran du joueur se donne
-- lui-même sa vitesse. `Debattre` : un appui de celui qui est tenu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Pilote = require(ReplicatedStorage.Shared.Robots.Pilote)
local CarteService = require(script.Parent.CarteService)

local PiloteService = {}

local DEBOUT: Murs.Corps = { Rayon = 0.9, Bas = 2.4, Haut = 4.6, Bord = 1 }
local PAS = 0.1

type Sorti = { Porteur: Model?, Depuis: number, Efforts: number, Appui: number, Libre: number }
local sortis: { [Player]: Sorti } = {}
local murs: { [string]: Murs.Murs } = {}
local evenement: RemoteEvent
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include

local function racineDe(joueur: Player): BasePart?
	local personnage = joueur.Character
	return if personnage then personnage:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function tenuPar(modele: Model): (Player?, Sorti?)
	for joueur, s in sortis do
		if s.Porteur == modele then
			return joueur, s
		end
	end
	return nil, nil
end

-- À partir de cette place, il est de nouveau maître de ses mouvements.
local function liberer(joueur: Player, place: CFrame, vitesse: Vector3)
	CarteService.lacher(joueur, place)
	local racine = racineDe(joueur)
	if racine then
		racine.AssemblyLinearVelocity = vitesse
		racine:SetNetworkOwner(joueur)
	end
end

-- Son robot vient d'être détruit : il est éjecté au-dessus. `retour` : secondes avant le suivant ; nil : pas de retour prévu.
function PiloteService.sortir(joueur: Player, robot: CFrame, retour: number?)
	local racine = racineDe(joueur)
	if not racine or sortis[joueur] then
		return
	end
	local _, cap = robot:ToOrientation()
	local place = CFrame.new(robot.Position + Vector3.new(0, Pilote.Sortie.Haut, 0)) * CFrame.Angles(0, cap, 0)
	local vitesse = CFrame.Angles(0, cap, 0) * Pilote.Sortie.Vitesse
	sortis[joueur] = { Porteur = nil, Depuis = 0, Efforts = 0, Appui = 0, Libre = os.clock() + Pilote.Prise.Repit }
	liberer(joueur, place, vitesse)
	joueur:SetAttribute("Revient", if retour then workspace:GetServerTimeNow() + retour else nil)
	joueur:SetAttribute("APied", true)
	evenement:FireAllClients("Sort", joueur, nil, place.Position, vitesse)
end

-- Il ne marche plus dans l'arène, quelle qu'en soit la raison. Rend vrai s'il y marchait.
function PiloteService.oublier(joueur: Player): boolean
	local s = sortis[joueur]
	if not s then
		return false
	end
	sortis[joueur] = nil
	if s.Porteur then
		s.Porteur:SetAttribute("Captif", nil)
		s.Porteur:SetAttribute("CaptifArme", nil)
	end
	joueur:SetAttribute("Captif", nil)
	joueur:SetAttribute("Revient", nil)
	joueur:SetAttribute("APied", nil)
	return true
end

-- Retour dans un robot, ou dans le public.
function PiloteService.rentrer(joueur: Player)
	if PiloteService.oublier(joueur) then
		CarteService.placer(joueur)
	end
end

-- La pince tendue de ce robot se referme sur quelqu'un qui passe devant elle, ami ou ennemi. Vrai si elle tient quelqu'un.
function PiloteService.attraper(modele: Model, centre: Vector3, lacet: number): boolean
	local maintenant = os.clock()
	local choix: Player?, record = nil, math.huge
	for joueur, s in sortis do
		local racine = racineDe(joueur)
		if racine and not s.Porteur and maintenant >= s.Libre and CarteService.carteDe(joueur).Nom == modele:GetAttribute("Carte") then
			local note = Pilote.saisissable(racine.Position - centre, lacet)
			if note and note < record then
				choix, record = joueur, note
			end
		end
	end
	local racine = if choix then racineDe(choix) else nil
	if not (choix and racine) then
		return false
	end
	local s = sortis[choix]
	s.Porteur, s.Depuis, s.Efforts = modele, maintenant, 0
	racine.AssemblyLinearVelocity = Vector3.zero
	racine.Anchored = true
	choix:SetAttribute("Captif", modele.Name)
	modele:SetAttribute("Captif", choix.UserId)
	evenement:FireAllClients("Prend", choix, modele, racine.Position, Vector3.zero)
	return true
end

-- Celui que tient ce robot.
function PiloteService.captif(modele: Model): Player?
	return (tenuPar(modele))
end

function PiloteService.tenu(joueur: Player): boolean
	local s = sortis[joueur]
	return s ~= nil and s.Porteur ~= nil
end

function PiloteService.armer(modele: Model, oui: boolean)
	modele:SetAttribute("CaptifArme", if oui then true else nil)
end

-- La pince s'ouvre. `vitesse` : elle le lance ; nil : elle le laisse tomber.
function PiloteService.lacher(modele: Model, vitesse: Vector3?)
	local joueur, s = tenuPar(modele)
	if not (joueur and s) then
		return
	end
	s.Porteur, s.Libre = nil, os.clock() + Pilote.Prise.Repit
	modele:SetAttribute("Captif", nil)
	modele:SetAttribute("CaptifArme", nil)
	joueur:SetAttribute("Captif", nil)
	local robot = modele.PrimaryPart
	local corps = racineDe(joueur)
	if not corps then
		return
	end
	local carte = CarteService.carteDe(joueur)
	local depart = corps.Position
	if robot then
		-- Devant le robot, sans jamais le poser derrière un mur.
		local vers = if vitesse and vitesse.Magnitude > 1 then vitesse.Unit else robot.CFrame.LookVector * Vector3.new(1, 0, 1)
		local centre = robot.Position + Vector3.new(0, 3, 0)
		local mur = workspace:Spherecast(centre, 1, vers * 5.5, rayon)
		depart = centre + vers * (if mur then math.max(mur.Distance - 0.3, 0) else 5.5)
	end
	local pieds = murs[carte.Nom]:degager(depart - carte.Centre - Vector3.new(0, 3, 0), DEBOUT)
	depart = pieds + carte.Centre + Vector3.new(0, 3, 0)
	local part = vitesse or Vector3.new(0, 14, 0)
	liberer(joueur, CFrame.new(depart) * corps.CFrame.Rotation, part)
	evenement:FireAllClients("Lance", joueur, modele, depart, part)
end

-- Quelqu'un à pied, libre, le plus près de ce point ; nil : personne à cette distance.
function PiloteService.proche(carte: string, moi: Vector3, portee: number): Vector3?
	local choix: Vector3?, record = nil, portee
	for joueur, s in sortis do
		local racine = racineDe(joueur)
		if racine and not s.Porteur and os.clock() >= s.Libre and CarteService.carteDe(joueur).Nom == carte then
			local loin = (racine.Position - moi).Magnitude
			if loin < record then
				choix, record = racine.Position, loin
			end
		end
	end
	return choix
end

local function debattre(joueur: Player)
	local s = sortis[joueur]
	local maintenant = os.clock()
	if not s or not s.Porteur or maintenant - s.Appui < Pilote.Prise.Cadence then
		return
	end
	s.Appui = maintenant
	s.Efforts += 1
	if s.Efforts >= Pilote.Prise.Efforts then
		PiloteService.lacher(s.Porteur, Vector3.new(0, 30, 0))
	end
end

function PiloteService.demarrer()
	evenement = Instance.new("RemoteEvent")
	evenement.Name = "PiloteVu"
	evenement.Parent = ReplicatedStorage
	local effort = Instance.new("RemoteEvent")
	effort.Name = "Debattre"
	effort.OnServerEvent:Connect(debattre)
	effort.Parent = ReplicatedStorage
	rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	for nom, carte in Liste.Cartes do
		murs[nom] = Murs.nouveau(carte)
	end
	for _, joueur in Players:GetPlayers() do
		PiloteService.suivre(joueur)
	end
	Players.PlayerAdded:Connect(PiloteService.suivre)
	Players.PlayerRemoving:Connect(function(joueur)
		PiloteService.oublier(joueur)
	end)
	task.spawn(function()
		while true do
			task.wait(PAS)
			for joueur, s in table.clone(sortis) do
				local modele = s.Porteur
				if modele and (not modele:IsDescendantOf(workspace) or os.clock() - s.Depuis > Pilote.Prise.Duree) then
					PiloteService.lacher(modele)
				elseif not joueur.Character then
					PiloteService.oublier(joueur)
				end
			end
		end
	end)
end

-- Personnage neuf (il a réinitialisé le sien) : CarteService le remet dans le public.
function PiloteService.suivre(joueur: Player)
	joueur.CharacterAdded:Connect(function()
		PiloteService.oublier(joueur)
	end)
end

return PiloteService
