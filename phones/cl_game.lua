local PHONE = ix.phones
local W = PHONE.W
local TOP, BOTTOM = 14, 145
local GAP, SPACING, SPEED, GRAVITY, LIFT = 46, 74, 46, 210, -92

function PHONE.OpenGame()
	local screen = {
		left = "Lift",
		right = "Quit",
		state = "ready",
		y = 70,
		vy = 0,
		score = 0,
		pylons = {},
		last = RealTime()
	}

	local function Reset()
		screen.state, screen.y, screen.vy, screen.score, screen.pylons = "ready", 70, 0, 0, {}

		for i = 1, 3 do
			screen.pylons[i] = {
				x = W + 30 + (i - 1) * SPACING,
				gap = math.random(TOP + 12, BOTTOM - GAP - 12)
			}
		end
	end

	Reset()

	function screen:draw()
		local theme = PHONE.T
		local now = RealTime()
		local dt = math.min(now - self.last, 0.05)
		self.last = now

		if self.state == "play" then
			self.vy = self.vy + GRAVITY * dt
			self.y = self.y + self.vy * dt

			for _, pylon in ipairs(self.pylons) do
				pylon.x = pylon.x - SPEED * dt

				if pylon.x < -14 then
					local far = 0

					for _, other in ipairs(self.pylons) do
						far = math.max(far, other.x)
					end

					pylon.x, pylon.gap, pylon.passed = far + SPACING, math.random(TOP + 12, BOTTOM - GAP - 12), nil
				end

				if not pylon.passed and pylon.x + 12 < 26 then
					pylon.passed = true
					self.score = self.score + 1
					surface.PlaySound("buttons/blip1.wav")
				end

				if pylon.x < 36 and pylon.x + 12 > 26 and (self.y < pylon.gap or self.y + 8 > pylon.gap + GAP) then
					self.state = "dead"
				end
			end

			if self.y < TOP or self.y + 8 > BOTTOM then
				self.state = "dead"
			end

			if self.state == "dead" then
				surface.PlaySound("buttons/button10.wav")

				if self.score > PHONE.data.best then
					PHONE.data.best = self.score
					PHONE.SaveData()
				end
			end
		end

		for _, pylon in ipairs(self.pylons) do
			local x = math.floor(pylon.x)
			PHONE.Rect(x, TOP, 12, pylon.gap - TOP, theme.ink)
			PHONE.Rect(x - 2, pylon.gap - 4, 16, 4, theme.ink)
			PHONE.Rect(x, pylon.gap + GAP, 12, BOTTOM - pylon.gap - GAP, theme.ink)
			PHONE.Rect(x - 2, pylon.gap + GAP, 16, 4, theme.ink)
		end

		local y = math.floor(self.y)
		PHONE.Rect(26, y + 2, 10, 4, theme.accent)
		PHONE.Rect(28, y, 6, 8, theme.accent)
		PHONE.Rect(34, y + 3, 2, 2, theme.bg)
		PHONE.Rect(22, y + 3, 4, 2, theme.ink)
		PHONE.Text(tostring(self.score), W / 2, TOP + 2, theme.ink, TEXT_ALIGN_CENTER, "ixPhoneBig")

		if self.state ~= "play" then
			PHONE.Rect(14, 56, W - 28, 44, theme.ink)
			PHONE.Rect(15, 57, W - 30, 42, theme.bg)
			PHONE.Text(self.state == "dead" and "Scanner down" or "Scanner Run", W / 2, 60, theme.ink, TEXT_ALIGN_CENTER, "ixPhoneBold")
			PHONE.Text("Best " .. PHONE.data.best, W / 2, 72, theme.dim, TEXT_ALIGN_CENTER)
			PHONE.Text("Enter to fly", W / 2, 84, theme.ink, TEXT_ALIGN_CENTER)
		end
	end

	function screen:key(key)
		if key == "ok" or key == "up" then
			if self.state == "dead" then
				Reset()
			else
				self.state = "play"
				self.vy = LIFT
			end

			return true
		end

		if key ~= "back" then return true end
	end

	PHONE.Push(screen)
end
