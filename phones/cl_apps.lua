local PHONE = ix.phones
local W = PHONE.W

PHONE.Icons = {
	calls = { "............", ".###........", ".####.......", ".####.......", "..###.......", "..###.......",
		"...###......", "....###..##.", ".....######.", "......#####.", ".......###..", "............" },
	messages = { "............", "............", "############", "##........##", "#.##....##.#", "#...####...#",
		"#....##....#", "#..........#", "#..........#", "############", "............", "............" },
	contacts = { "....####....", "...######...", "...######...", "...######...", "....####....", "............",
		"..########..", ".##########.", ".##########.", ".##########.", ".##########.", "............" },
	web = { "....####....", "..##.##.##..", ".#...##...#.", ".#..#..#..#.", "############", "#...#..#...#",
		"#...#..#...#", "############", ".#..#..#..#.", ".#...##...#.", "..##.##.##..", "....####...." },
	music = { "....########", "....########", "....#......#", "....#......#", "....#......#", "....#......#",
		"....#......#", ".####...####", "#####..#####", "#####..#####", ".###....###.", "............" },
	game = { "............", ".....##.....", "....####....", "..########..", ".##..##..##.", "####.##.####",
		".##..##..##.", "..########..", "....####....", ".....##.....", "............", "............" },
	notes = { ".#########..", ".#.......#..", ".#.#####.#..", ".#.......#..", ".#.#####.#..", ".#.......#..",
		".#.###...#..", ".#.......#..", ".#.......#..", ".#########..", "............", "............" },
	clock = { "....####....", "..##....##..", ".#....#...#.", ".#....#...#.", "#.....#....#", "#.....###..#",
		"#..........#", "#..........#", ".#........#.", ".#........#.", "..##....##..", "....####...." },
	settings = { "............", "..#.........", "#####.######", "..#.........", "............", ".......#....",
		"######.#####", ".......#....", "............", "....#.......", "###.#.######", "....#......." },
}

local function Ask(title, options)
	options.title = title
	PHONE.Push(PHONE.TextInput(options))
end

local function OpenCalls()
	PHONE.Push(PHONE.List({ title = "Calls", items = function()
		local items = {
			{ text = "Dial a number", action = function()
				Ask("Dial", { numeric = true, max = 10, done = PHONE.Dial })
			end }
		}

		for _, contact in ipairs(PHONE.data.contacts) do
			items[#items + 1] = {
				text = contact.name,
				right = "call",
				action = function() PHONE.Dial(contact.number) end
			}
		end

		for _, entry in ipairs(PHONE.log) do
			items[#items + 1] = {
				text = PHONE.NameFor(entry.number),
				right = entry.kind,
				action = function() PHONE.Dial(entry.number) end
			}
		end

		return items
	end }))
end

local function OpenThread(number)
	local screen = { title = PHONE.NameFor(number), left = "Reply", scroll = 0 }

	function screen:lines()
		local out = {}

		for _, message in ipairs(PHONE.sms) do
			local other = message.f == PHONE.number and message.t or message.f

			if other == number then
				local mine = message.f == PHONE.number

				for i, line in ipairs(PHONE.Wrap(message.x, W - 16)) do
					out[#out + 1] = { text = line, mine = mine, first = i == 1 }
				end

				out[#out + 1] = { gap = true }
			end
		end

		return out
	end

	function screen:draw()
		local theme = PHONE.T
		PHONE.unread[number] = nil

		local lines = self:lines()
		local rows = 9
		local maxScroll = math.max(0, #lines - rows)
		self.scroll = math.Clamp(self.scroll, 0, maxScroll)

		local first = maxScroll - self.scroll + 1

		for r = 0, rows - 1 do
			local line = lines[first + r]

			if line and not line.gap then
				local y = 29 + r * 13

				if line.mine then
					PHONE.Text(line.text, W - 4, y, theme.hi, TEXT_ALIGN_RIGHT)
				else
					PHONE.Text(line.text, 4, y, theme.ink)
				end
			end
		end

		if #lines == 0 then PHONE.Text("No messages yet", W / 2, 70, theme.dim, TEXT_ALIGN_CENTER) end
	end

	function screen:key(key)
		if key == "up" then
			self.scroll = self.scroll + 1
			return true
		end

		if key == "down" then
			self.scroll = self.scroll - 1
			return true
		end

		if key == "ok" then
			Ask("To " .. PHONE.NameFor(number), {
				max = PHONE.MaxSMS,
				done = function(text) PHONE.SendSMS(number, text) end
			})
			return true
		end
	end

	PHONE.Push(screen)
end

PHONE.OpenThread = OpenThread

local function NewMessage()
	Ask("Send to number", {
		numeric = true,
		max = 10,
		done = function(number)
			if not PHONE.ValidNumber(number) then return PHONE.Toast("Not a valid number") end

			Ask("To " .. PHONE.NameFor(number), {
				max = PHONE.MaxSMS,
				done = function(text)
					PHONE.SendSMS(number, text)
					OpenThread(number)
				end
			})
		end
	})
end

local function OpenMessages()
	PHONE.Push(PHONE.List({ title = "Messages", items = function()
		local items = { { text = "New message", action = NewMessage } }

		for _, convo in ipairs(PHONE.Conversations()) do
			local unread = PHONE.unread[convo.number]

			items[#items + 1] = {
				text = PHONE.NameFor(convo.number),
				right = unread and ("(" .. unread .. ")") or nil,
				action = function() OpenThread(convo.number) end
			}
		end

		return items
	end }))
end

local function OpenContact(contact)
	PHONE.Push(PHONE.List({
		title = contact.name,
		items = {
			{
				text = "Call",
				right = PHONE.FormatNumber(contact.number),
				action = function() PHONE.Dial(contact.number) end
			},
			{
				text = "Message",
				action = function() OpenThread(contact.number) end
			},
			{
				text = "Delete",
				action = function()
					table.RemoveByValue(PHONE.data.contacts, contact)
					PHONE.SaveData()
					PHONE.Pop()
				end
			}
		}
	}))
end

local function OpenContacts()
	PHONE.Push(PHONE.List({ title = "Contacts", items = function()
		local items = {
			{
				text = "Add contact",
				action = function()
					Ask("Name", {
						max = 18,
						done = function(name)
							if name == "" then return end

							Ask("Number", {
								numeric = true,
								max = 10,
								done = function(number)
									if not PHONE.ValidNumber(number) then return PHONE.Toast("Not a valid number") end

									table.insert(PHONE.data.contacts, { name = name, number = number })
									table.sort(PHONE.data.contacts, function(a, b) return a.name:lower() < b.name:lower() end)
									PHONE.SaveData()
								end
							})
						end
					})
				end
			}
		}

		for _, contact in ipairs(PHONE.data.contacts) do
			items[#items + 1] = {
				text = contact.name,
				action = function() OpenContact(contact) end
			}
		end

		return items
	end }))
end

net.Receive("ixPhonePages", function()
	local pages = net.ReadTable()

	if istable(pages) then
		PHONE.Pages = pages
	end
end)

net.Receive("ixPhoneBoard", function()
	local list = {}

	for i = 1, net.ReadUInt(8) do
		list[i] = { n = net.ReadString(), x = net.ReadString() }
	end

	PHONE.board = list
	hook.Run("ixPhoneBoardUpdated")
end)

local function BoardOpen()
	return ix.config.Get("phoneBoardEnabled", true)
end

local function NetScheme()
	return PHONE.NetName():lower():gsub("%s+", "") .. "://"
end

local function PageBody(id)
	if id == "board" then
		local body = { BoardOpen() and { post = true, text = "Post a notice" } or "Posting is closed." }

		for _, entry in ipairs(PHONE.board) do
			body[#body + 1] = PHONE.FormatNumber(entry.n) .. ": " .. entry.x
		end

		if #PHONE.board == 0 then
			body[#body + 1] = "No notices yet."
		end

		body[#body + 1] = { link = "home", text = "Back to start" }
		return "Notice board", body
	end

	local page = PHONE.Pages[id] or {
		title = "Not found",
		body = { "This page is not on the city network.", { link = "home", text = "Back to start" } }
	}

	return page.title, page.body
end

local function OpenWeb()
	if not PHONE.NetEnabled() then
		PHONE.Toast("No net service here")
		return
	end

	local ROWS = 8
	local screen = { history = {}, top = 1 }

	screen.title = function(self) return NetScheme() .. self.page end
	screen.left = "Open"

	local function IsActive(row)
		return row and (row.link or row.post)
	end

	function screen:rows()
		local _, body = PageBody(self.page)
		local rows = {}

		for _, line in ipairs(body) do
			if istable(line) then
				rows[#rows + 1] = { text = line.text, link = line.link, post = line.post }
			else
				for _, wrapped in ipairs(PHONE.Wrap(line, W - 8)) do
					rows[#rows + 1] = { text = wrapped }
				end

				rows[#rows + 1] = { text = "" }
			end
		end

		return rows
	end

	function screen:show(id)
		self.page, self.top, self.sel = id, 1, nil

		local rows = self:rows()

		for i = 1, math.min(ROWS, #rows) do
			if IsActive(rows[i]) then
				self.sel = i
				break
			end
		end
	end

	function screen:go(id)
		table.insert(self.history, self.page)
		self:show(id)
	end

	function screen:draw()
		local theme = PHONE.T
		local rows = self:rows()

		for r = 0, ROWS - 1 do
			local row = rows[self.top + r]
			if not row then break end

			local y = 42 + r * 13
			local selected = self.top + r == self.sel

			if selected then PHONE.Rect(0, y, W, 13, theme.hi) end

			if IsActive(row) then
				PHONE.Text("> " .. PHONE.Fit(row.text, W - 18), 4, y + 1, selected and theme.hiInk or theme.hi)
			else
				PHONE.Text(row.text, 4, y + 1, theme.ink)
			end
		end
	end

	function screen:key(key)
		local rows = self:rows()

		if key == "up" or key == "down" then
			local down = key == "down"
			local current = self.sel or (down and self.top - 1 or self.top + ROWS)
			local target

			if down then
				for i = current + 1, #rows do
					if IsActive(rows[i]) then target = i break end
				end
			else
				for i = current - 1, 1, -1 do
					if IsActive(rows[i]) then target = i break end
				end
			end

			local function Turn(top)
				self.top = top

				if self.sel and (self.sel < top or self.sel >= top + ROWS) then
					self.sel = nil
				end

				if target and target >= top and target < top + ROWS then
					self.sel = target
				end
			end

			if target and target >= self.top and target < self.top + ROWS then
				self.sel = target
			elseif down and self.top + ROWS <= #rows then
				Turn(math.min(self.top + ROWS - 1, #rows - ROWS + 1))
			elseif not down and self.top > 1 then
				Turn(math.max(1, self.top - (ROWS - 1)))
			end

			return true
		end

		if key == "ok" then
			local row = self.sel and rows[self.sel]

			if row and row.link then
				self:go(row.link)
			elseif row and row.post then
				if PHONE.number == "" then
					PHONE.Toast("Insert a SIM card")
				else
					Ask("Notice", {
						max = 120,
						done = function(text)
							if text == "" then return end

							net.Start("ixPhoneBoardPost")
								net.WriteString(text)
							net.SendToServer()
						end
					})
				end
			end

			return true
		end

		if key == "back" and #self.history > 0 then
			self:show(table.remove(self.history))
			return true
		end
	end

	screen:show("home")
	PHONE.Push(screen)
end


local function PlayTrack(index)
	net.Start("ixPhoneMusicPlay")
		net.WriteUInt(index, 8)
	net.SendToServer()
end

local function IsAdmin()
	return IsValid(LocalPlayer()) and LocalPlayer():IsAdmin()
end

local volumeConVar = GetConVar("ix_phone_volume")

local function OpenMusic()
	PHONE.Push(PHONE.List({
		title = function() return "Music  vol " .. volumeConVar:GetInt() end,
		left = "Play",
		empty = "No tracks yet",
		items = function()
			local music, items = PHONE.music, {}

			for i, track in ipairs(music.list) do
				items[#items + 1] = {
					text = track.title,
					right = music.playing == i and "playing" or nil,
					index = i,
					action = function() PlayTrack(music.playing == i and 0 or i) end
				}
			end

			if IsAdmin() then
				items[#items + 1] = {
					text = "+ Add track (admin)",
					action = function()
						Ask("Track title", {
							max = 40,
							done = function(title)
								if title == "" then return end

								Ask("YouTube or mp3 link", {
									max = 200,
									done = function(url)
										if not url:find("^https?://") then return PHONE.Toast("Link must start with http") end

										net.Start("ixPhoneMusicAdd")
											net.WriteString(title)
											net.WriteString(url)
										net.SendToServer()
									end
								})
							end
						})
					end
				}

				if #music.list > 0 then
					items[#items + 1] = {
						text = "- Remove a track (admin)",
						action = function()
							PHONE.Push(PHONE.List({ title = "Remove which?", left = "Remove", items = function()
								local out = {}

								for i, track in ipairs(PHONE.music.list) do
									out[i] = {
										text = track.title,
										action = function()
											net.Start("ixPhoneMusicDel")
												net.WriteUInt(i, 8)
											net.SendToServer()
											PHONE.Pop()
										end
									}
								end

								return out
							end }))
						end
					}
				end
			end

			return items
		end,
		key = function(self, key)
			if key == "left" or key == "right" then
				PHONE.StepVolume(key == "left" and -1 or 1)
				return true
			end
		end
	}))

	PHONE.Toast("Left / Right: volume", 2)
end

local function OpenNotes()
	PHONE.Push(PHONE.List({ title = "Notes", items = function()
		local items = {
			{
				text = "New note",
				action = function()
					Ask("Note", {
						max = 120,
						done = function(text)
							if text == "" then return end

							table.insert(PHONE.data.notes, 1, text)
							PHONE.SaveData()
						end
					})
				end
			}
		}

		for i, note in ipairs(PHONE.data.notes) do
			items[#items + 1] = {
				text = note,
				action = function()
					local lines = PHONE.Wrap(note, W - 8)

					PHONE.Push({
						title = "Note",
						left = "Delete",
						draw = function()
							for li, line in ipairs(lines) do
								PHONE.Text(line, 4, 16 + li * 13)
							end
						end,
						key = function(_, key)
							if key == "ok" then
								table.remove(PHONE.data.notes, i)
								PHONE.SaveData()
								PHONE.Pop()
								return true
							end
						end
					})
				end
			}
		end

		return items
	end }))
end


local function OpenClock()
	local screen = { title = "Clock", left = "Start", right = "Back", acc = 0 }
	screen.left = function(self) return self.started and "Stop" or "Start" end

	function screen:elapsed()
		return self.acc + (self.started and (RealTime() - self.started) or 0)
	end

	function screen:draw()
		local theme = PHONE.T

		PHONE.Text(os.date("%H:%M:%S"), W / 2, 34, theme.ink, TEXT_ALIGN_CENTER, "ixPhoneBig")
		PHONE.Text(os.date("%A %d %B"), W / 2, 58, theme.dim, TEXT_ALIGN_CENTER)
		PHONE.Rect(10, 78, W - 20, 1, theme.dim)
		PHONE.Text("Stopwatch", W / 2, 84, theme.dim, TEXT_ALIGN_CENTER)

		local elapsed = self:elapsed()
		PHONE.Text(string.format("%02d:%04.1f", math.floor(elapsed / 60), elapsed % 60), W / 2, 98, theme.ink, TEXT_ALIGN_CENTER, "ixPhoneBig")
		PHONE.Text("Left: reset", W / 2, 126, theme.dim, TEXT_ALIGN_CENTER)
	end

	function screen:key(key)
		if key == "ok" then
			if self.started then
				self.acc = self:elapsed()
				self.started = nil
			else
				self.started = RealTime()
			end

			return true
		end

		if key == "left" then
			self.acc, self.started = 0, nil
			return true
		end
	end

	PHONE.Push(screen)
end

local function OpenSettings()
	PHONE.Push(PHONE.List({ title = "Settings", left = "Change", items = function()
		return {
			{
				text = "My number",
				right = PHONE.number ~= "" and PHONE.FormatNumber(PHONE.number) or "no SIM"
			},
			{
				text = "Change number",
				action = function()
					if PHONE.number == "" then return PHONE.Toast("Insert a SIM card") end
					if not ix.config.Get("phoneNumberChange", true) then return PHONE.Toast("Not allowed here") end

					Ask("New number (7 digits)", {
						numeric = true,
						max = 7,
						done = function(number)
							if not PHONE.ValidCustomNumber(number) then return PHONE.Toast("7 digits, not 0 or 1 first") end

							net.Start("ixPhoneSetNumber")
								net.WriteString(number)
							net.SendToServer()
						end
					})
				end
			},
			{
				text = "Ringtone",
				right = PHONE.RingNames[PHONE.data.ring],
				action = function()
					PHONE.data.ring = PHONE.data.ring % #PHONE.RingNames + 1
					PHONE.SaveData()
				end
			},
			{
				text = "Key sounds",
				right = PHONE.data.keysound and "on" or "off",
				action = function()
					PHONE.data.keysound = not PHONE.data.keysound
					PHONE.SaveData()
				end
			},
			{
				text = "Music volume",
				right = tostring(volumeConVar:GetInt()),
				action = function()
					PHONE.StepVolume(1, true)
				end
			},
			{
				text = "Eject SIM card",
				action = function()
					if PHONE.number == "" then return PHONE.Toast("No SIM card inside") end

					net.Start("ixPhoneEject")
					net.SendToServer()
					PHONE.Toast("SIM card ejected")
				end
			}
		}
	end }))
end

local apps = {
	{ name = "Calls", icon = PHONE.Icons.calls, open = OpenCalls },
	{ name = "Messages", icon = PHONE.Icons.messages, open = OpenMessages },
	{ name = "Contacts", icon = PHONE.Icons.contacts, open = OpenContacts },
	{ name = function() return PHONE.NetName() end, icon = PHONE.Icons.web, open = OpenWeb, net = true },
	{ name = "Music", icon = PHONE.Icons.music, open = OpenMusic },
	{ name = "Scanner Run", icon = PHONE.Icons.game, open = function() PHONE.OpenGame() end },
	{ name = "Notes", icon = PHONE.Icons.notes, open = OpenNotes },
	{ name = "Clock", icon = PHONE.Icons.clock, open = OpenClock },
	{ name = "Settings", icon = PHONE.Icons.settings, open = OpenSettings }
}

local function VisibleApps()
	if PHONE.NetEnabled() then return apps end

	local visible = {}

	for _, app in ipairs(apps) do
		if not app.net then
			visible[#visible + 1] = app
		end
	end

	return visible
end

local function AppName(app)
	if isfunction(app.name) then return app.name() end
	return app.name
end

PHONE.Apps = apps

local home = { sel = 1, left = "Open", right = "" }

function home:draw()
	local theme = PHONE.T
	local visible = VisibleApps()

	self.sel = math.Clamp(self.sel, 1, #visible)

	PHONE.Text(AppName(visible[self.sel]), W / 2, 14, theme.ink, TEXT_ALIGN_CENTER, "ixPhoneBold")

	for i, app in ipairs(visible) do
		local x = 4 + ((i - 1) % 3) * 40
		local y = 29 + math.floor((i - 1) / 3) * 38
		local selected = i == self.sel

		if selected then PHONE.Rect(x, y, 40, 36, theme.hi) end

		PHONE.Icon(app.icon, x + 8, y + 6, 2, selected and theme.hiInk or theme.ink)
	end

	local unread = 0

	for _, n in pairs(PHONE.unread) do unread = unread + n end

	if unread > 0 then
		PHONE.Rect(4 + 40 + 28, 29 + 2, 10, 10, theme.accent)
		PHONE.Text(tostring(math.min(unread, 9)), 4 + 40 + 33, 29 + 1, theme.hiInk, TEXT_ALIGN_CENTER)
	end
end

function home:key(key)
	local visible = VisibleApps()
	local count = #visible

	self.sel = math.Clamp(self.sel, 1, count)

	local col, row = (self.sel - 1) % 3, math.floor((self.sel - 1) / 3)

	if key == "left" then
		col = (col - 1) % 3
	elseif key == "right" then
		col = (col + 1) % 3
	elseif key == "up" then
		row = (row - 1) % 3
	elseif key == "down" then
		row = (row + 1) % 3
	elseif key == "ok" then
		local app = visible[self.sel]

		if app then
			app.open()
		end

		return true
	end

	local nextSel = row * 3 + col + 1

	if nextSel > count then
		nextSel = count
	end

	self.sel = nextSel
	return true
end

PHONE.stack = { home }

