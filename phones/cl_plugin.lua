local PHONE = ix.phones
local W, H, SCALE = 128, 160, 3

PHONE.W, PHONE.H = W, H

surface.CreateFont("ixPhone", { font = "Tahoma", size = 11, weight = 500, antialias = false })
surface.CreateFont("ixPhoneBold", { font = "Tahoma", size = 11, weight = 800, antialias = false })
surface.CreateFont("ixPhoneBig", { font = "Tahoma", size = 20, weight = 800, antialias = false })
surface.CreateFont("ixPhoneHud", { font = "Tahoma", size = 18, weight = 700 })
surface.CreateFont("ixPhoneHudSmall", { font = "Tahoma", size = 14, weight = 500 })

CreateClientConVar("ix_phone_volume", "30", true, false, "Phone music volume, 0 to 100", 0, 100)
CreateClientConVar("ix_phone_hear_others", "1", true, false, "Hear music from other players' phones near you (0 = only your own)")

PHONE.VolumeSteps = { 0, 1, 2, 3, 5, 7, 10, 14, 20, 28, 38, 50, 65, 80, 100 }

function PHONE.VolumeGain(value)
	value = math.Clamp(value or GetConVar("ix_phone_volume"):GetFloat(), 0, 100) / 100
	return value * value
end

function PHONE.StepVolume(dir, wrap)
	local cur, steps = GetConVar("ix_phone_volume"):GetFloat(), PHONE.VolumeSteps
	local i = 1

	for k, v in ipairs(steps) do
		if v <= cur + 0.01 then i = k end
	end

	i = i + dir

	if wrap then
		i = (i - 1) % #steps + 1
	else
		i = math.Clamp(i, 1, #steps)
	end

	RunConsoleCommand("ix_phone_volume", tostring(steps[i]))
end

PHONE.stack = PHONE.stack or {}
PHONE.number = PHONE.number or ""
PHONE.sms = PHONE.sms or {}
PHONE.unread = PHONE.unread or {}
PHONE.call = PHONE.call or { state = "idle", number = "" }
PHONE.log = PHONE.log or {}
PHONE.T = PHONE.Themes.colour
PHONE.board = PHONE.board or {}

local DATA_FILE = "ix_phones/client.json"
local raw = file.Read(DATA_FILE, "DATA")
PHONE.data = istable(raw and util.JSONToTable(raw)) and util.JSONToTable(raw) or {}
PHONE.data.contacts = PHONE.data.contacts or {}
PHONE.data.notes = PHONE.data.notes or {}

if PHONE.data.keysound == nil then PHONE.data.keysound = true end

PHONE.data.ring = PHONE.data.ring or 1
PHONE.data.best = PHONE.data.best or 0

function PHONE.SaveData()
	file.CreateDir("ix_phones")
	file.Write(DATA_FILE, util.TableToJSON(PHONE.data))
end

function PHONE.NameFor(number)
	if number == "170" then return PHONE.NetName() end

	for _, contact in ipairs(PHONE.data.contacts) do
		if contact.number == number then return contact.name end
	end

	return PHONE.FormatNumber(number)
end

function PHONE.Text(text, x, y, color, align, font)
	draw.SimpleText(text, font or "ixPhone", x, y, color or PHONE.T.ink, align or TEXT_ALIGN_LEFT)
end

function PHONE.Rect(x, y, w, h, color)
	surface.SetDrawColor(color)
	surface.DrawRect(x, y, w, h)
end

function PHONE.Fit(text, width, font)
	surface.SetFont(font or "ixPhone")

	if surface.GetTextSize(text) <= width then return text end

	while #text > 1 and surface.GetTextSize(text .. "..") > width do
		text = text:sub(1, -2)
	end

	return text .. ".."
end

function PHONE.Wrap(text, width, font)
	surface.SetFont(font or "ixPhone")

	local lines, line = {}, ""

	for word in string.gmatch(text, "%S+") do
		while surface.GetTextSize(word) > width do
			local n = #word

			while n > 1 and surface.GetTextSize(word:sub(1, n)) > width do
				n = n - 1
			end

			if line ~= "" then
				lines[#lines + 1] = line
				line = ""
			end

			lines[#lines + 1] = word:sub(1, n)
			word = word:sub(n + 1)
		end

		local try = line == "" and word or (line .. " " .. word)

		if surface.GetTextSize(try) > width then
			lines[#lines + 1] = line
			line = word
		else
			line = try
		end
	end

	if line ~= "" then lines[#lines + 1] = line end

	return lines
end

function PHONE.Icon(rows, x, y, scale, color)
	surface.SetDrawColor(color)

	for r, row in ipairs(rows) do
		local c = 1

		while c <= #row do
			if row:byte(c) == 35 then
				local e = c

				while row:byte(e + 1) == 35 do e = e + 1 end

				surface.DrawRect(x + (c - 1) * scale, y + (r - 1) * scale, (e - c + 1) * scale, scale)
				c = e + 1
			else
				c = c + 1
			end
		end
	end
end

function PHONE.Top()
	return PHONE.stack[#PHONE.stack]
end

function PHONE.Push(screen)
	PHONE.stack[#PHONE.stack + 1] = screen

	if screen.enter then screen:enter() end
end

function PHONE.Pop()
	local screen = table.remove(PHONE.stack)

	if screen and screen.leave then screen:leave() end
end

function PHONE.Remove(screen)
	for i = #PHONE.stack, 1, -1 do
		if PHONE.stack[i] == screen then
			table.remove(PHONE.stack, i)

			if screen.leave then screen:leave() end
		end
	end
end

function PHONE.GoHome()
	while #PHONE.stack > 1 do PHONE.Pop() end
end

local toastText, toastEnd

function PHONE.Toast(text, duration)
	toastText, toastEnd = text, RealTime() + (duration or 2.5)
end

local function Label(screen, value)
	if isfunction(value) then return value(screen) end
	return value
end

function PHONE.Draw()
	local theme = PHONE.T
	local screen = PHONE.Top()

	PHONE.Rect(0, 0, W, H, theme.bg)

	if PHONE.number ~= "" then
		for i = 0, 3 do
			PHONE.Rect(3 + i * 3, 9 - i * 2, 2, 2 + i * 2, theme.ink)
		end
	else
		PHONE.Text("No SIM", 3, 0, theme.dim)
	end

	local unread = 0

	for _, n in pairs(PHONE.unread) do unread = unread + n end

	if unread > 0 then
		PHONE.Rect(50, 3, 10, 7, theme.accent)
		PHONE.Rect(51, 4, 8, 5, theme.bg)
		PHONE.Rect(53, 5, 4, 1, theme.accent)
	end

	if PHONE.music and PHONE.music.playing > 0 then
		PHONE.Rect(66, 3, 2, 7, theme.ink)
		PHONE.Rect(68, 3, 4, 2, theme.ink)
		PHONE.Rect(63, 8, 4, 3, theme.ink)
	end

	PHONE.Text(os.date("%H:%M"), W - 3, 0, theme.ink, TEXT_ALIGN_RIGHT)
	PHONE.Rect(0, 12, W, 1, theme.dim)

	if not screen then return end

	if screen.title then
		PHONE.Text(PHONE.Fit(Label(screen, screen.title), W - 6, "ixPhoneBold"), 3, 13, theme.ink, TEXT_ALIGN_LEFT, "ixPhoneBold")
		PHONE.Rect(0, 26, W, 1, theme.dim)
	end

	screen:draw()

	PHONE.Rect(0, 146, W, 14, theme.hi)

	local left, right = Label(screen, screen.left), Label(screen, screen.right)
	if left == nil then left = "Select" end
	if right == nil then right = "Back" end

	PHONE.Text(left, 3, 147, theme.hiInk, TEXT_ALIGN_LEFT, "ixPhoneBold")
	PHONE.Text(right, W - 3, 147, theme.hiInk, TEXT_ALIGN_RIGHT, "ixPhoneBold")

	if toastText and RealTime() < toastEnd then
		local lines = PHONE.Wrap(toastText, W - 24)
		local bh = #lines * 12 + 8
		local by = math.floor((H - bh) / 2)

		PHONE.Rect(6, by, W - 12, bh, theme.ink)
		PHONE.Rect(7, by + 1, W - 14, bh - 2, theme.bg)

		for i, line in ipairs(lines) do
			PHONE.Text(line, W / 2, by + 4 + (i - 1) * 12, theme.ink, TEXT_ALIGN_CENTER)
		end
	end
end

function PHONE.Press(key)
	local screen = PHONE.Top()
	if not screen then return end

	if PHONE.data.keysound then surface.PlaySound("zity17/phone/key.wav") end
	if screen.key and screen:key(key) then return end
	if key == "back" and #PHONE.stack > 1 then PHONE.Pop() end
end


function PHONE.List(options)
	local screen = {
		title = options.title,
		sel = 1,
		top = 1,
		left = options.left,
		right = options.right,
		enter = options.enter,
		leave = options.leave
	}

	local ROWS, RH, Y0 = 9, 13, 28

	function screen:items()
		local items = options.items
		if isfunction(items) then items = items() end
		return items or {}
	end

	function screen:draw()
		local theme, items = PHONE.T, self:items()
		self.sel = math.Clamp(self.sel, 1, math.max(#items, 1))

		if self.sel < self.top then self.top = self.sel end
		if self.sel >= self.top + ROWS then self.top = self.sel - ROWS + 1 end
		if #items == 0 then PHONE.Text(options.empty or "Nothing here", W / 2, 70, theme.dim, TEXT_ALIGN_CENTER) end

		for row = 0, ROWS - 1 do
			local item = items[self.top + row]
			if not item then break end

			local y = Y0 + row * RH
			local selected = self.top + row == self.sel

			if selected then PHONE.Rect(0, y, W, RH, theme.hi) end

			local rw = 0

			if item.right then
				surface.SetFont("ixPhone")
				rw = surface.GetTextSize(item.right) + 4
				PHONE.Text(item.right, W - 3, y + 1, selected and theme.hiInk or theme.dim, TEXT_ALIGN_RIGHT)
			end

			PHONE.Text(PHONE.Fit(item.text, W - 6 - rw), 3, y + 1, selected and theme.hiInk or theme.ink)
		end

		if #items > ROWS then
			local h = math.max(8, math.floor(ROWS * RH * ROWS / #items))
			local y = Y0 + math.floor((ROWS * RH - h) * (self.top - 1) / (#items - ROWS))
			PHONE.Rect(W - 2, y, 2, h, theme.dim)
		end
	end

	function screen:key(key)
		local items = self:items()

		if key == "up" then
			self.sel = self.sel > 1 and self.sel - 1 or math.max(#items, 1)
			return true
		end

		if key == "down" then
			self.sel = self.sel < #items and self.sel + 1 or 1
			return true
		end

		if key == "ok" then
			local item = items[self.sel]
			if item and item.action then item.action(item) end
			return true
		end

		if options.key then return options.key(self, key, items[self.sel]) end
	end

	return screen
end


function PHONE.TextInput(options)
	local screen = { title = options.title, left = "OK", right = "Cancel", text = options.text or "" }

	function screen:enter()
		local holder = vgui.Create("EditablePanel")
		holder:SetSize(1, 1)
		holder:SetPos(0, 0)
		holder:SetAlpha(0)
		holder:MakePopup()
		holder:SetMouseInputEnabled(false)

		local entry = vgui.Create("DTextEntry", holder)
		entry:SetSize(1, 1)
		entry:SetText(self.text)
		entry:SetCaretPos(#self.text)
		entry:RequestFocus()

		entry.AllowInput = function(panel, ch)
			if #panel:GetText() >= (options.max or 60) then return true end
			if options.numeric and not ch:find("%d") then return true end
		end

		entry.OnChange = function(panel)
			self.text = panel:GetText()
		end

		entry.OnEnter = function(panel)
			self.text = panel:GetText()
			self.finished = true
			PHONE.Remove(self)

			if options.done then options.done(string.Trim(self.text)) end
		end

		entry.OnKeyCodeTyped = function(panel, code)
			if code == KEY_ESCAPE or (code == KEY_BACKSPACE and panel:GetText() == "") then
				gui.HideGameUI()
				PHONE.Remove(self)
				return true
			elseif code == KEY_ENTER or code == KEY_PAD_ENTER then
				panel:OnEnter()
				return true
			end
		end

		entry.OnLoseFocus = function()
			timer.Simple(0, function()
				if not self.finished then PHONE.Remove(self) end
			end)
		end

		self.holder = holder
	end

	function screen:leave()
		self.finished = true
		if IsValid(self.holder) then self.holder:Remove() end
	end

	function screen:draw()
		local theme = PHONE.T

		PHONE.Rect(3, 30, W - 6, 100, theme.dim)
		PHONE.Rect(4, 31, W - 8, 98, theme.hiInk)

		local shown = self.text .. ((RealTime() % 1 < 0.5) and "_" or "")
		local lines = PHONE.Wrap(shown, W - 14)
		local start = math.max(1, #lines - 7)

		for i = start, #lines do
			PHONE.Text(lines[i], 7, 33 + (i - start) * 12, theme.ink)
		end

		PHONE.Text(#self.text .. "/" .. (options.max or 60), W - 4, 132, theme.dim, TEXT_ALIGN_RIGHT)
		PHONE.Text(self.text == "" and "Backspace: cancel" or "Type, then Enter", 4, 132, theme.dim)
	end

	function screen:key()
		return true
	end

	return screen
end

local renderTarget = GetRenderTarget("ix_phone_lcd", 512, 512)
local scaleMatrix = Matrix()
scaleMatrix:Scale(Vector(SCALE, SCALE, 1))

local materialCache = {}


hook.Add("PreDrawViewModel", "ixPhoneVMReset", function(vm, weapon, ply)
	if not IsValid(vm) or not IsValid(weapon) or not weapon.IsPhone then return end
	if not IsValid(ply) or ply ~= LocalPlayer() then return end

	vm:SetNoDraw(false)
	vm:SetModelScale(1, 0)

	if weapon.ViewModel and vm:GetModel() ~= weapon.ViewModel then
		vm:SetModel(weapon.ViewModel)
	end
end)

hook.Add("TFA_Holster", "ixPhoneAfterTFAHolster", function(weapon)
	local ply = LocalPlayer()
	if not IsValid(ply) then return end

	local active = ply:GetActiveWeapon()
	if not IsValid(active) or not active.IsPhone then return end

	ply:DrawViewModel(true)

	local hands = ply:GetHands()
	if IsValid(hands) then
		hands:SetNoDraw(false)
	end

	local vm = ply:GetViewModel()
	if IsValid(vm) then
		vm:SetNoDraw(false)
		vm:SetModelScale(1, 0)
	end

	if active.ResetViewModel then
		active:ResetViewModel()
	end
end)

hook.Add("PreRender", "ixPhoneScreen", function()
	local weapon = PHONE.Held(LocalPlayer())
	if not weapon then return end

	local materialName = weapon.ScreenMaterial

	if materialName then
		materialCache[materialName] = materialCache[materialName] or Material(materialName)
		materialCache[materialName]:SetTexture("$basetexture", renderTarget)
	end

	PHONE.T = PHONE.Themes[weapon.PhoneTheme or "colour"] or PHONE.Themes.colour

	render.PushRenderTarget(renderTarget)
	render.Clear(0, 0, 0, 255)
	cam.Start2D()
	render.PushFilterMag(TEXFILTER.POINT)
	render.PushFilterMin(TEXFILTER.POINT)
	cam.PushModelMatrix(scaleMatrix)

	local ok, err = pcall(PHONE.Draw)

	cam.PopModelMatrix()
	render.PopFilterMin()
	render.PopFilterMag()
	cam.End2D()
	render.PopRenderTarget()

	if not ok then ErrorNoHalt("[Phones] " .. tostring(err) .. "\n") end
end)


PHONE.HoldPose = {
	front = { Head1 = Angle(0, -26, 0), Neck1 = Angle(0, -10, 0) },
	ear = {}
}

PHONE.TP = {
	tilt = 65,
	front = Vector(10, 1.5, -11),
	ear = Vector(2.5, 3.4, 0.5),
	earTilt = 25,
	poleFront = Vector(-0.2, 0.7, -1),
	poleEar = Vector(0.3, 1, -0.7)
}

local posed = {}

function PHONE.HoldState(client)
	return posed[client]
end

local function ApplyPose(client, state)
	local seen = {}

	for _, which in ipairs({ "front", "ear" }) do
		for name in pairs(PHONE.HoldPose[which]) do seen[name] = true end
	end

	for name in pairs(state.bones or {}) do seen[name] = true end

	local grip = state.weapon and state.weapon.GripAngles or {}

	for name in pairs(grip) do seen[name] = true end

	state.bones = seen

	for name in pairs(seen) do
		local bone = client:LookupBone(grip[name] and name or ("ValveBiped.Bip01_" .. name))

		if bone then
			if grip[name] then
				client:ManipulateBoneAngles(bone, grip[name] * state.raise)
			else
				local front = PHONE.HoldPose.front[name] or angle_zero
				local earPose = PHONE.HoldPose.ear[name] or angle_zero
				client:ManipulateBoneAngles(bone, LerpAngle(state.ear, front, earPose) * state.raise)
			end
		end
	end
end

hook.Add("Think", "ixPhoneHold", function()
	for _, client in ipairs(player.GetAll()) do
		local weapon = client:Alive() and PHONE.Held(client)
		local state = posed[client]

		if weapon or state then
			state = state or { raise = 0, ear = 0 }
			posed[client] = state

			if weapon then state.weapon = weapon end

			if not client.ixPhoneArm then
				client.ixPhoneArm = true
				client:AddCallback("BuildBonePositions", function(ent)
					PHONE.AimArm(ent)
				end)
			end

			local out = weapon and CurTime() - weapon:GetDeployTime() >= 0
			state.raise = math.Approach(state.raise, out and 1 or 0, FrameTime() * 3.5)
			state.ear = math.Approach(state.ear, (weapon and client:GetNWBool("ixphone_atear")) and 1 or 0, FrameTime() * 2.5)

			local raise, ear = state.raise, state.ear
			state.raise, state.ear = raise * raise * (3 - 2 * raise), ear * ear * (3 - 2 * ear)
			ApplyPose(client, state)
			state.raise, state.ear = raise, ear

			if not weapon and raise == 0 then posed[client] = nil end
		end
	end
end)

local below = {}

local function Descendants(ent, bone)
	local key = ent:GetModel() .. "/" .. bone

	if below[key] then return below[key] end

	local out = {}

	local function Walk(b)
		out[#out + 1] = b

		for _, child in ipairs(ent:GetChildBones(b) or {}) do
			Walk(child)
		end
	end

	Walk(bone)
	below[key] = out

	return out
end

local function Turn(ent, bones, pivot, rotation)
	for _, bone in ipairs(bones) do
		local m = ent:GetBoneMatrix(bone)

		if m then
			local nm = rotation * m
			nm:SetTranslation(pivot + rotation * (m:GetTranslation() - pivot))
			ent:SetBoneMatrix(bone, nm)
		end
	end
end

local function Swing(from, to)
	local axis = from:Cross(to)
	local s = axis:Length()
	local rotation = Matrix()

	if s < 1e-5 then return rotation end

	axis:Div(s)

	local angle = Angle(0, 0, 0)
	angle:RotateAroundAxis(axis, math.deg(math.atan2(s, from:Dot(to))))
	rotation:SetAngles(angle)

	if (rotation * from):Dot(to) < (rotation:GetInverseTR() * from):Dot(to) then
		rotation = rotation:GetInverseTR()
	end

	return rotation
end

function PHONE.AimArm(client)
	local state = posed[client]
	local weapon = state and state.weapon

	if not state or state.raise <= 0 or not IsValid(weapon) or not weapon.HandOffset or not weapon.TPTarget then return end

	local bUpper, bForearm, bHand = client:LookupBone("ValveBiped.Bip01_R_UpperArm"), client:LookupBone("ValveBiped.Bip01_R_Forearm"), client:LookupBone("ValveBiped.Bip01_R_Hand")
	if not (bUpper and bForearm and bHand) then return end

	local mUpper, mForearm, mHand = client:GetBoneMatrix(bUpper), client:GetBoneMatrix(bForearm), client:GetBoneMatrix(bHand)
	if not (mUpper and mForearm and mHand) then return end

	local phoneMatrix, pole = weapon:TPTarget(client)
	if not phoneMatrix then return end

	local want = phoneMatrix * weapon.HandOffset:GetInverse()
	local k = state.raise * state.raise * (3 - 2 * state.raise)
	local S, E, Wpos = mUpper:GetTranslation(), mForearm:GetTranslation(), mHand:GetTranslation()
	local a, b = S:Distance(E), E:Distance(Wpos)
	local T = LerpVector(k, Wpos, want:GetTranslation())
	local d = T - S
	local dist = math.Clamp(d:Length(), math.abs(a - b) + 0.01, (a + b) * 0.999)

	d:Normalize()

	local x = (a * a - b * b + dist * dist) / (2 * dist)
	local h = math.sqrt(math.max(a * a - x * x, 0))
	local p = pole - d * pole:Dot(d)
	p:Normalize()

	local E2 = S + d * x + p * h
	Turn(client, Descendants(client, bUpper), S, Swing((E - S):GetNormalized(), (E2 - S):GetNormalized()))

	local E3, W3 = client:GetBoneMatrix(bForearm):GetTranslation(), client:GetBoneMatrix(bHand):GetTranslation()
	Turn(client, Descendants(client, bForearm), E3, Swing((W3 - E3):GetNormalized(), ((S + d * dist) - E3):GetNormalized()))

	local mHand3 = client:GetBoneMatrix(bHand)
	local cur, goal = Matrix(), Matrix()
	cur:SetAngles(mHand3:GetAngles())
	goal:SetAngles(LerpAngle(k, mHand3:GetAngles(), want:GetAngles()))
	Turn(client, Descendants(client, bHand), mHand3:GetTranslation(), goal * cur:GetInverseTR())
end


local CALL_WORD = { dialing = "Calling", incall = "On call" }

hook.Add("HUDPaint", "ixPhoneCallHud", function()
	local client = LocalPlayer()
	local call = PHONE.call

	if not PHONE.Held(client) or not client:GetNWBool("ixphone_atear") or not CALL_WORD[call.state] then return end

	local w, h = 260, 58
	local x, y = ScrW() - w - 24, ScrH() - h - 120

	surface.SetDrawColor(10, 12, 14, 205)
	surface.DrawRect(x, y, w, h)
	surface.SetDrawColor(255, 255, 255, 30)
	surface.DrawOutlinedRect(x, y, w, h)
	surface.SetDrawColor(200, 200, 200, 255)
	surface.DrawRect(x, y, 2, h)

	local line = CALL_WORD[call.state] .. "  " .. PHONE.NameFor(call.number)

	if call.state == "incall" then
		local t = math.floor(RealTime() - (call.since or RealTime()))
		line = line .. string.format("  %02d:%02d", math.floor(t / 60), t % 60)
	end

	draw.SimpleText(line, "ixPhoneHud", x + 14, y + 8, color_white)
	draw.SimpleText("Backspace or right click: hang up", "ixPhoneHudSmall", x + 14, y + 33, Color(170, 170, 170))
end)

local phoneKeys = {
	[KEY_UP] = "up",
	[KEY_DOWN] = "down",
	[KEY_LEFT] = "left",
	[KEY_RIGHT] = "right",
	[KEY_ENTER] = "ok",
	[KEY_PAD_ENTER] = "ok",
	[KEY_BACKSPACE] = "back"
}

local keysDown = {}

hook.Add("Think", "ixPhoneKeys", function()
	local active = PHONE.Held(LocalPlayer()) and not gui.IsGameUIVisible() and not vgui.GetKeyboardFocus()

	for code, name in pairs(phoneKeys) do
		local down = input.IsKeyDown(code)

		if active and down and not keysDown[code] then
			PHONE.Press(name)
		end

		keysDown[code] = down
	end
end)

hook.Add("PlayerBindPress", "ixPhoneKeys", function(client, _, _, code)
	if phoneKeys[code] and PHONE.Held(client) then return true end
end)

local function ReadSMS()
	return { f = net.ReadString(), t = net.ReadString(), x = net.ReadString(), d = net.ReadUInt(32) }
end

net.Receive("ixPhoneSync", function()
	PHONE.number = net.ReadString()
	PHONE.sms, PHONE.unread = {}, {}

	for _ = 1, net.ReadUInt(8) do
		PHONE.sms[#PHONE.sms + 1] = ReadSMS()
	end
end)

net.Receive("ixPhoneToast", function()
	PHONE.Toast(net.ReadString(), 3)
end)

net.Receive("ixPhoneSMS", function()
	local message = ReadSMS()
	PHONE.sms[#PHONE.sms + 1] = message

	if message.f ~= PHONE.number then
		PHONE.unread[message.f] = (PHONE.unread[message.f] or 0) + 1
		surface.PlaySound("zity17/phone/sms.wav")
		PHONE.Toast("Message from " .. PHONE.NameFor(message.f))
	end
end)

function PHONE.Conversations()
	local by, order = {}, {}

	for _, message in ipairs(PHONE.sms) do
		local other = message.f == PHONE.number and message.t or message.f

		if not by[other] then
			by[other] = { number = other, list = {} }
			order[#order + 1] = by[other]
		end

		local convo = by[other]
		convo.list[#convo.list + 1] = message
		convo.last = message
	end

	table.sort(order, function(a, b) return a.last.d > b.last.d end)
	return order
end


local REASONS = {
	busy = "Line busy",
	unavailable = "Not reachable",
	noanswer = "No answer",
	missed = "Missed call",
	nosim = "Insert a SIM card",
	self = "That is your own number",
	ended = "Call ended"
}

local RINGS = { "zity17/phone/ring1.wav", "zity17/phone/ring2.wav", "zity17/phone/ring3.wav" }
PHONE.RingNames = { "Trill", "Melody", "Discreet" }

net.Receive("ixPhoneCallState", function()
	local state, number, reason = net.ReadString(), net.ReadString(), net.ReadString()
	local was = PHONE.call

	PHONE.call = { state = state, number = number ~= "" and number or was.number, since = RealTime() }
	timer.Remove("ixPhoneRing")

	if state == "ringing" then
		local sound = RINGS[PHONE.data.ring] or RINGS[1]
		surface.PlaySound(sound)
		timer.Create("ixPhoneRing", 2.8, 0, function() surface.PlaySound(sound) end)
	elseif state == "dialing" then
		surface.PlaySound("zity17/phone/ringback.wav")
		timer.Create("ixPhoneRing", 4, 0, function() surface.PlaySound("zity17/phone/ringback.wav") end)
	end

	if state == "idle" and reason == "busy" then
		surface.PlaySound("zity17/phone/busy.wav")
	end

	if state == "idle" then
		if was.state ~= "idle" then
			table.insert(PHONE.log, 1, {
				number = was.number,
				kind = reason == "missed" and "Missed" or (was.dialed and "Dialed" or "Received")
			})

			while #PHONE.log > 20 do table.remove(PHONE.log) end
		end

		PHONE.Remove(PHONE.CallScreen)

		if REASONS[reason] then PHONE.Toast(REASONS[reason]) end
	else
		PHONE.call.dialed = state == "dialing" or was.dialed

		local found = false

		for _, screen in ipairs(PHONE.stack) do
			found = found or screen == PHONE.CallScreen
		end

		if not found then PHONE.Push(PHONE.CallScreen) end
	end
end)

function PHONE.Dial(number)
	if not PHONE.ValidNumber(number) then return PHONE.Toast("Not a valid number") end

	PHONE.call.number = number

	net.Start("ixPhoneCall")
		net.WriteString("dial")
		net.WriteString(number)
	net.SendToServer()
end

function PHONE.SendSMS(number, text)
	if PHONE.number == "" then return PHONE.Toast("Insert a SIM card") end
	if not PHONE.ValidNumber(number) or text == "" then return PHONE.Toast("Not sent") end

	net.Start("ixPhoneSMSSend")
		net.WriteString(number)
		net.WriteString(text)
	net.SendToServer()
end

PHONE.CallScreen = { title = "Call" }

local CALL_LABEL = { dialing = "Calling...", ringing = "Incoming call", incall = "Connected" }

function PHONE.CallScreen:draw()
	local theme, call = PHONE.T, PHONE.call

	PHONE.Text(CALL_LABEL[call.state] or "", W / 2, 40, theme.dim, TEXT_ALIGN_CENTER)
	PHONE.Text(PHONE.Fit(PHONE.NameFor(call.number), W - 8, "ixPhoneBig"), W / 2, 58, theme.ink, TEXT_ALIGN_CENTER, "ixPhoneBig")

	if call.state == "incall" then
		local t = math.floor(RealTime() - call.since)
		PHONE.Text(string.format("%02d:%02d", math.floor(t / 60), t % 60), W / 2, 90, theme.ink, TEXT_ALIGN_CENTER, "ixPhoneBold")
		PHONE.Text("Hold your voice key to talk", W / 2, 112, theme.dim, TEXT_ALIGN_CENTER)
	elseif (RealTime() * 2) % 2 < 1 then
		PHONE.Icon(PHONE.Icons.calls, W / 2 - 12, 92, 2, theme.accent)
	end
end

PHONE.CallScreen.left = function()
	return PHONE.call.state == "ringing" and "Answer" or ""
end

PHONE.CallScreen.right = "Hang up"

function PHONE.CallScreen:key(key)
	if key == "ok" and PHONE.call.state == "ringing" then
		net.Start("ixPhoneCall")
			net.WriteString("answer")
			net.WriteString("")
		net.SendToServer()
	elseif key == "back" then
		net.Start("ixPhoneCall")
			net.WriteString("hangup")
			net.WriteString("")
		net.SendToServer()
	end

	return true
end

