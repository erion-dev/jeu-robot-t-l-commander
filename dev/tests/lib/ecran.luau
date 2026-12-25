--[[
	Un faux écran Roblox : fait tourner le vrai code d'un menu hors de Roblox. Chaque objet garde un vrai objet de Lune : une propriété
	qui n'existe pas, ou d'un mauvais type, est une erreur, comme en jeu. Les signaux se déclenchent avec `ecran.tirer(objet, "Activated")`.
	  local ecran = require("./lib/ecran")
	  ecran.services.MarketplaceService = { ... }                 remplace un service
	  ecran.communs.Parties = dossier                             ce que ReplicatedStorage contient
	  ecran.modules["src/client/Controllers/X.luau"] = { ... }    remplace un module
	  local X = ecran.charger("src/client/Controllers/Y.luau")
	  ecran.arbre(objet)                                          tableau pour tools/apercu_menu.py
	  ecran.horloge = 0                                           os.clock() donne ce nombre
	  ecran.taches = { delay = ... }                              remplace `task` : le test fait passer le temps lui-même
	  ecran.emettre = function(emetteur, nombre) end               prévenu à chaque bouffée de particules (dev/effets_film.luau)
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local ecran = { horloge = nil :: number?, communs = {} :: { [string]: any }, services = {
	ContentProvider = { PreloadAsync = function() end },
	TweenService = { Create = function(_, o: any, _, buts: any) -- on est tout de suite à l'arrivée
		return { Play = function()
			for cle, x in buts do
				o[cle] = x
			end
		end }
	end },
} :: { [string]: any }, modules = {} :: { [string]: any }, taille = roblox.Vector2.new(1280, 720), envois = {} :: { any }, emettre = nil :: ((any, number) -> ())?, CFrame = nil :: any }

local SIGNAUX = {}
for _, nom in {
	"Activated", "InputBegan", "InputChanged", "InputEnded", "Focused", "FocusLost", "RenderStepped", "Heartbeat", "ChildAdded", "LastInputTypeChanged",
	"MouseButton1Down", "MouseButton1Up", "MouseButton1Click", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost", "AttributeChanged", "ChildRemoved", "Destroying",
} do
	SIGNAUX[nom] = true
end

local function signal(): any
	local suiveurs: { any } = {}
	return {
		Suiveurs = suiveurs,
		Connect = function(_, faire: any)
			table.insert(suiveurs, faire)
			return { Disconnect = function()
				local i = table.find(suiveurs, faire)
				if i then
					table.remove(suiveurs, i)
				end
			end }
		end,
		Once = function(s, faire: any)
			local lien: any
			lien = s:Connect(function(...)
				lien.Disconnect()
				faire(...)
			end)
			return lien
		end,
	}
end

-- Lune ne connaît pas la physique : ces valeurs existent pour toutes les pièces.
local VITESSES: { [string]: boolean } = { AssemblyLinearVelocity = true, AssemblyAngularVelocity = true }
local DANS_LE_MONDE: { [string]: boolean } = { WorldCFrame = true, WorldPosition = true } -- place d'une attache, calculée depuis sa pièce

local infos: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local objet: any = {}

local methodes = {}
function methodes.GetChildren(o: any): any
	return table.clone(infos[o].Enfants)
end
function methodes.IsA(o: any, classe: string): boolean
	return infos[o].Vrai:IsA(classe)
end
function methodes.FindFirstChild(o: any, nom: string): any
	for _, e in infos[o].Enfants do
		if e.Name == nom then
			return e
		end
	end
	return nil
end
function methodes.FindFirstAncestor(o: any, nom: string): any
	local x = o.Parent
	while x and x.Name ~= nom do
		x = x.Parent
	end
	return x
end
function methodes.WaitForChild(o: any, nom: string, attente: number?): any
	local x = methodes.FindFirstChild(o, nom)
	if not x and attente and ecran.horloge and ecran.taches then -- le test fait passer le temps : on attend pour de vrai
		local fin = ecran.horloge + attente
		while not x and ecran.horloge < fin do
			ecran.taches.wait()
			x = methodes.FindFirstChild(o, nom)
		end
		return x
	end
	return assert(x, `rien ne s'appelle {nom}`)
end
function methodes.Destroy(o: any)
	if not infos[o].Detruit then
		ecran.tirer(o, "Destroying")
	end
	o.Parent = nil
	infos[o].Detruit = true
	for _, e in table.clone(infos[o].Enfants) do
		methodes.Destroy(e)
	end
end
function methodes.FindFirstChildWhichIsA(o: any, classe: string): any
	for _, e in infos[o].Enfants do
		if infos[e].Vrai:IsA(classe) then
			return e
		end
	end
	return nil
end
function methodes.GetDescendants(o: any): any
	local liste = ecran.tous(o)
	table.remove(liste, 1)
	return liste
end
function methodes.IsDescendantOf(o: any, autre: any): boolean
	local p = infos[o].Parent
	while p and p ~= autre do
		p = infos[p].Parent
	end
	return p ~= nil
end
-- Comme dans Roblox : ce qui n'est pas Archivable n'est pas copié, et une copie désigne les morceaux copiés, pas les vrais.
function methodes.Clone(o: any): any
	if o.Archivable == false then
		return nil
	end
	local copies = {}
	local function copier(x: any): any
		local y = ecran.creer(infos[x].Vrai.ClassName)
		copies[x] = y
		infos[y].Attributs = table.clone(infos[x].Attributs)
		for _, e in infos[x].Enfants do
			if e.Archivable ~= false then
				copier(e).Parent = y
			end
		end
		return y
	end
	local copie = copier(o)
	for x, y in copies do
		for cle, valeur in infos[x].Valeurs do
			y[cle] = copies[valeur or 0] or valeur
		end
	end
	return copie
end
function methodes.GetPropertyChangedSignal(o: any, nom: string): any
	local s = infos[o].Signaux
	s["@" .. nom] = s["@" .. nom] or signal()
	return s["@" .. nom]
end
methodes.GetAttributeChangedSignal = methodes.GetPropertyChangedSignal
function methodes.FindFirstChildOfClass(o: any, classe: string): any
	for _, e in infos[o].Enfants do
		if infos[e].Vrai.ClassName == classe then
			return e
		end
	end
	return nil
end
function methodes.GetAttribute(o: any, nom: string): any
	return infos[o].Attributs[nom]
end
function methodes.GetAttributes(o: any): any
	return table.clone(infos[o].Attributs)
end
function methodes.SetAttribute(o: any, nom: string, valeur: any)
	if infos[o].Attributs[nom] ~= valeur then
		infos[o].Attributs[nom] = valeur
		ecran.tirer(o, "@" .. nom)
		ecran.tirer(o, "AttributeChanged", nom)
	end
end
function methodes.Emit(o: any, nombre: number)
	assert(infos[o].Vrai:IsA("ParticleEmitter"))
	if ecran.emettre then
		ecran.emettre(o, nombre)
	end
end
function methodes.IsFocused(o: any): boolean
	return infos[o].Actif == true
end

function objet.__index(o: any, cle: string): any
	local i = infos[o]
	if methodes[cle] then
		return methodes[cle]
	elseif SIGNAUX[cle] then
		i.Signaux[cle] = i.Signaux[cle] or signal()
		return i.Signaux[cle]
	elseif cle == "Parent" then
		return i.Parent
	elseif cle == "AbsoluteSize" then
		return ecran.taille
	elseif cle == "AbsolutePosition" then
		return roblox.Vector2.new(0, 0)
	elseif cle == "IsLoaded" then
		return i.Charge == true
	elseif i.Valeurs[cle] ~= nil then
		return i.Valeurs[cle]
	end
	local ok, valeur = pcall(function()
		return i.Vrai[cle]
	end)
	if ok then
		return valeur
	elseif VITESSES[cle] and i.Vrai:IsA("BasePart") then
		return roblox.Vector3.zero
	elseif cle == "LocalTransparencyModifier" and i.Vrai:IsA("BasePart") then
		return 0
	elseif cle == "Position" and (i.Vrai:IsA("BasePart") or i.Vrai:IsA("Attachment")) then
		return o.CFrame.Position
	elseif DANS_LE_MONDE[cle] and i.Vrai:IsA("Attachment") then
		local cadre = (if i.Parent and infos[i.Parent].Vrai:IsA("BasePart") then i.Parent.CFrame else roblox.CFrame.identity) * o.CFrame
		return if cle == "WorldPosition" then cadre.Position else cadre
	end
	return methodes.FindFirstChild(o, cle) or error(`{i.Vrai.ClassName} n'a rien qui s'appelle {cle}`)
end
function objet.__newindex(o: any, cle: string, valeur: any)
	local i = infos[o]
	assert(not (i.Detruit and cle == "Parent" and valeur), "objet détruit")
	if cle == "Parent" then
		if i.Parent then
			local freres = infos[i.Parent].Enfants
			table.remove(freres, assert(table.find(freres, o)))
		end
		if valeur and not infos[valeur] then -- rangé dans ReplicatedStorage
			i.Parent = nil
			ecran.communs[o.Name] = o
			return
		end
		i.Parent = valeur
		if valeur then
			table.insert(infos[valeur].Enfants, o)
		end
		return
	end
	if DANS_LE_MONDE[cle] and i.Vrai:IsA("Attachment") then
		local parent = if i.Parent and infos[i.Parent].Vrai:IsA("BasePart") then i.Parent.CFrame else roblox.CFrame.identity
		o.CFrame = parent:ToObjectSpace(if cle == "WorldPosition" then o.WorldCFrame.Rotation + valeur else valeur)
		return
	end
	if cle == "Position" and (i.Vrai:IsA("Attachment") or i.Vrai:IsA("BasePart")) then
		o.CFrame = o.CFrame.Rotation + valeur -- la même chose, dite autrement
		return
	end
	if i.Plus[cle] or VITESSES[cle] or cle == "LocalTransparencyModifier" then
		i.Valeurs[cle] = valeur
		return
	end
	if valeur == nil then
		local _ = i.Vrai[cle] -- Lune ne sait pas vider une propriété ; elle doit au moins exister
		i.Valeurs[cle] = nil
		return
	end
	i.Vrai[cle] = if infos[valeur or 0] then infos[valeur].Vrai else valeur -- erreur si elle n'existe pas ou si ce n'est pas le bon type
	local avant = i.Valeurs[cle]
	i.Valeurs[cle] = valeur
	if avant ~= valeur and i.Signaux["@" .. cle] then
		for _, faire in i.Signaux["@" .. cle].Suiveurs do
			faire()
		end
	end
end

-- `plus` : ce que la vraie classe a et que Lune ne sait pas imiter (`{ UserId = 4 }`).
function ecran.creer(classe: string, plus: any?): any
	local o = setmetatable({}, objet)
	infos[o] = { Vrai = roblox.Instance.new(classe :: any), Valeurs = plus or { Name = classe }, Enfants = {}, Signaux = {}, Attributs = {}, Plus = {} }
	for cle in plus or {} do
		infos[o].Plus[cle] = true
	end
	return o
end

-- Déclenche un signal d'un objet du faux écran.
function ecran.tirer(o: any, nom: string, ...: any)
	local s = infos[o].Signaux[nom]
	for _, faire in if s then table.clone(s.Suiveurs) else {} do
		faire(...)
	end
end
function ecran.actif(o: any, oui: boolean)
	infos[o].Actif = oui
	ecran.tirer(o, if oui then "Focused" else "FocusLost", false)
end
function ecran.charge(o: any)
	infos[o].Charge = true
	ecran.tirer(o, "@IsLoaded")
end

-- Tous les objets sous celui-ci, lui compris.
function ecran.tous(o: any, classe: string?): { any }
	local liste = {}
	local function aller(x: any)
		if not classe or infos[x].Vrai:IsA(classe) then
			table.insert(liste, x)
		end
		for _, e in infos[x].Enfants do
			aller(e)
		end
	end
	aller(o)
	return liste
end

local function noeud(chemin: string): any
	return setmetatable({ Chemin = chemin }, {
		__index = function(_, nom)
			if nom == "Parent" then
				return noeud(chemin:match("^(.*)/") or ".")
			elseif nom == "WaitForChild" or nom == "FindFirstChild" then
				-- Un événement du serveur : il n'arrive jamais rien, et ce qui part est gardé dans `envois`.
				return function(_, evenement: string)
					if ecran.communs[evenement] then
						return ecran.communs[evenement]
					end
					return { OnClientEvent = signal(), FireServer = function(_, ...)
						table.insert(ecran.envois, { evenement, ... })
					end }
				end
			elseif chemin == "src" and ecran.communs[nom] then
				return ecran.communs[nom]
			end
			return noeud(if nom == "Shared" and chemin == "src" then "src/shared" else `{chemin}/{nom}`)
		end,
	})
end

-- Le lookAt et le lookAlong de Lune regardent à l'envers ; ceux-ci font comme Roblox.
local function regarder(de: any, vers: any, haut: any?): any
	local arriere = -vers.Unit
	local droite = (haut or roblox.Vector3.new(0, 1, 0)):Cross(arriere)
	droite = if droite.Magnitude < 1e-4 then roblox.Vector3.new(1, 0, 0) else droite.Unit
	return roblox.CFrame.fromMatrix(de, droite, arriere:Cross(droite), arriere)
end
ecran.CFrame = setmetatable({ lookAlong = regarder, lookAt = function(de: any, a: any, haut: any?): any
	return regarder(de, a - de, haut)
end }, { __index = roblox.CFrame })

local env: { [string]: any } = {
	Instance = { new = function(classe: string, parent: any)
		local o = ecran.creer(classe)
		if parent then
			o.Parent = parent
		end
		return o
	end },
	Random = { new = function()
		return {
			NextNumber = function(_, a: number?, b: number?)
				local bas = a or 0
				return bas + math.random() * ((b or 1) - bas)
			end,
			NextInteger = function(_, a: number, b: number)
				return math.random(a, b)
			end,
			NextUnitVector = function()
				local y, t = math.random() * 2 - 1, math.random() * 2 * math.pi
				local r = math.sqrt(1 - y * y)
				return roblox.Vector3.new(r * math.cos(t), y, r * math.sin(t))
			end,
		}
	end },
	PhysicalProperties = roblox.PhysicalProperties,
	Enum = roblox.Enum, Rect = roblox.Rect, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, CFrame = ecran.CFrame, Color3 = roblox.Color3, UDim = roblox.UDim,
	UDim2 = roblox.UDim2, ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, NumberRange = roblox.NumberRange,
	TweenInfo = { new = function(temps: number?, style: any, sens: any, fois: number?, retour: boolean?, attente: number?)
		return { Temps = temps or 1, Style = if style then style.Name else "Quad", Sens = if sens then sens.Name else "Out", Fois = fois or 0, Retour = retour == true, Attente = attente or 0 }
	end }, RaycastParams = { new = function() return {} end },
	os = setmetatable({ clock = function()
		return ecran.horloge or os.clock()
	end }, { __index = os }),
	NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, Font = roblox.Font, task = task,
	workspace = setmetatable({}, { __index = function(_, nom)
		return assert(ecran.services.Workspace, "workspace à imiter")[nom]
	end }),
	game = { IsLoaded = function() return true end, GetService = function(_, nom: string): any
		return if nom == "ReplicatedStorage" then noeud("src") elseif nom == "ReplicatedFirst" then { Premier = noeud("src/premier") } else assert(ecran.services[nom], `service {nom} à imiter`)
	end },
}

function ecran.charger(chemin: string): any
	if ecran.modules[chemin] == nil then
		local ici = table.clone(env)
		ici.script = noeud((chemin:gsub("%.luau$", "")))
		ici.task = ecran.taches or task
		ici.require = function(module: any): any
			return ecran.charger(`{module.Chemin}.luau`)
		end
		if infos[ecran.services.Workspace or 0] then
			ici.workspace = ecran.services.Workspace -- un vrai objet du faux écran : on peut y ranger des choses
		end
		setmetatable(ici :: any, { __index = getfenv() })
		ecran.modules[chemin] = luau.load(fs.readFile(chemin), { debugName = chemin, environment = ici })()
	end
	return ecran.modules[chemin]
end

-- ---- Pour l'aperçu

local VUES = {
	"Position", "Size", "AnchorPoint", "Rotation", "BackgroundColor3", "BackgroundTransparency", "Visible", "ZIndex", "LayoutOrder", "ClipsDescendants", "Text",
	"TextSize", "TextColor3", "TextXAlignment", "TextYAlignment", "PlaceholderText", "Image", "ImageColor3", "ImageTransparency", "Color", "Thickness", "Transparency",
	"TextWrapped", "ApplyStrokeMode", "CornerRadius", "Enabled", "Padding", "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom", "FontFace", "TextScaled", "MaxTextSize",
	"TextTransparency", "ScaleType", "SliceCenter", "SliceScale", "TileSize", "ImageRectOffset", "ImageRectSize", "AutomaticSize", "FillDirection", "Scale", "GroupTransparency", "Name",
}

local function simple(x: any): any
	local type = typeof(x)
	if type == "UDim2" then
		return { x.X.Scale, x.X.Offset, x.Y.Scale, x.Y.Offset }
	elseif type == "UDim" then
		return { x.Scale, x.Offset }
	elseif type == "Vector2" then
		return { x.X, x.Y }
	elseif type == "Color3" then
		return { math.round(x.R * 255), math.round(x.G * 255), math.round(x.B * 255) }
	elseif type == "ColorSequence" then
		local points = {}
		for _, p in x.Keypoints do
			table.insert(points, { p.Time, simple(p.Value) })
		end
		return points
	elseif type == "NumberSequence" then
		local points = {}
		for _, p in x.Keypoints do
			table.insert(points, { p.Time, p.Value })
		end
		return points
	elseif type == "Rect" then
		return { x.Min.X, x.Min.Y, x.Max.X, x.Max.Y }
	elseif type == "Font" then
		return { x.Family:match("([^/]+)%.json$") or x.Family:match("%d+$"), x.Weight.Value }
	elseif type == "EnumItem" then
		return x.Name
	end
	return if type == "number" or type == "string" or type == "boolean" then x else nil
end

function ecran.arbre(o: any): any
	local i = infos[o]
	local t: any = { Classe = i.Vrai.ClassName, Enfants = {} }
	for _, cle in VUES do
		local ok, x = pcall(function()
			return o[cle]
		end)
		if ok and x ~= nil then
			t[cle] = simple(x)
		end
	end
	for _, e in i.Enfants do
		table.insert(t.Enfants, ecran.arbre(e))
	end
	return t
end

return ecran
