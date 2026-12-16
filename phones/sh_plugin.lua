local PLUGIN = PLUGIN

PLUGIN.name = "Phones"
PLUGIN.author = "claire"
PLUGIN.description = "Helix phones with SIM cards, calls, messages, music and a notice board."

ix.phones = ix.phones or {}
local PHONE = ix.phones

PHONE.MaxSMS = 160
PHONE.MaxTracks = 50
PHONE.HearRange = 400

ix.config.Add("phoneAutoSim", false, "Give a phone a SIM card the first time it is taken out.", nil, {
	category = "Phones"
})
ix.config.Add("phoneNumberChange", true, "Whether players may choose their own phone number.", nil, {
	category = "Phones"
})
ix.config.Add("phoneMsgKeep", 60, "Messages kept per number.", nil, {
	data = { min = 10, max = 200 },
	category = "Phones"
})
ix.config.Add("phoneMsgDays", 0, "Delete messages after this many days. 0 keeps them forever.", nil, {
	data = { min = 0, max = 365 },
	category = "Phones"
})
ix.config.Add("phoneBoardEnabled", true, "Whether the notice board accepts new notices.", nil, {
	category = "Phones"
})
ix.config.Add("phoneBoardMax", 20, "Notices kept on the board.", nil, {
	data = { min = 1, max = 50 },
	category = "Phones"
})
ix.config.Add("phoneBoardCooldown", 30, "Seconds between notices from one player.", nil, {
	data = { min = 0, max = 600 },
	category = "Phones"
})
ix.config.Add("phoneNetEnabled", true, "Whether the net app is available on phones.", nil, {
	category = "Phones"
})
ix.config.Add("phoneNetName", "C17 Net", "Display name of the net app and its system sender.", nil, {
	data = { type = "string" },
	category = "Phones"
})
ix.config.Add("phoneWelcomeSim", "Your SIM card is active. Your number is {number}.", "Message sent to a new number when its SIM is activated. Use {number} for the number.", nil, {
	data = { type = "string" },
	category = "Phones"
})
ix.config.Add("phoneWelcomeNumber", "Your number is now {number}. Messages to your old number do not follow you.", "Message sent after a player changes their number. Use {number} for the new number.", nil, {
	data = { type = "string" },
	category = "Phones"
})

function PHONE.NetName()
	return ix.config.Get("phoneNetName", "C17 Net")
end

function PHONE.NetEnabled()
	return ix.config.Get("phoneNetEnabled", true) == true
end

function PHONE.FormatServiceText(template, number)
	template = tostring(template or "")

	if number ~= nil then
		template = template:gsub("{number}", PHONE.FormatNumber(number))
	end

	return template
end

PHONE.Themes = {
	colour = { bg = Color(204, 212, 216), ink = Color(18, 26, 44), dim = Color(104, 116, 132),
		hi = Color(34, 60, 116), hiInk = Color(236, 240, 244), accent = Color(190, 112, 36) },
	amber = { bg = Color(26, 20, 12), ink = Color(240, 160, 52), dim = Color(140, 92, 30),
		hi = Color(240, 160, 52), hiInk = Color(26, 20, 12), accent = Color(255, 208, 120) },
	mono = { bg = Color(146, 168, 112), ink = Color(22, 34, 20), dim = Color(84, 104, 66),
		hi = Color(22, 34, 20), hiInk = Color(146, 168, 112), accent = Color(22, 34, 20) },
}

PHONE.DefaultPages = {
	home = { title = "C17 NET", body = {
		"Welcome to the city network.",
		{ link = "bulletin", text = "City bulletin" },
		{ link = "rations", text = "Ration distribution" },
		{ link = "transit", text = "Transit status" },
		{ link = "board", text = "Notice board" },
		{ link = "about", text = "About this service" },
	} },
	bulletin = { title = "City bulletin", body = {
		"Curfew begins at nightfall. Remain in your assigned block.",
		"Report unregistered devices to the nearest checkpoint.",
		"Water service in the canal districts is suspended until further notice.",
		{ link = "home", text = "Back to start" },
	} },
	rations = { title = "Ration distribution", body = {
		"Distribution terminals open at the start of each work cycle.",
		"Bring your identification. One issue per citizen per cycle.",
		"Lost ration units are not replaced.",
		{ link = "home", text = "Back to start" },
	} },
	transit = { title = "Transit status", body = {
		"Trainstation plaza: open.",
		"Canal routes: closed.",
		"Outbound travel requires a relocation coupon.",
		{ link = "home", text = "Back to start" },
	} },
	about = { title = "About this service", body = {
		"C17 NET carries text pages, calls and short messages inside the city.",
		"Connections outside the city are not available.",
		{ link = "home", text = "Back to start" },
	} },
}

PHONE.Pages = PHONE.Pages or table.Copy(PHONE.DefaultPages)

function PHONE.FormatNumber(number)
	number = tostring(number or "")

	if #number == 7 then
		return number:sub(1, 3) .. "-" .. number:sub(4)
	end

	return number
end

function PHONE.ValidNumber(number)
	return isstring(number) and #number >= 3 and #number <= 10 and not number:find("%D")
end

function PHONE.ValidCustomNumber(number)
	return isstring(number) and number:match("^[2-9]%d%d%d%d%d%d$") ~= nil
end

function PHONE.YouTubeID(url)
	if not url or not url:find("youtu") then return end

	local id = url:match("[?&]v=([%w_%-]+)") or url:match("youtu%.be/([%w_%-]+)")
		or url:match("/embed/([%w_%-]+)") or url:match("/shorts/([%w_%-]+)")

	if id and #id == 11 then return id end
end

function PHONE.IsPhoneSWEP(weapon)
	return IsValid(weapon) and weapon.IsPhone == true
end

function PHONE.HasPhone(client)
	if not IsValid(client) then return false end

	for _, weapon in ipairs(client:GetWeapons()) do
		if weapon.IsPhone then return true end
	end

	return false
end

function PHONE.Held(client)
	if not IsValid(client) then return nil end

	local weapon = client:GetActiveWeapon()
	return IsValid(weapon) and weapon.IsPhone and weapon or nil
end

function PHONE.GetPhoneItem(client)
	if not IsValid(client) then return nil end

	if IsValid(client:GetCharacter()) then
		local inventory = client:GetCharacter():GetInventory()

		if inventory then
			local item = inventory:HasItemOfBase("base_phone")

			if item then return item end

			for _, invItem in pairs(inventory:GetItems()) do
				if invItem.isPhone then return invItem end
			end
		end
	end

	if PHONE.HasPhone(client) then
		for _, weapon in ipairs(client:GetWeapons()) do
			if weapon.IsPhone and weapon.ixItem then return weapon.ixItem end
		end
	end

	return nil
end

function PHONE.NumberOf(client)
	local item = PHONE.GetPhoneItem(client)
	return item and item:GetData("simNumber") or ""
end

function PHONE.GetPhoneItemByNumber(number)
	for _, item in pairs(ix.item.instances) do
		if istable(item) and item.isPhone and item:GetData("simNumber") == number then
			return item
		end
	end

	return nil
end

function PHONE.SetupDropHitbox(entity)
	if not IsValid(entity) then return end

	entity:PhysicsInitBox(Vector(-1.7, -1.7, -1.2), Vector(1.7, 1.7, 1.2))
	entity:SetCollisionBounds(Vector(-1.7, -1.7, -1.2), Vector(1.7, 1.7, 1.2))

	local phys = entity:GetPhysicsObject()

	if IsValid(phys) then
		phys:EnableMotion(true)
		phys:Wake()
	end
end

ix.command.Add("PhoneEdit", {
	description = "Open the phone editor.",
	superAdminOnly = true,
	OnCheckAccess = function(self, client)
		if CLIENT then
			return IsValid(client) and client:IsSuperAdmin()
		end

		return client:IsSuperAdmin()
	end,
	OnRun = function(self, client)
		if CLIENT then
			if IsValid(client) and client:IsSuperAdmin() then
				PHONE.OpenEditor()
			end

			return
		end

		if IsValid(client) and client:IsSuperAdmin() then
			net.Start("ixPhoneEditorOpen")
			net.Send(client)
		end
	end
})

ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_editor.lua")
ix.util.Include("cl_plugin.lua")
ix.util.Include("cl_apps.lua")
ix.util.Include("cl_audio.lua")
ix.util.Include("cl_game.lua")
ix.util.Include("cl_settings.lua")

