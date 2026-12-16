local PLUGIN = PLUGIN
local PHONE = ix.phones

for _, name in ipairs({
	"ixPhoneSync", "ixPhoneSMS", "ixPhoneSMSSend", "ixPhoneCall", "ixPhoneCallState",
	"ixPhoneMusicList", "ixPhoneMusicAdd", "ixPhoneMusicDel", "ixPhoneMusicPlay", "ixPhoneMusicState",
	"ixPhoneBoard", "ixPhoneBoardPost", "ixPhoneSetNumber", "ixPhoneToast", "ixPhoneAdmin", "ixPhoneEject",
	"ixPhonePages", "ixPhonePagesSave", "ixPhoneEditorOpen", "ixPhoneSetSIMNumber"
}) do
	util.AddNetworkString(name)
end

PHONE.db = PHONE.db or { sims = {}, sms = {}, playlist = {}, board = {}, pages = nil }
PHONE.db.sims = PHONE.db.sims or {}
PHONE.db.sms = PHONE.db.sms or {}
PHONE.db.playlist = PHONE.db.playlist or {}
PHONE.db.board = PHONE.db.board or {}

local calls = {}
PHONE.calls = calls

local function SaveDB()
	ix.data.Set("phonesDB", PHONE.db, true, true)
end

local function Dirty()
	timer.Create("ixPhoneSave", 5, 1, SaveDB)
end

local SanitizePages

function PLUGIN:LoadData()
	local db = ix.data.Get("phonesDB", nil, true, true) or {}

	PHONE.db = {
		sims = istable(db.sims) and db.sims or {},
		sms = istable(db.sms) and db.sms or {},
		playlist = istable(db.playlist) and db.playlist or {},
		board = istable(db.board) and db.board or {},
		pages = istable(db.pages) and db.pages or nil
	}

	PHONE.Pages = PHONE.db.pages and SanitizePages(PHONE.db.pages) or table.Copy(PHONE.DefaultPages)
	PHONE.db.pages = PHONE.Pages
end

function PLUGIN:SaveData()
	SaveDB()
end

local function Limited(client, key, delay)
	local limits = client.ixPhoneLimits or {}
	client.ixPhoneLimits = limits

	if (limits[key] or 0) > CurTime() then return true end

	limits[key] = CurTime() + delay
	return false
end

local function Clean(text, max)
	text = string.gsub(tostring(text or ""), "[%c]", " ")
	return string.Trim(string.sub(text, 1, max))
end

local function Toast(client, text)
	net.Start("ixPhoneToast")
		net.WriteString(text)
	net.Send(client)
end

local PAGE_ID_PATTERN = "^[%w_%-]+$"

function SanitizePages(pages)
	if not istable(pages) then return nil end

	local clean = {}
	local count = 0

	for id, page in pairs(pages) do
		count = count + 1
		if count > 64 then return nil end

		if not isstring(id) or not id:match(PAGE_ID_PATTERN) then return nil end
		if id == "board" then return nil end
		if not istable(page) then return nil end

		local title = Clean(page.title, 40)
		if title == "" then title = id end

		local body = {}
		local bodyCount = 0

		for _, line in ipairs(page.body or {}) do
			bodyCount = bodyCount + 1
			if bodyCount > 200 then return nil end

			if istable(line) then
				local link = Clean(line.link, 32)
				local text = Clean(line.text, 80)

				if link == "" or text == "" or not link:match(PAGE_ID_PATTERN) then return nil end

				body[#body + 1] = { link = link, text = text }
			else
				local text = Clean(line, 200)
				if #text > 0 then body[#body + 1] = text end
			end
		end

		clean[id] = { title = title, body = body }
	end

	if clean.home == nil then return nil end

	return clean
end

local function SendPages(to)
	net.Start("ixPhonePages")
		net.WriteTable(PHONE.Pages or {})

	if to then net.Send(to) else net.Broadcast() end
end

PHONE.SendPages = SendPages
PHONE.SanitizePages = SanitizePages

local function SimKey(client)
	return "s" .. (client:SteamID64() or client:UniqueID())
end

function PHONE.PlayerByNumber(number, exceptClient, exceptItem)
	if number == nil or number == "" then return nil end

	for _, client in ipairs(player.GetAll()) do
		if client ~= exceptClient then
			local item = PHONE.GetPhoneItem(client)

			if item and item ~= exceptItem and item:GetData("simNumber") == number then
				return client
			end
		end
	end

	return nil
end

function PHONE.NumberTaken(number)
	if number == "170" then return true end
	if PHONE.db.sms["n" .. number] ~= nil then return true end

	for _, v in pairs(PHONE.db.sims) do
		if v == number then return true end
	end

	for _, item in pairs(ix.item.instances) do
		if istable(item) and item.isPhone and item:GetData("simNumber") == number then return true end
	end

	for _, item in pairs(ix.item.instances) do
		if istable(item) and item.uniqueID == "sim_card" and item:GetData("simNumber") == number then return true end
	end

	return false
end

function PHONE.Sync(client)
	if not IsValid(client) then return end

	local number = PHONE.NumberOf(client)
	local box = PHONE.db.sms["n" .. number] or {}
	local first = math.max(1, #box - 39)

	net.Start("ixPhoneSync")
		net.WriteString(number)
		net.WriteUInt(#box - first + 1, 8)

		for i = first, #box do
			local message = box[i]
			net.WriteString(message.f)
			net.WriteString(message.t)
			net.WriteString(message.x)
			net.WriteUInt(message.d, 32)
		end
	net.Send(client)
end

function PHONE.RefreshPhone(client, phoneItem)
	if not IsValid(client) then return end

	phoneItem = phoneItem or PHONE.GetPhoneItem(client)
	if not phoneItem then return end

	PHONE.Sync(client)
end

local function Deliver(message)
	for _, number in ipairs(message.f == message.t and { message.f } or { message.f, message.t }) do
		if number ~= "170" then
			local box = PHONE.db.sms["n" .. number] or {}
			PHONE.db.sms["n" .. number] = box
			box[#box + 1] = message

			while #box > ix.config.Get("phoneMsgKeep", 60) do
				table.remove(box, 1)
			end

			local target = PHONE.PlayerByNumber(number)

			if target then
				net.Start("ixPhoneSMS")
					net.WriteString(message.f)
					net.WriteString(message.t)
					net.WriteString(message.x)
					net.WriteUInt(message.d, 32)
				net.Send(target)
			end
		end
	end

	Dirty()
end

local function CleanMessages()
	local keep = ix.config.Get("phoneMsgKeep", 60)
	local days = ix.config.Get("phoneMsgDays", 0)
	local cutoff = days > 0 and os.time() - days * 86400 or nil
	local changed = false

	for _, box in pairs(PHONE.db.sms) do
		local i = 1

		while box[i] do
			if cutoff and box[i].d < cutoff then
				table.remove(box, i)
				changed = true
			else
				i = i + 1
			end
		end

		while #box > keep do
			table.remove(box, 1)
			changed = true
		end
	end

	if changed then
		Dirty()

		for _, client in ipairs(player.GetAll()) do
			if client.ixPhoneSynced then PHONE.Sync(client) end
		end
	end
end

timer.Create("ixPhoneCleanup", 600, 0, CleanMessages)
timer.Simple(0, CleanMessages)

local function NewNumber()
	for _ = 1, 200 do
		local number = tostring(math.random(200, 999)) .. string.format("%04d", math.random(0, 9999))
		local used = PHONE.db.sms["n" .. number] ~= nil

		for _, v in pairs(PHONE.db.sims) do
			used = used or v == number
		end

		for _, item in pairs(ix.item.instances) do
			if istable(item) and item.isPhone and item:GetData("simNumber") == number then
				used = true
			end
		end

		if not used then return number end
	end
end

local function GiveNumber(client, phoneItem, number)
	local fresh = number == nil
	number = number or NewNumber()

	if not number then return nil end

	phoneItem:SetSIMNumber(number)
	PHONE.db.sims[SimKey(client)] = number
	Dirty()
	PHONE.Sync(client)

	if fresh then
		Deliver({
			f = "170",
			t = number,
			d = os.time(),
			x = PHONE.FormatServiceText(ix.config.Get("phoneWelcomeSim", ""), number)
		})
	end

	return number
end

PHONE.GiveNumber = GiveNumber
PHONE.GiveNewNumber = function(client, phoneItem)
	return GiveNumber(client, phoneItem)
end

function PHONE.OnDeploy(client)
	if not IsValid(client) or not client:IsPlayer() then return end

	local phoneItem = PHONE.GetPhoneItem(client)
	if not phoneItem then return end

	if phoneItem:GetData("simNumber") == nil or phoneItem:GetData("simNumber") == "" then
		local known = PHONE.db.sims[SimKey(client)]
		local knownTakenElsewhere = known and PHONE.PlayerByNumber(known, client, phoneItem) ~= nil

		if known and not knownTakenElsewhere then
			phoneItem:SetSIMNumber(known)
			PHONE.Sync(client)
		elseif ix.config.Get("phoneAutoSim", true) then
			GiveNumber(client, phoneItem)
		elseif not client.ixPhoneSynced then
			PHONE.Sync(client)
		end
	else
		PHONE.db.sims[SimKey(client)] = phoneItem:GetData("simNumber")
		Dirty()

		if not client.ixPhoneSynced then
			PHONE.Sync(client)
		end
	end

	client.ixPhoneSynced = true
end

function PHONE.EjectSIM(client, phoneItem)
	if not IsValid(client) then return false end

	phoneItem = phoneItem or PHONE.GetPhoneItem(client)
	if not phoneItem then return false end

	local number = phoneItem:GetData("simNumber") or ""
	if number == "" then return false end

	PHONE.EndCall(client, "ended")
	phoneItem:SetSIMNumber("")
	PHONE.db.sims[SimKey(client)] = nil
	Dirty()
	PHONE.Sync(client)

	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()

	if inventory then
		local x, y = inventory:Add("sim_card", 1, { simNumber = number })

		if x != false then
			client:EmitSound("buttons/lightswitch2.wav", 60, 120)
			client:Notify("SIM card ejected.")
			return true
		end
	end

	ix.item.Spawn("sim_card", client:EyePos() + client:GetAimVector() * 24, nil, nil, { simNumber = number })
	client:EmitSound("buttons/lightswitch2.wav", 60, 120)
	client:Notify("SIM card ejected.")
	return true
end


local function CallState(client, state, number, reason)
	if not IsValid(client) then return end

	local atEar = state == "dialing" or state == "incall"

	if client:GetNWBool("ixphone_atear") ~= atEar then
		client:SetNWBool("ixphone_atear", atEar)
	end

	net.Start("ixPhoneCallState")
		net.WriteString(state)
		net.WriteString(number or "")
		net.WriteString(reason or "")
	net.Send(client)
end

local function EndCall(client, reason, peerReason)
	local call = calls[client]
	if not call then return end

	calls[client] = nil
	CallState(client, "idle", "", reason)
	timer.Remove("ixPhoneRingSnd" .. client:EntIndex())

	local peer = call.peer

	if IsValid(peer) and calls[peer] and calls[peer].peer == client then
		calls[peer] = nil
		CallState(peer, "idle", "", peerReason or reason)
		timer.Remove("ixPhoneRing" .. peer:EntIndex())
		timer.Remove("ixPhoneRingSnd" .. peer:EntIndex())
	end

	timer.Remove("ixPhoneRing" .. client:EntIndex())
end

PHONE.EndCall = EndCall

local function Dial(client, number)
	if calls[client] then return end

	local mine = PHONE.NumberOf(client)
	if not mine or mine == "" then return CallState(client, "idle", number, "nosim") end
	if number == mine then return CallState(client, "idle", number, "self") end

	local peer = PHONE.PlayerByNumber(number)

	if not IsValid(peer) or not peer:Alive() or not PHONE.HasPhone(peer) then
		return CallState(client, "idle", number, "unavailable")
	end

	if calls[peer] then return CallState(client, "idle", number, "busy") end

	calls[client] = { peer = peer, state = "dialing" }
	calls[peer] = { peer = client, state = "ringing" }

	CallState(client, "dialing", number)
	CallState(peer, "ringing", mine)

	local function Ring()
		if not IsValid(peer) then return end

		local filter = RecipientFilter()
		filter:AddPAS(peer:GetPos())
		filter:RemovePlayer(peer)
		peer:EmitSound("zity17/phone/ring1.wav", 65, 100, 0.8, CHAN_AUTO, 0, 0, filter)
	end

	Ring()
	timer.Create("ixPhoneRingSnd" .. peer:EntIndex(), 2.8, 8, Ring)
	timer.Create("ixPhoneRing" .. client:EntIndex(), 25, 1, function()
		if IsValid(client) and calls[client] and calls[client].state == "dialing" then
			EndCall(client, "noanswer", "missed")
		end
	end)
end

local function Answer(client)
	local call = calls[client]
	if not call or call.state ~= "ringing" or not PHONE.Held(client) then return end

	local peer = call.peer

	if not IsValid(peer) or not calls[peer] then
		return EndCall(client, "ended")
	end

	call.state, calls[peer].state = "incall", "incall"
	timer.Remove("ixPhoneRing" .. peer:EntIndex())
	timer.Remove("ixPhoneRingSnd" .. peer:EntIndex())

	CallState(client, "incall", PHONE.NumberOf(peer))
	CallState(peer, "incall", PHONE.NumberOf(client))
end

PHONE.Dial, PHONE.Answer = Dial, Answer

net.Receive("ixPhoneCall", function(_, client)
	if Limited(client, "call", 0.4) then return end

	local action = net.ReadString()
	local number = net.ReadString()

	if action == "dial" then
		if not PHONE.ValidNumber(number) or not PHONE.HasPhone(client) then return end
		Dial(client, number)
	elseif action == "answer" then
		Answer(client)
	elseif action == "hangup" then
		EndCall(client, "ended")
	end
end)

hook.Add("PlayerDisconnected", "ixPhoneCalls", function(client)
	EndCall(client, "ended")
	calls[client] = nil
end)

hook.Add("PlayerDeath", "ixPhoneCalls", function(client)
	EndCall(client, "ended")
end)

hook.Add("PlayerCanHearPlayersVoice", "ixPhoneCalls", function(listener, talker)
	local call = calls[talker]

	if call and call.state == "incall" and call.peer == listener then
		return true, false
	end
end)


net.Receive("ixPhoneSMSSend", function(_, client)
	if Limited(client, "sms", 1.5) then return end

	local to = net.ReadString()
	local text = Clean(net.ReadString(), PHONE.MaxSMS)
	local from = PHONE.NumberOf(client)

	if not from or from == "" or not PHONE.HasPhone(client) or not PHONE.ValidNumber(to) or text == "" then return end

	Deliver({ f = from, t = to, x = text, d = os.time() })
end)

net.Receive("ixPhoneEject", function(_, client)
	if Limited(client, "eject", 2) then return end

	local phoneItem = PHONE.GetPhoneItem(client)
	if phoneItem then PHONE.EjectSIM(client, phoneItem) end
end)

net.Receive("ixPhoneSetNumber", function(_, client)
	if Limited(client, "setnum", 3) then return end

	local newNumber = net.ReadString()
	local phoneItem = PHONE.GetPhoneItem(client)
	local old = phoneItem and phoneItem:GetData("simNumber") or ""

	if not ix.config.Get("phoneNumberChange", true) then return Toast(client, "Changing numbers is turned off") end
	if not old or old == "" or not PHONE.HasPhone(client) then return Toast(client, "Insert a SIM card first") end
	if not PHONE.ValidCustomNumber(newNumber) then return Toast(client, "Use 7 digits, not starting with 0 or 1") end
	if newNumber == old then return Toast(client, "That is already your number") end
	if PHONE.NumberTaken(newNumber) then return Toast(client, "That number is taken") end

	EndCall(client, "ended")

	phoneItem:SetSIMNumber(newNumber)
	PHONE.db.sims[SimKey(client)] = newNumber
	Dirty()
	PHONE.Sync(client)

	Deliver({
		f = "170",
		t = newNumber,
		d = os.time(),
		x = PHONE.FormatServiceText(ix.config.Get("phoneWelcomeNumber", ""), newNumber)
	})

	Toast(client, "Your number is now " .. PHONE.FormatNumber(newNumber))
end)

local function SendPlaylist(to)
	net.Start("ixPhoneMusicList")
		net.WriteUInt(#PHONE.db.playlist, 8)

		for _, track in ipairs(PHONE.db.playlist) do
			net.WriteString(track.title)
			net.WriteString(track.url)
		end

	if to then net.Send(to) else net.Broadcast() end
end

net.Receive("ixPhoneMusicAdd", function(_, client)
	if not client:IsAdmin() or Limited(client, "madd", 1) then return end

	local title = Clean(net.ReadString(), 40)
	local url = Clean(net.ReadString(), 200)

	if title == "" or not url:find("^https?://[%w%-%.]+/") or #PHONE.db.playlist >= PHONE.MaxTracks then return end

	table.insert(PHONE.db.playlist, { title = title, url = url })
	Dirty()
	SendPlaylist()
end)

net.Receive("ixPhoneMusicDel", function(_, client)
	if not client:IsAdmin() or Limited(client, "mdel", 0.5) then return end

	local index = net.ReadUInt(8)
	if not PHONE.db.playlist[index] then return end

	table.remove(PHONE.db.playlist, index)
	Dirty()

	for _, p in ipairs(player.GetAll()) do p.ixPhoneTrack = nil end

	net.Start("ixPhoneMusicState")
		net.WriteEntity(NULL)
		net.WriteUInt(0, 8)
		net.WriteFloat(0)
	net.Broadcast()

	SendPlaylist()
end)

local function SetTrack(client, index)
	client.ixPhoneTrack = index > 0 and { i = index, start = CurTime() } or nil

	net.Start("ixPhoneMusicState")
		net.WriteEntity(client)
		net.WriteUInt(index, 8)
		net.WriteFloat(CurTime())
	net.Broadcast()
end

net.Receive("ixPhoneMusicPlay", function(_, client)
	if Limited(client, "mplay", 0.5) then return end

	local index = net.ReadUInt(8)
	if index > 0 and (not PHONE.db.playlist[index] or not PHONE.HasPhone(client)) then return end

	SetTrack(client, index)
end)

hook.Add("PlayerDeath", "ixPhoneMusic", function(client)
	if client.ixPhoneTrack then SetTrack(client, 0) end
end)

local function SendBoard(to)
	net.Start("ixPhoneBoard")
		net.WriteUInt(#PHONE.db.board, 8)

		for _, entry in ipairs(PHONE.db.board) do
			net.WriteString(entry.n)
			net.WriteString(entry.x)
		end

	if to then net.Send(to) else net.Broadcast() end
end

net.Receive("ixPhoneBoardPost", function(_, client)
	if not ix.config.Get("phoneBoardEnabled", true) then return Toast(client, "The notice board is closed") end
	if Limited(client, "board", ix.config.Get("phoneBoardCooldown", 30)) then return Toast(client, "Wait before posting again") end

	local text = Clean(net.ReadString(), 120)
	local number = PHONE.NumberOf(client)

	if text == "" or not number or number == "" or not PHONE.HasPhone(client) then return end

	table.insert(PHONE.db.board, 1, { n = number, x = text })

	while #PHONE.db.board > ix.config.Get("phoneBoardMax", 20) do
		table.remove(PHONE.db.board)
	end

	Dirty()
	SendBoard()
end)


net.Receive("ixPhoneAdmin", function(_, client)
	if not client:IsAdmin() then return end

	local action = net.ReadString()

	if Limited(client, "admin_" .. action, 0.2) then return end

	if action == "set" then
		local key = net.ReadString()
		local value = net.ReadFloat()

		local settings = {
			phoneAutoSim = { min = 0, max = 1 },
			phoneNumberChange = { min = 0, max = 1 },
			phoneMsgKeep = { min = 10, max = 200 },
			phoneMsgDays = { min = 0, max = 365 },
			phoneBoardEnabled = { min = 0, max = 1 },
			phoneBoardMax = { min = 1, max = 50 },
			phoneBoardCooldown = { min = 0, max = 600 },
			phoneNetEnabled = { min = 0, max = 1 }
		}

		local setting = settings[key]
		if not setting then return end

		value = math.Clamp(math.floor(value + 0.5), setting.min, setting.max)

		if setting.max == 1 then
			ix.config.Set(key, value ~= 0)
		else
			ix.config.Set(key, value)
		end

		if key == "phoneBoardMax" then
			while #PHONE.db.board > ix.config.Get("phoneBoardMax", 20) do
				table.remove(PHONE.db.board)
			end

			Dirty()
			SendBoard()
		elseif key == "phoneMsgKeep" or key == "phoneMsgDays" then
			CleanMessages()
		end
	elseif action == "set_text" then
		local key = net.ReadString()
		local value = Clean(net.ReadString(), 300)

		local textKeys = {
			phoneNetName = true,
			phoneWelcomeSim = true,
			phoneWelcomeNumber = true
		}

		if not textKeys[key] then return end

		if ix.config.stored[key] then
			ix.config.Set(key, value)
		end
	elseif action == "clear_messages" then
		PHONE.db.sms = {}
		Dirty()

		for _, p in ipairs(player.GetAll()) do PHONE.Sync(p) end

		Toast(client, "All messages deleted")
	elseif action == "clear_board" then
		PHONE.db.board = {}
		Dirty()
		SendBoard()
		Toast(client, "Notice board cleared")
	elseif action == "board_remove" then
		local index = net.ReadUInt(8)

		if PHONE.db.board[index] then
			table.remove(PHONE.db.board, index)
			Dirty()
			SendBoard()
		end
	end
end)

net.Receive("ixPhonePagesSave", function(_, client)
	if not client:IsSuperAdmin() or Limited(client, "pagesave", 0.5) then return end

	local pages = net.ReadTable()
	local clean = SanitizePages(pages)

	if not clean then
		Toast(client, "Pages rejected. Check ids, links and limits.")
		return
	end

	PHONE.Pages = clean
	PHONE.db.pages = clean
	Dirty()
	SendPages()
	Toast(client, "Net pages saved.")

net.Receive("ixPhoneSetSIMNumber", function(_, client)
	if not client:IsSuperAdmin() or Limited(client, "simedit", 0.5) then return end

	local itemID = net.ReadUInt(32)
	local number = net.ReadString()
	local item = ix.item.instances[itemID]

	if not item or item.uniqueID ~= "sim_card" then return end
	if not PHONE.ValidCustomNumber(number) then
		client:Notify("A number is 7 digits and does not start with 0 or 1.")
		return
	end

	for _, other in pairs(ix.item.instances) do
		if istable(other) and other ~= item and (other.isPhone or other.uniqueID == "sim_card") and other:GetData("simNumber") == number then
			client:Notify("That number is already in use.")
			return
		end
	end

	item:SetData("simNumber", number)
	client:Notify("SIM number set to " .. PHONE.FormatNumber(number) .. ".")
end)

end)

-- PhoneEdit is registered shared in sh_plugin.lua.


hook.Add("PlayerInitialSpawn", "ixPhoneSync", function(client)
	timer.Simple(5, function()
		if not IsValid(client) then return end

		SendPlaylist(client)
		SendBoard(client)
		SendPages(client)

		for _, p in ipairs(player.GetAll()) do
			if p.ixPhoneTrack then
				net.Start("ixPhoneMusicState")
					net.WriteEntity(p)
					net.WriteUInt(p.ixPhoneTrack.i, 8)
					net.WriteFloat(p.ixPhoneTrack.start)
				net.Send(client)
			end
		end
	end)
end)

ix.command.Add("PhoneGiveSIM", {
	description = "Give a SIM card to a phone or spawn one in front of a player.",
	adminOnly = true,
	arguments = {
		bit.bor(ix.type.player, ix.type.optional)
	},
	OnRun = function(self, client, target)
		local targetPlayer = target or client
		local phoneItem = PHONE.GetPhoneItem(targetPlayer)

		if phoneItem and (phoneItem:GetData("simNumber") or "") == "" then
			GiveNumber(targetPlayer, phoneItem)
			client:Notify("SIM card inserted. Number " .. PHONE.FormatNumber(PHONE.NumberOf(targetPlayer)) .. ".")
			return
		end

		local character = targetPlayer:GetCharacter()
		local inventory = character and character:GetInventory()

		if inventory then
			local ok = inventory:Add("sim_card", 1, {})

			if ok != false then
				client:Notify("SIM card given to " .. targetPlayer:Name() .. ".")
				return
			end
		end

		ix.item.Spawn("sim_card", targetPlayer:EyePos() + targetPlayer:GetAimVector() * 24)
		client:Notify("SIM card spawned in front of " .. targetPlayer:Name() .. ".")
	end
})

