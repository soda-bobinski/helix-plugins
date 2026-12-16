local PHONE = ix.phones

local function SendAdmin(action, fill)
	net.Start("ixPhoneAdmin")
		net.WriteString(action)

		if fill then fill() end

	net.SendToServer()
end

local function IsAdmin()
	return IsValid(LocalPlayer()) and LocalPlayer():IsAdmin()
end

local function YourPhone(panel)
	panel:ClearControls()
	panel:SetName("Your phone")

	local label = panel:Help("")
	label.Think = function(self)
		local number = PHONE.number or ""
		local text = "Your number: " .. (number ~= "" and PHONE.FormatNumber(number) or "no SIM card")

		if self.zText ~= text then
			self.zText = text
			self:SetText(text)
		end
	end

	panel:Button("Choose a new number...").DoClick = function()
		Derma_StringRequest("Phones", "New number: 7 digits, not starting with 0 or 1", "", function(number)
			if not PHONE.ValidCustomNumber(number) then
				notification.AddLegacy("A number is 7 digits and does not start with 0 or 1", NOTIFY_ERROR, 4)
				return
			end

			net.Start("ixPhoneSetNumber")
				net.WriteString(number)
			net.SendToServer()
		end)
	end

	panel:NumSlider("Music volume", "ix_phone_volume", 0, 100, 0)
	panel:CheckBox("Hear music from other players' phones", "ix_phone_hear_others")

	local keys = panel:CheckBox("Key sounds")
	keys:SetChecked(PHONE.data.keysound)
	keys.OnChange = function(_, value)
		PHONE.data.keysound = value
		PHONE.SaveData()
	end

	local combo = panel:ComboBox("Ringtone")

	for i, name in ipairs(PHONE.RingNames) do
		combo:AddChoice(name, i, i == PHONE.data.ring)
	end

	combo.OnSelect = function(_, _, _, index)
		PHONE.data.ring = index
		PHONE.SaveData()
	end

	panel:Help("The same settings are in the phone's Settings app.")
end

local function ServerPage(panel)
	panel:ClearControls()
	panel:SetName("Phone server settings")

	local note = panel:Help("")
	local controls = {}

	local settings = {
		{ key = "phoneAutoSim", label = "Give players a SIM on first use", min = 0, max = 1, def = 0 },
		{ key = "phoneNumberChange", label = "Players may choose their own number", min = 0, max = 1, def = 1 },
		{ key = "phoneMsgKeep", label = "Messages kept per number", min = 10, max = 200, def = 60 },
		{ key = "phoneMsgDays", label = "Delete messages after (days, 0 = never)", min = 0, max = 365, def = 0 },
		{ key = "phoneBoardEnabled", label = "Notice board open for posting", min = 0, max = 1, def = 1 },
		{ key = "phoneBoardMax", label = "Notices kept on the board", min = 1, max = 50, def = 20 },
		{ key = "phoneBoardCooldown", label = "Seconds between notices", min = 0, max = 600, def = 30 },
		{ key = "phoneNetEnabled", label = "Net app enabled", min = 0, max = 1, def = 1 }
	}

	for _, setting in ipairs(settings) do
		local value = ix.config.Get(setting.key, setting.def)
		local control

		if setting.max == 1 then
			control = panel:CheckBox(setting.label)
			control:SetChecked(value == true or value == 1)
			control.OnChange = function(_, checked)
				SendAdmin("set", function()
					net.WriteString(setting.key)
					net.WriteFloat(checked and 1 or 0)
				end)
			end
		else
			control = panel:NumSlider(setting.label, nil, setting.min, setting.max, 0)
			control:SetValue(value)

			local ready = false
			timer.Simple(0.1, function() ready = true end)

			control.OnValueChanged = function(_, sliderValue)
				if not ready then return end

				timer.Create("ixPhoneAdmin_" .. setting.key, 0.6, 1, function()
					SendAdmin("set", function()
						net.WriteString(setting.key)
						net.WriteFloat(sliderValue)
					end)
				end)
			end
		end

		controls[#controls + 1] = control
	end

	panel:Help("")

	local netName = panel:Button("Net app name...")
	netName.DoClick = function()
		Derma_StringRequest("Phones", "Net app name", PHONE.NetName(), function(text)
			text = string.Trim(tostring(text or ""))
			if text == "" then return end

			SendAdmin("set_text", function()
				net.WriteString("phoneNetName")
				net.WriteString(text)
			end)
		end)
	end
	controls[#controls + 1] = netName

	local welcomeSim = panel:Button("New SIM message...")
	welcomeSim.DoClick = function()
		Derma_StringRequest("Phones", "Message sent to a new number when its SIM activates. Use {number}.", ix.config.Get("phoneWelcomeSim", ""), function(text)
			SendAdmin("set_text", function()
				net.WriteString("phoneWelcomeSim")
				net.WriteString(tostring(text or ""))
			end)
		end)
	end
	controls[#controls + 1] = welcomeSim

	local welcomeNumber = panel:Button("Number changed message...")
	welcomeNumber.DoClick = function()
		Derma_StringRequest("Phones", "Message sent after a number change. Use {number}.", ix.config.Get("phoneWelcomeNumber", ""), function(text)
			SendAdmin("set_text", function()
				net.WriteString("phoneWelcomeNumber")
				net.WriteString(tostring(text or ""))
			end)
		end)
	end
	controls[#controls + 1] = welcomeNumber

	local editPhones = panel:Button("Open phone editor (/phoneedit)")
	editPhones.DoClick = function()
		RunConsoleCommand("say", "/phoneedit")
	end
	controls[#controls + 1] = editPhones

	local clearMessages = panel:Button("Delete all messages...")
	clearMessages.DoClick = function()
		Derma_Query("Delete every message for every number?", "Phones", "Delete all",
			function() SendAdmin("clear_messages") end, "Cancel")
	end

	local clearBoard = panel:Button("Clear the notice board...")
	clearBoard.DoClick = function()
		Derma_Query("Remove every notice from the board?", "Phones", "Clear",
			function() SendAdmin("clear_board") end, "Cancel")
	end

	panel:Help("Notices on the board (newest first)")

	local list = vgui.Create("DListView")
	list:SetTall(160)
	list:SetMultiSelect(false)
	list:AddColumn("Number"):SetFixedWidth(70)
	list:AddColumn("Notice")
	panel:AddItem(list)

	local function Fill()
		if not IsValid(list) then return end

		list:Clear()

		for i, entry in ipairs(PHONE.board or {}) do
			list:AddLine(PHONE.FormatNumber(entry.n), entry.x).zIndex = i
		end
	end

	Fill()
	hook.Add("ixPhoneBoardUpdated", list, Fill)

	local remove = panel:Button("Remove the selected notice")
	remove.DoClick = function()
		local _, line = list:GetSelectedLine()

		if not line then return end

		SendAdmin("board_remove", function()
			net.WriteUInt(line.zIndex, 8)
		end)
	end

	controls[#controls + 1], controls[#controls + 2], controls[#controls + 3], controls[#controls + 4] =
		clearMessages, clearBoard, list, remove

	panel.Think = function(self)
		local admin = IsAdmin()

		if admin == self.zAdmin then return end

		self.zAdmin = admin
		note:SetText(admin and "You are an admin: changes apply to the server at once."
			or "Only admins can change these. The values below are the server's current settings.")

		for _, control in ipairs(controls) do
			control:SetEnabled(admin)
		end
	end
end

hook.Add("AddToolMenuCategories", "ixPhones", function()
	spawnmenu.AddToolCategory("Utilities", "Phones", "Phones")
end)

hook.Add("PopulateToolMenu", "ixPhones", function()
	spawnmenu.AddToolMenuOption("Utilities", "Phones", "ix_phones_you", "Your phone", "", "", YourPhone)
	spawnmenu.AddToolMenuOption("Utilities", "Phones", "ix_phones_server", "Server", "", "", ServerPage)
end)
