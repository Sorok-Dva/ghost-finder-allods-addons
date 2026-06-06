local ADDON_PREFIX = "GhostFinderFR: "
local GHOST_LEVEL = 99

local knownGhostNames = {
	"Artem Furazhkin",
	"Barbe rouge",
	"Brian Forox",
	"Cargallas",
	"Daguta de Dernier",
	"Deux-fois-né",
	"Feint Kaböche",
	"Fénia",
	"Flamme",
	"Galenel",
	"Ghim",
	"Golem électrique",
	"Gukumatz",
	"Gÿr Torgnöl",
	"Horatrix",
	"Iglez",
	"Ivan Neladov",
	"Khima",
	"Ligea",
	"Loudemeir",
	"Maîtresse des ténèbres",
	"Maria Neladova",
	"Miroslav Kramolsky",
	"Nastasia Zhmurova",
	"Nicholas Meule",
	"Nomarkh Khephu",
	"Polytoc Hexnut",
	"Rajima",
	"Saidan",
	"Snut",
	"Spartacus",
	"Tante Agatha",
	"Tom-tom",
	"Valir IV",
	"Veglud",
	"Vieux-Crocs",
	"Vladimir Evdokimov",
	"Yasskul Bathory",
	"Zlobinya Yadov",
}

local state = {
	status = nil,
	details = nil,
	arrowDesc = nil,
	arrow = nil,
	arrowAttachedId = nil,
	arrow3D = nil,
	arrow3DAttachedId = nil,
	arrow3DAdded = false,
	control3D = nil,
	knownW = {},
	active = {},
	best = nil,
	lastAnnouncedKey = nil,
	secondTick = 0,
}

local chatContainer
local chatText = common.CreateValuedText()

local function ToWString(value)
	if common.IsWString(value) then
		return value
	end
	return userMods.ToWString(tostring(value or ""))
end

local function FromWString(value)
	if value == nil then
		return ""
	end
	if common.IsWString(value) then
		return userMods.FromWString(value)
	end
	return tostring(value)
end

local function SafeCall(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end

	local ok, result = pcall(fn, ...)
	if ok then
		return result
	end
	return nil
end

local function TryCall(fn, ...)
	if type(fn) ~= "function" then
		return false
	end

	return pcall(fn, ...)
end

local function ConfigureArrowWidget(widget)
	if not widget then
		return
	end

	widget:Show(false)
	local arrowText = SafeCall(function()
		return widget:GetChildUnchecked("Arrow", false)
	end)
	if arrowText then
		arrowText:SetFormat(userMods.ToWString("<header color='0xFFFF0000' alignx='center' fontsize='40' outline='2' shadow='1'><r name='value'/></header>"))
		arrowText:SetVal("value", userMods.ToWString("VVVVVV"))
		arrowText:Show(true)
	end
end

local function FormatDistance(distance)
	if not distance then
		return userMods.ToWString("?m")
	end
	return common.FormatFloat(distance, "%.1fm")
end

local function LogToChat(message)
	if not chatContainer then
		local chatLog = stateMainForm and stateMainForm:GetChildUnchecked("ChatLog", false)
		if chatLog then
			chatContainer = chatLog:GetChildUnchecked("Container", true)
			chatText:SetFormat(userMods.ToWString("<html fontname='AllodsFantasy' fontsize='14' shadow='1'><rs class='color'><r name='addon'/><r name='text'/></rs></html>"))
		end
	end

	if chatContainer and chatContainer.PushFrontValuedText then
		chatText:ClearValues()
		chatText:SetClassVal("color", "LogColorYellow")
		chatText:SetVal("addon", userMods.ToWString(ADDON_PREFIX))
		chatText:SetVal("text", ToWString(message))
		chatContainer:PushFrontValuedText(chatText)
	end
end

local function SetupTextWidgets()
	local arrowTemplate = mainForm:GetChildUnchecked("ArrowPanel", false)
	state.status = mainForm:GetChildUnchecked("Status", false)
	state.details = mainForm:GetChildUnchecked("Details", false)

	if arrowTemplate then
		arrowTemplate:Show(false)
		state.arrowDesc = arrowTemplate:GetWidgetDesc()
		state.arrow = SafeCall(function()
			return mainForm:CreateWidgetByDesc(state.arrowDesc)
		end)
		ConfigureArrowWidget(state.arrow)
	end

	if state.status then
		state.status:SetFormat(userMods.ToWString("<header color='0xFFFF3333' alignx='center' fontsize='36' outline='1' shadow='1'><r name='prefix'/><r name='name'/></header>"))
		state.status:Show(false)
	end

	if state.details then
		state.details:SetFormat(userMods.ToWString("<header color='0xFFFFFFFF' alignx='center' fontsize='18' outline='1' shadow='1'><r name='value'/></header>"))
		state.details:Show(false)
	end
end

local function PrepareKnownNames()
	state.knownW = {}
	for _, name in ipairs(knownGhostNames) do
		table.insert(state.knownW, userMods.ToWString(name))
	end
end

local function IsKnownGhostName(nameW)
	if not nameW then
		return false
	end

	for _, knownW in ipairs(state.knownW) do
		if common.CompareWStringEx then
			if common.CompareWStringEx(nameW, knownW) == 0 then
				return true
			end
		elseif FromWString(nameW) == FromWString(knownW) then
			return true
		end
	end

	return false
end

local function IsEmptyName(nameW)
	return FromWString(nameW) == ""
end

local function GetFactionInfo(id)
	local factionId = SafeCall(unit.GetFactionId, id)
	if not factionId then
		return nil, nil, false
	end

	local info = SafeCall(function()
		return factionId:GetInfo()
	end)
	if not info then
		return nil, nil, false
	end

	local sysName = info.sysName or ""
	local nameW = info.name
	local name = FromWString(nameW)
	local sysLower = string.lower(sysName)
	local nameLower = string.lower(name)
	local looksNeutral = string.find(sysLower, "neutral", 1, true) ~= nil
		or string.find(nameLower, "neutre", 1, true) ~= nil
		or string.find(nameLower, "neutral", 1, true) ~= nil

	return nameW, sysName, looksNeutral
end

local function GetInteractorScore(id)
	local info = SafeCall(object.GetInteractorInfo, id)
	if not info then
		return 0, false, false
	end

	local score = 0
	if info.hasInteraction then score = score + 20 end
	if info.hasCues then score = score + 20 end
	if info.isSecretFinisher then score = score + 40 end
	if info.isQuestGiver then score = score + 10 end

	if info.isVendor then score = score - 20 end
	if info.isTrainer then score = score - 20 end
	if info.isMailBox or info.isAuction or info.isTeleportMaster then score = score - 30 end

	return score, info.hasInteraction == true, info.hasCues == true
end

local function IsCandidate(id)
	if not id then
		return nil
	end
	if not SafeCall(object.IsExist, id) then
		return nil
	end
	if not SafeCall(object.IsUnit, id) then
		return nil
	end
	if SafeCall(object.IsDead, id) then
		return nil
	end
	if SafeCall(unit.IsPlayer, id) then
		return nil
	end
	if SafeCall(unit.IsPet, id) then
		return nil
	end

	local level = SafeCall(unit.GetLevel, id)
	if level ~= GHOST_LEVEL then
		return nil
	end

	local nameW = SafeCall(object.GetName, id)
	if IsEmptyName(nameW) or IsKnownGhostName(nameW) then
		return nil
	end

	local enemy = SafeCall(object.IsEnemy, id) == true
	if enemy then
		return nil
	end

	local friend = SafeCall(object.IsFriend, id) == true
	local distance = SafeCall(object.GetDistance, id, true)
	local factionNameW, factionSysName, factionLooksNeutral = GetFactionInfo(id)
	local interactionScore, hasInteraction, hasCues = GetInteractorScore(id)
	local neutralRelation = not friend and not enemy

	local score = 100 + interactionScore
	if neutralRelation then score = score + 60 end
	if factionLooksNeutral then score = score + 60 end
	if hasInteraction then score = score + 20 end
	if hasCues then score = score + 20 end
	if SafeCall(object.IsDetected, id) then score = score + 10 end
	if distance then score = score + math.max(0, 35 - distance) end

	return {
		id = id,
		nameW = nameW,
		name = FromWString(nameW),
		level = level,
		distance = distance,
		friend = friend,
		enemy = enemy,
		neutralRelation = neutralRelation,
		factionNameW = factionNameW,
		factionSysName = factionSysName,
		factionLooksNeutral = factionLooksNeutral,
		hasInteraction = hasInteraction,
		hasCues = hasCues,
		score = score,
	}
end

local function RememberId(id)
	if id then
		state.active[id] = true
	end
end

local function RememberList(list)
	if not list then
		return
	end

	for _, id in pairs(list) do
		RememberId(id)
	end
end

local function EnableNpcDetectors()
	local detectors = {
		CLIENT_DETECTOR_QUEST_NPC,
		CLIENT_DETECTOR_TRAINER_NPC,
		CLIENT_DETECTOR_VENDOR_NPC,
		CLIENT_DETECTOR_SERVICE_NPC,
		CLIENT_DETECTOR_PROFESSION_NPC,
	}

	for _, detector in pairs(detectors) do
		if detector ~= nil then
			SafeCall(avatar.EnableClientDetector, detector, true)
		end
	end
end

local function RefreshKnownObjects()
	RememberList(SafeCall(avatar.GetUnitList))
	RememberList(SafeCall(avatar.GetDetectedObjects))
	RememberId(SafeCall(avatar.GetTarget))
end

local function HighlightCandidate(candidate)
	if not candidate then
		return
	end

	SafeCall(object.Highlight, candidate.id, "SELECTION", { r = 1, g = 0.05, b = 0.05, a = 0.45 })
	SafeCall(object.Highlight, candidate.id, "AMBIENT", { r = 1, g = 0, b = 0, a = 1 }, { r = 1, g = 1, b = 1, a = 1 }, 2)
end

local function GetMainControl3D()
	if state.control3D then
		return state.control3D
	end

	local mainAddon = SafeCall(function()
		return stateMainForm:GetChildUnchecked("MainAddonMainForm", false)
	end)
	if not mainAddon then
		return nil
	end

	state.control3D = SafeCall(function()
		return mainAddon:GetChildUnchecked("MainScreenControl3D", false)
	end)
	return state.control3D
end

local function GetAvatarPosition()
	local avatarId = SafeCall(avatar.GetId)
	if not avatarId then
		return nil
	end

	return SafeCall(object.GetPos, avatarId)
end

local function EnsureArrow3D()
	if state.arrow3D then
		return state.arrow3D
	end
	if not state.arrowDesc then
		return nil
	end

	state.arrow3D = SafeCall(function()
		return mainForm:CreateWidgetByDesc(state.arrowDesc)
	end)
	ConfigureArrowWidget(state.arrow3D)
	return state.arrow3D
end

local function DetachArrow3D()
	if state.arrow3DAttachedId and state.arrow3D then
		TryCall(object.DetachWidget3D, state.arrow3DAttachedId, state.arrow3D)
	end

	state.arrow3DAttachedId = nil
	if state.arrow3D then
		state.arrow3D:Show(false)
	end
end

local function TryAttachArrow3D(candidate)
	local control3D = GetMainControl3D()
	local arrow3D = EnsureArrow3D()
	local pos = GetAvatarPosition()
	if not control3D or not arrow3D or not pos then
		return false
	end

	if not state.arrow3DAdded then
		local size = { sizeX = 0, sizeY = 3.8 }
		if not TryCall(control3D.AddWidget3D, control3D, arrow3D, size, pos, true, false, 500, WIDGET_3D_BIND_POINT_HIGH, 1.4, 4) then
			return false
		end
		state.arrow3DAdded = true
	end

	if state.arrow3DAttachedId ~= candidate.id then
		DetachArrow3D()
		if not TryCall(object.AttachWidget3D, candidate.id, control3D, arrow3D, 4.2) then
			return false
		end
		state.arrow3DAttachedId = candidate.id
	end

	arrow3D:Show(true)
	return true
end

local function DetachArrow()
	DetachArrow3D()

	if state.arrowAttachedId and state.arrow then
		TryCall(object.DetachWidget2D, state.arrowAttachedId, state.arrow)
	end

	state.arrowAttachedId = nil
	if state.arrow then
		state.arrow:Show(false)
	end
end

local function AttachArrow(candidate)
	if not candidate then
		return
	end

	if TryAttachArrow3D(candidate) then
		if state.arrowAttachedId and state.arrow then
			TryCall(object.DetachWidget2D, state.arrowAttachedId, state.arrow)
			state.arrowAttachedId = nil
			state.arrow:Show(false)
		end
		return
	end

	if not state.arrow then
		return
	end

	if state.arrowAttachedId ~= candidate.id then
		DetachArrow()
		if TryCall(object.AttachWidget2D, candidate.id, state.arrow, ATTACHED_OBJECT_POS_UP) then
			state.arrowAttachedId = candidate.id
		end
	end

	state.arrow:Show(state.arrowAttachedId == candidate.id)
end

local function ClearUi()
	state.best = nil
	DetachArrow()
	if state.status then state.status:Show(false) end
	if state.details then state.details:Show(false) end
end

local function CandidateDetails(candidate, count)
	local relation
	if candidate.neutralRelation then
		relation = "relation neutre"
	elseif candidate.friend then
		relation = "relation amie"
	else
		relation = "relation inconnue"
	end

	local faction = FromWString(candidate.factionNameW)
	if faction == "" then
		faction = candidate.factionSysName or "faction ?"
	end

	local interaction = candidate.hasCues and "dialogue oui" or (candidate.hasInteraction and "interaction oui" or "interaction ?")
	local suffix = count > 1 and (" | candidats: " .. tostring(count)) or ""

	return userMods.ToWString(
		relation
		.. " | "
		.. interaction
		.. " | distance "
		.. FromWString(FormatDistance(candidate.distance))
		.. " | "
		.. faction
		.. suffix
	)
end

local function UpdateUi(best, count)
	if not best then
		ClearUi()
		return
	end

	state.best = best
	if state.status then
		state.status:SetVal("prefix", userMods.ToWString("FANTOME A VERIFIER : "))
		state.status:SetVal("name", best.nameW)
		state.status:Show(true)
	end

	if state.details then
		state.details:SetVal("value", CandidateDetails(best, count))
		state.details:Show(true)
	end

	local announceKey = tostring(best.id) .. ":" .. best.name
	if state.lastAnnouncedKey ~= announceKey then
		state.lastAnnouncedKey = announceKey
		LogToChat("Candidat fantome niveau 99: " .. best.name .. " (" .. FromWString(FormatDistance(best.distance)) .. ")")
	end

	HighlightCandidate(best)
	AttachArrow(best)
end

local function RefreshCandidates()
	local best
	local count = 0

	for id in pairs(state.active) do
		if SafeCall(object.IsExist, id) then
			local candidate = IsCandidate(id)
			if candidate then
				count = count + 1
				if not best or candidate.score > best.score then
					best = candidate
				end
			end
		else
			state.active[id] = nil
		end
	end

	UpdateUi(best, count)
end

local function FullRefresh()
	RefreshKnownObjects()
	RefreshCandidates()
end

local function OnUnitsChanged(params)
	if params then
		RememberList(params.spawned)
		if params.despawned then
			for _, id in pairs(params.despawned) do
				state.active[id] = nil
			end
		end
	end
	RefreshCandidates()
end

local function OnObjectChanged(params)
	if params then
		RememberId(params.objectId or params.unitId or params.id)
	end
	RefreshCandidates()
end

local function OnZoneChanged()
	state.active = {}
	state.best = nil
	state.lastAnnouncedKey = nil
	DetachArrow()
	EnableNpcDetectors()
	FullRefresh()
end

local function OnSecondTimer()
	state.secondTick = state.secondTick + 1
	FullRefresh()
	if state.best and state.secondTick % 3 == 0 then
		HighlightCandidate(state.best)
		AttachArrow(state.best)
	end
end

local function RegisterHandlers()
	common.RegisterEventHandler(OnSecondTimer, "EVENT_SECOND_TIMER")
	common.RegisterEventHandler(OnUnitsChanged, "EVENT_UNITS_CHANGED")
	common.RegisterEventHandler(OnZoneChanged, "EVENT_AVATAR_CLIENT_ZONE_CHANGED")
	common.RegisterEventHandler(OnZoneChanged, "EVENT_AVATAR_ZONE_CHANGED")
	common.RegisterEventHandler(OnZoneChanged, "EVENT_AVATAR_MAP_CHANGED")
	common.RegisterEventHandler(OnObjectChanged, "EVENT_OBJECT_NAME_CHANGED")
	common.RegisterEventHandler(OnObjectChanged, "EVENT_UNIT_LEVEL_CHANGED")
	common.RegisterEventHandler(OnObjectChanged, "EVENT_UNIT_FACTION_CHANGED")
	common.RegisterEventHandler(OnObjectChanged, "EVENT_OBJECT_DETECTOR_LIST_CHANGED")
end

local function Init()
	SetupTextWidgets()
	PrepareKnownNames()
	EnableNpcDetectors()
	RegisterHandlers()
	FullRefresh()
	LogToChat("scan continu actif")
end

if avatar.IsExist() then
	Init()
else
	common.RegisterEventHandler(Init, "EVENT_AVATAR_CREATED")
end
