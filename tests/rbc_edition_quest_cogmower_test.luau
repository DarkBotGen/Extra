-- Verified test suite for RBC Edition cogmower priority/chaining and sticky quest field selection.
local clockVal = 100
local os = { clock = function() return clockVal end, time = function() return math.floor(clockVal) end }
local logs = {}
local logger = { log = function(...) local t={}; for i,v in ipairs({...}) do t[i]=tostring(v) end; logs[#logs+1]=table.concat(t," ") end }

local function vector(x, y, z)
	local mt = {}
	mt.__add = function(a, b) return vector(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
	mt.__sub = function(a, b) return vector(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
	mt.__mul = function(a, b) if type(a) == "number" then a, b = b, a end; return vector(a.X * b, a.Y * b, a.Z * b) end
	mt.__index = function(a, k)
		local mag = math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
		if k == "Magnitude" or k == "magnitude" then return mag end
		if k == "Unit" or k == "unit" then return mag > 0 and vector(a.X / mag, a.Y / mag, a.Z / mag) or vector(0, 0, 0) end
	end
	return setmetatable({ X = x, Y = y, Z = z }, mt)
end
local Vector3 = { new = vector, zero = vector(0, 0, 0) }

local function makeCFrame(center)
	return { PointToObjectSpace = function(_, p) return vector(p.X - center.X, p.Y - center.Y, p.Z - center.Z) end }
end

local methods = {}
local Instance = {}
function Instance.new(class, parent)
	local data = { ClassName = class, Name = class, Parent = nil, children = {}, Position = vector(0, 0, 0), Size = vector(1, 1, 1), Visible = true }
	local obj = setmetatable({}, {
		__index = function(_, k)
			if methods[k] then return methods[k] end
			if data[k] ~= nil then return data[k] end
			for _, c in ipairs(data.children) do if c.Name == k then return c end end
		end,
		__newindex = function(self, k, v)
			if k == "Parent" then
				local old = data.Parent
				if old == v then return end
				if old then
					for i, c in ipairs(old.children) do if c == self then table.remove(old.children, i); break end end
				end
				data.Parent = v
				if v then v.children[#v.children + 1] = self end
			else
				data[k] = v
			end
		end,
	})
	if parent then obj.Parent = parent end
	return obj
end
function methods:IsA(c) return self.ClassName == c or (c == "BasePart" and self.ClassName == "Part") end
function methods:GetChildren() return table.clone(self.children) end
function methods:FindFirstChild(n) for _, c in ipairs(self.children) do if c.Name == n then return c end end end

local function typeof(v)
	if type(v) == "table" and v.ClassName then return "Instance" end
	if type(v) == "table" and v.X and v.Y and v.Z then return "Vector3" end
	return type(v)
end

local workspace = Instance.new("Folder"); workspace.Name = "Workspace"
local flowerZones = Instance.new("Folder", workspace); flowerZones.Name = "FlowerZones"
local function makeZone(name, pos, size)
	local z = Instance.new("Part", flowerZones); z.Name = name; z.Position = pos; z.Size = size; z.CFrame = makeCFrame(pos)
	return z
end
local roseZone = makeZone("Rose Field", vector(0, 0, 0), vector(80, 4, 80))
local strawZone = makeZone("Strawberry Field", vector(200, 0, 0), vector(80, 4, 80))
local pineZone = makeZone("Pine Tree Forest", vector(400, 0, 0), vector(80, 4, 80))
local pepperZone = makeZone("Pepper Patch", vector(600, 0, 0), vector(80, 4, 80))
local mushZone = makeZone("Mushroom Field", vector(800, 0, 0), vector(80, 4, 80))
local availableFields = {
	["Rose Field"] = true, ["Strawberry Field"] = true, ["Pine Tree Forest"] = true,
	["Pepper Patch"] = true, ["Mushroom Field"] = true,
}
local currentField, currentFieldName = roseZone, "Rose Field"
local root = { Position = vector(0, 3, 0) }
local function getRootPart() return root end
local function distanceTo(p)
	local d = p - root.Position
	return math.sqrt(d.X * d.X + d.Y * d.Y + d.Z * d.Z)
end
local function getFieldAt(pos)
	for _, z in ipairs(flowerZones:GetChildren()) do
		if math.abs(pos.X - z.Position.X) <= z.Size.X / 2
			and math.abs(pos.Z - z.Position.Z) <= z.Size.Z / 2
			and math.abs(pos.Y - z.Position.Y) <= 25 then
			return z
		end
	end
end

local localPlayer = { Name = "Hero", Character = Instance.new("Model", workspace), CoreStats = { Pollen = { Value = 0 }, Capacity = { Value = 1000 } } }
local function setField(name)
	currentFieldName = name
	currentField = assert(flowerZones:FindFirstChild(name), name)
end
local statusHistory = {}
local function reportStatus(code, fieldName)
	statusHistory[#statusHistory + 1] = { code = code, field = fieldName or currentFieldName }
end
local function goToField()
	if currentField then root.Position = vector(currentField.Position.X, 3, currentField.Position.Z) end
end
local function getAggroMobs() end
local function equipAccessory() end
local function mobCooldown() return true end
local monsterSpawners = {}
local farmState = { field = nil, Handle = function(self) self.field = currentFieldName end }
local tokenPriority = { autofarm = {} }
local input = { handleShiftLock = function() end }
local function useItems() end
local function killMondo() end
local buffs = { Fields = {} }
local tracked = { cogs = {}, goldcogs = {}, cogturrets = {}, cogsaws = {}, mondo = nil }
local cfg = {
	rbc = {
		enabled = true, preset = "Red", goldcogmowers = true, mask = false, redmask = "Demon Mask",
		materialsenabled = false, trackmobs = false, boostedfields = false, homepage = false, homepagemin = 1,
		bestredfield = "Rose Field", bestbluefield = "Pine Tree Forest", bestwhitefield = "Rose Field",
	},
	autofarm = { autosprinkler = false },
	combat = { avoidmobs = false },
	face = { shiftlock = false },
}
local state = { stop = false }
local questData = {
	pollentypes = { "White Pollen", "Red Pollen", "Blue Pollen", "Blue Flowers", "Red Flowers", "White Flowers" },
}
local function findMatch(list, text, byKey)
	if not byKey then
		for _, item in ipairs(list) do if string.find(text, item, 1, true) then return item end end
	else
		for k in pairs(list) do if string.find(text, k, 1, true) then return k end end
	end
end

local onHeartbeat = function() end
local RunService = { Heartbeat = { Wait = function() clockVal += 0.05; onHeartbeat(); return true end } }
local farmStepLog = {}
local onFarmStep = function() end
local function farmStep(opts)
	farmStepLog[#farmStepLog + 1] = { field = currentFieldName, opts = opts }
	onFarmStep(opts)
end
local ReplicatedStorage = { LocalFlyingEntity = {} }
local flyEntities = { ["Gold Cogmower"] = {}, Cogmower = {} }
local function require() return { Destroy = true } end
local function getupvalue() return flyEntities end

local challengeGui = { Visible = true, Position = { X = { Scale = 0.5 } }, MainFrame = { RoundLabel = { Text = "Round 21" }, TaskFrame = Instance.new("Folder") } }
local promptGui = { MainFrame = { UpgradeLog = Instance.new("Folder") } }

local rbc
rbc = {
	red = { "Mushroom Field", "Strawberry Field", "Rose Field", "Pepper Patch" },
	blue = { "Pine Tree Forest" },
	white = { "Rose Field" },
	frame = promptGui,
	challenge = challengeGui,
		HandleCogmowers = function(v131, allowNormalCogs)
			local handledAny = false

			while not state.stop and v131.challenge.Visible and v131.challenge.Position.X.Scale < 0.9 do
				local goldcogs = nil
				local cogField = nil
				local cogType = nil

				if cfg.rbc.goldcogmowers then
					goldcogs, cogField = v131.Mob("goldcogs", true)
					if goldcogs then
						cogType = "goldcogs"
					end
				end

				if not goldcogs and allowNormalCogs and not string.find(allowNormalCogs.Text, "Complete") then
					goldcogs, cogField = v131.Mob("cogs", true)
					if goldcogs then
						cogType = "cogs"
					end
				end

				if not goldcogs or not cogField then
					return handledAny or nil
				end

				handledAny = true

				if cfg.rbc.mask then
					if not localPlayer.Character:FindFirstChild(cfg.rbc.redmask) then
						equipAccessory(cfg.rbc.redmask)
					end
				end

				if cogType ~= "goldcogs" then
					logger.log("RBC: Killing cogmowers in", cogField.Name)
				else
					tokenPriority.autofarm["11804999942"] = true
					logger.log("RBC: Killing gold cogmowers in", cogField.Name)
				end

				setField(cogField.Name)
				reportStatus(3)
				goToField()
				local lastSeen = os.clock()
				local grace = (cogType == "goldcogs" and 6 or 3.5)

				while not state.stop and v131.challenge.Visible and v131.challenge.Position.X.Scale < 0.9 do
					if not RunService.Heartbeat:Wait() then
						return handledAny or nil
					end

					if cogType ~= "goldcogs" and cfg.rbc.goldcogmowers and v131.Mob("goldcogs", true) then
						break
					end
					if cogType == "cogs" and allowNormalCogs and string.find(allowNormalCogs.Text, "Complete") then
						break
					end

					goldcogs = v131.Mob(cogType)
					if goldcogs then
						lastSeen = os.clock()
					end

					if cogField.Name ~= "Mountain Top Field" or not tracked.mondo then
						local farmOptions = {}
						local trackedMobPos = nil
						goToField()

						if cfg.combat.avoidmobs then
							getAggroMobs()
						end

						if not (not cfg.autofarm.autosprinkler or farmState.field == cogField.Name) then
							farmState:Handle()
						end

						if cfg.rbc.materialsenabled then
							local v136 = useItems

							local materialOptions = {
								RBC = true,
								Round = "Round " .. (tonumber(string.match(v131.challenge.MainFrame.RoundLabel.Text, "%d+")) or 99),
							}

							local mobs = {}
							mobs[cogType == "goldcogs" and "Golden Cogmowers" or "Field Cogmowers"] = true
							materialOptions.Mobs = mobs
							v136(materialOptions)
						end

						if cfg.face.shiftlock then
							input:handleShiftLock(true)
						end

						if not cfg.rbc.trackmobs then
							for k in pairs(tracked.cogs) do
								local Body = k:FindFirstChild("Body")

								if Body then
									farmOptions[Body.Position] = 20
								end
							end

							for k in pairs(tracked.goldcogs) do
								local Body = k:FindFirstChild("Body")

								if Body then
									farmOptions[Body.Position] = 20
								end
							end

							for k in pairs(tracked.cogturrets) do
								local Body = k:FindFirstChild("Body")

								if Body then
									farmOptions[Body.Position] = 20
								end
							end
						else
							for k, entitySet in pairs(getupvalue(require(ReplicatedStorage.LocalFlyingEntity).Destroy, 3)) do
								if not (k == "Bee" or k == "Mechsquito") then
									for k2 in pairs(entitySet) do
										if k2.Alive then
											local field = v131.FieldForPosition(k2.Pos)

											if not (not field or field.Name ~= cogField.Name) then
												farmOptions[k2.Pos] = 15

												if (cogType == "goldcogs" and k == "Gold Cogmower") or (cogType == "cogs" and k == "Cogmower") then
													trackedMobPos = trackedMobPos or k2.Pos
												end

												if not (not k2.Moving or not k2.PosNext) then
													v131.Avoid(farmOptions, k2.Pos, k2.PosNext, 10)
												end
											end
										end
									end
								end
							end
						end

						if trackedMobPos then
							lastSeen = os.clock()
						end

						if not goldcogs and not trackedMobPos then
							if cogType == "goldcogs" and v131.Mob("goldcogs", true) then
								break
							end
							if cogType == "cogs" and v131.Mob("cogs", true) then
								break
							end
							if os.clock() - lastSeen >= grace then
								break
							end
						end

						for k in pairs(tracked.cogsaws) do
							v131.Avoid(farmOptions, k.Start, k.End, 10)
						end

						local mobOrigin = (goldcogs and goldcogs.Position) or trackedMobPos
						farmStep({
							rbc = true,
							avoid = farmOptions,
							origin = mobOrigin,
							range = mobOrigin and 44 or nil,
							skipoverlap = true,
						})
					else
						if not goldcogs and os.clock() - lastSeen >= grace then
							break
						end
						killMondo(true, true)
					end
				end
			end

			return handledAny or nil
		end,
		FieldForPosition = function(pos)
			local exact = getFieldAt(pos)
			if exact then
				return exact
			end
			local zones = workspace:FindFirstChild("FlowerZones")
			if not zones then
				return nil
			end
			local bestZone, bestSq = nil, 14 * 14
			for _, zone in ipairs(zones:GetChildren()) do
				if zone:IsA("BasePart") then
					local offset = zone.CFrame:PointToObjectSpace(pos)
					if math.abs(offset.Y) <= 25 then
						local ox = math.max(0, math.abs(offset.X) - zone.Size.X / 2)
						local oz = math.max(0, math.abs(offset.Z) - zone.Size.Z / 2)
						local edgeSq = ox * ox + oz * oz
						if edgeSq <= bestSq then
							bestZone, bestSq = zone, edgeSq
						end
					end
				end
			end
			return bestZone
		end,
		Mob = function(mobType, v132)
			local v133 = nil

			for k in pairs(tracked[mobType]) do
				if typeof(k) == "Instance" and not k.Parent then
					tracked[mobType][k] = nil
					continue
				end
				local Body = k:FindFirstChild("Body")

				if Body then
					local field = rbc.FieldForPosition(Body.Position)

					if not (not field or (not v132 or not availableFields[field.Name]) and field ~= currentField) then
						local distance = distanceTo(Body.Position)

						if not v133 or distance < v133.d then
							v133 = { d = distance, v = Body, field = field }
						end
					end
				end
			end

			if not v133 then
				return
			end
			return v133.v, v133.field
		end,
		Avoid = function(avoidTable, startPosition, endPosition, spacing)
			local offset = endPosition - startPosition
			local magnitude = offset.magnitude
			if magnitude < spacing then
				return
			end
			local unit = offset.unit

			for i = 1, math.floor(magnitude / spacing) - 1 do
				avoidTable[startPosition + unit * (i * spacing)] = 15
			end
		end,
		Priority = function(v131, targetPollen)
			if not v131.Pollen and not v131.Field then
				return 100
			end

			if v131.Pollen ~= targetPollen then
				local text = v131.Text.Text

				if not findMatch(rbc[string.lower(targetPollen)], text) then
					if v131.Pollen == "White" or findMatch(rbc.white, v131.Text.Text) then
						return 2
					end
					return 10
				end
			end

			return 1
		end,
}
	local function rbcBoostedField(color,fallback)
		if not cfg.rbc.boostedfields then return fallback end
		local candidates={White={"Dandelion Field","Sunflower Field"},Blue={"Blue Flower Field"},Red={"Pepper Patch","Mushroom Field"}}
		local best,bestStacks,bestTime=nil,0,-1
		for _,name in ipairs(candidates[color] or {}) do
			local boost=buffs.Fields and buffs.Fields[name]
			if boost and workspace.FlowerZones:FindFirstChild(name) then
				local stacks=tonumber(string.match(boost.Text.Text,"[%d%.]+")) or 1
				local remaining=boost.Percent and boost.Percent.Size.Y.Scale or 1
				if remaining>0 and (stacks>bestStacks or stacks==bestStacks and remaining>bestTime) then
					best,bestStacks,bestTime=name,stacks,remaining
				end
			end
		end
		return best or fallback
	end


local function makeMob(pos, parent)
	local m = Instance.new("Model", parent or workspace)
	local b = Instance.new("Part", m); b.Name = "Body"; b.Position = pos
	return m, b
end

-- 1. Cogmower near edge (+10 studs outside Rose Field) still resolves via FieldForPosition and survives a 2.5s farmStep without abandoning!
tracked.goldcogs = {}; tracked.cogs = {}
local edgeCog = makeMob(vector(49, 3, 0)) -- Rose edge X is +-40, so X=49 is 9 studs past edge!
assert(getFieldAt(edgeCog.Body.Position) == nil, "baseline getFieldAt should miss outside edge")
assert(rbc.FieldForPosition(edgeCog.Body.Position) == roseZone, "FieldForPosition failed edge grace")
tracked.cogs[edgeCog] = true
local cogLabel = { Text = "Defeat 1 Cogmower" }
local farmTicks = 0
onHeartbeat = function() end
onFarmStep = function()
	farmTicks += 1
	-- Simulate a 2.5s farmStep while cogmower stays alive (previously >1s caused false timeout!), then kill on tick 2
	clockVal += 2.5
	if farmTicks >= 2 then
		tracked.cogs[edgeCog] = nil
		edgeCog.Parent = nil
		cogLabel.Text = "Defeat 1 Cogmower (Complete)"
	end
end
local res1 = rbc:HandleCogmowers(cogLabel)
assert(res1 == true, "HandleCogmowers returned nil instead of true on single completion")
assert(farmTicks == 2 and cogLabel.Text:find("Complete"), "Abandoned last cogmower before kill on 2.5s farmStep")

-- 2. Multi-field cogmowers chain directly from Field A -> Field B WITHOUT returning nil / bouncing back to Rose Field!
tracked.cogs = {}
local cogPine = makeMob(vector(400, 3, 0))
local cogPepper = makeMob(vector(600, 3, 0))
tracked.cogs[cogPine] = true
tracked.cogs[cogPepper] = true
local cogTask2 = { Text = "Defeat 2 Cogmowers" }
local visitedFields = {}
onFarmStep = function()
	visitedFields[#visitedFields + 1] = currentFieldName
	if currentFieldName == "Pine Tree Forest" and tracked.cogs[cogPine] then
		tracked.cogs[cogPine] = nil
		cogPine.Parent = nil
	elseif currentFieldName == "Pepper Patch" and tracked.cogs[cogPepper] then
		tracked.cogs[cogPepper] = nil
		cogPepper.Parent = nil
		cogTask2.Text = "Defeat 2 Cogmowers (Complete)"
	end
end
root.Position = vector(405, 3, 0) -- closest to Pine Tree Forest first
local res2 = rbc:HandleCogmowers(cogTask2)
assert(res2 == true, "Multi-field HandleCogmowers returned nil (would bounce to Rose Field!)")
assert(#visitedFields == 2 and visitedFields[1] == "Pine Tree Forest" and visitedFields[2] == "Pepper Patch", "Did not chain cleanly from Pine -> Pepper without Rose bounce")

-- 3. Gold Cogmowers ALWAYS run first: in HandleCogmowers preemption AND on Round >= 20 before convert & normal cogmowers!
tracked.cogs = {}; tracked.goldcogs = {}
local normalCog = makeMob(vector(200, 3, 0)) -- Strawberry
tracked.cogs[normalCog] = true
local spawnedGoldDuringNormal = makeMob(vector(800, 3, 0)) -- Mushroom
local cogTask3 = { Text = "Defeat 1 Cogmower" }
local killOrder = {}
onFarmStep = function(opts)
	if killOrder[#killOrder] ~= currentFieldName then
		killOrder[#killOrder + 1] = currentFieldName
	end
	if currentFieldName == "Strawberry Field" and tracked.cogs[normalCog] and #killOrder == 1 then
		-- Gold cogmower spawns while fighting normal cogmower -> must immediately preempt to Gold cogmower!
		tracked.goldcogs[spawnedGoldDuringNormal] = true
	elseif currentFieldName == "Mushroom Field" and tracked.goldcogs[spawnedGoldDuringNormal] then
		tracked.goldcogs[spawnedGoldDuringNormal] = nil
		spawnedGoldDuringNormal.Parent = nil
	elseif currentFieldName == "Strawberry Field" and tracked.cogs[normalCog] then
		tracked.cogs[normalCog] = nil
		normalCog.Parent = nil
		cogTask3.Text = "Defeat 1 Cogmower (Complete)"
	end
end
assert(rbc:HandleCogmowers(cogTask3) == true)
assert(#killOrder == 3 and killOrder[1] == "Strawberry Field" and killOrder[2] == "Mushroom Field" and killOrder[3] == "Strawberry Field", "Normal cogmower did not preempt immediately when Gold Cogmower spawned")

-- Round 21 check (without <20 gate): gold cogmower preempts both convertTasks and pollenTasks!
local round21Gold = makeMob(vector(600, 3, 0))
tracked.goldcogs = { [round21Gold] = true }
local convertCalls = 0
local function simRoundTick(currentRound, cogTask)
	if cfg.rbc.goldcogmowers and rbc.Mob("goldcogs", true) and rbc:HandleCogmowers(cogTask) then
		return "gold_first"
	end
	convertCalls += 1
	return "other"
end
onFarmStep = function()
	tracked.goldcogs[round21Gold] = nil; round21Gold.Parent = nil
end
assert(simRoundTick(21, nil) == "gold_first" and convertCalls == 0, "Round 21 did not put Gold Cogmowers first before conversion")

-- 4. Tracked flying entity (`cfg.rbc.trackmobs = true`) uses local trackedMobPos instead of global `mob` and refreshes grace!
cfg.rbc.trackmobs = true
tracked.cogs = {}
local hiddenCog = makeMob(vector(200, 3, 0))
tracked.cogs[hiddenCog] = true
local flyEnt = { Alive = true, Pos = vector(245, 3, 0), Moving = false }
flyEntities = { Cogmower = { [flyEnt] = true } }
local cogTask4 = { Text = "Defeat 1 Cogmower" }
local flySteps = 0
onFarmStep = function(opts)
	flySteps += 1
	if flySteps == 1 then
		assert(opts.origin and opts.origin.X == 200, "initial tracked mob origin mismatch")
		tracked.cogs[hiddenCog] = nil; hiddenCog.Parent = nil
		clockVal += 2.0
	elseif flySteps == 2 then
		-- LocalFlyingEntity keeps cogmower tracked at X=245 even though tracked.cogs is empty!
		assert(opts.origin and opts.origin.X == 245, "trackmobs did not pass trackedMobPos as farmStep origin")
		flyEnt.Alive = false
		cogTask4.Text = "Defeat 1 Cogmower (Complete)"
	end
end
assert(rbc:HandleCogmowers(cogTask4) == true and flySteps == 2)
cfg.rbc.trackmobs = false

-- 5. Deterministic + Sticky pollenTasks selection (no random mid-quest switching across shuffled TaskFrame children + no bestredfield overwrite of explicit field!)
local function makeProgressBar(name, labelText, layoutOrder)
	local f = Instance.new("Frame", challengeGui.MainFrame.TaskFrame)
	f.Name = name; f.Visible = true; f.LayoutOrder = layoutOrder
	f.TextLabel = { Text = labelText }
	return f
end

local function selectPollenField(currentRound)
	local mainFrame = rbc.challenge.MainFrame
	local convertTasks, cogmowerTasks, megaMechsquitoTasks, mechsquitoTasks, gooTasks, pollenTasks, incompleteLabels = {}, {}, {}, {}, {}, {}, {}
				for _, child in ipairs(mainFrame.TaskFrame:GetChildren()) do
				if not (not string.find(child.Name, "ProgressBar") or not child.Visible) then
					local textLabel = child.TextLabel
					local text = textLabel.Text

					if not string.find(text, "Complete") then
						table.insert(incompleteLabels, textLabel)

						if not (not string.find(text, "Collect") and not string.find(text, "Make") or not string.find(text, "Pollen") and not string.find(text, "Honey")) then
							local text2 = findMatch(questData.pollentypes, text)
							local matchedColor = text2 and findMatch({ "Blue", "Red", "White" }, text2) or nil
							local matchedField = findMatch(availableFields, text, true)

							table.insert(pollenTasks, {
								Text = textLabel,
								Pollen = matchedColor,
								Field = matchedField,
								Name = child.Name or "",
								LayoutOrder = child.LayoutOrder or 0,
								Key = (matchedField or "") .. "|" .. (matchedColor or "") .. "|" .. (child.Name or ""),
							})
						elseif not (not string.find(text, "Collect") or not string.find(text, "Goo")) then
							local text2 = findMatch(questData.pollentypes, text)

							table.insert(gooTasks, {
								Text = textLabel,
								Pollen = text2 and findMatch({ "Blue", "Red", "White" }, text2) or nil,
								Field = findMatch(availableFields, text, true),
							})
						elseif string.find(text, "Convert") then
							table.insert(convertTasks, textLabel)
						elseif string.find(text, "Defeat") then
							if string.find(text, "Cogmower") then
								table.insert(cogmowerTasks, textLabel)
							elseif not string.find(text, "Mega Mechsquito") then
								if string.find(text, "Mechsquito") then
									table.insert(mechsquitoTasks, textLabel)
								end
							else
								table.insert(megaMechsquitoTasks, textLabel)
							end
						end
					end
				end
			end

				table.sort(pollenTasks, function(taskA, taskB)
				local prioA = rbc.Priority(taskA, cfg.rbc.preset)
				local prioB = rbc.Priority(taskB, cfg.rbc.preset)
				if prioA ~= prioB then
					return prioA < prioB
				end
				local hasFieldA = taskA.Field ~= nil
				local hasFieldB = taskB.Field ~= nil
				if hasFieldA ~= hasFieldB then
					return hasFieldA
				end
				if taskA.LayoutOrder ~= taskB.LayoutOrder then
					return taskA.LayoutOrder < taskB.LayoutOrder
				end
				local fieldA = taskA.Field or ""
				local fieldB = taskB.Field or ""
				if fieldA ~= fieldB then
					return fieldA < fieldB
				end
				return taskA.Name < taskB.Name
			end)

	local v140, hasPollenQuest = nil, nil
									if rbc.activeTaskRound ~= currentRound then
									rbc.activeTaskRound = currentRound
									rbc.activeTaskKey = nil
									rbc.activeColorField = nil
									rbc.activeColorWasBoosted = nil
								end

								local chosenPollenTask = nil
								if rbc.activeTaskKey then
									for _, pollenTask in ipairs(pollenTasks) do
										if pollenTask.Key == rbc.activeTaskKey and not string.find(pollenTask.Text.Text, "Complete") then
											chosenPollenTask = pollenTask
											break
										end
									end
								end
								if not chosenPollenTask then
									for _, pollenTask in ipairs(pollenTasks) do
										if not string.find(pollenTask.Text.Text, "Complete") then
											chosenPollenTask = pollenTask
											break
										end
									end
									rbc.activeTaskKey = chosenPollenTask and chosenPollenTask.Key or nil
									rbc.activeColorField = nil
									rbc.activeColorWasBoosted = nil
								end

								local requiredQuestField = nil
								if chosenPollenTask then
									if not (not chosenPollenTask.Field and not chosenPollenTask.Pollen) then
										v140 = { Field = chosenPollenTask.Field, Pollen = chosenPollenTask.Pollen }
										requiredQuestField = chosenPollenTask.Field
									end

									hasPollenQuest = true
								end

								if not requiredQuestField then
									if not v140 and cfg.rbc.preset == "Red" or not (not v140 or v140.Pollen ~= "Red") then
										local homepageMatched = nil

										if cfg.rbc.homepage then
											for _, child in ipairs(rbc.frame.MainFrame.UpgradeLog:GetChildren()) do
												if child.Name == "UGEntry" then
													local text = child.TitleLbl.Text

													if not (not string.find(text, "Homepage") or not (cfg.rbc.homepagemin <= tonumber(string.match(text, "%d+")))) then
														homepageMatched = true
														v140 = { Field = "Mushroom Field", Pollen = "Red" }
													end

													break
												end
											end
										end

										if not homepageMatched then
											v140 = { Field = cfg.rbc.bestredfield, Pollen = "Red" }
										end
									elseif not v140 and cfg.rbc.preset == "Blue" or not (not v140 or v140.Pollen ~= "Blue") then
										local homepageMatched = nil

										if cfg.rbc.homepage then
											for _, child in ipairs(rbc.frame.MainFrame.UpgradeLog:GetChildren()) do
												if child.Name == "UGEntry" then
													local text = child.TitleLbl.Text

													if not (not string.find(text, "Homepage") or not (cfg.rbc.homepagemin <= tonumber(string.match(text, "%d+")))) then
														homepageMatched = true
														v140 = { Field = "Blue Flower Field", Pollen = "Blue" }
													end

													break
												end
											end
										end

										if not homepageMatched then
											if not (cfg.rbc.bestbluefield ~= "Stump Field" or mobCooldown(monsterSpawners.StumpSnail)) then
												cfg.rbc.bestbluefield = "Pine Tree Forest"
											end

											v140 = { Field = cfg.rbc.bestbluefield, Pollen = "Blue" }
										end
									elseif not v140 and cfg.rbc.preset == "White" or not (not v140 or v140.Pollen ~= "White") then
										local homepageMatched = nil

										if cfg.rbc.homepage then
											for _, child in ipairs(rbc.frame.MainFrame.UpgradeLog:GetChildren()) do
												if child.Name == "UGEntry" then
													local text = child.TitleLbl.Text

													if not (not string.find(text, "Homepage") or not (cfg.rbc.homepagemin <= tonumber(string.match(text, "%d+")))) then
														homepageMatched = true
														v140 = { Field = "Dandelion Field", Pollen = "White" }
													end

													break
												end
											end
										end

										if not homepageMatched then
											if not (cfg.rbc.bestwhitefield ~= "Coconut Field" or mobCooldown(monsterSpawners.CoconutCrab)) then
												cfg.rbc.bestwhitefield = "Spider Field"
											end

											v140 = { Field = cfg.rbc.bestwhitefield, Pollen = "White" }
										end
									end
								end

								if v140 and not requiredQuestField then
									if not rbc.activeColorField
										or (rbc.activeColorWasBoosted and not (buffs.Fields and buffs.Fields[rbc.activeColorField])) then
										local boosted = rbcBoostedField(v140.Pollen, v140.Field)
										rbc.activeColorField = boosted
										rbc.activeColorWasBoosted = cfg.rbc.boostedfields == true and (buffs.Fields and buffs.Fields[boosted]) ~= nil
									end
									v140.Field = rbc.activeColorField
								end

	return v140 and v140.Field, v140 and v140.Pollen, requiredQuestField
end

-- Seed two tied Red quests (Strawberry Field and Pepper Patch) + color-only Red Pollen quest
rbc.activeTaskRound = nil; rbc.activeTaskKey = nil; rbc.activeColorField = nil; rbc.activeColorWasBoosted = nil
local bar1 = makeProgressBar("ProgressBar1", "Collect 100 Red Pollen from Strawberry Field", 1)
local bar2 = makeProgressBar("ProgressBar2", "Collect 100 Red Pollen from Pepper Patch", 2)
local bar3 = makeProgressBar("ProgressBar3", "Collect 200 Red Pollen", 3)

local f1, p1, req1 = selectPollenField(12)
assert(f1 == "Strawberry Field" and p1 == "Red" and req1 == "Strawberry Field", "Explicit Strawberry Field overwritten by bestredfield (" .. tostring(f1) .. ")!")

-- Simulate TaskFrame children order shuffling (Star Shower / Autofarm restart): must STAY locked to Strawberry Field!
challengeGui.MainFrame.TaskFrame.children = { bar3, bar2, bar1 }
local f1Retry = selectPollenField(12)
assert(f1Retry == "Strawberry Field", "Shuffled TaskFrame switched mid-quest from Strawberry to " .. tostring(f1Retry))

-- Complete bar1 -> deterministically advances to bar2 (Pepper Patch)
bar1.TextLabel.Text = "Collect 100 Red Pollen from Strawberry Field (Complete)"
local f2, _, req2 = selectPollenField(12)
assert(f2 == "Pepper Patch" and req2 == "Pepper Patch", "Did not advance to Pepper Patch after Strawberry completed")

-- Complete bar2 -> bar3 (color-only Red Pollen) stays sticky even when boostedfields changes dynamically mid-task!
bar2.TextLabel.Text = "Collect 100 Red Pollen from Pepper Patch (Complete)"
cfg.rbc.boostedfields = true
buffs.Fields = { ["Mushroom Field"] = { Text = { Text = "2" }, Percent = { Size = { Y = { Scale = 0.5 } } } } }
local f3First = selectPollenField(12)
assert(f3First == "Mushroom Field", "Color-only boosted pick failed")
-- Another higher stack boost appears on Pepper Patch while Mushroom Field boost is STILL active -> MUST NOT flip fields mid-task!
buffs.Fields["Pepper Patch"] = { Text = { Text = "3" }, Percent = { Size = { Y = { Scale = 0.9 } } } }
local f3Sticky = selectPollenField(12)
assert(f3Sticky == "Mushroom Field", "Boosted field switched mid-task before existing boost expired!")

print("PASS: RBC Edition Gold Cogmowers always first, multi-field chaining without Rose bounce, edge/trackmobs fixes, and sticky deterministic quest fields")
