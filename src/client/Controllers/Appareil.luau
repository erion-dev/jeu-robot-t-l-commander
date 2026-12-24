--!strict
-- L'appareil suit-il ? Un téléphone dessine moins d'effets ; un ordinateur trop lent aussi, dès qu'on s'en aperçoit. Le joueur peut choisir
-- lui-même (réglage « Effets »). Ceux qui dessinent s'inscrivent avec `suivre` et changent d'allure en pleine partie.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Appareil = {}

local TACTILE = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
local LENT = 1 / 38 -- secondes par image : au-dessus, ça saccade
local PATIENCE = 8 -- secondes de lenteur avant d'alléger
local REPIT = 12 -- après un voyage ou une fenêtre rouverte, on ne juge pas

local leger = TACTILE
local suiveurs: { (boolean) -> () } = {}
local choix = 1 -- réglage : 1 tout seul, 2 moins d'effets, 3 tous
local moyenne, lenteur = 1 / 60, 0
local juge = 0

local function decider(lent: boolean)
	local nouveau = if choix == 2 then true elseif choix == 3 then false else TACTILE or lent
	if nouveau ~= leger then
		leger = nouveau
		for _, faire in suiveurs do
			faire(leger)
		end
	end
end

function Appareil.leger(): boolean
	return leger
end

-- `faire` est rappelée quand la réponse change.
function Appareil.suivre(faire: (boolean) -> ())
	table.insert(suiveurs, faire)
end

-- Une image de plus. `dt` : le temps qu'elle a pris.
local alourdi = false
function Appareil.mesurer(dt: number)
	local maintenant = os.clock()
	if dt > 0.4 then
		juge = maintenant + REPIT -- la fenêtre était cachée, ou un gros chargement
	end
	if maintenant < juge or alourdi then
		return
	end
	moyenne += (dt - moyenne) * 0.05
	lenteur = if moyenne > LENT then lenteur + dt else math.max(0, lenteur - 2 * dt)
	if lenteur > PATIENCE then
		alourdi = true -- jusqu'à la fin de la visite : changer sans arrêt se verrait plus que des effets en moins
		decider(true)
	end
end

-- On vient de changer d'endroit : les premières secondes ne disent rien de l'appareil.
function Appareil.attendre()
	juge = os.clock() + REPIT
	lenteur = 0
end

-- `x` : le réglage « Effets » du joueur.
function Appareil.choisir(x: number)
	choix = x
	decider(alourdi)
end

function Appareil.demarrer()
	Appareil.attendre()
	RunService.RenderStepped:Connect(Appareil.mesurer)
end

return Appareil
