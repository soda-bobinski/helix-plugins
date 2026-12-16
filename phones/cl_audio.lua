local PHONE = ix.phones
local Audio = {}

PHONE.Audio = Audio
PHONE.music = PHONE.music or { list = {}, playing = 0, others = {} }

local players = {}
Audio.players = players

local function SetVolume(playerData, volume)
	playerData.vol = volume

	if IsValid(playerData.panel) then
		playerData.panel:QueueJavascript(string.format(
			"var f=document.getElementById('zp');var v=f&&f.contentDocument&&f.contentDocument.querySelector('video');"
				.. "if(v){v.muted=false;v.volume=%.3f;}", math.Clamp(volume, 0, 1)))
	elseif IsValid(playerData.channel) then
		playerData.channel:SetVolume(math.Clamp(volume, 0, 1))
	end
end

function Audio.Stop(key)
	local playerData = players[key]
	if not playerData then return end

	if IsValid(playerData.panel) then playerData.panel:Remove() end
	if IsValid(playerData.channel) then playerData.channel:Stop() end

	players[key] = nil
end

function Audio.Play(key, track, offset, volume)
	Audio.Stop(key)

	local playerData = { vol = volume }
	players[key] = playerData

	offset = math.max(0, math.floor(offset or 0))

	local videoID = PHONE.YouTubeID(track.url)

	if videoID then
		local panel = vgui.Create("DHTML")
		panel:SetSize(320, 180)
		panel:SetPos(0, 0)
		panel:SetPaintedManually(true)
		panel:SetMouseInputEnabled(false)
		panel:SetKeyboardInputEnabled(false)

		local src = "https://www.youtube-nocookie.com/embed/" .. videoID .. "?autoplay=1&mute=1&controls=0&start=" .. offset
		panel:OpenURL("https://www.youtube-nocookie.com/robots.txt")

		panel.OnDocumentReady = function(pnl)
			if pnl.zLoaded then return end

			pnl.zLoaded = true
			pnl:QueueJavascript("document.documentElement.innerHTML='<body style=\"margin:0;background:#000\">"
				.. "<iframe id=\"zp\" width=\"320\" height=\"180\" frameborder=\"0\" allow=\"autoplay; encrypted-media\" src=\""
				.. src .. "\"></iframe></body>';")
		end

		playerData.panel = panel
	else
		sound.PlayURL(track.url, "noblock noplay", function(channel)
			if players[key] ~= playerData or not IsValid(channel) then
				if IsValid(channel) then channel:Stop() end
				return
			end

			playerData.channel = channel

			if offset > 0 then channel:SetTime(offset) end

			channel:SetVolume(math.Clamp(playerData.vol, 0, 1))
			channel:Play()
		end)
	end
end

local function MasterVolume()
	return PHONE.VolumeGain()
end

local hearOthers = GetConVar("ix_phone_hear_others")

net.Receive("ixPhoneMusicList", function()
	local list = {}

	for i = 1, net.ReadUInt(8) do
		list[i] = { title = net.ReadString(), url = net.ReadString() }
	end

	PHONE.music.list = list
end)

net.Receive("ixPhoneMusicState", function()
	local client, index, startTime = net.ReadEntity(), net.ReadUInt(8), net.ReadFloat()
	local music = PHONE.music

	if not IsValid(client) then
		music.playing, music.others = 0, {}

		for key in pairs(players) do
			Audio.Stop(key)
		end

		return
	end

	if client == LocalPlayer() then
		music.playing = index

		if index > 0 and music.list[index] then
			Audio.Play("self", music.list[index], CurTime() - startTime, MasterVolume())
		else
			Audio.Stop("self")
		end
	else
		music.others[client] = index > 0 and { i = index, start = startTime } or nil
	end
end)

timer.Create("ixPhoneAudio", 0.5, 0, function()
	local me = LocalPlayer()
	if not IsValid(me) then return end

	local music = PHONE.music

	if players.self then
		SetVolume(players.self, MasterVolume())
	end

	local best, bestDistance

	for client, state in pairs(music.others) do
		if not IsValid(client) or not client:Alive() then
			music.others[client] = nil
		else
			local distance = client:GetPos():Distance(me:GetPos())

			if hearOthers:GetBool() and distance < PHONE.HearRange and (not bestDistance or distance < bestDistance) then
				best, bestDistance = client, distance
			end
		end
	end

	local key = best and ("other" .. best:EntIndex()) or nil

	for k in pairs(players) do
		if k ~= "self" and k ~= key then Audio.Stop(k) end
	end

	if best then
		local state = music.others[best]
		local volume = MasterVolume() * 0.6 * (1 - bestDistance / PHONE.HearRange)

		if not players[key] or players[key].i ~= state.i then
			if music.list[state.i] then
				Audio.Play(key, music.list[state.i], CurTime() - state.start, volume)
				players[key].i = state.i
			end
		else
			SetVolume(players[key], volume)
		end
	end
end)
