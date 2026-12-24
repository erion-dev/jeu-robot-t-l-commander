--!strict
-- Le pilote sorti de son robot détruit : il est à pied dans l'arène. N'importe quel robot peut l'attraper avec sa pince, le bouger dans tous
-- les sens et le lancer, sans le blesser. Seul celui qui l'a fait sortir (son chasseur) peut le tuer, mais avec n'importe quoi : un coup, un
-- tir, ses pattes s'il lui marche dessus, le mur ou le sol contre lequel il le lance ; alors seulement il a un robot neuf. Il peut aussi remonter dans une épave (RobotService). Quand plus personne ne peut le tuer, son robot neuf vient tout seul.
-- Les écrans montrent d'après ces attributs :
--   du joueur : APied (il marche dans l'arène), Captif (nom du robot qui le tient), Chasseur (nom de celui qui peut le tuer), Mort (tué, il
--   est à terre), Revient (heure du serveur de son robot neuf, s'il vient tout seul), Delai (dans un mode à une vie : après cette heure, il ne
--   peut plus remonter dans une épave), Sienne (heure du serveur où il pourra reprendre sa propre épave) ;
--   du robot : Captif (UserId de celui qu'il tient), CaptifArme (bras en arrière, prêt à lancer).
-- La vitre de son robot brisée, il peut aussi être tué dans son siège, ou en être sorti par une pince (CombatService).
-- L'événement `PiloteVu` dit ce qui se passe : Sort, Prend, Lance, Meurt (action, joueur, robot, place, vitesse) ; l'écran du joueur se donne
-- lui-même sa vitesse. `Debattre` : un appui de celui qui est tenu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Pilote = require(ReplicatedStorage.Shared.Robots.Pilote)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local CarteService = require(script.Parent.CarteService)

local PiloteService = {}

local DEBOUT: Murs.Corps = { Rayon = 0.9, Bas = 2.4, Haut = 4.6, Bord = 1 }
local PAS = 0.1
local VOL = 4 -- secondes en l'air au plus, quand on le lance

type Sorti = {
	Porteur: Model?,
	Depuis: number,
	Efforts: number,
	Appui: number,
	Libre: number, -- rien ne peut lui arriver avant
	Chasseur: string?, -- nom du robot qui l'a fait sortir ; il garde ce nom d'un robot à l'autre
	Retour: boolean, -- dans ce mode, il aura un robot neuf
	Fin: number, -- il l'a tout seul à cet instant, ou il a trop traîné
	Compte: boolean, -- le robot neuf vient tout seul
	Sienne: number, -- il peut reprendre sa propre épave à partir de là
	Mort: boolean,
	Choc: { Quand: number, Par: Model, Vitesse: Vector3 }?, -- son chasseur l'a lancé : il s'écrase à cet instant
}
local sortis: { [Player]: Sorti } = {}
local murs: { [string]: Murs.Murs } = {}
local evenement: RemoteEvent
local fini: (Player) -> () = function() end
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

-- Appelé quand il n'a plus rien à faire à pied : tué, ou son robot neuf est là.
function PiloteService.surFin(faire: (Player) -> ())
	fini = faire
end

-- Plus personne pour le tuer : son robot neuf vient tout seul.
local function compter(joueur: Player, s: Sorti)
	s.Compte, s.Fin = true, os.clock() + Pilote.Retour
	joueur:SetAttribute("Revient", workspace:GetServerTimeNow() + Pilote.Retour)
end

local saisir: (Player, Sorti, BasePart, Model) -> ()
local tuer: (Player, Model, Vector3) -> ()

-- Son robot vient d'être détruit par `chasseur` (nil : personne) : il est éjecté au-dessus. `retour` : ce mode lui rend un robot. Rend faux
-- s'il n'a pas de personnage à faire sortir. `fin` : il a été « Tue » dans son siège, ou « Sorti » par la pince du chasseur. `taille` :
-- celle de son robot.
function PiloteService.sortir(joueur: Player, robot: CFrame, retour: boolean, chasseur: Model?, fin: string?, taille: number?): boolean
	local racine = racineDe(joueur)
	if not racine or sortis[joueur] then
		return false
	end
	local maintenant = os.clock()
	local _, cap = robot:ToOrientation()
	local place = CFrame.new(if fin then robot * (Pilote.Assis * (taille or 1)) else robot.Position + Vector3.new(0, Pilote.Sortie.Haut * (taille or 1), 0)) * CFrame.Angles(0, cap, 0)
	local vitesse = if fin then Vector3.zero else CFrame.Angles(0, cap, 0) * Pilote.Sortie.Vitesse
	local s: Sorti = {
		Porteur = nil,
		Depuis = 0,
		Efforts = 0,
		Appui = 0,
		Libre = if fin then maintenant else maintenant + Pilote.Prise.Repit,
		Chasseur = if chasseur then chasseur.Name else nil,
		Retour = retour,
		Fin = if retour then math.huge else maintenant + Pilote.Limite,
		Compte = false,
		Sienne = maintenant + Combat.Carcasse.Sienne,
		Mort = false,
		Choc = nil,
	}
	sortis[joueur] = s
	liberer(joueur, place, vitesse)
	joueur:SetAttribute("Chasseur", if chasseur then chasseur.Name else nil)
	joueur:SetAttribute("Mort", nil)
	joueur:SetAttribute("Delai", if retour then nil else workspace:GetServerTimeNow() + Pilote.Limite)
	joueur:SetAttribute("Sienne", workspace:GetServerTimeNow() + Combat.Carcasse.Sienne)
	joueur:SetAttribute("APied", true)
	if retour and not chasseur then
		compter(joueur, s)
	end
	if fin == "Sorti" and chasseur then
		saisir(joueur, s, racine, chasseur)
		return true
	elseif fin and chasseur then
		local de = chasseur.PrimaryPart
		local sens = if de then (place.Position - de.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		tuer(joueur, chasseur, (if sens.Magnitude > 0.1 then sens.Unit * 26 else Vector3.zero) + Vector3.new(0, 30, 0))
		return true
	end
	evenement:FireAllClients("Sort", joueur, nil, place.Position, vitesse)
	return true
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
	joueur:SetAttribute("Chasseur", nil)
	joueur:SetAttribute("Mort", nil)
	joueur:SetAttribute("Delai", nil)
	joueur:SetAttribute("Sienne", nil)
	joueur:SetAttribute("APied", nil)
	return true
end

-- Retour dans un robot, ou dans le public.
function PiloteService.rentrer(joueur: Player)
	if PiloteService.oublier(joueur) then
		CarteService.placer(joueur)
	end
end

-- Le voilà dans la pince de ce robot.
function saisir(joueur: Player, s: Sorti, racine: BasePart, modele: Model)
	s.Porteur, s.Depuis, s.Efforts, s.Choc = modele, os.clock(), 0, nil
	racine.AssemblyLinearVelocity = Vector3.zero
	racine.Anchored = true
	joueur:SetAttribute("Captif", modele.Name)
	modele:SetAttribute("Captif", joueur.UserId)
	evenement:FireAllClients("Prend", joueur, modele, racine.Position, Vector3.zero)
end

-- La pince tendue de ce robot se referme sur quelqu'un qui passe devant elle, ami ou ennemi. Vrai si elle tient quelqu'un.
function PiloteService.attraper(modele: Model, centre: Vector3, lacet: number): boolean
	local maintenant = os.clock()
	local choix: Player?, record = nil, math.huge
	for joueur, s in sortis do
		local racine = racineDe(joueur)
		if racine and not s.Porteur and not s.Mort and maintenant >= s.Libre and CarteService.carteDe(joueur).Nom == modele:GetAttribute("Carte") then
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
	saisir(choix, sortis[choix], racine, modele)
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
	if s.Chasseur == modele.Name and not s.Mort and part.Magnitude >= Pilote.Fracasse then
		local duree, reste = Pilote.vol(depart, part, workspace.Gravity, VOL, function(de, pas)
			local mur = workspace:Raycast(de, pas, rayon)
			return if mur then mur.Normal else nil
		end)
		s.Choc = { Quand = os.clock() + (duree or VOL), Par = modele, Vitesse = reste }
	end
	evenement:FireAllClients("Lance", joueur, modele, depart, part)
end

-- Quelqu'un à pied, libre, le plus près de ce point ; nil : personne à cette distance.
function PiloteService.proche(carte: string, moi: Vector3, portee: number): Vector3?
	local choix: Vector3?, record = nil, portee
	for joueur, s in sortis do
		local racine = racineDe(joueur)
		if racine and not s.Porteur and not s.Mort and os.clock() >= s.Libre and CarteService.carteDe(joueur).Nom == carte then
			local loin = (racine.Position - moi).Magnitude
			if loin < record then
				choix, record = racine.Position, loin
			end
		end
	end
	return choix
end

-- À pied, vivant et libre de ses mouvements : où il est. nil sinon.
function PiloteService.debout(joueur: Player): Vector3?
	local s = sortis[joueur]
	local racine = racineDe(joueur)
	return if s and racine and not s.Porteur and not s.Mort then racine.Position else nil
end

-- Sa propre épave est-elle déjà prête pour lui ?
function PiloteService.sienne(joueur: Player): boolean
	local s = sortis[joueur]
	return s ~= nil and os.clock() >= s.Sienne
end

-- À pied, il peut encore remonter dans une carcasse.
function PiloteService.vivant(joueur: Player): boolean
	local s = sortis[joueur]
	return s ~= nil and not s.Mort
end

-- Le pilote le plus proche que ce robot doit encore tuer.
function PiloteService.proie(modele: Model): BasePart?
	local robot = modele.PrimaryPart
	local choix: BasePart?, record = nil, math.huge
	for joueur, s in sortis do
		local racine = racineDe(joueur)
		if robot and racine and s.Chasseur == modele.Name and not s.Porteur and not s.Mort and CarteService.carteDe(joueur).Nom == modele:GetAttribute("Carte") then
			local loin = (racine.Position - robot.Position).Magnitude
			if loin < record then
				choix, record = racine, loin
			end
		end
	end
	return choix
end

-- Tué : il tombe, reste un moment à terre, puis c'est fini (voir surFin).
function tuer(joueur: Player, modele: Model, vitesse: Vector3)
	local s = sortis[joueur]
	local racine = racineDe(joueur)
	if not (s and racine) or s.Mort then
		return
	end
	s.Mort, s.Fin = true, os.clock() + Pilote.Mort
	joueur:SetAttribute("Mort", true)
	joueur:SetAttribute("Revient", nil)
	if s.Porteur then
		PiloteService.lacher(s.Porteur, vitesse)
	else
		racine.AssemblyLinearVelocity = vitesse
	end
	evenement:FireAllClients("Meurt", joueur, modele, racine.Position, vitesse)
end

-- Ce robot vient de frapper, de tirer ou de sauter quelque part : `touche` dit si quelqu'un qui se tient là est pris dedans. Seuls ceux
-- qu'il a fait sortir de leur robot en meurent. `vers` : d'où vient le coup (nil : du robot).
function PiloteService.faucher(modele: Model, touche: (Vector3) -> boolean, vers: Vector3?)
	for joueur, s in sortis do
		local racine = if s.Chasseur == modele.Name and not s.Mort and os.clock() >= s.Libre then racineDe(joueur) else nil
		if racine and CarteService.carteDe(joueur).Nom == modele:GetAttribute("Carte") and touche(racine.Position) then
			local robot = modele.PrimaryPart
			local sens = (vers or (if robot then racine.Position - robot.Position else Vector3.zero)) * Vector3.new(1, 0, 1)
			tuer(joueur, modele, (if sens.Magnitude > 0.1 then sens.Unit * 32 else Vector3.zero) + Vector3.new(0, 24, 0))
		end
	end
end

-- La carte elle-même le tue (lave, train, baril) : ça compte comme son chasseur. Sans chasseur, son robot neuf arrive déjà tout seul.
function PiloteService.peril(carte: string, touche: (Vector3) -> boolean, vitesse: Vector3)
	local dossier = workspace:FindFirstChild("Robots")
	for joueur, s in sortis do
		local racine = if s.Chasseur and dossier and not s.Porteur and not s.Mort and os.clock() >= s.Libre then racineDe(joueur) else nil
		if racine and CarteService.carteDe(joueur).Nom == carte and touche(racine.Position) then
			local chasseur = (dossier :: Instance):FindFirstChild(s.Chasseur :: string)
			if chasseur then
				tuer(joueur, chasseur :: Model, vitesse)
			end
		end
	end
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
	-- Le robot de ce nom peut-il encore tuer quelqu'un sur cette carte ?
	local function chasse(nom: string, carte: string): boolean
		local dossier = workspace:FindFirstChild("Robots")
		local robot = if dossier then dossier:FindFirstChild(nom) else nil
		return robot ~= nil and not robot:GetAttribute("Detruit") and robot:GetAttribute("Carte") == carte
	end
	-- Le robot de son chasseur lui marche dessus.
	local avant: { [Model]: { Place: Vector3, Quand: number } } = {}
	local function pietiner(joueur: Player, s: Sorti, avances: { [Model]: Vector3 })
		local dossier = workspace:FindFirstChild("Robots")
		local robot = if dossier and s.Chasseur then dossier:FindFirstChild(s.Chasseur) :: Model? else nil
		local base, racine = if robot then robot.PrimaryPart else nil, racineDe(joueur)
		if not (robot and base and racine) or robot:GetAttribute("Detruit") or robot:GetAttribute("Carte") ~= CarteService.carteDe(joueur).Nom then
			return
		end
		local avance = avances[robot]
		if not avance then
			local ici, maintenant, d = base.Position, os.clock(), avant[robot]
			avance = if d and maintenant - d.Quand < 0.5 and maintenant > d.Quand then (ici - d.Place) / (maintenant - d.Quand) else Vector3.zero
			avances[robot], avant[robot] = avance, { Place = ici, Quand = maintenant }
		end
		if not s.Porteur and not s.Mort and os.clock() >= s.Libre and Pilote.pietine((racine.Position - base.Position) / Taille.de(robot), avance) then
			tuer(joueur, robot, avance * Vector3.new(0.8, 0, 0.8) + Vector3.new(0, 14, 0))
		end
	end
	task.spawn(function()
		while true do
			task.wait(PAS)
			local avances: { [Model]: Vector3 } = {}
			for joueur, s in table.clone(sortis) do
				local choc = s.Choc
				if choc and os.clock() >= choc.Quand then
					s.Choc = nil
					tuer(joueur, choc.Par, choc.Vitesse)
				end
				pietiner(joueur, s, avances)
				local modele = s.Porteur
				if modele and (not modele:IsDescendantOf(workspace) or os.clock() - s.Depuis > Pilote.Prise.Duree) then
					PiloteService.lacher(modele)
				end
				if s.Retour and not s.Compte and not s.Mort and not (s.Chasseur and chasse(s.Chasseur, CarteService.carteDe(joueur).Nom)) then
					compter(joueur, s)
				end
				-- Encore dans une pince, il attend d'en sortir.
				if os.clock() >= s.Fin and not s.Porteur and racineDe(joueur) then
					task.spawn(fini, joueur)
				end
			end
			for robot in avant do
				if not avances[robot] then
					avant[robot] = nil
				end
			end
		end
	end)
end

-- Personnage neuf (il a réinitialisé le sien) : CarteService le remet dans le public, et son robot neuf arrive. Personne ne reste coincé.
function PiloteService.suivre(joueur: Player)
	joueur.CharacterAdded:Connect(function()
		if PiloteService.oublier(joueur) then
			fini(joueur)
		end
	end)
end

return PiloteService
