--!strict
-- Garde les réglages de chaque joueur (touches, sensibilité, viseur...) d'une partie à l'autre. L'écran les envoie en fermant son
-- menu ; le serveur ne garde que ce que `Preferences.valider` accepte.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Preferences = require(ReplicatedStorage.Shared.Reglages.Preferences)

local PreferencesService = {}

local ESSAIS = 3
local REPOS = 1 -- secondes entre deux envois d'un joueur
local ECRITURE = 60 -- secondes entre deux sauvegardes d'un joueur ; le reste attend son départ

type Etat = { Valeurs: Preferences.Valeurs, Charge: boolean, Change: boolean, Recu: number, Ecrit: number }
local etats: { [Player]: Etat } = {}
local magasin: DataStore?

local function essayer(nom: string, faire: () -> any): (boolean, any)
	local ok, r
	for i = 1, ESSAIS do
		ok, r = pcall(faire)
		if ok then
			return true, r
		end
		if i < ESSAIS then
			task.wait(i * 1.5)
		end
	end
	warn(`[PreferencesService] {nom} : {r}`)
	return false, nil
end

local function ecrire(joueur: Player)
	local e, m = etats[joueur], magasin
	-- Lecture ratée : on ne remplace pas une sauvegarde qu'on n'a jamais vue.
	if not (e and m and e.Charge and e.Change) then
		return
	end
	e.Change, e.Ecrit = false, os.clock()
	local valeurs = e.Valeurs
	if not essayer("écriture", function()
		m:SetAsync(tostring(joueur.UserId), valeurs)
		return true
	end) then
		e.Change = true
	end
end

local function accueillir(joueur: Player, evenement: RemoteEvent)
	local e: Etat = { Valeurs = Preferences.defaut(), Charge = false, Change = false, Recu = 0, Ecrit = 0 }
	etats[joueur] = e
	local m = magasin
	if m then
		local ok, sauvees = essayer("lecture", function()
			return m:GetAsync(tostring(joueur.UserId))
		end)
		e.Charge = ok
		if ok and not e.Change then
			e.Valeurs = Preferences.valider(sauvees)
		end
	end
	if joueur.Parent then
		evenement:FireClient(joueur, e.Valeurs)
	end
end

-- Modifications et couleurs choisies par ce joueur (texte de Modifs.ecrire).
function PreferencesService.robot(joueur: Player): string?
	local e = etats[joueur]
	return if e then e.Valeurs.Robot else nil
end

function PreferencesService.demarrer()
	local ok, m = pcall(function()
		return DataStoreService:GetDataStore("Preferences_v1")
	end)
	magasin = if ok then m else nil

	local evenement = Instance.new("RemoteEvent")
	evenement.Name = "Preferences"
	evenement.OnServerEvent:Connect(function(joueur: Player, valeurs: any)
		local e = etats[joueur]
		local maintenant = os.clock()
		if not e or type(valeurs) ~= "table" or maintenant - e.Recu < REPOS then
			return
		end
		e.Recu = maintenant
		e.Valeurs = Preferences.valider(valeurs)
		e.Change = true
	end)
	evenement.Parent = ReplicatedStorage

	Players.PlayerAdded:Connect(function(joueur)
		accueillir(joueur, evenement)
	end)
	for _, joueur in Players:GetPlayers() do
		task.spawn(accueillir, joueur, evenement)
	end
	Players.PlayerRemoving:Connect(function(joueur)
		ecrire(joueur)
		etats[joueur] = nil
	end)
	game:BindToClose(function()
		local reste = 0
		for joueur in etats do
			reste += 1
			task.spawn(function()
				ecrire(joueur)
				reste -= 1
			end)
		end
		local debut = os.clock()
		while reste > 0 and os.clock() - debut < 20 do
			task.wait()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			for joueur, e in etats do
				if e.Change and os.clock() - e.Ecrit > ECRITURE then
					task.spawn(ecrire, joueur)
				end
			end
		end
	end)
end

return PreferencesService
