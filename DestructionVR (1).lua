local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local RADIUS = 3
local WALK_SPEED, RUN_SPEED, CROUCH_SPEED = 16, 28, 8
local RATE = 11025

local function synth(name, length, build, rate)
	rate = rate or RATE
	local count = math.floor(rate * length)
	local buf = table.create(count, 0)
	build(buf, count)
	local peak = 0.001
	for i = 1, count do
		peak = math.max(peak, math.abs(buf[i]))
	end
	local data = table.create(count, "")
	for i = 1, count do
		data[i] = string.pack("<i2", math.floor(buf[i] / peak * 30000))
	end
	local file = "Destruct_" .. name .. ".wav"
	writefile(file, "RIFF" .. string.pack("<I4", 36 + count * 2) .. "WAVEfmt " .. string.pack("<I4I2I2I4I4I2I2", 16, 1, 1, rate, rate * 2, 2, 16) .. "data" .. string.pack("<I4", count * 2) .. table.concat(data))
	return getcustomasset(file)
end

local function noise(buf, start, length, volume, smooth)
	local first = math.floor(start * RATE)
	local last = 0
	for i = 1, math.floor(length * RATE) do
		local index = first + i
		if index > #buf then
			break
		end
		last += ((math.random() * 2 - 1) - last) * smooth
		buf[index] += last * volume * math.exp(-5 * i / (length * RATE))
	end
end

local function ring(buf, start, length, volume, freq)
	local first = math.floor(start * RATE)
	for i = 1, math.floor(length * RATE) do
		local index = first + i
		if index > #buf then
			break
		end
		buf[index] += math.sin(2 * math.pi * freq * i / RATE) * volume * math.exp(-6 * i / (length * RATE))
	end
end

local function scatter(buf, amount, span, fn)
	for _ = 1, amount do
		local t = math.random() ^ 2 * span
		fn(buf, t, 1 - t / (span * 1.2))
	end
end

local builders = {
	stone = function(buf)
		noise(buf, 0, 0.09, 1.4, 0.8)
		noise(buf, 0.005, 0.25, 1, 0.12)
		ring(buf, 0, 0.12, 0.5, 90)
		scatter(buf, 90, 1, function(b, t, v)
			noise(b, t + 0.03, 0.008 + math.random() * 0.035, v * math.random() * 0.8, 0.15 + math.random() * 0.6)
		end)
	end,
	wood = function(buf)
		noise(buf, 0, 0.05, 1.4, 0.6)
		ring(buf, 0, 0.1, 0.7, 180 + math.random(0, 60))
		ring(buf, 0, 0.07, 0.5, 430 + math.random(0, 120))
		scatter(buf, 35, 0.6, function(b, t, v)
			noise(b, t + 0.02, 0.012, v, 0.5)
			ring(b, t + 0.02, 0.03, v * 0.4, math.random(250, 900))
		end)
	end,
	glass = function(buf)
		noise(buf, 0, 0.08, 1, 1)
		scatter(buf, 110, 0.9, function(b, t, v)
			ring(b, t, 0.03 + math.random() * 0.12, v * math.random() * 0.45, math.random(2500, 8000))
		end)
	end,
	metal = function(buf)
		noise(buf, 0, 0.04, 1.2, 0.9)
		for _, freq in { 213, 577, 1129, 1867, 2790 } do
			ring(buf, 0, 0.9, 0.35, freq + math.random(-20, 20))
		end
		scatter(buf, 20, 0.6, function(b, t, v)
			ring(b, t + 0.05, 0.08, v * 0.3, math.random(900, 3000))
		end)
	end,
	whoosh = function(buf, count)
		local last = 0
		for i = 1, count do
			local a = math.sin(math.pi * i / count)
			last += ((math.random() * 2 - 1) - last) * (0.03 + 0.2 * a)
			buf[i] = last * a * a
		end
	end,
}

builders.motor = function(buf, count)
	local last = 0
	for i = 1, count do
		local t = i / RATE
		last += ((math.random() * 2 - 1) - last) * 0.4
		local saw = (t * 95) % 1 * 2 - 1
		buf[i] = (saw * 0.7 + last) * (0.7 + 0.3 * math.sin(t * 2 * math.pi * 31)) * math.min(1, i / 500, (count - i) / 500)
	end
end

builders.zip = function(buf)
	local t = 0.01
	while t < 0.55 do
		noise(buf, t, 0.006, 0.6 + math.random() * 0.4, 0.75)
		ring(buf, t, 0.004, 0.2, 1800 + t * 2500)
		t += 0.014 - t * 0.014
	end
end

builders.rustle = function(buf)
	for i = 0, 11 do
		noise(buf, i * 0.035 + math.random() * 0.03, 0.05 + math.random() * 0.09, 0.3 + math.random() * 0.6, 0.12 + math.random() * 0.25)
	end
end

builders.thump = function(buf)
	ring(buf, 0, 0.18, 0.8, 75)
	noise(buf, 0, 0.14, 1.2, 0.07)
	noise(buf, 0.04, 0.2, 0.3, 0.2)
end

builders.clink = function(buf)
	for i = 0, 3 do
		local t = i * 0.06 + math.random() * 0.03
		ring(buf, t, 0.12, 0.4, math.random(1400, 2600))
		ring(buf, t, 0.08, 0.25, math.random(3100, 4800))
		noise(buf, t, 0.008, 0.5, 0.9)
	end
end

builders.clatter = function(buf)
	scatter(buf, 30, 0.8, function(b, t, v)
		noise(b, t, 0.01 + math.random() * 0.03, v * math.random(), 0.1 + math.random() * 0.3)
		ring(b, t, 0.03, v * 0.2, math.random(120, 600))
	end)
end

builders.squelch = function(buf)
	for i = 0, 6 do
		noise(buf, i * 0.04 + math.random() * 0.02, 0.07, 0.5 + math.random() * 0.6, 0.06 + math.random() * 0.1)
	end
	ring(buf, 0, 0.12, 0.4, 110)
end

-- male scream: rough vocal cords through a moving open-mouth throat
local SCREAM_RATE = 22050
builders.scream = function(buf, count)
	local base = math.random(250, 340)
	local phase, cycle, rough, breath, previous = 0, 0, 0, 0, 0
	local strength = 1
	local catch = 0.45 + math.random() * 0.3
	local formants = {}
	for i, f in { { 620, 900, 90 }, { 1100, 1350, 110 }, { 2500, 2850, 170 }, { 3400, 3600, 260 } } do
		formants[i] = { from = f[1], to = f[2], r = math.exp(-math.pi * f[3] / SCREAM_RATE), gain = ({ 1, 0.8, 0.55, 0.3 })[i], y1 = 0, y2 = 0 }
	end
	for i = 1, count do
		local p, t = i / count, i / SCREAM_RATE
		-- pitch leaps up, strains, cracks, then sags
		local bend = p < 0.1 and 0.6 + p * 7 or p < 0.65 and 1.3 + math.sin(t * 7) * 0.05 or 1.3 - (p - 0.65) * 1.7
		if p > catch and p < catch + 0.035 then
			bend *= 1.35
		end
		rough += ((math.random() * 2 - 1) - rough) * 0.02
		phase += base * bend * (1 + math.sin(t * 34) * 0.025 * p + rough * 0.35) / SCREAM_RATE
		if phase >= 1 then
			phase -= 1
			cycle += 1
			-- uneven every other pulse gives the torn-throat rasp
			strength = (cycle % 2 == 0 and p > 0.3 and 0.55 or 1) * (0.8 + math.random() * 0.4)
		end
		local pulse = phase < 0.4 and 0.5 - 0.5 * math.cos(math.pi * phase / 0.4) or phase < 0.56 and math.cos(math.pi * (phase - 0.4) / 0.32) or 0
		breath += ((math.random() * 2 - 1) - breath) * 0.5
		local source = (pulse - previous) * 9 * strength + breath * (0.1 + 0.25 * pulse + (p > 0.75 and (p - 0.75) * 1.5 or 0))
		previous = pulse
		local open = math.sin(math.min(p * 1.3, 1) * math.pi)
		local out = 0
		for _, f in formants do
			local freq = f.from + (f.to - f.from) * open
			local y = source * (1 - f.r) * f.gain * 4 + 2 * f.r * math.cos(2 * math.pi * freq / SCREAM_RATE) * f.y1 - f.r * f.r * f.y2
			f.y2, f.y1 = f.y1, y
			out += y
		end
		local envelope = math.min(p / 0.03, 1) * math.min((1 - p) / 0.25, 1) * (0.85 + rough * 1.5)
		local driven = out * 2.2
		buf[i] = driven / (1 + math.abs(driven)) * envelope
	end
end

-- optional: put real Roblox audio ids here ("rbxassetid://...") to use them instead
local SCREAM_IDS = {}

local lengths = { scream = 2, stone = 1.2, wood = 0.8, glass = 1.1, metal = 1, whoosh = 0.25, motor = 0.5, zip = 0.6, rustle = 0.6, thump = 0.3, clink = 0.4, clatter = 1, squelch = 0.45 }
local FALLBACK = "rbxasset://sounds/swordslash.wav"
local SFX = {}
for name in builders do
	SFX[name] = {}
end

local function loadSounds()
	if not (writefile and getcustomasset) then
		return
	end
	for _, name in { "scream", "scream", "scream", "scream", "scream", "rustle", "zip", "thump", "clink", "whoosh", "stone", "wood", "metal", "glass", "clatter", "motor", "squelch", "stone", "wood", "metal", "glass" } do
		local ok, id = pcall(synth, name .. #SFX[name], lengths[name], builders[name], name == "scream" and SCREAM_RATE or nil)
		if ok then
			table.insert(SFX[name], id)
		end
		task.wait(0.15)
	end
end

local function playSound(kind, position, speed, volume)
	local list = SFX[kind]
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position
	holder.Parent = workspace
	local sound = Instance.new("Sound")
	sound.SoundId = list[math.random(math.max(#list, 1))] or FALLBACK
	sound.PlaybackSpeed = speed * (0.9 + math.random() * 0.2)
	sound.Volume = volume
	sound.RollOffMaxDistance = 300
	sound.Parent = holder
	sound:Play()
	Debris:AddItem(holder, 5)
end

local function soundKind(material)
	local n = material.Name
	if n:find("Wood") then
		return "wood"
	elseif n == "Glass" or n == "Ice" then
		return "glass"
	elseif n:find("Metal") or n == "DiamondPlate" or n == "Foil" then
		return "metal"
	end
	return "stone"
end

local oldRubble = workspace:FindFirstChild("DestructionRubble")
if oldRubble then
	oldRubble:Destroy()
end
local rubble = Instance.new("Folder")
rubble.Name = "DestructionRubble"
rubble.Parent = workspace
local chunks = {}

local function spill(position, normal, color, material)
	local glass = material == Enum.Material.Glass
	for _ = 1, math.clamp(math.floor(RADIUS * 4), 4, 14) do
		local chunk = Instance.new(math.random() < 0.5 and "Part" or "WedgePart")
		local size = math.clamp(RADIUS * (0.12 + math.random() * 0.22), 0.2, 1.3)
		chunk.Size = Vector3.new(size, glass and 0.08 or size * (0.4 + math.random() * 0.5), size * (0.6 + math.random() * 0.7))
		chunk.Color = color
		chunk.Material = material
		chunk.Transparency = glass and 0.4 or 0
		local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * RADIUS
		chunk.CFrame = CFrame.new(position + normal * 0.8 + offset) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		chunk.Parent = rubble
		chunk.AssemblyLinearVelocity = normal * math.random(3, 9) + offset * 3
		table.insert(chunks, chunk)
		task.delay(3.5, function()
			if chunk.Parent then
				chunk.Anchored = true
			end
		end)
		Debris:AddItem(chunk, 45)
	end
	while #chunks > 140 do
		table.remove(chunks, 1):Destroy()
	end
	task.delay(0.45, playSound, "clatter", position - Vector3.new(0, 3, 0), 1, 1.2)
end

local oldNPCs = workspace:FindFirstChild("DestructionNPCs")
if oldNPCs then
	oldNPCs:Destroy()
end
local npcFolder = Instance.new("Folder")
npcFolder.Name = "DestructionNPCs"
npcFolder.Parent = workspace
local hurtNPC

local function ignored(part)
	if part:IsA("Terrain") or part.Transparency >= 1 or part:IsDescendantOf(rubble) or part:IsDescendantOf(npcFolder) then
		return true
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return true
	end
	return part:IsDescendantOf(workspace.CurrentCamera) or (player.Character ~= nil and part:IsDescendantOf(player.Character))
end

local function touching(cf, size)
	local found = {}
	for _, part in workspace:GetPartBoundsInBox(cf, size + Vector3.one * 0.15) do
		if not ignored(part) then
			table.insert(found, part)
		end
	end
	return found
end

local function grounded(part)
	if part.Name == "Baseplate" or part:IsA("SpawnLocation") or (part.Size.X >= 60 and part.Size.Z >= 60) then
		return true
	end
	local c, z = part.CFrame, part.Size / 2
	local height = math.abs(c.RightVector.Y) * z.X + math.abs(c.UpVector.Y) * z.Y + math.abs(c.LookVector.Y) * z.Z
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(part.Position, Vector3.new(0, -height - 0.6, 0), params) ~= nil
end

local function weldTo(root, part)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

local function loosen(part)
	part.Archivable = true
	local copy = part:Clone()
	for _, child in copy:GetDescendants() do
		if child:IsA("JointInstance") or child:IsA("WeldConstraint") or child:IsA("BasePart") then
			child:Destroy()
		end
	end
	return copy
end

local function drop(group)
	local copies, parents = {}, {}
	for i, part in group do
		copies[i] = loosen(part)
		parents[i] = part.Parent
	end
	for _, part in group do
		part:Destroy()
	end
	local root = copies[1]
	for i, copy in copies do
		local parent = parents[i]
		while parent and parent:IsA("BasePart") and not parent.Parent do
			parent = workspace
		end
		copy.CanCollide = true
		copy.Parent = parent or workspace
		if i > 1 then
			weldTo(root, copy)
		end
	end
	for _, copy in copies do
		copy.Anchored = false
	end
	root.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 0.6
	local landed = false
	for i = 1, math.min(#copies, 12) do
		copies[i].Touched:Connect(function(other)
			if not landed and other.Anchored and root.AssemblyLinearVelocity.Magnitude > 8 then
				landed = true
				playSound(soundKind(root.Material), root.Position, 0.7, 3)
				playSound("thump", root.Position, 0.6, 3)
			end
		end)
	end
end

local function settle(seeds)
	local supported, checked = {}, {}
	for _, seed in seeds do
		if seed.Parent and seed.Anchored and not checked[seed] then
			local group, seen, held, i = { seed }, { [seed] = true }, false, 1
			while i <= #group and not held do
				local part = group[i]
				if supported[part] or grounded(part) or #group > 350 then
					held = true
					break
				end
				for _, other in touching(part.CFrame, part.Size) do
					if not seen[other] and other.Anchored then
						seen[other] = true
						table.insert(group, other)
					end
				end
				i += 1
			end
			for _, part in group do
				checked[part] = true
				supported[part] = held or nil
			end
			if not held then
				drop(group)
			end
		end
	end
end

local function carve(part, hit)
	local half = part.Size / 2
	local p = part.CFrame:PointToObjectSpace(hit)
	local r = Vector3.one * RADIUS * 1.1
	local lo, hi = (p - r):Max(-half), (p + r):Min(half)
	local pieces = {}
	if lo.X >= hi.X or lo.Y >= hi.Y or lo.Z >= hi.Z then
		return pieces
	end
	local template = loosen(part)
	local V = Vector3.new
	local function piece(a, b)
		local size = b - a
		if math.min(size.X, size.Y, size.Z) < 0.05 then
			return
		end
		local copy = template:Clone()
		copy.Size = size
		copy.CFrame = part.CFrame * CFrame.new((a + b) / 2)
		copy.Parent = part.Parent
		table.insert(pieces, copy)
	end
	piece(-half, V(lo.X, half.Y, half.Z))
	piece(V(hi.X, -half.Y, -half.Z), half)
	piece(V(lo.X, -half.Y, -half.Z), V(hi.X, lo.Y, half.Z))
	piece(V(lo.X, hi.Y, -half.Z), V(hi.X, half.Y, half.Z))
	piece(V(lo.X, lo.Y, -half.Z), V(hi.X, hi.Y, lo.Z))
	piece(V(lo.X, lo.Y, hi.Z), V(hi.X, hi.Y, half.Z))
	local cell = math.max(0.45, RADIUS / 3.5)
	local span = hi - lo
	local nx = math.clamp(math.ceil(span.X / cell), 1, 9)
	local ny = math.clamp(math.ceil(span.Y / cell), 1, 9)
	local nz = math.clamp(math.ceil(span.Z / cell), 1, 9)
	local step = V(span.X / nx, span.Y / ny, span.Z / nz)
	local solid = {}
	local function key(x, y, z)
		return x + y * 16 + z * 256
	end
	for x = 0, nx - 1 do
		for y = 0, ny - 1 do
			for z = 0, nz - 1 do
				local center = lo + step * V(x + 0.5, y + 0.5, z + 0.5)
				solid[key(x, y, z)] = (center - p).Magnitude > RADIUS * (0.75 + math.random() * 0.35) or nil
			end
		end
	end
	local function filled(x1, x2, y1, y2, z1, z2)
		for x = x1, x2 do
			for y = y1, y2 do
				for z = z1, z2 do
					if not solid[key(x, y, z)] then
						return false
					end
				end
			end
		end
		return true
	end
	for z = 0, nz - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				if solid[key(x, y, z)] then
					local x2, y2, z2 = x, y, z
					while x2 + 1 < nx and filled(x2 + 1, x2 + 1, y, y, z, z) do
						x2 += 1
					end
					while y2 + 1 < ny and filled(x, x2, y2 + 1, y2 + 1, z, z) do
						y2 += 1
					end
					while z2 + 1 < nz and filled(x, x2, y, y2, z2 + 1, z2 + 1) do
						z2 += 1
					end
					for a = x, x2 do
						for b = y, y2 do
							for c = z, z2 do
								solid[key(a, b, c)] = nil
							end
						end
					end
					piece(lo + step * V(x, y, z), lo + step * V(x2 + 1, y2 + 1, z2 + 1))
				end
			end
		end
	end
	template:Destroy()
	part:Destroy()
	return pieces
end

local function destroyAt(result, direction)
	local target, position = result.Instance, result.Position
	if not target:IsA("Terrain") and ignored(target) then
		return
	end
	playSound(soundKind(result.Material), position, math.clamp(1.3 - RADIUS * 0.1, 0.75, 1.2), 2.5)
	if target:IsA("Terrain") then
		spill(position, result.Normal, workspace.Terrain:GetMaterialColor(result.Material), result.Material)
		target:FillBall(position, RADIUS, Enum.Material.Air)
		settle(touching(CFrame.new(position), Vector3.one * RADIUS * 2))
		return
	end
	local around = touching(target.CFrame, target.Size)
	if target:IsA("Part") and target.Shape == Enum.PartType.Block and not target:FindFirstChildOfClass("SpecialMesh") then
		spill(position, result.Normal, target.Color, target.Material)
		local loose = not target.Anchored
		local others = loose and target:GetConnectedParts(true) or {}
		local pieces = carve(target, position + direction * 0.2)
		if loose then
			for _, other in others do
				if other ~= target and other.Parent then
					table.insert(pieces, other)
				end
			end
			local joined = {}
			for _, root in pieces do
				if not joined[root] then
					joined[root] = true
					local queue = { root }
					for _, current in queue do
						for _, near in touching(current.CFrame, current.Size) do
							if not joined[near] and table.find(pieces, near) then
								joined[near] = true
								table.insert(queue, near)
								weldTo(current, near)
							end
						end
					end
				end
			end
			return
		end
		for _, piece in pieces do
			table.insert(around, piece)
		end
	else
		local damage = (target:GetAttribute("Damage") or 0) + RADIUS
		target:SetAttribute("Damage", damage)
		if damage < target.Size.Magnitude * 0.4 then
			spill(position, result.Normal, target.Color, target.Material)
			return
		end
		spill(position, result.Normal, target.Color, target.Material)
		target:Destroy()
	end
	settle(around)
end

local camera = workspace.CurrentCamera
local RED, WHITE, DARK = Color3.fromRGB(170, 25, 30), Color3.fromRGB(215, 215, 215), Color3.fromRGB(45, 42, 40)
local WOOD, METAL = Enum.Material.Wood, Enum.Material.Metal

local function box(sx, sy, sz, x, y, z, color, material)
	return { Vector3.new(sx, sy, sz), CFrame.new(x, y, z), color, material }
end

local function at(x, y, z, pitch, yaw)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
end

local REST = at(0.8, -1, -1.7, 40, 8)
local STYLES = {
	tap = { rest = REST, up = at(0.9, -0.6, -1.5, 80, 5), down = at(0.4, -0.9, -2.2, 0, 8), wind = 0.16, hit = 0.07 },
	overhead = { rest = REST, up = at(0.5, -0.2, -1.4, 105), down = at(0.2, -1.1, -2.3, -8, 6), wind = 0.42, hit = 0.11 },
	side = { rest = REST, up = at(1.5, -0.5, -1.6, 18, -70), down = at(-0.9, -0.8, -2, 5, 65), wind = 0.3, hit = 0.12 },
	push = { rest = at(0.5, -0.8, -1.8, -20, 5), up = at(0.5, -0.8, -1.6, -20, 5), down = at(0.4, -0.95, -2.3, -25, 5), wind = 0.04, hit = 0.04 },
}

local TOOLS = {
	{ name = "Hammer", radius = 1.4, reach = 9, style = "tap", parts = {
		box(0.2, 0.2, 1.6, 0, 0, -0.5, DARK, WOOD), box(0.35, 0.9, 0.35, 0, 0, -1.3, DARK, METAL) } },
	{ name = "Sledgehammer", radius = 3.8, reach = 11, style = "overhead", two = true, parts = {
		box(0.22, 0.22, 2.8, 0, 0, -0.9, DARK, WOOD), box(0.7, 1.3, 0.7, 0, 0, -2.3, DARK, METAL), box(0.73, 0.15, 0.73, 0, 0, -2.3, RED, METAL) } },
	{ name = "Pickaxe", radius = 1.3, reach = 11, style = "overhead", two = true, parts = {
		box(0.2, 0.2, 2.4, 0, 0, -0.8, DARK, WOOD), box(0.18, 1.9, 0.25, 0, -0.15, -2, WHITE, METAL), box(0.25, 0.4, 0.35, 0, 0, -2, RED, METAL) } },
	{ name = "Axe", radius = 1.9, reach = 10, style = "side", two = true, roll = -90, parts = {
		box(0.2, 0.2, 2.4, 0, 0, -0.8, DARK, WOOD), box(0.15, 0.7, 0.7, 0, -0.4, -1.8, RED, METAL), box(0.06, 0.2, 0.95, 0, -0.85, -1.8, WHITE, METAL) } },
	{ name = "Crowbar", radius = 1.5, reach = 9, style = "side", roll = -90, parts = {
		box(0.16, 0.16, 2.4, 0, 0, -0.8, RED, METAL), box(0.16, 0.55, 0.16, 0, -0.25, -2, RED, METAL), box(0.16, 0.14, 0.35, 0, -0.5, -1.85, WHITE, METAL) } },
	{ name = "Baseball Bat", radius = 1.7, reach = 9, style = "side", two = true, parts = {
		box(0.18, 0.18, 1, 0, 0, -0.2, DARK, WOOD), box(0.3, 0.3, 0.8, 0, 0, -1.1, WHITE, WOOD), box(0.4, 0.4, 1, 0, 0, -2, WHITE, WOOD) } },
	{ name = "Mace", radius = 2.4, reach = 9, style = "tap", parts = {
		box(0.2, 0.2, 1.6, 0, 0, -0.5, DARK, WOOD), box(0.75, 0.75, 0.75, 0, 0, -1.6, DARK, METAL), box(1.05, 0.18, 0.18, 0, 0, -1.6, WHITE, METAL), box(0.18, 1.05, 0.18, 0, 0, -1.6, WHITE, METAL) } },
	{ name = "Shovel", radius = 2.1, reach = 10, style = "overhead", two = true, parts = {
		box(0.18, 0.18, 2.4, 0, 0, -0.8, DARK, WOOD), box(0.9, 0.1, 1.1, 0, 0, -2.4, WHITE, METAL) } },
	{ name = "Jackhammer", radius = 1.3, reach = 10, style = "push", two = true, gap = 0.02, parts = {
		box(1.2, 0.25, 0.25, 0, 0, 0, DARK, METAL), box(0.6, 0.6, 1.3, 0, 0, -0.8, RED, METAL), box(0.18, 0.18, 1.4, 0, 0, -2.1, WHITE, METAL) } },
	{ name = "Chainsaw", radius = 1, reach = 9, style = "push", two = true, motor = true, gap = 0.04, parts = {
		box(0.6, 0.65, 1.1, 0, 0, -0.5, RED, Enum.Material.SmoothPlastic), box(0.12, 0.5, 2, 0, 0, -2, WHITE, METAL), box(0.14, 0.62, 1.9, 0, 0, -2, DARK, Enum.Material.DiamondPlate) } },
	{ name = "Drill", radius = 0.7, reach = 9, style = "push", gap = 0.05, parts = {
		box(0.45, 0.55, 1, 0, 0, -0.4, RED, Enum.Material.SmoothPlastic), box(0.25, 0.7, 0.3, 0, -0.5, -0.1, DARK, METAL), box(0.12, 0.12, 1.2, 0, 0, -1.5, WHITE, METAL) } },
	{ name = "Splitting Maul", radius = 3.2, reach = 11, style = "overhead", two = true, parts = {
		box(0.22, 0.22, 2.8, 0, 0, -0.9, RED, WOOD), box(0.55, 1.2, 0.6, 0, -0.1, -2.3, DARK, METAL), box(0.12, 0.3, 0.6, 0, -0.85, -2.3, WHITE, METAL) } },
	{ name = "Machete", radius = 1, reach = 8, style = "side", roll = -90, parts = {
		box(0.2, 0.25, 0.7, 0, 0, 0, DARK, WOOD), box(0.06, 0.4, 2.1, 0, -0.05, -1.4, WHITE, METAL) } },
	{ name = "Pipe Wrench", radius = 1.3, reach = 8, style = "tap", parts = {
		box(0.2, 0.2, 1.7, 0, 0, -0.5, RED, METAL), box(0.22, 0.75, 0.25, 0, 0.15, -1.45, DARK, METAL), box(0.22, 0.45, 0.2, 0, 0.3, -1.1, DARK, METAL) } },
	{ name = "Golf Club", radius = 0.9, reach = 10, style = "side", two = true, roll = -90, parts = {
		box(0.08, 0.08, 3, 0, 0, -1.2, WHITE, METAL), box(0.2, 0.2, 0.8, 0, 0, 0, DARK, Enum.Material.Fabric), box(0.25, 0.6, 0.3, 0, -0.2, -2.7, DARK, METAL) } },
	{ name = "Katana", radius = 0.9, reach = 9, style = "side", two = true, roll = -90, parts = {
		box(0.18, 0.22, 0.9, 0, 0, -0.1, DARK, Enum.Material.Fabric), box(0.3, 0.55, 0.1, 0, 0, -0.6, DARK, METAL), box(0.05, 0.24, 2.6, 0, 0, -1.9, WHITE, METAL) } },
	{ name = "Fire Axe", radius = 2.4, reach = 11, style = "overhead", two = true, parts = {
		box(0.2, 0.22, 2.7, 0, 0, -0.9, RED, WOOD), box(0.16, 0.8, 0.65, 0, -0.45, -2.1, RED, METAL), box(0.07, 0.2, 0.9, 0, -0.95, -2.1, WHITE, METAL), box(0.16, 0.5, 0.2, 0, 0.35, -2.1, DARK, METAL) } },
	{ name = "Rubber Mallet", radius = 1.5, reach = 8, style = "tap", parts = {
		box(0.2, 0.2, 1.5, 0, 0, -0.45, WHITE, WOOD), box(0.6, 1, 0.6, 0, 0, -1.35, DARK, Enum.Material.SmoothPlastic) } },
	{ name = "War Hammer", radius = 2.9, reach = 10, style = "side", two = true, roll = -90, parts = {
		box(0.2, 0.2, 2.8, 0, 0, -0.9, DARK, WOOD), box(0.55, 0.9, 0.65, 0, -0.45, -2.2, WHITE, METAL), box(0.18, 0.8, 0.18, 0, 0.45, -2.2, DARK, METAL) } },
	{ name = "Frying Pan", radius = 1.2, reach = 8, style = "tap", parts = {
		box(0.16, 0.16, 1.2, 0, 0, -0.3, DARK, METAL), box(1.3, 0.14, 1.3, 0, 0, -1.55, DARK, METAL), box(1.1, 0.16, 1.1, 0, 0, -1.55, WHITE, METAL) } },
	{ name = "Demolition Breaker", radius = 2.2, reach = 10, style = "push", two = true, gap = 0.12, parts = {
		box(1.3, 0.25, 0.25, 0, 0, 0.1, DARK, METAL), box(0.75, 0.75, 1.5, 0, 0, -0.8, Color3.fromRGB(220, 170, 30), METAL), box(0.25, 0.25, 1.6, 0, 0, -2.3, DARK, METAL) } },
	{ name = "Hatchet", radius = 1.3, reach = 8, style = "tap", parts = {
		box(0.2, 0.2, 1.4, 0, 0, -0.4, DARK, WOOD), box(0.14, 0.6, 0.5, 0, -0.3, -1.05, RED, METAL), box(0.06, 0.15, 0.65, 0, -0.65, -1.05, WHITE, METAL) } },
	{ name = "Meat Cleaver", radius = 0.9, reach = 8, style = "tap", parts = {
		box(0.2, 0.22, 0.7, 0, 0, 0, DARK, WOOD), box(0.07, 0.8, 1.2, 0, -0.2, -0.9, WHITE, METAL) } },
	{ name = "Lead Pipe", radius = 1.4, reach = 9, style = "side", roll = -90, parts = {
		box(0.22, 0.22, 2.6, 0, 0, -0.9, DARK, METAL), box(0.34, 0.34, 0.35, 0, 0, -2.2, WHITE, METAL) } },
	{ name = "Spiked Club", radius = 2, reach = 9, style = "side", two = true, parts = {
		box(0.2, 0.2, 1.2, 0, 0, -0.3, DARK, WOOD), box(0.45, 0.45, 1.4, 0, 0, -1.5, DARK, WOOD), box(0.9, 0.1, 0.1, 0, 0, -1.3, WHITE, METAL), box(0.1, 0.9, 0.1, 0, 0, -1.7, WHITE, METAL), box(0.9, 0.1, 0.1, 0, 0, -2.05, WHITE, METAL) } },
	{ name = "Battle Axe", radius = 3, reach = 10, style = "side", two = true, roll = -90, parts = {
		box(0.22, 0.22, 2.8, 0, 0, -0.9, DARK, WOOD), box(0.14, 1.9, 0.6, 0, 0, -2.2, DARK, METAL), box(0.06, 0.2, 1, 0, -1, -2.2, WHITE, METAL), box(0.06, 0.2, 1, 0, 1, -2.2, WHITE, METAL) } },
	{ name = "Mattock", radius = 1.8, reach = 11, style = "overhead", two = true, parts = {
		box(0.22, 0.22, 2.8, 0, 0, -0.9, DARK, WOOD), box(0.2, 1, 0.25, 0, -0.55, -2.2, DARK, METAL), box(0.6, 0.7, 0.12, 0, 0.45, -2.2, DARK, METAL) } },
	{ name = "Greatsword", radius = 1.6, reach = 11, style = "overhead", two = true, parts = {
		box(0.2, 0.22, 1, 0, 0, 0, DARK, Enum.Material.Fabric), box(0.25, 1.1, 0.18, 0, 0, -0.6, RED, METAL), box(0.08, 0.5, 3, 0, 0, -2.1, WHITE, METAL) } },
	{ name = "Trident", radius = 1.2, reach = 12, style = "push", two = true, gap = 0.25, parts = {
		box(0.22, 0.22, 2.8, 0, 0, -0.9, DARK, WOOD), box(0.15, 1.1, 0.15, 0, 0, -2.3, WHITE, METAL), box(0.1, 0.1, 0.9, 0, -0.5, -2.75, WHITE, METAL), box(0.1, 0.1, 1.1, 0, 0, -2.85, WHITE, METAL), box(0.1, 0.1, 0.9, 0, 0.5, -2.75, WHITE, METAL) } },
	{ name = "Giant Mallet", radius = 5.5, reach = 12, style = "overhead", two = true, parts = {
		box(0.22, 0.22, 2.8, 0, 0, -0.9, DARK, WOOD), box(1.3, 1.9, 1.3, 0, 0, -2.4, RED, WOOD), box(1.35, 0.2, 1.35, 0, 0.8, -2.4, DARK, METAL), box(1.35, 0.2, 1.35, 0, -0.8, -2.4, DARK, METAL) } },
	{ name = "Angle Grinder", radius = 0.6, reach = 8, style = "push", two = true, motor = true, gap = 0.05, parts = {
		box(0.4, 0.4, 1.2, 0, 0, -0.3, RED, Enum.Material.SmoothPlastic), box(0.1, 1.1, 1.1, 0, 0, -1.3, DARK, METAL), box(0.2, 0.3, 0.4, 0, 0.55, -1.1, WHITE, METAL) } },
	{ name = "Chisel", radius = 0.5, reach = 7, style = "push", gap = 0.2, parts = {
		box(0.28, 0.28, 0.8, 0, 0, -0.1, DARK, WOOD), box(0.14, 0.14, 1.2, 0, 0, -1.1, WHITE, METAL) } },
	{ name = "Electric Guitar", radius = 1.8, reach = 9, style = "overhead", two = true, parts = {
		box(0.18, 0.3, 1.9, 0, 0, -0.6, WHITE, WOOD), box(0.22, 1.2, 1.1, 0, 0, -1.9, RED, Enum.Material.SmoothPlastic), box(0.3, 0.45, 0.45, 0, 0, 0.45, DARK, WOOD) } },
}

do
	local S, FAB = Enum.Material.SmoothPlastic, Enum.Material.Fabric
	local YELLOW, RUST = Color3.fromRGB(220, 170, 30), Color3.fromRGB(120, 70, 40)
	local function add(name, radius, reach, style, parts, extra)
		local info = extra or {}
		info.name, info.radius, info.reach, info.style, info.parts = name, radius, reach, style, parts
		info.roll = info.roll or (style == "side" and -90 or nil)
		table.insert(TOOLS, info)
	end
	local function handle(length, color, material)
		return box(0.2, 0.2, length, 0, 0, -length / 2 + 0.5, color or DARK, material or WOOD)
	end
	local function blade(sy, sz, y, z, color)
		return box(0.06, sy, sz, 0, y, z, color or WHITE, METAL)
	end
	add("Scythe", 1.4, 11, "side", { handle(3.2), blade(2, 0.35, -0.9, -2.6) }, { two = true })
	add("Sickle", 0.9, 8, "side", { handle(1), blade(0.9, 0.2, -0.3, -0.85), blade(0.2, 0.7, -0.75, -0.55) })
	add("Spear", 1, 13, "push", { handle(3.6), blade(0.4, 0.9, 0, -3.5) }, { two = true, gap = 0.2 })
	add("Halberd", 2.3, 12, "overhead", { handle(3.4), blade(0.9, 0.7, -0.45, -2.7), blade(0.15, 0.8, 0, -3.3) }, { two = true })
	add("Morning Star", 2.6, 9, "overhead", { handle(1.6), box(0.7, 0.7, 0.7, 0, 0, -1.6, DARK, METAL), box(1.3, 0.1, 0.1, 0, 0, -1.6, WHITE, METAL), box(0.1, 1.3, 0.1, 0, 0, -1.6, WHITE, METAL), box(0.1, 0.1, 0.6, 0, 0, -2.2, WHITE, METAL) })
	add("Kukri", 0.9, 8, "side", { handle(0.8), blade(0.35, 0.8, 0, -0.7), blade(0.55, 0.8, -0.2, -1.4) })
	add("Bowie Knife", 0.7, 7, "push", { handle(0.8), blade(0.35, 1.3, 0, -1) }, { gap = 0.15 })
	add("Dagger", 0.5, 7, "push", { handle(0.7), box(0.15, 0.6, 0.12, 0, 0, -0.25, RED, METAL), blade(0.2, 1, 0, -0.8) }, { gap = 0.1 })
	add("Cutlass", 1.2, 9, "side", { handle(0.8), box(0.35, 0.6, 0.15, 0, 0, -0.35, YELLOW, METAL), blade(0.35, 2, 0, -1.4) })
	add("Claymore", 2, 11, "overhead", { handle(1.2, DARK, FAB), box(0.15, 1.3, 0.15, 0, 0, -0.75, DARK, METAL), blade(0.4, 3.2, 0, -2.4) }, { two = true })
	add("Ice Pick", 0.4, 7, "push", { handle(0.8), box(0.07, 0.07, 1.1, 0, 0, -0.85, WHITE, METAL) }, { gap = 0.1 })
	add("Pitchfork", 1.3, 12, "push", { handle(3), box(0.1, 1, 0.1, 0, 0, -2.5, DARK, METAL), box(0.07, 0.07, 0.9, 0, -0.45, -2.95, WHITE, METAL), box(0.07, 0.07, 0.9, 0, 0, -2.95, WHITE, METAL), box(0.07, 0.07, 0.9, 0, 0.45, -2.95, WHITE, METAL) }, { two = true, gap = 0.2 })
	add("Harpoon", 1, 13, "push", { handle(3.2, DARK, METAL), blade(0.6, 0.3, 0, -2.8), blade(0.2, 0.7, 0, -3.2) }, { two = true, gap = 0.3 })
	add("Meat Hook", 0.9, 9, "overhead", { handle(1.2), box(0.1, 0.1, 0.8, 0, 0, -1, WHITE, METAL), box(0.1, 0.7, 0.1, 0, -0.3, -1.4, WHITE, METAL), box(0.1, 0.1, 0.4, 0, -0.65, -1.2, WHITE, METAL) })
	add("Stop Sign", 2.7, 11, "side", { handle(3, WHITE, METAL), box(0.12, 1.5, 1.5, 0, 0, -2.6, RED, METAL) }, { two = true })
	add("Anchor", 4.5, 11, "overhead", { handle(2.8, DARK, METAL), box(0.3, 1.8, 0.3, 0, 0, -2.3, DARK, METAL), box(0.3, 0.3, 0.7, 0, -0.9, -2, DARK, METAL), box(0.3, 0.3, 0.7, 0, 0.9, -2, DARK, METAL) }, { two = true })
	add("Dumbbell", 2.2, 8, "tap", { handle(1.4, WHITE, METAL), box(0.8, 0.8, 0.35, 0, 0, -0.95, DARK, METAL), box(0.8, 0.8, 0.35, 0, 0, 0.45, DARK, METAL) })
	add("Brick", 1.3, 7, "tap", { box(0.55, 0.45, 1.1, 0, 0, -0.3, Color3.fromRGB(150, 65, 45), Enum.Material.Brick) })
	add("Hockey Stick", 1.4, 10, "side", { handle(3), box(0.1, 0.9, 0.35, 0, -0.45, -2.45, WHITE, WOOD) }, { two = true })
	add("Cricket Bat", 1.8, 9, "side", { handle(1), box(0.2, 0.65, 2, 0, 0, -1.5, Color3.fromRGB(205, 170, 120), WOOD) }, { two = true })
	add("Circular Saw", 0.9, 8, "push", { box(0.5, 0.6, 0.9, 0, 0, -0.2, YELLOW, S), blade(1.3, 1.3, -0.2, -1.2), box(0.2, 0.4, 0.4, 0, 0.45, -0.8, DARK, METAL) }, { two = true, motor = true, gap = 0.04 })
	add("Hedge Trimmer", 1, 10, "push", { box(0.6, 0.5, 1, 0, 0, -0.2, YELLOW, S), blade(0.35, 2.4, 0, -1.9), box(0.08, 0.6, 2.2, 0, 0, -1.9, DARK, Enum.Material.DiamondPlate) }, { two = true, motor = true, gap = 0.05 })
	add("Earth Auger", 1.6, 9, "push", { box(1.4, 0.3, 0.3, 0, 0, 0, DARK, METAL), box(0.6, 0.6, 0.8, 0, 0, -0.5, RED, S), box(0.2, 0.2, 2, 0, 0, -1.9, RUST, METAL), box(0.7, 0.1, 0.25, 0, 0, -1.7, RUST, METAL), box(0.1, 0.7, 0.25, 0, 0, -2.2, RUST, METAL) }, { two = true, motor = true, gap = 0.03 })
	add("Nail Gun", 0.4, 14, "push", { box(0.4, 0.55, 1.1, 0, 0, -0.4, YELLOW, S), box(0.25, 0.7, 0.3, 0, -0.55, -0.1, DARK, S), box(0.12, 0.12, 0.6, 0, 0, -1.2, WHITE, METAL) }, { gap = 0.08 })
end

local TOUGHNESS = { stone = 1, wood = 1.15, glass = 1.7, metal = 0.55 }

local view, viewParts, arms, current, equipped
local grabPoint
local holding, busy, clock = false, false, 0

local function newPart(size, color, material)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = material
	part.Parent = view
	return part
end

local function placeArm(arm, hand, shoulder)
	local length = (hand - shoulder).Magnitude
	arm.Size = Vector3.new(0.45, 0.45, length)
	arm.CFrame = CFrame.lookAt((hand + shoulder) / 2, hand)
end

local function render(dt)
	if not view then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local speed = root and Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude or 0
	clock += dt * (speed > 1 and 9 or 1.6)
	local amount = speed > 1 and 0.07 or 0.015
	local base = camera.CFrame * CFrame.new(math.sin(clock / 2) * amount, math.abs(math.cos(clock / 2)) * amount, 0)
	local jitter = (equipped.gap and holding) and Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.06 or Vector3.zero
	local grip = base * CFrame.new(jitter) * current
	local weapon = grip * CFrame.Angles(0, 0, math.rad(equipped.roll or 0))
	for _, item in viewParts do
		item[1].CFrame = weapon * item[2]
	end
	placeArm(arms[1], grip.Position, base:PointToWorldSpace(Vector3.new(1.3, -2.1, 0.3)))
	local leftHand = grabPoint or equipped.two and (grip * CFrame.new(0, 0, -0.8)).Position or base:PointToWorldSpace(Vector3.new(-1.2, -1.6, -1.2))
	placeArm(arms[2], leftHand, base:PointToWorldSpace(Vector3.new(-1.3, -2.1, 0.3)))
end

local function move(target, duration, style, direction)
	local from = current
	local elapsed = 0
	while elapsed < duration and view do
		elapsed += RunService.RenderStepped:Wait()
		current = from:Lerp(target, TweenService:GetValue(math.min(elapsed / duration, 1), style, direction))
	end
end

local cameraBase = Vector3.zero

local function shake(power)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	task.spawn(function()
		for i = 8, 1, -1 do
			humanoid.CameraOffset = cameraBase + Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * (i / 8) * power
			task.wait(0.02)
		end
		humanoid.CameraOffset = cameraBase
	end)
end

local baseFov

local function kick(power)
	baseFov = baseFov or camera.FieldOfView
	camera.FieldOfView = baseFov - math.min(power * 2, 8)
	TweenService:Create(camera, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = baseFov }):Play()
end

local function strike(info)
	local size = camera.ViewportSize
	local ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, rubble }
	local result = workspace:Raycast(ray.Origin, ray.Direction * info.reach, params)
	if not result then
		return false
	end
	local kind = soundKind(result.Material)
	RADIUS = info.radius * TOUGHNESS[kind] * (0.85 + math.random() * 0.3)
	if result.Instance:IsDescendantOf(npcFolder) then
		hurtNPC(result.Instance, info.radius, ray.Direction)
	else
		destroyAt(result, ray.Direction)
	end
	shake(info.radius * 0.18)
	kick(info.radius)
	return true
end

local function swing()
	if busy or not equipped then
		return
	end
	busy = true
	local info = equipped
	local style = STYLES[info.style]
	repeat
		if info.motor then
			playSound("motor", camera.CFrame.Position + camera.CFrame.LookVector * 3, 1, 1.2)
		end
		move(style.up, style.wind, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		if not info.gap then
			playSound("whoosh", camera.CFrame.Position, info.radius > 3 and 0.7 or 1.1, 1)
		end
		move(style.down, style.hit, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		if equipped ~= info then
			break
		end
		if strike(info) then
			task.wait(info.gap or 0.06 + info.radius * 0.02)
			if not info.gap then
				move(style.down:Lerp(style.up, 0.12), 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			end
		end
		if not info.gap then
			move(style.rest, 0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
	until not holding or equipped ~= info
	if equipped == info then
		move(style.rest, 0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	end
	busy = false
end

local crosshair = Instance.new("ScreenGui")
crosshair.ResetOnSpawn = false
crosshair.IgnoreGuiInset = true
crosshair.Enabled = false
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(5, 5)
dot.BackgroundColor3 = Color3.new(1, 1, 1)
dot.Parent = crosshair
crosshair.Parent = player:WaitForChild("PlayerGui")

local previousMode = player.CameraMode

local function unequip()
	equipped = nil
	holding = false
	crosshair.Enabled = false
	player.CameraMode = previousMode
	RunService:UnbindFromRenderStep("DestructionView")
	if view then
		view:Destroy()
		view = nil
	end
end

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 1)
title.Position = UDim2.fromScale(0.5, 0.8)
title.Size = UDim2.fromOffset(240, 26)
title.BackgroundTransparency = 1
title.TextColor3 = Color3.new(1, 1, 1)
title.TextStrokeTransparency = 0.3
title.Font = Enum.Font.GothamBlack
title.TextSize = 18
title.Parent = crosshair

local function equip(info)
	title.Text = info.name
	camera = workspace.CurrentCamera
	view = Instance.new("Model")
	view.Name = "DestructionViewModel"
	viewParts = {}
	for _, data in info.parts do
		table.insert(viewParts, { newPart(data[1], data[3], data[4]), data[2] })
	end
	local character = player.Character
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local skin = hand and hand.Color or Color3.fromRGB(230, 190, 150)
	arms = { newPart(Vector3.one, skin, Enum.Material.SmoothPlastic), newPart(Vector3.one, skin, Enum.Material.SmoothPlastic) }
	equipped = info
	current = STYLES[info.style].rest * CFrame.new(0, -1.2, 0)
	view.Parent = camera
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	crosshair.Enabled = true
	RunService:BindToRenderStep("DestructionView", Enum.RenderPriority.Camera.Value + 1, render)
	if not busy then
		task.spawn(move, STYLES[info.style].rest, 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
end

local playerGui = player:WaitForChild("PlayerGui")
for _, name in { "DestructionControls", "DestructionBag" } do
	local old = playerGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

local BROWN, LEATHER, STEEL = Color3.fromRGB(112, 74, 44), Color3.fromRGB(74, 45, 26), Color3.fromRGB(160, 150, 135)
local CLOTH, SMOOTH = Enum.Material.Fabric, Enum.Material.SmoothPlastic

local function buildBag(parent)
	local list = {}
	local function add(size, offset, color, material, tag, cylinder)
		local part = Instance.new("Part")
		part.Size = size
		part.Color = color
		part.Material = material
		part.Shape = cylinder and Enum.PartType.Cylinder or Enum.PartType.Block
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.Parent = parent
		table.insert(list, { part = part, offset = offset, tag = tag })
	end
	local c = CFrame.new
	add(Vector3.new(1.7, 1.6, 0.75), c(0, -0.1, 0), BROWN, CLOTH)
	add(Vector3.new(1.7, 0.75, 0.75), c(0, 0.7, 0), BROWN, CLOTH, nil, true)
	add(Vector3.new(1.7, 0.5, 0.5), c(0, -0.85, 0.1), BROWN, CLOTH, nil, true)
	add(Vector3.new(1.3, 0.75, 0.3), c(0, -0.45, 0.48), BROWN, CLOTH)
	add(Vector3.new(1.36, 0.14, 0.34), c(0, -0.05, 0.48), LEATHER, SMOOTH)
	add(Vector3.new(1.55, 0.04, 0.12), c(0, 1.085, 0), DARK, METAL)
	add(Vector3.new(0.1, 0.08, 0.16), c(-0.7, 1.12, 0), STEEL, METAL, "zip")
	for _, x in { -0.5, 0.5 } do
		add(Vector3.new(0.2, 1.8, 0.1), c(x, 0, -0.43), LEATHER, SMOOTH)
		add(Vector3.new(0.16, 0.85, 0.06), c(x, 0.55, 0.42), LEATHER, SMOOTH, "flap")
		add(Vector3.new(0.24, 0.18, 0.09), c(x, 0.2, 0.45), STEEL, METAL, "flap")
	end
	add(Vector3.new(1.75, 0.08, 0.8), c(0, 1.16, 0.02), LEATHER, SMOOTH, "flap")
	add(Vector3.new(1.75, 0.5, 0.06), c(0, 0.93, 0.41), LEATHER, SMOOTH, "flap")
	for i, x in { -0.45, -0.1, 0.25, 0.55 } do
		add(Vector3.new(0.13, 0.9, 0.13), c(x, 0.85, -0.05) * CFrame.Angles(0, 0, math.rad(-x * 25)), i % 2 == 0 and RED or DARK, WOOD, "inside")
	end
	return list
end

local function poseBag(list, base, flap, zip)
	local hinge = CFrame.new(0, 1.16, -0.38)
	for _, item in list do
		local offset = item.offset
		if item.tag == "flap" then
			offset = hinge * CFrame.Angles(math.rad(-flap), 0, 0) * hinge:Inverse() * offset
		elseif item.tag == "zip" then
			offset = offset + Vector3.new(zip * 1.4, 0, 0)
		elseif item.tag == "inside" then
			item.part.LocalTransparencyModifier = flap > 30 and 0 or 1
		end
		item.part.CFrame = base * offset
	end
end

local backBag

local function wearBag(character)
	local torso = character:WaitForChild("UpperTorso", 2) or character:WaitForChild("Torso", 5)
	if not torso then
		return
	end
	if backBag then
		backBag:Destroy()
	end
	backBag = Instance.new("Model")
	backBag.Name = "DestructionBackBag"
	local list = buildBag(backBag)
	local base = torso.CFrame * CFrame.new(0, torso.Name == "Torso" and 0 or -0.1, torso.Size.Z / 2 + 0.45)
	poseBag(list, base, 0, 0)
	for _, item in list do
		if item.tag == "inside" then
			item.part.Transparency = 1
		end
		weldTo(torso, item.part)
		item.part.Anchored = false
	end
	backBag.Parent = character
end

local menu = Instance.new("ScreenGui")
menu.Name = "DestructionBag"
menu.ResetOnSpawn = false
menu.Enabled = false
menu.Parent = playerGui

local scroll = Instance.new("ScrollingFrame")
scroll.AnchorPoint = Vector2.new(0.5, 0)
scroll.Position = UDim2.fromScale(0.5, 0.04)
scroll.Size = UDim2.fromScale(0.75, 0.45)
scroll.BackgroundColor3 = Color3.fromRGB(45, 29, 18)
scroll.BackgroundTransparency = 0.25
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.CanvasSize = UDim2.new()
scroll.ScrollBarThickness = 5
scroll.Parent = menu
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(82, 82)
grid.CellPadding = UDim2.fromOffset(6, 6)
grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
grid.Parent = scroll

local freeMouse = Instance.new("TextButton")
freeMouse.Modal = true
freeMouse.Text = ""
freeMouse.BackgroundTransparency = 1
freeMouse.Size = UDim2.fromOffset(1, 1)
freeMouse.Parent = menu

local bagView, bagList, lastTool
local bagOpen, bagBusy = false, false
local bagState = { cf = CFrame.new(), flap = 0, zip = 0, rh = Vector3.zero, lh = Vector3.zero }

local function sfx(name)
	playSound(name, camera.CFrame.Position + camera.CFrame.LookVector * 2, 1, 1.5)
end

local function animate(duration, goal)
	duration *= 0.85
	local from = table.clone(bagState)
	local elapsed = 0
	while elapsed < duration do
		elapsed += RunService.RenderStepped:Wait()
		local a = TweenService:GetValue(math.min(elapsed / duration, 1), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		bagState.cf = goal.cf and from.cf:Lerp(goal.cf, a) or from.cf
		bagState.flap = from.flap + ((goal.flap or from.flap) - from.flap) * a
		bagState.rh = from.rh:Lerp(goal.rh or from.rh, a)
		bagState.lh = from.lh:Lerp(goal.lh or from.lh, a)
		bagState.zip = from.zip + ((goal.zip or from.zip) - from.zip) * a
	end
end

local BEHIND = CFrame.new(2.6, -1.2, 0.6) * CFrame.Angles(0, math.rad(150), math.rad(-25))
local SHOULDER = CFrame.new(1.5, -0.7, -1.8) * CFrame.Angles(0, math.rad(70), math.rad(-12))
local FRONT = CFrame.new(0, -1.7, -3) * CFrame.Angles(math.rad(22), 0, 0)

local function showBack(visible)
	if backBag then
		for _, part in backBag:GetChildren() do
			part.LocalTransparencyModifier = visible and 0 or 1
		end
	end
end

local function removeBagView()
	RunService:UnbindFromRenderStep("DestructionBagView")
	if bagView then
		bagView:Destroy()
		bagView = nil
	end
	showBack(true)
end

local function getJoints(character)
	local function find(partName, jointName)
		local part = character:FindFirstChild(partName)
		return part and part:FindFirstChild(jointName)
	end
	if character:FindFirstChild("Torso") then
		return {
			Root = find("HumanoidRootPart", "RootJoint"),
			Right = find("Torso", "Right Shoulder"),
			Left = find("Torso", "Left Shoulder"),
		}
	end
	return {
		Root = find("UpperTorso", "Waist"),
		Right = find("RightUpperArm", "RightShoulder"),
		Left = find("LeftUpperArm", "LeftShoulder"),
		Elbow = find("RightLowerArm", "RightElbow"),
	}
end

local function pose(joints, originals, angles, duration, style)
	for name, joint in joints do
		local a = angles[name] or Vector3.zero
		local c0 = originals[name]
		local rotation = CFrame.Angles(0, math.rad(a.Y), 0) * CFrame.Angles(math.rad(a.X), 0, math.rad(a.Z))
		TweenService:Create(joint, TweenInfo.new(duration, style, Enum.EasingDirection.Out), {
			C0 = CFrame.new(c0.Position) * rotation * c0.Rotation,
		}):Play()
	end
	task.wait(duration)
end

local bodyJoints, bodyOriginals = nil, {}

local function body(angles, duration)
	local character = player.Character
	if not character then
		return
	end
	if not bodyJoints then
		bodyJoints, bodyOriginals = getJoints(character), {}
		for name, joint in bodyJoints do
			bodyOriginals[name] = joint.C0
		end
	end
	task.spawn(pose, bodyJoints, bodyOriginals, angles, duration, Enum.EasingStyle.Sine)
end

local V3 = Vector3.new
local REACH = { Right = V3(205, 0, -20), Elbow = V3(70, 0, 0), Root = V3(0, -20, 0) }
local HOLD = { Right = V3(75, 0, -15), Left = V3(75, 0, 15), Elbow = V3(40, 0, 0), Root = V3(-8, 0, 0) }

local function makeArms(parent)
	local character = player.Character
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local skin = hand and hand.Color or Color3.fromRGB(230, 190, 150)
	local made = {}
	for i = 1, 2 do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
		part.Color = skin
		part.Material = SMOOTH
		part.Parent = parent
		made[i] = part
	end
	return made
end

local function poseArms(made)
	for i, side in { 1, -1 } do
		local hand = camera.CFrame:PointToWorldSpace(side == 1 and bagState.rh or bagState.lh)
		placeArm(made[i], hand, camera.CFrame:PointToWorldSpace(V3(1.3 * side, -2.1, 0.3)))
	end
end

local function openBag()
	if bagBusy or bagOpen or busy or not player.Character then
		return
	end
	bagBusy = true
	holding = false
	lastTool = equipped
	unequip()
	camera = workspace.CurrentCamera
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	bagView = Instance.new("Model")
	bagList = buildBag(bagView)
	bagView.Parent = camera
	bagState = { cf = BEHIND, flap = 0, zip = 0, rh = Vector3.new(1.3, -1.8, -1.8), lh = Vector3.new(-1.5, -2.5, -1.8) }
	local hands = makeArms(bagView)
	showBack(false)
	RunService:BindToRenderStep("DestructionBagView", Enum.RenderPriority.Camera.Value + 1, function()
		poseBag(bagList, camera.CFrame * bagState.cf, bagState.flap, bagState.zip)
		poseArms(hands)
	end)
	body(REACH, 0.3)
	animate(0.3, { rh = Vector3.new(1.3, 0.1, -1.6) })
	sfx("rustle")
	animate(0.35, { cf = SHOULDER, rh = SHOULDER * Vector3.new(0.5, 1.2, 0) })
	body(HOLD, 0.35)
	animate(0.4, { cf = FRONT, rh = FRONT * Vector3.new(0.9, 0.5, 0.3), lh = FRONT * Vector3.new(-0.9, 0.2, 0.3) })
	sfx("thump")
	animate(0.25, { rh = FRONT * Vector3.new(-0.7, 1.2, 0.2) })
	sfx("zip")
	animate(0.55, { zip = 1, rh = FRONT * Vector3.new(0.7, 1.2, 0.2) })
	sfx("rustle")
	animate(0.35, { flap = 120, rh = FRONT * Vector3.new(0.95, 0.9, 0.2) })
	sfx("clink")
	menu.Enabled = true
	bagOpen, bagBusy = true, false
end

local function closeBag(choice)
	if bagBusy or not bagOpen then
		return
	end
	bagBusy = true
	menu.Enabled = false
	if choice then
		animate(0.25, { rh = FRONT * Vector3.new(0.2, 1.7, 0) })
		animate(0.2, { rh = FRONT * Vector3.new(0.1, 0.6, 0) })
		sfx("clink")
		sfx("rustle")
		animate(0.3, { rh = FRONT * Vector3.new(0.6, 2, 0.6) })
	end
	animate(0.3, { flap = 0, rh = FRONT * Vector3.new(0.7, 1.2, 0.2) })
	sfx("zip")
	animate(0.5, { zip = 0, rh = FRONT * Vector3.new(-0.7, 1.2, 0.2) })
	animate(0.3, { cf = SHOULDER, rh = SHOULDER * Vector3.new(0.5, 1.2, 0) })
	sfx("rustle")
	body(REACH, 0.3)
	animate(0.25, { cf = BEHIND, rh = Vector3.new(1.3, 0.1, -1.6), lh = Vector3.new(-1.5, -2.5, -1.8) })
	sfx("thump")
	body({}, 0.25)
	removeBagView()
	player.CameraMode = previousMode
	bagOpen, bagBusy = false, false
	local nextTool = choice or lastTool
	if nextTool then
		equip(nextTool)
	end
end

local function slot(name, order)
	local button = Instance.new("TextButton")
	button.LayoutOrder = order
	button.BackgroundColor3 = LEATHER
	button.Text = name
	button.TextColor3 = WHITE
	button.TextSize = 11
	button.Font = Enum.Font.GothamBold
	button.TextYAlignment = Enum.TextYAlignment.Bottom
	button.TextWrapped = true
	button.Parent = scroll
	return button
end

for i, info in TOOLS do
	local button = slot(info.name, i)
	local port = Instance.new("ViewportFrame")
	port.Size = UDim2.new(1, 0, 1, -16)
	port.BackgroundTransparency = 1
	port.Active = false
	port.Parent = button
	for _, data in info.parts do
		local part = Instance.new("Part")
		part.Size, part.CFrame, part.Color, part.Material = data[1], data[2], data[3], data[4]
		part.Parent = port
	end
	local lens = Instance.new("Camera")
	lens.FieldOfView = 40
	local near, far = 0, 0
	for _, data in info.parts do
		near = math.max(near, data[2].Position.Z + data[1].Z / 2)
		far = math.min(far, data[2].Position.Z - data[1].Z / 2)
	end
	local middle = Vector3.new(0, 0, (near + far) / 2)
	lens.CFrame = CFrame.lookAt(middle + Vector3.new((near - far) * 1.3 + 0.8, 0.5, 0), middle)
	lens.Parent = port
	port.CurrentCamera = lens
	button.Activated:Connect(function()
		closeBag(info)
	end)
end

slot("CLOSE BAG", #TOOLS + 1).Activated:Connect(function()
	closeBag()
end)

local controls = Instance.new("ScreenGui")
controls.Name = "DestructionControls"
controls.ResetOnSpawn = false
controls.Parent = playerGui

local function round(object)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = object
end

local function circle(x, y)
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.new(1, x, 1, y)
	button.Size = UDim2.fromOffset(66, 66)
	button.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	button.BackgroundTransparency = 0.35
	button.AutoButtonColor = false
	button.Text = ""
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Font = Enum.Font.GothamBlack
	button.TextSize = 17
	round(button)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	button.Parent = controls
	return button
end

local small = math.min(camera.ViewportSize.X, camera.ViewportSize.Y) <= 500
local runButton = circle(small and -155 or -250, small and -55 or -130)
local crouchButton = circle(small and -100 or -190, small and -140 or -230)
runButton.Text = "RUN"
local bagButton = circle(small and -55 or -130, small and -215 or -320)
bagButton.Text = "BAG"
bagButton.BackgroundColor3 = Color3.fromRGB(112, 74, 44)
local hitButton = circle(small and -175 or -270, small and -215 or -320)
hitButton.Text = "HIT"

local function bar(x1, y1, x2, y2)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
	frame.Size = UDim2.fromOffset(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) + 6, 7)
	frame.Rotation = math.deg(math.atan2(y2 - y1, x2 - x1))
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BorderSizePixel = 0
	round(frame)
	frame.Parent = crouchButton
end

local head = Instance.new("Frame")
head.Position = UDim2.fromOffset(34, 9)
head.Size = UDim2.fromOffset(13, 13)
head.BackgroundColor3 = Color3.new(1, 1, 1)
head.BorderSizePixel = 0
round(head)
head.Parent = crouchButton
bar(35, 25, 23, 39)
bar(23, 39, 42, 39)
bar(42, 39, 36, 53)
bar(23, 39, 18, 53)
bar(34, 28, 47, 34)

local running, crouching = false, false

local function apply()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	cameraBase = Vector3.new(0, crouching and -1.8 or 0, 0)
	runButton.BackgroundColor3 = running and RED or Color3.fromRGB(25, 25, 25)
	crouchButton.BackgroundColor3 = crouching and RED or Color3.fromRGB(25, 25, 25)
	if humanoid then
		humanoid.WalkSpeed = crouching and CROUCH_SPEED or running and RUN_SPEED or WALK_SPEED
		humanoid.CameraOffset = cameraBase
	end
end

local function toggleRun()
	running = not running
	crouching = false
	apply()
end

local function toggleCrouch()
	crouching = not crouching
	running = false
	apply()
end

runButton.Activated:Connect(toggleRun)
crouchButton.Activated:Connect(toggleCrouch)

local function toggleBag()
	if bagOpen then
		closeBag()
	else
		openBag()
	end
end

bagButton.Activated:Connect(toggleBag)

local function press(input)
	if bagOpen or bagBusy or not equipped then
		return
	end
	holding = true
	local connection
	connection = input.Changed:Connect(function()
		if input.UserInputState == Enum.UserInputState.End then
			holding = false
			connection:Disconnect()
		end
	end)
	task.spawn(swing)
end

hitButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		press(input)
	end
end)

do
	local putAway = circle(small and -115 or -200, small and -290 or -410)
	putAway.Text = "PUT\nAWAY"
	putAway.TextSize = 14
	putAway.Visible = false

	local function stow()
		if not equipped or bagOpen or bagBusy or busy then
			return
		end
		busy, holding = true, false
		local info = equipped
		-- lift it a little, then swing it down behind the hip
		move(CFrame.new(0, 0.2, 0.2) * current * CFrame.Angles(math.rad(15), 0, math.rad(-10)), 0.14, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		sfx("rustle")
		move(CFrame.new(0.7, -1.9, 1.1) * current * CFrame.Angles(math.rad(-75), math.rad(-20), math.rad(-35)), 0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		if equipped == info then
			sfx("clink")
			unequip()
		end
		busy = false
	end

	putAway.Activated:Connect(stow)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and controls.Parent and input.KeyCode == Enum.KeyCode.Q then
			stow()
		end
	end)

	local connection
	connection = RunService.Heartbeat:Connect(function()
		if not controls.Parent then
			connection:Disconnect()
			return
		end
		putAway.Visible = equipped ~= nil and not bagOpen and not bagBusy
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not controls.Parent then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		press(input)
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		toggleRun()
	elseif input.KeyCode == Enum.KeyCode.C then
		toggleCrouch()
	elseif input.KeyCode == Enum.KeyCode.B then
		toggleBag()
	end
end)

player.CharacterAdded:Connect(function(character)
	bodyJoints = nil
	unequip()
	removeBagView()
	menu.Enabled = false
	bagOpen, bagBusy, busy = false, false, false
	character:WaitForChild("Humanoid")
	running, crouching = false, false
	apply()
	wearBag(character)
end)

if player.Character then
	task.spawn(wearBag, player.Character)
end

task.spawn(loadSounds)

do
	local RED_BLOOD, BONE = Color3.fromRGB(125, 10, 12), Color3.fromRGB(225, 215, 190)
	local MAX_NPCS = 6
	local npcs, owner, pools, loose = {}, {}, {}, {}
	local held
	local lift

	local function groundBelow(position)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { npcFolder, rubble, player.Character }
		return workspace:Raycast(position, Vector3.new(0, -14, 0), params)
	end

	local function newBit(size, cf, color, material, parent)
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = cf
		part.Color = color
		part.Material = material
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.Parent = parent
		return part
	end

	local function gib(size, position, color, velocity)
		local part = newBit(size, CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), color, Enum.Material.SmoothPlastic, rubble)
		part.CanCollide = true
		part.Anchored = false
		part.AssemblyLinearVelocity = velocity + Vector3.new(math.random(-8, 8), math.random(4, 14), math.random(-8, 8))
		task.delay(3, function()
			if part.Parent then
				part.Anchored = true
			end
		end)
		Debris:AddItem(part, 25)
		return part
	end

	local function pool(position, size)
		local hit = groundBelow(position)
		if not hit then
			return
		end
		local disc = newBit(Vector3.new(0.05, size, size), CFrame.new(hit.Position + hit.Normal * 0.03, hit.Position + hit.Normal) * CFrame.Angles(0, math.rad(90), 0), RED_BLOOD, Enum.Material.SmoothPlastic, rubble)
		disc.Shape = Enum.PartType.Cylinder
		disc.CanQuery = false
		disc.Reflectance = 0.12
		disc.Size = Vector3.new(0.05, size * 0.3, size * 0.3)
		TweenService:Create(disc, TweenInfo.new(4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, size * 1.4, size * 1.4) }):Play()
		table.insert(pools, disc)
		if #pools > 40 then
			table.remove(pools, 1):Destroy()
		end
		Debris:AddItem(disc, 30)
	end

	local function cry(npc)
		if npc.dead or (npc.scream and npc.scream.IsPlaying) then
			return
		end
		local list = #SCREAM_IDS > 0 and SCREAM_IDS or SFX.scream
		if #list == 0 then
			return
		end
		if npc.scream then
			npc.scream:Destroy()
		end
		local sound = Instance.new("Sound")
		sound.SoundId = list[math.random(#list)]
		sound.PlaybackSpeed = 0.92 + math.random() * 0.16
		sound.Volume = 2
		sound.RollOffMaxDistance = 300
		sound.Parent = npc.limbs.Head.part
		npc.scream = sound
		sound:Play()
	end

	local MEAT = Color3.fromRGB(150, 35, 45)

	local function spray(position, direction, amount)
		local point = Instance.new("Attachment")
		point.Parent = workspace.Terrain
		point.WorldCFrame = CFrame.lookAt(position, position + direction)
		local mist = Instance.new("ParticleEmitter")
		mist.Color = ColorSequence.new(RED_BLOOD)
		mist.Size = NumberSequence.new(0.3, 0.05)
		mist.Lifetime = NumberRange.new(0.3, 0.8)
		mist.Speed = NumberRange.new(6, 18)
		mist.SpreadAngle = Vector2.new(40, 40)
		mist.Acceleration = Vector3.new(0, -40, 0)
		mist.LightInfluence = 1
		mist.Rate = 0
		mist.EmissionDirection = Enum.NormalId.Front
		mist.Parent = point
		mist:Emit(amount)
		Debris:AddItem(point, 1.5)
		-- splatter whatever is behind him
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { npcFolder, rubble, player.Character }
		local hit = workspace:Raycast(position, direction.Unit * 9, params)
		if hit then
			for _ = 1, 5 do
				local size = 0.15 + math.random() * 0.8
				local at = hit.Position + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2
				at -= hit.Normal * (at - hit.Position):Dot(hit.Normal)
				local splat = newBit(Vector3.new(size, size * (0.5 + math.random()), 0.03), CFrame.lookAt(at + hit.Normal * 0.03, at + hit.Normal), RED_BLOOD, Enum.Material.SmoothPlastic, rubble)
				splat.CanQuery = false
				Debris:AddItem(splat, 30)
			end
		end
	end

	-- heartbeat-like spurts from a wound that stays on the part
	local function spurt(part, offset, duration)
		task.spawn(function()
			for i = 1, math.floor(duration / 0.1) do
				if not part.Parent then
					return
				end
				local position = part.CFrame:PointToWorldSpace(offset)
				local beat = i % 6 < 3 and 1 or 0.25
				local drop = gib(Vector3.one * (0.1 + math.random() * 0.14), position, RED_BLOOD, part.CFrame:VectorToWorldSpace(offset.Magnitude > 0 and offset.Unit or Vector3.yAxis) * 9 * beat)
				drop.CanQuery = false
				Debris:AddItem(drop, 1.2)
				if i % 7 == 0 then
					pool(position, 1.5)
				end
				task.wait(0.1)
			end
		end)
	end

	local function bleed(position, direction, amount)
		spray(position, direction, amount * 6)
		for _ = 1, math.ceil(amount * 1.5) do
			local drop = gib(Vector3.one * (0.1 + math.random() * 0.22), position, RED_BLOOD, direction * 8)
			drop.Reflectance = 0.1
			Debris:AddItem(drop, 1.5)
		end
		for _ = 1, math.floor(amount / 4) do
			local chunk = gib(Vector3.new(0.3, 0.15, 0.25) * (0.6 + math.random()), position, MEAT, direction * 6)
			chunk.CanQuery = false
			Debris:AddItem(chunk, 12)
		end
		pool(position, 1 + math.random() * 2)
		playSound("squelch", position, 1, 1.5)
	end

	local function detach(npc, name, direction)
		local limb = npc.limbs[name]
		if not limb or not limb.attached then
			return
		end
		cry(npc)
		limb.attached = false
		local part = limb.part
		if limb.socket then
			limb.socket:Destroy()
		end
		local top = part.CFrame * CFrame.new(0, name == "Head" and -0.6 or 1, 0)
		gib(Vector3.new(0.3, 0.8, 0.3), top.Position, BONE, direction * 4)
		bleed(top.Position, direction, 10)
		playSound("wood", top.Position, 1.3, 1.5)
		part.Parent = rubble
		part.CanCollide = true
		part.Anchored = false
		part.AssemblyLinearVelocity = direction * 14 + Vector3.new(0, 10, 0)
		local stump = Vector3.new(0, name == "Head" and -0.6 or 1, 0)
		spurt(part, stump, 2.5)
		if npc.limbs.Torso.attached then
			spurt(npc.limbs.Torso.part, limb.offset * 0.65, 4)
		end
		table.insert(loose, part)
		if #loose > 24 then
			table.remove(loose, 1):Destroy()
		end
		task.delay(3, function()
			if part.Parent then
				part.Anchored = true
			end
		end)
		return part
	end

	local function ragdoll(npc)
		local torso = npc.limbs.Torso.part
		for name, limb in npc.limbs do
			if limb.attached then
				limb.part.CanCollide = true
				if name ~= "Torso" then
					local a, b = Instance.new("Attachment"), Instance.new("Attachment")
					local joint = limb.part.CFrame * CFrame.new(0, name == "Head" and -0.6 or 0.9, 0)
					a.CFrame = torso.CFrame:ToObjectSpace(joint)
					b.CFrame = limb.part.CFrame:ToObjectSpace(joint)
					a.Parent, b.Parent = torso, limb.part
					local socket = Instance.new("BallSocketConstraint")
					socket.Attachment0, socket.Attachment1 = a, b
					socket.Parent = torso
					limb.socket = socket
				end
			end
		end
		for _, limb in npc.limbs do
			if limb.attached then
				limb.part.Anchored = false
			end
		end
	end

	local function die(npc)
		if npc.dead then
			return
		end
		npc.dead = true
		if npc.scream then
			npc.scream:Destroy()
			npc.scream = nil
		end
		ragdoll(npc)
		task.delay(25, function()
			if not npc.carried then
				npc.model:Destroy()
			end
		end)
	end

	local function openChest(npc, direction)
		if npc.open then
			return
		end
		npc.open = true
		local torso = npc.limbs.Torso.part
		local center = torso.Position
		torso.Color = RED_BLOOD
		for i = 1, 4 do
			for _, side in { -1, 1 } do
				gib(Vector3.new(0.9, 0.14, 0.14), center + Vector3.new(side * 0.5, i * 0.3 - 0.7, 0), BONE, direction * 10)
			end
		end
		gib(Vector3.new(0.2, 1.6, 0.2), center, BONE, direction * 6)
		for _ = 1, 7 do
			gib(Vector3.one * (0.35 + math.random() * 0.35), center, Color3.fromRGB(math.random(110, 165), 30, 45), direction * 8)
		end
		bleed(center, direction, 16)
		die(npc)
	end

	hurtNPC = function(part, power, direction)
		local npc = owner[part]
		if not npc then
			return
		end
		local limb = npc.limbs[part.Name]
		if not limb or not limb.attached then
			return
		end
		cry(npc)
		limb.health -= power * 4
		bleed(part.Position, direction, 5)
		if limb.health > 0 then
			return
		end
		if part.Name == "Torso" then
			openChest(npc, direction)
		else
			detach(npc, part.Name, direction)
			if part.Name == "Head" or not (npc.limbs["Left Leg"].attached or npc.limbs["Right Leg"].attached) then
				die(npc)
			end
		end
	end

	local OFFSETS = {
		Torso = { Vector3.new(2, 2, 1), Vector3.new(0, 0, 0) },
		Head = { Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0) },
		["Left Arm"] = { Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0) },
		["Right Arm"] = { Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0) },
		["Left Leg"] = { Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0) },
		["Right Leg"] = { Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0) },
	}

	local function spawnNPC()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local angle, distance = math.random() * math.pi * 2, math.random(25, 60)
		local hit = groundBelow(root.Position + Vector3.new(math.cos(angle) * distance, 8, math.sin(angle) * distance))
		if not hit or hit.Normal.Y < 0.8 then
			return
		end
		local npc = { model = Instance.new("Model"), limbs = {}, cf = CFrame.new(hit.Position + Vector3.new(0, 3, 0)), turn = 0, clock = 0 }
		local shirt = Color3.fromHSV(math.random(), 0.6, 0.7)
		local skin = Color3.fromRGB(230, 185, 140)
		for name, data in OFFSETS do
			local color = name == "Torso" and shirt or name:find("Leg") and Color3.fromRGB(45, 55, 80) or skin
			local part = newBit(data[1], npc.cf + data[2], color, Enum.Material.SmoothPlastic, npc.model)
			part.Name = name
			npc.limbs[name] = { part = part, offset = data[2], attached = true, health = name == "Torso" and 30 or 12 }
			owner[part] = npc
		end
		local face = Instance.new("Decal")
		face.Texture = "rbxasset://textures/face.png"
		face.Parent = npc.limbs.Head.part
		npc.model.Parent = npcFolder
		table.insert(npcs, npc)
	end

	local function walk(npc, dt)
		npc.turn -= dt
		if npc.turn <= 0 then
			npc.turn = math.random(2, 5)
			npc.cf = CFrame.new(npc.cf.Position) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
		end
		local legs = npc.limbs["Left Leg"].attached and npc.limbs["Right Leg"].attached
		local ahead = npc.cf * CFrame.new(0, 0, -(legs and 5 or 2) * dt)
		local hit = groundBelow(ahead.Position)
		if hit and math.abs(hit.Position.Y + 3 - ahead.Y) < 1.5 then
			npc.cf = ahead.Rotation + Vector3.new(ahead.X, hit.Position.Y + 3, ahead.Z)
		else
			npc.turn = 0
		end
		npc.clock += dt * 6
		for name, limb in npc.limbs do
			if limb.attached then
				local angle = (name == "Torso" or name == "Head") and 0 or math.sin(npc.clock) * 0.6 * ((name == "Left Arm" or name == "Right Leg") and 1 or -1)
				limb.part.CFrame = npc.cf * CFrame.new(limb.offset) * CFrame.new(0, 1, 0) * CFrame.Angles(angle, 0, 0) * CFrame.new(0, -1, 0)
			end
		end
	end

	local MAX_PULL = 1.6
	local rips = {}

	local function newFibers(count, parent)
		local list = {}
		for i = 1, count do
			local top = newBit(Vector3.one, CFrame.new(), RED_BLOOD, Enum.Material.SmoothPlastic, parent)
			local bottom = top:Clone()
			bottom.Parent = parent
			top.CanQuery, bottom.CanQuery = false, false
			list[i] = { top, bottom, snap = 0.55 + math.random() * 0.6 }
		end
		return list
	end

	-- two-piece strand that sags, thins out and snaps as tension rises
	local function drawFiber(fiber, a, b, tension, width, color)
		local gap = (b - a).Magnitude
		local hidden = gap < 0.08 or tension > fiber.snap
		local middle = (a + b) / 2 - Vector3.new(0, gap * 0.18 * (1 - tension), 0)
		local thick = math.max(width * (1 - tension * 0.8), 0.04)
		for i, ends in { { a, middle }, { middle, b } } do
			local piece = fiber[i]
			local length = (ends[2] - ends[1]).Magnitude
			piece.Transparency = hidden and 1 or 0
			piece.Color = color
			piece.Size = Vector3.new(thick, thick, math.max(length, 0.05))
			if length > 0.01 then
				piece.CFrame = CFrame.lookAt((ends[1] + ends[2]) / 2, ends[2])
			end
		end
	end

	local function updateRip(npc)
		local rip = npc.rip
		local base = rip.base
		local total = (rip.pull[-1] + rip.pull[1]) / (MAX_PULL * 2)
		local shiver = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * total * 0.07
		for _, side in { -1, 1 } do
			local pull = rip.pull[side]
			local p = pull / MAX_PULL
			local half = rip.halves[side]
			local width = 1 + p * 0.25
			local frame = base * CFrame.new(side * (width / 2 + pull * 0.75), -p * 0.15, 0) * CFrame.Angles(0, 0, side * p * 0.22)
			half.Size = Vector3.new(width, 2 - p * 0.2, 1 - p * 0.2)
			half.CFrame = frame + shiver
			for _, name in (side == -1 and { "Left Arm", "Left Leg" } or { "Right Arm", "Right Leg" }) do
				local limb = npc.limbs[name]
				if limb.attached then
					limb.part.CFrame = frame * CFrame.new(limb.offset - Vector3.new(side * 0.5, 0, 0)) + shiver
				end
			end
		end
		local head = npc.limbs.Head
		if head.attached then
			head.part.CFrame = base * CFrame.new((rip.pull[1] - rip.pull[-1]) * 0.25, 1.6 - total * 0.35, 0) * CFrame.Angles(math.rad(total * 25), 0, (rip.pull[-1] - rip.pull[1]) * 0.2) + shiver
		end
		if rip.heads then
			for _, side in { -1, 1 } do
				local h = rip.heads[side]
				local half = rip.halves[side]
				local cf = half.CFrame * CFrame.new(-side * (half.Size.X / 2 - 0.3), 1.6, 0)
				h.skull.CFrame = cf
				h.eye.CFrame = cf * CFrame.new(-side * 0.05, 0.18, -0.62)
				h.mouth.CFrame = cf * CFrame.new(-side * 0.15, -0.25, -0.62)
				h.inside.CFrame = cf * CFrame.new(-side * 0.31, 0, 0)
			end
		end
		for i, fiber in rip.fibers do
			if i > 10 then
				if rip.heads then
					local offset = Vector3.new(0, 0.4 - (i - 11) * 0.27, (i % 2 - 0.5) * 0.6)
					drawFiber(fiber, rip.heads[-1].skull.CFrame:PointToWorldSpace(offset + Vector3.new(0.3, 0, 0)), rip.heads[1].skull.CFrame:PointToWorldSpace(offset - Vector3.new(0.3, 0, 0)), total, 0.2, RED_BLOOD)
				end
				continue
			end
			local y = 0.85 - (i - 1) % 5 * 0.42
			local z = i > 5 and 0.25 or -0.25
			local a = rip.halves[-1].CFrame:PointToWorldSpace(Vector3.new(rip.halves[-1].Size.X / 2, y, z))
			local b = rip.halves[1].CFrame:PointToWorldSpace(Vector3.new(-rip.halves[1].Size.X / 2, y, z))
			drawFiber(fiber, a, b, total, 0.3, i % 3 == 0 and rip.color or RED_BLOOD)
		end
	end

	local function endRip(npc)
		local rip = npc.rip
		if not rip then
			return
		end
		npc.rip = nil
		rips[npc] = nil
		for _, half in rip.halves do
			owner[half] = nil
			half:Destroy()
		end
		for _, fiber in rip.fibers do
			fiber[1]:Destroy()
			fiber[2]:Destroy()
		end
		if rip.heads then
			for _, h in rip.heads do
				owner[h.skull] = nil
				for _, bit in h do
					bit:Destroy()
				end
			end
			local head = npc.limbs.Head
			if head.attached then
				head.part.Transparency = 0
				head.part.CanQuery = true
				local face = head.part:FindFirstChildOfClass("Decal")
				if face then
					face.Transparency = 0
				end
			end
		end
		local torso = npc.limbs.Torso
		if torso.attached then
			torso.part.Transparency = 0
			torso.part.CanQuery = true
		end
	end

	local function startRip(npc)
		if npc.rip then
			return npc.rip
		end
		local torso = npc.limbs.Torso.part
		local rip = { base = torso.CFrame, color = torso.Color, pull = { [-1] = 0, [1] = 0 }, done = {}, halves = {} }
		for _, side in { -1, 1 } do
			local half = newBit(torso.Size, torso.CFrame, torso.Color, Enum.Material.SmoothPlastic, npc.model)
			half.Name = "Torso"
			owner[half] = npc
			rip.halves[side] = half
		end
		rip.fibers = newFibers(14, npc.model)
		local head = npc.limbs.Head
		if head.attached then
			rip.heads = {}
			for _, side in { -1, 1 } do
				local function piece(size, color)
					local bit = newBit(size, torso.CFrame, color, Enum.Material.SmoothPlastic, npc.model)
					bit.CanQuery = false
					return bit
				end
				local skull = piece(Vector3.new(0.6, 1.2, 1.2), head.part.Color)
				skull.Name = "Head"
				owner[skull] = npc
				rip.heads[side] = { skull = skull, eye = piece(Vector3.new(0.14, 0.18, 0.04), Color3.new(0, 0, 0)), mouth = piece(Vector3.new(0.3, 0.14, 0.04), Color3.fromRGB(45, 0, 0)), inside = piece(Vector3.new(0.05, 1.1, 1.1), RED_BLOOD) }
			end
			head.part.Transparency = 1
			head.part.CanQuery = false
			local face = head.part:FindFirstChildOfClass("Decal")
			if face then
				face.Transparency = 1
			end
		end
		torso.Transparency = 1
		torso.CanQuery = false
		npc.rip = rip
		rips[npc] = true
		updateRip(npc)
		return rip
	end

	local function stretchLimb(part, size, isHead, joint, goal, rest, fibers, view)
		local line = goal - joint
		local extra = math.max(line.Magnitude - rest, 0)
		local down = line.Magnitude > 0.05 and line.Unit or -Vector3.yAxis
		local right = down:Cross(view.LookVector)
		right = right.Magnitude > 0.05 and right.Unit or view.RightVector
		local tension = math.clamp(extra / 3.2, 0, 1)
		local thin = isHead and 1 or 1 / math.sqrt(1 + extra * 0.25)
		part.Size = Vector3.new(size.X * thin, size.Y + (isHead and 0 or extra * 0.3), size.Z * thin)
		local shiver = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * tension * 0.08
		part.CFrame = CFrame.fromMatrix(goal + shiver, right, isHead and down or -down)
		local tip = part.CFrame:PointToWorldSpace(Vector3.new(0, isHead and -part.Size.Y / 2 or part.Size.Y / 2, 0))
		for i, fiber in fibers do
			local spread = Vector3.new(i % 2 == 0 and 0.22 or -0.22, 0, i > 2 and 0.22 or -0.22)
			drawFiber(fiber, joint + spread, tip + part.CFrame:VectorToWorldSpace(spread * thin), tension * 0.9, 0.34, i == 1 and part.Color or RED_BLOOD)
		end
	end

	local grabButton = circle(small and -240 or -350, small and -140 or -230)
	grabButton.Text = "GRAB"
	local stabButton = circle(small and -240 or -350, small and -55 or -130)
	stabButton.Text = "STAB"
	stabButton.Visible = false

	local pad = Instance.new("TextButton")
	pad.AnchorPoint = Vector2.new(0.5, 0.5)
	pad.Position = UDim2.new(0, 110, 0.4, 0)
	pad.Size = UDim2.fromOffset(120, 120)
	pad.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	pad.BackgroundTransparency = 0.5
	pad.Text = ""
	pad.Visible = false
	round(pad)
	pad.Parent = controls
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.Size = UDim2.fromOffset(48, 48)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	round(knob)
	knob.Parent = pad

	local stickInput, stickStart, stick = nil, nil, Vector2.zero

	-- limb joystick, sits above the split joystick while you hold him by the torso
	local limbPad = pad:Clone()
	limbPad.Position = UDim2.new(0, 110, 0.4, -62)
	limbPad.Size = UDim2.fromOffset(110, 110)
	limbPad.Parent = controls
	local limbKnob = limbPad:FindFirstChildOfClass("Frame")
	local limbInput, limbStart, limbStick, limbSpent = nil, nil, Vector2.zero, false
	local PAD_HOME = pad.Position

	local function resetLimbStick()
		limbInput, limbStick = nil, Vector2.zero
		limbKnob.Position = UDim2.fromScale(0.5, 0.5)
	end
	local stabInput, stabStart, depth, stabbed = nil, 0, 0, false

	local function endStab()
		if not stabInput then
			return
		end
		stabInput, depth, stabbed = nil, 0, false
		busy = false
		if equipped then
			current = STYLES[equipped.style].rest
		end
	end

	local function release()
		if not held then
			return
		end
		local grab = held
		held, grabPoint = nil, nil
		endStab()
		stickInput, stick = nil, Vector2.zero
		knob.Position = UDim2.fromScale(0.5, 0.5)
		pad.Visible = false
		stabButton.Visible = false
		grabButton.Text = "GRAB"
		for _, arm in grab.arms do
			arm:Destroy()
		end
		if grab.fibers then
			for _, fiber in grab.fibers do
				fiber[1]:Destroy()
				fiber[2]:Destroy()
			end
		end
		local part = grab.part
		if part.Parent then
			if grab.torn then
				part.Anchored = false
				part.CanCollide = true
				part.AssemblyLinearVelocity = camera.CFrame.LookVector * 18
				task.delay(3, function()
					if part.Parent and not (held and held.part == part) then
						part.Anchored = true
					end
				end)
			else
				part.Size = grab.size
				part.CFrame = grab.home
				if grab.npc.dead then
					part.Anchored = false
				end
			end
		end
		if not equipped and not bagOpen then
			crosshair.Enabled = false
			player.CameraMode = previousMode
		end
	end

	local function split(npc, rip)
		if npc.split then
			return
		end
		npc.split = true
		npc.rip = nil
		rips[npc] = nil
		local torso = npc.limbs.Torso
		local base = rip.base
		for _, fiber in rip.fibers do
			fiber[1]:Destroy()
			fiber[2]:Destroy()
		end
		for _, side in { -1, 1 } do
			local half = rip.halves[side]
			local body, extra = {}, {}
			for _, name in (side == -1 and { "Left Arm", "Left Leg" } or { "Right Arm", "Right Leg" }) do
				local limb = npc.limbs[name]
				if limb.attached then
					table.insert(body, limb.part)
				end
			end
			if rip.heads then
				local h = rip.heads[side]
				table.insert(body, h.skull)
				for _, bit in { h.eye, h.mouth, h.inside } do
					table.insert(extra, bit)
				end
			end
			local inner = half.CFrame * CFrame.new(-side * (half.Size.X / 2 + 0.03), 0, 0)
			local function add(size, cf, color)
				table.insert(extra, newBit(size, cf, color, Enum.Material.SmoothPlastic, rubble))
			end
			add(Vector3.new(0.06, half.Size.Y * 0.96, half.Size.Z * 0.92), inner, MEAT)
			for i = 1, 4 do
				add(Vector3.new(0.08, 0.09, 0.75), inner * CFrame.new(-side * 0.05, i * 0.32 - 0.5, 0), BONE)
			end
			for i = 1, 8 do
				add(Vector3.one * (0.22 + math.random() * 0.16), inner * CFrame.new(-side * 0.1, -0.2 - math.random() * 0.7, math.random() * 0.6 - 0.3), Color3.fromRGB(math.random(140, 190), 60, 70))
			end
			local function join(part, solid)
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = half, part
				weld.Parent = part
				part.Parent = rubble
				part.CanCollide = solid
				part.Massless = not solid
				part.Anchored = false
				Debris:AddItem(part, 40)
			end
			for _, part in body do
				owner[part] = npc
				part.CanQuery = true
				join(part, true)
				table.insert(loose, part)
			end
			for _, part in extra do
				part.CanQuery = false
				join(part, false)
			end
			half.Parent = rubble
			half.CanCollide = true
			half.CanQuery = true
			half.Anchored = false
			half.AssemblyLinearVelocity = base.RightVector * side * 7
			half.AssemblyAngularVelocity = base.LookVector * side * 2
			Debris:AddItem(half, 40)
			table.insert(loose, half)
			spurt(half, Vector3.new(-side * half.Size.X / 2, 0.6, 0), 4)
		end
		for _, limb in npc.limbs do
			limb.attached = false
		end
		die(npc)
		torso.part:Destroy()
		npc.limbs.Head.part:Destroy()
		for _ = 1, 4 do
			bleed(base.Position, Vector3.new(math.random() - 0.5, 0.5, math.random() - 0.5).Unit, 8)
		end
		pool(base.Position, 6)
	end

	local function comeOff(downward)
		if not held or held.torn then
			return
		end
		local grab = held
		local npc, direction = grab.npc, -camera.CFrame.LookVector
		if grab.fibers then
			for _, fiber in grab.fibers do
				fiber[1]:Destroy()
				fiber[2]:Destroy()
			end
			grab.fibers = nil
		end
		grab.part.Size = grab.size
		kick(3)
		if grab.name == "Head" and downward then
			release()
			split(npc, startRip(npc))
			return
		end
		local part = detach(npc, grab.name, direction)
		if part then
			grab.torn = true
			part.Anchored = true
			part.CanCollide = false
			grabButton.Text = "THROW"
			if grab.name == "Head" or not (npc.limbs["Left Leg"].attached or npc.limbs["Right Leg"].attached) then
				die(npc)
			end
		end
	end

	local function aim()
		camera = workspace.CurrentCamera
		local size = camera.ViewportSize
		local ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		local targets = { npcFolder }
		for _, part in loose do
			if part.Parent then
				table.insert(targets, part)
			end
		end
		params.FilterDescendantsInstances = targets
		return workspace:Raycast(ray.Origin, ray.Direction * 10, params), ray.Direction
	end

	local carry

	local freeButton = circle(small and -240 or -350, small and -55 or -130)
	freeButton.Text = "FREE\nHAND"
	freeButton.TextSize = 14
	freeButton.Visible = false

	local splitButton = circle(small and -240 or -350, small and -55 or -130)
	splitButton.Text = "BOTH\nHANDS"
	splitButton.TextSize = 13
	splitButton.Visible = false

	local function clearFibers(list)
		for _, fiber in list do
			fiber[1]:Destroy()
			fiber[2]:Destroy()
		end
	end

	local function freeHand()
		local second = carry and carry.second
		if not second then
			return
		end
		carry.second = nil
		if second.split then
			endRip(carry.npc)
		else
			clearFibers(second.fibers)
			if second.limb.attached then
				second.limb.part.Size = second.size
			end
		end
	end

	local function drop()
		if not carry then
			return
		end
		freeHand()
		endStab()
		local npc = carry.npc
		for _, arm in carry.arms do
			arm:Destroy()
		end
		carry, grabPoint = nil, nil
		npc.carried = false
		stickInput, stick = nil, Vector2.zero
		knob.Position = UDim2.fromScale(0.5, 0.5)
		pad.Visible, stabButton.Visible, freeButton.Visible = false, false, false
		limbPad.Visible = false
		pad.Position = PAD_HOME
		resetLimbStick()
		splitButton.Visible = false
		grabButton.Text = "GRAB"
		if npc.dead then
			ragdoll(npc)
			task.delay(20, function()
				if not npc.carried then
					npc.model:Destroy()
				end
			end)
		elseif npc.limbs.Torso.attached then
			local position = npc.limbs.Torso.part.Position
			local hit = groundBelow(position)
			if hit then
				npc.cf = npc.cf.Rotation + Vector3.new(position.X, hit.Position.Y + 3, position.Z)
			end
		end
		if not equipped and not bagOpen then
			crosshair.Enabled = false
			player.CameraMode = previousMode
		end
	end

	lift = function(npc)
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		crosshair.Enabled = true
		npc.carried = true
		carry = { npc = npc, tool = equipped, arms = {}, offset = Vector3.new(0, -0.2, -5) }
		grabButton.Text = "LET GO"
		pad.Visible = true
		pad.Position = UDim2.new(0, 110, 0.4, 66)
		cry(npc)
		playSound("thump", npc.limbs.Torso.part.Position, 1.4, 1)
	end

	splitButton.Activated:Connect(function()
		if not carry or carry.second or equipped or bagOpen or bagBusy then
			return
		end
		startRip(carry.npc)
		carry.second = { split = true }
		playSound("thump", carry.npc.limbs.Torso.part.Position, 1.6, 1)
	end)

	local function makeHands()
		if #carry.arms > 0 then
			return
		end
		local hand = player.Character:FindFirstChild("RightHand") or player.Character:FindFirstChild("Right Arm")
		local skin = hand and hand.Color or Color3.fromRGB(230, 190, 150)
		for i = 1, 2 do
			carry.arms[i] = newBit(Vector3.one, CFrame.new(), skin, Enum.Material.SmoothPlastic, camera)
			carry.arms[i].CanQuery = false
		end
	end

	-- tap a body part on screen to reach for it with the other hand
	local function reach(position)
		if not carry or carry.second then
			return
		end
		if equipped then
			return
		end
		local npc = carry.npc
		local ray = camera:ScreenPointToRay(position.X, position.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { npc.model }
		local result = workspace:Raycast(ray.Origin, ray.Direction * 15, params)
		if not result then
			return
		end
		local name = result.Instance.Name
		local limb = npc.limbs[name]
		if not limb or not limb.attached then
			return
		end
		if name == "Torso" then
			startRip(npc)
			carry.second = { split = true }
		else
			carry.second = { name = name, limb = limb, size = limb.part.Size, offset = Vector3.zero, fibers = newFibers(4, camera) }
		end
		playSound("thump", result.Position, 1.6, 1)
	end

	local function key(code)
		return UserInputService:IsKeyDown(code) and 1 or 0
	end

	local function updateCarry(dt, x, y)
		local npc = carry.npc
		if not npc.model.Parent or not npc.limbs.Torso.attached or not player.Character then
			drop()
			return
		end
		if equipped ~= carry.tool then
			freeHand()
			carry.tool = equipped
		end
		local view = camera.CFrame
		local pullX = limbStick.X + key(Enum.KeyCode.L) - key(Enum.KeyCode.J)
		local pullY = -limbStick.Y + key(Enum.KeyCode.I) - key(Enum.KeyCode.K)
		local pushing = Vector2.new(pullX, pullY).Magnitude
		if pushing < 0.15 then
			limbSpent = false
			if carry.second and carry.second.byStick then
				freeHand()
			end
		elseif pushing > 0.5 and not carry.second and not limbSpent and not equipped and not bagOpen and not bagBusy then
			-- push toward the limb you want. He faces you, so your left is his right
			local side = pullX < 0 and "Right" or "Left"
			local name = pullY > math.abs(pullX) and "Head" or side .. (pullY < -0.35 and " Leg" or " Arm")
			local limb = npc.limbs[name]
			if limb.attached then
				carry.second = { name = name, limb = limb, size = limb.part.Size, offset = Vector3.zero, fibers = newFibers(4, camera), byStick = true }
				cry(npc)
			end
		end
		local second = carry.second
		if not (second and second.split) then
			-- unless you are splitting him, the bottom stick moves him around
			local moved = carry.offset + Vector3.new(x, y, 0) * dt * 3
			carry.offset = Vector3.new(math.clamp(moved.X, -2.5, 2.5), math.clamp(moved.Y, -2, 2), moved.Z)
		end
		local position = view:PointToWorldSpace(carry.offset) + Vector3.new(0, math.sin(os.clock() * 2) * 0.08, 0)
		local flat = Vector3.new(view.LookVector.X, 0, view.LookVector.Z)
		if flat.Magnitude > 0.05 then
			npc.cf = CFrame.lookAt(position, position - flat.Unit)
		else
			npc.cf = npc.cf.Rotation + position
		end
		for name, limb in npc.limbs do
			if limb.attached then
				if limb.socket then
					limb.socket:Destroy()
					limb.socket = nil
				end
				limb.part.Anchored = true
				limb.part.CanCollide = false
				local swing = (name == "Torso" or name == "Head" or npc.dead) and 0 or math.sin(os.clock() * 9 + limb.offset.X * 4) * 0.35
				limb.part.CFrame = npc.cf * CFrame.new(limb.offset) * CFrame.new(0, 1, 0) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -1, 0)
			end
		end
		local torso = npc.limbs.Torso.part
		-- he faces you, so his +X side is on your left
		local firstHand = torso.CFrame:PointToWorldSpace(Vector3.new(0.9, 0.1, -0.55))
		local otherHand
		if second and second.split then
			local rip = npc.rip
			rip.base = torso.CFrame
			local pull = math.clamp(rip.pull[1] + math.abs(x) * (1 - rip.pull[1] / MAX_PULL * 0.65) * dt * 1.2, 0, MAX_PULL)
			rip.pull[-1], rip.pull[1] = pull, pull
			if math.abs(x) > 0.2 then
				cry(npc)
			end
			updateRip(npc)
			-- one hand on each side
			local function edge(i)
				local half = rip.halves[i]
				return half.CFrame:PointToWorldSpace(Vector3.new(i * half.Size.X / 2, 0.1, -0.55))
			end
			local a, b = edge(-1), edge(1)
			if (a - view.Position):Dot(view.RightVector) > (b - view.Position):Dot(view.RightVector) then
				a, b = b, a
			end
			firstHand, otherHand = a, b
			if pull >= MAX_PULL - 0.02 then
				npc.rip = nil
				rips[npc] = nil
				kick(3)
				drop()
				split(npc, rip)
				return
			end
		elseif second then
			local limb = second.limb
			if not limb.attached then
				freeHand()
				return
			end
			local isHead = second.name == "Head"
			local joint = torso.CFrame:PointToWorldSpace(limb.offset + Vector3.new(0, isHead and -0.6 or 1, 0))
			local rest = npc.cf:PointToWorldSpace(limb.offset)
			local stretched = second.offset.Magnitude
			if pushing > 0.15 then
				cry(npc)
			end
			second.offset += (view.RightVector * pullX + view.UpVector * pullY) * dt * 4 / (1 + stretched * 0.6)
			stretchLimb(limb.part, second.size, isHead, joint, rest + second.offset, (rest - joint).Magnitude, second.fibers, view)
			otherHand = limb.part.Position
			if second.offset.Magnitude > 3 then
				local name, direction = second.name, -view.LookVector
				limb.part.Size = second.size
				freeHand()
				limbSpent = true
				kick(3)
				detach(npc, name, direction)
				if name == "Head" or not (npc.limbs["Left Leg"].attached or npc.limbs["Right Leg"].attached) then
					die(npc)
				end
				return
			end
		end
		local bagging = bagOpen or bagBusy
		stabButton.Visible = equipped ~= nil
		freeButton.Visible = second ~= nil and not bagging
		splitButton.Visible = not equipped and not second and not bagging
		limbPad.Visible = not equipped and not bagging and not (second and second.split)
		if not bagging then
			crosshair.Enabled = true
			player.CameraMode = Enum.CameraMode.LockFirstPerson
		end
		if equipped or bagging then
			grabPoint = firstHand
			for _, arm in carry.arms do
				arm.Transparency = 1
			end
		else
			grabPoint = nil
			makeHands()
			-- arm 1 is the left hand holding him, arm 2 the free right hand
			carry.arms[1].Transparency = 0
			placeArm(carry.arms[1], firstHand, view:PointToWorldSpace(Vector3.new(-1.3, -2.1, 0.3)))
			carry.arms[2].Transparency = 0
			placeArm(carry.arms[2], otherHand or view:PointToWorldSpace(Vector3.new(1.3, -1.4, -2)), view:PointToWorldSpace(Vector3.new(1.3, -2.1, 0.3)))
		end
	end

	freeButton.Activated:Connect(freeHand)
	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if not processed and controls.Parent then
			reach(position)
		end
	end)

	local function grab()
		if carry then
			drop()
			return
		end
		if held then
			release()
			return
		end
		if bagOpen or bagBusy or busy then
			return
		end
		local result = aim()
		local part = result and result.Instance
		local npc = part and owner[part]
		if not npc then
			return
		end
		local isLoose = table.find(loose, part) ~= nil
		local name = part.Name
		if not isLoose and (not npc.limbs[name].attached or (name ~= "Torso" and npc.rip)) then
			return
		end
		if not isLoose and name == "Torso" then
			lift(npc)
			return
		end
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		crosshair.Enabled = true
		local hand = player.Character:FindFirstChild("RightHand") or player.Character:FindFirstChild("Right Arm")
		local skin = hand and hand.Color or Color3.fromRGB(230, 190, 150)
		local made = {}
		for i = 1, (equipped and 0 or 2) do
			made[i] = newBit(Vector3.one, CFrame.new(), skin, Enum.Material.SmoothPlastic, camera)
			made[i].CanQuery = false
		end
		held = { npc = npc, name = name, part = part, tool = equipped, arms = made, torn = isLoose, offset = Vector3.zero, size = part.Size, home = part.CFrame }
		if isLoose then
			part.Anchored = true
			part.CanCollide = false
			held.carry = camera.CFrame:PointToObjectSpace(part.Position)
		else
			held.joint = part.CFrame:PointToWorldSpace(Vector3.new(0, name == "Head" and -0.6 or 1, 0))
			held.reach = part.Position - held.joint
			held.fibers = newFibers(4, camera)
			cry(npc)
		end
		grabButton.Text = isLoose and "THROW" or "LET GO"
		pad.Visible = true
		playSound("thump", result.Position, 1.4, 1)
	end

	local function stabHit()
		local result, direction = aim()
		if not result or not owner[result.Instance] then
			return
		end
		bleed(result.Position, -direction, 6)
		local wound = newBit(Vector3.new(0.18, 0.4, 0.06), CFrame.lookAt(result.Position, result.Position + result.Normal), RED_BLOOD, Enum.Material.SmoothPlastic, rubble)
		wound.CanQuery = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = result.Instance, wound
		weld.Parent = wound
		wound.Anchored = false
		Debris:AddItem(wound, 20)
		kick(1)
		hurtNPC(result.Instance, 1, direction)
	end

	local function setDepth(value)
		depth = math.clamp(value, 0, 1)
		current = STYLES.push.rest:Lerp(at(0.25, -0.55, -3.4, -4, 4), depth)
		if depth > 0.7 and not stabbed then
			stabbed = true
			stabHit()
		elseif depth < 0.35 then
			stabbed = false
		end
	end

	local function quickStab()
		if not (held or carry) or not equipped or busy then
			return
		end
		busy = true
		for i = 1, 6 do
			setDepth(i / 6)
			task.wait(0.02)
		end
		task.wait(0.08)
		busy = false
		current = STYLES[equipped and equipped.style or "tap"].rest
		depth, stabbed = 0, false
	end

	local function pressed(input)
		return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
	end

	grabButton.Activated:Connect(grab)
	stabButton.InputBegan:Connect(function(input)
		if pressed(input) and (held or carry) and equipped and not busy then
			busy = true
			stabInput, stabStart = input, input.Position.Y
			setDepth(0)
		end
	end)
	pad.InputBegan:Connect(function(input)
		if pressed(input) then
			stickInput, stickStart = input, input.Position
		end
	end)
	limbPad.InputBegan:Connect(function(input)
		if pressed(input) then
			limbInput, limbStart = input, input.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		local moving = input.UserInputType == Enum.UserInputType.MouseMovement
		if limbInput and (input == limbInput or moving) then
			local delta = Vector2.new(input.Position.X - limbStart.X, input.Position.Y - limbStart.Y)
			if delta.Magnitude > 45 then
				delta = delta.Unit * 45
			end
			limbStick = delta / 45
			limbKnob.Position = UDim2.new(0.5, delta.X, 0.5, delta.Y)
		end
		if stickInput and (input == stickInput or moving) then
			local delta = Vector2.new(input.Position.X - stickStart.X, input.Position.Y - stickStart.Y)
			if delta.Magnitude > 45 then
				delta = delta.Unit * 45
			end
			stick = delta / 45
			knob.Position = UDim2.new(0.5, delta.X, 0.5, delta.Y)
		elseif stabInput and (input == stabInput or moving) then
			setDepth((stabStart - input.Position.Y) / 90)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if limbInput and (input == limbInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
			resetLimbStick()
		end
		if stickInput and (input == stickInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
			stickInput, stick = nil, Vector2.zero
			knob.Position = UDim2.fromScale(0.5, 0.5)
		end
		if stabInput and (input == stabInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
			endStab()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not controls.Parent then
			return
		end
		if input.KeyCode == Enum.KeyCode.G then
			grab()
		elseif input.KeyCode == Enum.KeyCode.V then
			quickStab()
		end
	end)

	local clock = 0
	local heartbeat
	heartbeat = RunService.Heartbeat:Connect(function(dt)
		if not controls.Parent then
			heartbeat:Disconnect()
			return
		end
		clock += dt
		if clock > 4 then
			clock = 0
			local alive = 0
			for i = #npcs, 1, -1 do
				if npcs[i].dead then
					table.remove(npcs, i)
				else
					alive += 1
				end
			end
			if alive < MAX_NPCS then
				spawnNPC()
			end
		end
		for npc in rips do
			if (npc.dead and not npc.carried) or not npc.limbs.Torso.attached or not npc.model.Parent then
				endRip(npc)
			end
		end
		for _, npc in npcs do
			if not npc.dead and not npc.rip and not npc.carried and not (held and held.npc == npc and not held.torn) then
				walk(npc, dt)
			end
		end
		if carry then
			updateCarry(dt, stick.X + key(Enum.KeyCode.Right) - key(Enum.KeyCode.Left), -stick.Y + key(Enum.KeyCode.Up) - key(Enum.KeyCode.Down))
			return
		end
		if not held then
			return
		end
		if equipped ~= held.tool or bagOpen or not held.part.Parent then
			release()
			return
		end
		stabButton.Visible = equipped ~= nil
		local view = camera.CFrame
		local x = stick.X + key(Enum.KeyCode.Right) - key(Enum.KeyCode.Left)
		local y = -stick.Y + key(Enum.KeyCode.Up) - key(Enum.KeyCode.Down)
		local motion = (view.RightVector * x + view.UpVector * y) * dt * 4
		local part = held.part
		part.Anchored = true
		if held.torn then
			held.carry += view:VectorToObjectSpace(motion)
			part.CFrame = CFrame.new(view:PointToWorldSpace(held.carry)) * view.Rotation * CFrame.Angles(math.rad(30), 0, 0)
		else
			local limb = held.npc.limbs[held.name]
			if not limb.attached then
				release()
				return
			end
			if limb.socket then
				limb.socket:Destroy()
				limb.socket = nil
			end
			local stretched = math.max((held.reach + held.offset).Magnitude - held.reach.Magnitude, 0)
			held.offset += motion / (1 + stretched * 0.6)
			local goal = held.joint + held.reach + held.offset
			stretchLimb(part, held.size, held.name == "Head", held.joint, goal, held.reach.Magnitude, held.fibers, view)
			local extra = math.max((goal - held.joint).Magnitude - held.reach.Magnitude, 0)
			local away = (held.joint - view.Position).Magnitude
			if held.offset.Magnitude > 3.5 or away > 12 then
				comeOff(held.offset.Y < -2.2)
				return
			end
		end
		if equipped then
			grabPoint = part.Position
		else
			for i, side in { 1, -1 } do
				placeArm(held.arms[i], part.Position + view.RightVector * side * 0.35, view:PointToWorldSpace(Vector3.new(1.3 * side, -2.1, 0.3)))
			end
		end
	end)

	for _ = 1, MAX_NPCS do
		spawnNPC()
	end
end
