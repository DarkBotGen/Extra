-- Verified test suite for Atlas+ RBC Edition Coconut Combo port.
local now = 0
local os = { clock = function() return now end, time = function() return math.floor(now) end }
local warns = {}
local function warn(v) warns[#warns + 1] = v end
local env = {}
local function getgenv() return env end

local function vector(x, y, z)
	local mt = {}
	mt.__add = function(a, b) return vector(a.X + b.X, a.Y + b.Y, a.Z and b.Z and (a.Z + b.Z) or nil) end
	mt.__sub = function(a, b) return vector(a.X - b.X, a.Y - b.Y, a.Z and b.Z and (a.Z - b.Z) or nil) end
	mt.__mul = function(a, b) if type(a) == "number" then a, b = b, a end; return vector(a.X * b, a.Y * b, a.Z and a.Z * b or nil) end
	mt.__div = function(a, b) return vector(a.X / b, a.Y / b, a.Z and a.Z / b or nil) end
	mt.__index = function(a, k)
		local z = rawget(a, "Z")
		local mag = math.sqrt(a.X * a.X + a.Y * a.Y + (z or 0) ^ 2)
		if k == "Magnitude" then return mag end
		if k == "Unit" then return mag > 0 and a / mag or vector(0, 0, z and 0 or nil) end
	end
	return setmetatable({ X = x, Y = y, Z = z }, mt)
end
local Vector2 = { new = function(x, y) return vector(x, y) end }
local Vector3 = { new = vector, zero = vector(0, 0, 0) }
local Color3 = { new = function(r, g, b) return { R = r, G = g, B = b } end, fromRGB = function(r, g, b) return { R = r / 255, G = g / 255, B = b / 255 } end }
local Enum = setmetatable({ RenderPriority = { Character = { Value = 100 } } }, {
	__index = function(t, k)
		local e = setmetatable({}, { __index = function(et, n) rawset(et, n, n); return n end })
		rawset(t, k, e); return e
	end,
})

local liveConnections = 0
local function signal()
	local listeners = {}
	local s = {}
	function s:Connect(fn)
		local c = { Connected = true, fn = fn }
		listeners[c] = true; liveConnections += 1
		function c:Disconnect() if self.Connected then self.Connected = false; listeners[self] = nil; liveConnections -= 1 end end
		return c
	end
	function s:Fire(...)
		local snap = {}; for c in pairs(listeners) do snap[#snap + 1] = c end
		for _, c in ipairs(snap) do if c.Connected then c.fn(...) end end
	end
	function s:Clear()
		local snap = {}; for c in pairs(listeners) do snap[#snap + 1] = c end
		for _, c in ipairs(snap) do c:Disconnect() end
	end
	return s
end

local methods = {}
local Instance = {}
function Instance.new(class, parent)
	local data = {
		ClassName = class, Name = class, children = {}, signals = {}, Visible = true, Enabled = true,
		Health = 100, WalkSpeed = 40, controlsEnabled = true, Position = Vector3.zero, Size = vector(1, 1, 1),
		AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero,
	}
	for _, name in ipairs({ "ChildAdded", "ChildRemoved", "DescendantAdded", "DescendantRemoving", "Destroying" }) do
		data[name] = signal()
	end
	local object = setmetatable({}, {
		__index = function(_, key)
			if methods[key] then return methods[key] end
			if data[key] ~= nil then return data[key] end
			for _, c in ipairs(data.children) do if c.Name == key then return c end end
		end,
		__newindex = function(self, key, value)
			if key == "Parent" then
				local old = data.Parent; if old == value then return end
				if old then
					for i, c in ipairs(old.children) do if c == self then table.remove(old.children, i); break end end
					old.ChildRemoved:Fire(self)
				end
				data.Parent = value
				if value then value.children[#value.children + 1] = self; value.ChildAdded:Fire(self) end
			else
				data[key] = value
			end
		end,
	})
	if parent then object.Parent = parent end
	return object
end
function methods:IsA(class) return self.ClassName == class or (class == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart")) end
function methods:GetChildren() return table.clone(self.children) end
function methods:FindFirstChild(name) for _, c in ipairs(self.children) do if c.Name == name then return c end end end
function methods:FindFirstChildOfClass(class) for _, c in ipairs(self.children) do if c:IsA(class) then return c end end end
function methods:Move(direction) self.direction = direction; self.moveGoal = nil end
function methods:MoveTo(goal)
	self.lastMoveTo = goal
	self.moveGoal = goal
end
function methods:Destroy() self.Destroying:Fire(); self.Parent = nil end

local task = {}
function task.spawn(thread) local ok, e = coroutine.resume(thread); assert(ok, e) end
function task.cancel(thread) coroutine.close(thread) end
function task.delay(_, thread) task.spawn(thread) end
function task.wait() coroutine.yield() end

local RunService = { Heartbeat = signal(), bound = {} }
function RunService:BindToRenderStep(name, _, fn) self.bound[name] = fn end
function RunService:UnbindFromRenderStep(name) self.bound[name] = nil end
do
	local origFire = RunService.Heartbeat.Fire
	local waiters = {}
	function RunService.Heartbeat:Wait()
		local co = coroutine.running()
		waiters[#waiters + 1] = co
		return coroutine.yield()
	end
	function RunService.Heartbeat:Fire(...)
		origFire(self, ...)
		local list = waiters; waiters = {}
		for _, co in ipairs(list) do
			if coroutine.status(co) == "suspended" then
				local ok, err = coroutine.resume(co, true)
				if not ok then warn(err) end
			end
		end
	end
end

local workspace = Instance.new("Folder"); workspace.Name = "Workspace"
local particles = Instance.new("Folder", workspace); particles.Name = "Particles"
local flowerZones = Instance.new("Folder", workspace); flowerZones.Name = "FlowerZones"
local pepperZone = Instance.new("Part", flowerZones); pepperZone.Name = "Pepper Patch"; pepperZone.Position = vector(0, 0, 0); pepperZone.Size = vector(100, 2, 100)
local cocoZone = Instance.new("Part", flowerZones); cocoZone.Name = "Coconut Field"; cocoZone.Position = vector(120, 0, 0); cocoZone.Size = vector(100, 2, 100)

local localPlayer = Instance.new("Player")
localPlayer.Name = "AltOne"; localPlayer.UserId = 101
localPlayer.PlayerScripts = Instance.new("Folder")
local controlModule = Instance.new("ModuleScript", localPlayer.PlayerScripts); controlModule.Name = "PlayerModule"
local controlsObj = { controlsEnabled = true, Disable = function(self) self.controlsEnabled = false end, Enable = function(self) self.controlsEnabled = true end }
local function require() return { GetControls = function() return controlsObj end } end

local mainPlayer = Instance.new("Player"); mainPlayer.Name = "MainBee"; mainPlayer.UserId = 1
local altTwo = Instance.new("Player"); altTwo.Name = "AltTwo"; altTwo.UserId = 102
local playerList = { localPlayer, mainPlayer, altTwo }
local Players = { LocalPlayer = localPlayer, PlayerAdded = signal() }
function Players:GetPlayers() return playerList end

local function makeChar(p, pos)
	local ch = Instance.new("Model", workspace); p.Character = ch
	local hum = Instance.new("Humanoid", ch)
	local rt = Instance.new("Part", ch); rt.Name = "HumanoidRootPart"; rt.Position = pos
	return ch, hum, rt
end
local _, h, root = makeChar(localPlayer, vector(0, 3, 0))
local _, _, mainRoot = makeChar(mainPlayer, vector(500, 3, 500))
local _, _, altTwoRoot = makeChar(altTwo, vector(10, 3, 0))

local PhysicalProperties = { new = function(d, f, e, fw, ew) return { Density = d, Friction = f, Elasticity = e, FrictionWeight = fw, ElasticityWeight = ew } end }
root.CurrentPhysicalProperties = PhysicalProperties.new(0.7, 0.5, 0.2, 1, 1); root.Massless = false

local services = { Players = Players, RunService = RunService }
local function getService(name) return assert(services[name], name) end
local function typeof(v)
	if type(v) == "table" and v.ClassName then return "Instance" end
	if type(v) == "table" and v.X and v.Y and v.Z then return "Vector3" end
	return type(v)
end

local function inBox(p, f) return math.abs(p.X - f.Position.X) <= f.Size.X / 2 and math.abs(p.Z - f.Position.Z) <= f.Size.Z / 2 end
local function getFieldAt(p) if inBox(p, pepperZone) then return pepperZone elseif inBox(p, cocoZone) then return cocoZone end end
local currentField = pepperZone
local function getHumanoid() return h end
local function getRootPart() return root end
local function distanceTo(p, flat)
	local dx, dz = p.X - root.Position.X, p.Z - root.Position.Z
	local dy = flat and 0 or (p.Y - root.Position.Y)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local cfg = {
	coconutcombo = { enabled = false, catchall = false, main = "None", mainevery = 3, maxspeed = 180 },
	autofarm = { enabled = true, farmshowers = true },
	detected = { background = false },
}
local state = { activityStatus = 1, stop = false }
local function saveConfig() end
local gameApi = { Events = Instance.new("Folder") }
local fx = Instance.new("RemoteEvent", gameApi.Events); fx.Name = "LocalFX"; fx.OnClientEvent = signal()

local smoothMovement = { Reset = function(self) if self.showerController then self.showerController:CancelMovement() end end }
local stopCalls = 0
local function stopMovement() stopCalls += 1; smoothMovement:Reset() end

local threads = { list = {}, closed = false }
local connections = { list = {}, closed = false }
local function step(dt)
	now += dt
	RunService.Heartbeat:Fire(dt)
	for _, fn in pairs(RunService.bound) do fn() end
	if h.Health > 0 then
		if h.moveGoal then
			local delta = vector(h.moveGoal.X - root.Position.X, 0, h.moveGoal.Z - root.Position.Z)
			local maxStep = h.WalkSpeed * dt
			if delta.Magnitude > maxStep then
				root.Position = root.Position + delta.Unit * maxStep
			elseif delta.Magnitude > 0 then
				root.Position = vector(h.moveGoal.X, root.Position.Y, h.moveGoal.Z)
			end
		elseif h.direction then
			root.Position = root.Position + h.direction * (h.WalkSpeed * dt)
		end
	end
end

local showerController = {
	active = false,
	paused = {},
	cancelledReason = nil,
	movementJobs = { Autofarm = true, fasttween = true },
	IsMovementJob = function(self, id) return self.movementJobs[id] == true end,
	CancelMovement = function(self) if self.cancel then self.cancel("Cancelled") end end,
	PauseOthers = function(self) end,
	ResumeOthers = function(self) end,
}
showerController.cancel = function(reason) showerController.active = false; showerController.cancelledReason = reason end
smoothMovement.showerController = showerController

-- Verbatim comboController ported to atlasbss-showers-smileys.lua:
-- Atlas+ Coconut Combo controller: catches own combo from drop 1 (0x) onward and yields every Nth drop to Main.
local comboController = {records={}, byKey={}, chains={}, chainCount=0, disks={}, mainZones={}, skipZones={}, serial=0, active=false, comboPriority=false, ownPriority=false, privatePriority=false, status="Disabled", mainDebug="Main: Disabled"}
smoothMovement.comboController = comboController

function comboController:FieldAt(position)
	local field=getFieldAt(position)
	if field then return field end
	if self.fieldFallback then return self.fieldFallback(position) end
end

function comboController:IsCatchAll()
	return cfg.coconutcombo and cfg.coconutcombo.catchall==true
end

function comboController:Managed()
	return cfg.coconutcombo and (cfg.coconutcombo.enabled==true or cfg.coconutcombo.catchall==true)
end

function comboController:MainChimeInterval()
	local n=tonumber(cfg.coconutcombo and cfg.coconutcombo.mainevery)
	if n==nil or n~=n then return 3 end
	return math.clamp(math.floor(n),0,10)
end

function comboController:Owner(value)
	if typeof(value) == "Instance" and value:IsA("Player") then return value.Name end
	if type(value) == "string" and not tonumber(value) then return value end
	local id = tonumber(value)
	if id then
		for _, player in ipairs(getService("Players"):GetPlayers()) do
			if player.UserId == id then return player.Name end
		end
	end
end

function comboController:IsMainAccount()
	local main=cfg.coconutcombo and cfg.coconutcombo.main
	return type(main)=="string" and main~="" and main~="None" and string.lower(localPlayer.Name)==string.lower(main)
end

function comboController:MainOwned(owner)
	local main=cfg.coconutcombo and cfg.coconutcombo.main
	return type(owner)=="string" and type(main)=="string" and main~="" and main~="None"
		and string.lower(owner)==string.lower(main)
end

function comboController:IsMainInField(r, myField)
	local main=cfg.coconutcombo and cfg.coconutcombo.main
	if type(main)~="string" or main=="" or main=="None" then return false end
	local playersService=getService("Players")
	if not playersService then return false end
	local mainLower=string.lower(main)
	local matched
	for _,p in ipairs(playersService:GetPlayers()) do
		if p and type(p.Name)=="string" and string.lower(p.Name)==mainLower then matched=p;break end
	end
	if not matched then
		for _,p in ipairs(playersService:GetPlayers()) do
			if p and type(p.DisplayName)=="string" and string.lower(p.DisplayName)==mainLower then matched=p;break end
		end
	end
	if not matched or matched==localPlayer then return false end
	local char=matched.Character
	local mainRoot=char and char:FindFirstChild("HumanoidRootPart")
	local h=char and char:FindFirstChildOfClass("Humanoid")
	if not mainRoot or not h or h.Health<=0 then return false end
	local rField=type(r.field)=="string" and r.field or ""
	if rField~="" then
		local mf=self:FieldAt(mainRoot.Position)
		return mf~=nil and mf.Name==rField
	end
	if myField then
		local mf=self:FieldAt(mainRoot.Position)
		return mf~=nil and mf.Name==myField.Name
	end
	if math.abs(mainRoot.Position.Y-r.position.Y)<=14 then
		local dx,dz=mainRoot.Position.X-r.position.X,mainRoot.Position.Z-r.position.Z
		return dx*dx+dz*dz<=150*150
	end
	return false
end

function comboController:Observe(effectName, data)
	if not self:Managed() or type(data)~="table" then return end
	local kicked=(effectName=="KickedComboCoconut")
	if effectName~="FallingCoconut" and not kicked then return end
	local now=os.clock()
	local kickedSource, kickedDist = nil, 8
	if kicked and typeof(data.Pos1)=="Vector3" then
		for _,r in ipairs(self.records) do
			local d=(r.position-data.Pos1).Magnitude
			if d<kickedDist and r.owner then kickedSource,kickedDist=r,d end
			if now-r.seen>0.05 and d<6 then r.deadline=math.min(r.deadline,now-0.26) end
		end
		for _,entry in pairs(self.disks or {}) do
			if entry.fallback then
				local d=(entry.fallback.position-data.Pos1).Magnitude
				if d<kickedDist and entry.fallback.owner then kickedSource,kickedDist=entry.fallback,d end
				if now-entry.fallback.seen>0.05 and d<6 then entry.fallback.deadline=math.min(entry.fallback.deadline,now-0.26) end
			end
		end
	end
	if (not kicked and not data.Combo) or data.Friendly==false then return end
	local goal=kicked and (data.GoalPos or data.EndPos or data.Pos2 or data.Pos) or data.Pos
	local dur=tonumber(data.FallDuration or data.Dur or data.Duration)
	if typeof(goal)~="Vector3" or not dur or dur~=dur or dur<=0 or dur>12 then
		self.effectStatus=kicked and "Combo kicked" or "Landing FX missing position or duration"
		return
	end
	local radius=math.clamp(tonumber(data.Radius or data.Rad) or 13,8,25)
	local id=data.ComboID or data.ChainID or data.FEID or data.ID
	local chainKey=(type(id)=="number" or type(id)=="string") and tostring(id) or nil
	local chain=chainKey and self.chains[chainKey]
	if chain and chain.expires<=now then chain=nil end
	local stack=type(data.Combo)=="number" and data.Combo or nil
	if stack and (stack~=stack or stack<0 or stack==math.huge) then stack=nil end
	local explicit=self:Owner(data.ComboOwner) or self:Owner(data.Owner)
	local private=(not kicked) and (stack==0)
	local owner=explicit or (not private and chain and chain.owner) or (not private and kickedSource and kickedSource.owner) or self:Owner(data.Player) or self:Owner(data.PID) or self:Owner(data.Target)
	if private and not owner then owner=localPlayer.Name end
	local runKey=owner and ("owner:"..string.lower(owner))
	local run=runKey and self.chains[runKey]
	local previous=(chain and chain.record) or (run and run.expires>now and run.record)
	if previous and previous.stack==stack and now-previous.seen<0.075 and (previous.position-goal).Magnitude<0.1 then return end
	if #self.records>=32 then return end
	if previous then
		previous.deadline=math.min(previous.deadline,now-0.26)
	end
	local field=self:FieldAt(goal)
	self.serial+=1
	local fieldName=field and field.Name or ""
	local key=string.format("%s:%.1f:%.1f:%.1f:%s:%d",string.lower(owner or "unknown"),goal.X,goal.Y,goal.Z,tostring(id or data.Points or 0),self.serial)
	local record={
		key=key,
		owner=owner,
		ownerLower=owner and string.lower(owner) or nil,
		position=goal,
		radius=radius,
		deadline=now+dur,
		private=private,
		stack=stack,
		field=fieldName,
		seen=now,
		chain=chainKey,
		mainInside=false,
	}
	if chainKey and owner then
		if self.chains[chainKey] or self.chainCount<64 then
			if not self.chains[chainKey] then self.chainCount+=1 end
			self.chains[chainKey]={owner=owner,record=record,expires=now+30}
		end
	end
	if runKey and (self.chains[runKey] or self.chainCount<64) then
		if not self.chains[runKey] then self.chainCount+=1 end
		self.chains[runKey]={owner=owner,record=record,expires=now+30}
	end
	self.byKey[key]=record
	self.records[#self.records+1]=record
	self.lastOwner=owner or "Unknown"
	self.effectStatus=string.format("%s: %s | %s | %s",effectName,owner or "unknown",stack~=nil and (tostring(stack).."x") or "?x",fieldName)
end

function comboController:TrackDisk(disk)
	if not self:Managed() then return end
	self.disks=self.disks or {}
	if not self.disks[disk] then self.disks[disk]={seen=os.clock()} end
end

function comboController:ReadDiskStack(disk)
	if disk.Name==true then
		return type(disk.Combo)=="number" and disk.Combo or nil
	end
	local ok,text=pcall(function()
		local attach=disk:FindFirstChild("GuiAttach")
		local gui=attach and attach:FindFirstChild("Gui")
		local label=gui and gui:FindFirstChild("TextLabel")
		return label and label.Text
	end)
	if ok and type(text)=="string" then
		return tonumber(string.match(text,"%d+"))
	end
end

function comboController:SyncDisks(now)
	for target in pairs(self.atlasTargets and self:atlasTargets() or {}) do self:TrackDisk(target) end
	for disk,entry in pairs(self.disks or {}) do
		local virtual=(disk.Name==true)
		if (virtual and now>=(disk.ExpiresAt or entry.seen+12)) or (not virtual and not disk.Parent) or now-entry.seen>12 then
			if entry.record and not virtual then entry.record.deadline=math.min(entry.record.deadline,now-0.26) end
			if entry.fallback then entry.fallback.deadline=math.min(entry.fallback.deadline,now-0.26) end
			self.disks[disk]=nil
		elseif virtual or disk:FindFirstChild("GuiAttach") then
			local position=disk.Position
			local diskRadius=(not virtual and typeof(disk.Size)=="Vector3" and disk.Size.X>20) and math.clamp(disk.Size.X/2,13,20) or 13
			local match
			for _,r in ipairs(self.records) do
				if r.deadline+0.12>now and math.abs(r.seen-entry.seen)<2
					and (r.position-position).Magnitude<14
					and (not match or (r.position-position).Magnitude<(match.position-position).Magnitude) then match=r end
			end
			if match then
				match.position=position
				match.radius=diskRadius
				entry.record=match
				entry.fallback=nil
			elseif not entry.record then
				if not entry.fallback then
					local labelStack=self:ReadDiskStack(disk)
					local isPrivateZero=(labelStack==0)
					local field=self:FieldAt(position)
					local fieldName=field and field.Name or ""
					entry.fallback={
						key="disk:"..tostring(disk),
						owner=isPrivateZero and localPlayer.Name or nil,
						ownerLower=isPrivateZero and string.lower(localPlayer.Name) or nil,
						private=isPrivateZero,
						stack=labelStack,
						position=position,
						radius=diskRadius,
						field=fieldName,
						deadline=virtual and (disk.ExpiresAt or entry.seen+4) or (entry.seen+4),
						seen=entry.seen,
						mainInside=false,
					}
					self.effectStatus=isPrivateZero and ("Combo disk (0x) | "..fieldName) or ("Combo disk ("..tostring(labelStack or "?").."x) | "..fieldName)
				else
					entry.fallback.position=position
					entry.fallback.radius=diskRadius
					if entry.fallback.stack==nil then
						local labelStack=self:ReadDiskStack(disk)
						if labelStack~=nil then
							entry.fallback.stack=labelStack
							if labelStack==0 then
								entry.fallback.private=true
								entry.fallback.owner=localPlayer.Name
								entry.fallback.ownerLower=string.lower(localPlayer.Name)
								self.effectStatus="Combo disk (0x) | "..(entry.fallback.field or "")
							end
						end
					end
				end
			end
		end
	end
end

function comboController:ActiveCombos(now)
	local list={}
	for _,r in ipairs(self.records) do
		if r.deadline+0.12>now then list[#list+1]=r end
	end
	for _,entry in pairs(self.disks or {}) do
		if not entry.record and entry.fallback and entry.fallback.deadline+0.12>now then
			list[#list+1]=entry.fallback
		end
	end
	return list
end

function comboController:HelperNear(r)
	local playersService=getService("Players")
	if not playersService then return false end
	local rField=type(r.field)=="string" and r.field or ""
	for _,p in ipairs(playersService:GetPlayers()) do
		if p~=localPlayer then
			local char=p.Character
			local pRoot=char and char:FindFirstChild("HumanoidRootPart")
			local h=char and char:FindFirstChildOfClass("Humanoid")
			if pRoot and h and h.Health>0 then
				if rField~="" then
					local pf=self:FieldAt(pRoot.Position)
					if pf and pf.Name==rField then return true end
				elseif math.abs(pRoot.Position.Y-r.position.Y)<=25 then
					local dx,dz=pRoot.Position.X-r.position.X,pRoot.Position.Z-r.position.Z
					if dx*dx+dz*dz<=120*120 then return true end
				end
			end
		end
	end
	return false
end

function comboController:MainShouldCatch(r)
	local every=self:MainChimeInterval()
	if every<=0 or r.private or type(r.stack)~="number" or r.stack<=0 then return true end
	if r.stack%every==0 then return true end
	if not self:HelperNear(r) then return true end
	return false
end

function comboController:MainShouldIntercept(r)
	if not self:IsMainAccount() or self:IsCatchAll() then return false end
	if r.private or type(r.stack)~="number" or r.stack<=0 then return false end
	local every=self:MainChimeInterval()
	if every<=0 then return false end
	local localLower=string.lower(localPlayer.Name)
	if r.ownerLower==localLower then return false end
	return r.stack%every==0
end

function comboController:AltShouldYieldToMain(r, myField)
	if self:IsMainAccount() or self:IsCatchAll() then return false end
	if r.private or type(r.stack)~="number" or r.stack<=0 then return false end
	local every=self:MainChimeInterval()
	if every<=0 or r.stack%every~=0 then return false end
	return self:IsMainInField(r, myField)
end

function comboController:IsRestrictedZone()
	return false
end

function comboController:PathCrossesRestrictedZone()
	return false
end

function comboController:BlocksMove()
	return false
end

function comboController:MatchesField(r, root, myField, allowPrivate)
	myField=myField or self:FieldAt(root.Position)
	local myFieldName=myField and myField.Name or ""
	local dx,dz=r.position.X-root.Position.X,r.position.Z-root.Position.Z
	local dist=math.sqrt(dx*dx+dz*dz)
	if myFieldName~="" and r.field==myFieldName then return true end
	if allowPrivate and r.private and math.abs(r.position.Y-root.Position.Y)<=20 and dist<=160 then return true end
	if (myFieldName=="" or r.field=="") and math.abs(r.position.Y-root.Position.Y)<=12 and dist<=150 then return true end
	return false
end

function comboController:OwnComboLanding(root, combos, now, myField)
	local localLower=string.lower(localPlayer.Name)
	local isMain=self:IsMainAccount()
	local best
	for _,r in ipairs(combos) do
		if r.ownerLower==localLower and r.deadline+0.12>now and self:MatchesField(r,root,myField,true) then
			local allowed
			if isMain then allowed=self:MainShouldCatch(r) else allowed=not self:AltShouldYieldToMain(r,myField) end
			if allowed and (not best or r.deadline<best.deadline or (r.deadline==best.deadline and r.private and not best.private)) then
				best=r
			end
		end
	end
	return best
end

function comboController:MainComboLanding(root, combos, now, myField)
	if self:IsMainAccount() then return nil end
	local best
	for _,r in ipairs(combos) do
		if not r.private and self:MainOwned(r.owner) and r.deadline+0.12>now and self:MatchesField(r,root,myField,false)
			and not self:AltShouldYieldToMain(r,myField) then
			if not best or r.deadline<best.deadline then best=r end
		end
	end
	return best
end

function comboController:MainInterceptComboLanding(root, combos, now, myField)
	if not self:IsMainAccount() or self:IsCatchAll() then return nil end
	local localLower=string.lower(localPlayer.Name)
	local best
	for _,r in ipairs(combos) do
		if not r.private and r.ownerLower~=localLower and r.deadline+0.12>now
			and self:MainShouldIntercept(r) and self:MatchesField(r,root,myField,false) then
			if not best or r.deadline<best.deadline then best=r end
		end
	end
	return best
end

function comboController:AnyFieldComboLanding(root, combos, now, myField)
	local best
	for _,r in ipairs(combos) do
		if r.deadline+0.12>now and self:MatchesField(r,root,myField,true) then
			if not best or r.deadline<best.deadline or (r.deadline==best.deadline and r.private and not best.private) then
				best=r
			end
		end
	end
	return best
end

function comboController:TravelBlocked()
	local lock=self.taskTravel
	if lock and (coroutine.status(lock.thread)=="dead" or localPlayer.Character~=lock.character) then self.taskTravel=nil;lock=nil end
	return lock~=nil or state.tweennoclip~=nil or state.fasttween==true or state.movementTween~=nil
end

function comboController:WithTaskTravel(callback,...)
	local running=coroutine.running()
	if self.taskTravel and self.taskTravel.thread==running then return callback(...) end
	while self:TravelBlocked() do
		if state.stop then error("return",0) end
		RunService.Heartbeat:Wait()
	end
	local lock={thread=running,character=localPlayer.Character}
	self.taskTravel=lock
	self.comboPriority,self.ownPriority,self.privatePriority=false,false,false
	self:Finish("Task travel has movement priority")
	local result=table.pack(pcall(callback,...))
	if not result[1] then pcall(stopMovement) end
	if not state.stop and self.awaitLanding and localPlayer.Character==lock.character then pcall(self.awaitLanding) end
	if self.taskTravel==lock then self.taskTravel=nil end
	if not result[1] then error(result[2],0) end
	return table.unpack(result,2,result.n)
end

function comboController:Available(bypassActivity)
	if self:TravelBlocked() then return false end
	local bypass=(bypassActivity==true) or (self.session~=nil and (self.session.yieldJob~=nil or self.session.catchAll==true))
	local focused=bypass or self.comboPriority or self.ownPriority
	if self.closed or state.stop or (showerController.active and not focused) then return false end
	local char = localPlayer.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not h or not root or h.Health <= 0 then return false end
	if not bypass and cfg.autofarm.enabled and (state.activityStatus ~= 1 or state.fasttween) then return false end
	return true, h, root
end

function comboController:IsMovementJob(id)
	return showerController:IsMovementJob(id)
end

function comboController:ApplyDensity(session)
	pcall(function()
		local root=session.root
		local physical=root.CurrentPhysicalProperties
		if not physical then return end
		session.originalPhysical=root.CustomPhysicalProperties
		session.originalMassless=root.Massless
		session.densityChanged=true
		root.Massless=false
		root.CustomPhysicalProperties=PhysicalProperties.new(math.clamp(physical.Density*10,0.01,100),physical.Friction,physical.Elasticity,physical.FrictionWeight,physical.ElasticityWeight)
	end)
end

function comboController:Finish(reason)
	local session = self.session
	if not session then self.status=reason or "Waiting for combo";return end
	self.session, self.active = nil, false
	threads:Cancel("comboAtlasCatch")
	if session.densityChanged then
		pcall(function()session.root.CustomPhysicalProperties=session.originalPhysical end)
		pcall(function()session.root.Massless=session.originalMassless end)
	end
	RunService:UnbindFromRenderStep("AtlasComboMovement")
	local env = type(getgenv)=="function" and getgenv() or _G
	if env[session.leaseKey] == session.lease then env[session.leaseKey] = session.previousLease end
	pcall(function()
		session.h:Move(Vector3.zero,false)
		session.h.WalkSpeed=session.originalSpeed
		session.root.AssemblyLinearVelocity=Vector3.zero
	end)
	if session.controls and session.restoreControls then pcall(function()session.controls:Enable()end) end
	if smoothMovement then smoothMovement.goal=nil end
	self.status=reason or "Waiting for combo"
	showerController:ResumeOthers()
end

function comboController:Begin(job, h, root)
	if self.session and self.session.key == job.key then return self.session end
	self:Finish("Changing combo landing")
	if showerController.active or self.closed or self:TravelBlocked() then return end
	local env = type(getgenv)=="function" and getgenv() or _G
	local key = "AtlasTemporaryPMS_" .. localPlayer.UserId
	local s = {key=job.key,h=h,root=root,originalSpeed=h.WalkSpeed,leaseKey=key,lease={},previousLease=env[key],direction=Vector3.zero,speed=0,yieldJob=job.yielding and job or nil,catchAll=job.catchAll==true}
	pcall(function()
		local module=localPlayer.PlayerScripts:FindFirstChild("PlayerModule")
		if module then s.controls=require(module):GetControls();s.restoreControls=s.controls.controlsEnabled~=false;s.controls:Disable() end
	end)
	self.session,self.active=s,true
	showerController:PauseOthers()
	self:ApplyDensity(s)
	RunService:BindToRenderStep("AtlasComboMovement",Enum.RenderPriority.Character.Value+1,function()
		self:Drive(s)
	end)
	return s
end

-- Heartbeat also drives movement, since rendering can be disabled or throttled.
function comboController:Drive(s)
	if self.session~=s then return end
	if not self:Available() or not s.root.Parent then self:Finish("Combo movement interrupted");return end
	local env=type(getgenv)=="function" and getgenv() or _G
	s.lease.speed,s.lease.expires=s.speed,os.clock()+0.3
	env[s.leaseKey]=s.lease
	s.h.WalkSpeed=s.speed
	if not self.atlasCatch or s.speed==0 or s.yieldJob then s.h:Move(s.direction,false) end
end

function comboController:Tick()
	local now=os.clock()
	for key,chain in pairs(self.chains) do
		if chain.expires<=now then self.chains[key]=nil;self.chainCount-=1 end
	end
	for i=#self.records,1,-1 do
		local r=self.records[i]
		if now>r.deadline+0.25 then
			if self.byKey[r.key]==r then self.byKey[r.key]=nil end
			table.remove(self.records,i)
		end
	end
	if not self:Managed() then
		table.clear(self.mainZones)
		table.clear(self.skipZones)
		self.mainDebug="Main: Disabled"
		self.ownPriority,self.comboPriority,self.privatePriority=false,false,false
		self:Finish("Disabled")
		return
	end
	if self:TravelBlocked() then
		table.clear(self.mainZones)
		table.clear(self.skipZones)
		self.ownPriority,self.comboPriority,self.privatePriority=false,false,false
		self:Finish("Task travel protected; combo movement deferred")
		return
	end
	local character=localPlayer.Character
	local root=character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		table.clear(self.mainZones)
		table.clear(self.skipZones)
		self.ownPriority,self.comboPriority,self.privatePriority=false,false,false
		self:Finish("No character")
		return
	end
	self:SyncDisks(now)
	local combos=self:ActiveCombos(now)
	local myField=self:FieldAt(root.Position)
	local catchAll=self:IsCatchAll()
	local every=self:MainChimeInterval()
	if catchAll then
		self.mainDebug="Catch All ON: Main rules ignored"
	elseif self:IsMainAccount() then
		self.mainDebug=string.format("Main: this account (own + alts every %d)",every)
	else
		local main=cfg.coconutcombo and cfg.coconutcombo.main
		if type(main)=="string" and main~="" and main~="None" then
			self.mainDebug=string.format("Main: %s (yields every %d)",main,every)
		else
			self.mainDebug="Main: NOT SET (set Main Account!)"
		end
	end
	local job=catchAll and self:AnyFieldComboLanding(root,combos,now,myField)
		or (self:OwnComboLanding(root,combos,now,myField) or (self:IsMainAccount() and self:MainInterceptComboLanding(root,combos,now,myField) or self:MainComboLanding(root,combos,now,myField)))
	if job and catchAll then job.catchAll=true end
	self.privatePriority=(job~=nil and job.private==true)
	self.ownPriority=(job~=nil)
	self.comboPriority=(job~=nil)
	if job and showerController.active and showerController.cancel then showerController.cancel("Coconut Combo has priority") end
	local available,h,activeRoot=self:Available(catchAll and job~=nil)
	if not available then self:Finish("Busy with another activity");return end
	if self.session and (self.session.root~=activeRoot or self.session.h~=h) then self:Finish("Character changed") end
	if not job then
		self:Finish("Waiting for combo")
		return
	end
	local s=self:Begin(job,h,activeRoot)
	if not s then return end
	local delta=Vector3.new(job.position.X-activeRoot.Position.X,0,job.position.Z-activeRoot.Position.Z)
	local d=delta.Magnitude
	local cap=math.max(180,tonumber(cfg.coconutcombo.maxspeed) or 180)
	local elapsed=now-(s.lastUpdate or (now-1/30))
	s.lastUpdate=now
	s.speed=d>0.5 and math.min(cap,d/math.max(0.05,elapsed+1/60)) or 0
	s.direction=d>0.5 and delta.Unit or Vector3.zero
	if d<=0.5 then
		local v=activeRoot.AssemblyLinearVelocity
		activeRoot.AssemblyLinearVelocity=Vector3.new(0,v.Y,0)
		activeRoot.AssemblyAngularVelocity=Vector3.zero
	end
	s.yieldJob=nil
	s.target=s.target or {Name=true}
	s.target.Position,s.target.ExpiresAt=job.position,job.deadline
	self:Drive(s)
	if self.atlasCatch and not threads:Get("comboAtlasCatch") then
		threads:Add("comboAtlasCatch",function()self.atlasCatch(s.target,s)end)
	end
	local stackText=job.stack~=nil and (tostring(job.stack).."x") or "?"
	local isOwn=job.ownerLower==string.lower(localPlayer.Name)
	local verb=(self:IsMainAccount() and not isOwn and not catchAll) and "Intercepting" or "Catching"
	local label=isOwn and "own" or tostring(job.owner or (catchAll and "field" or (self:IsMainAccount() and "alt" or cfg.coconutcombo.main)))
	self.status=string.format("%s %s combo (%s) | %.0f PMS",verb,label,stackText,s.speed)
end

function comboController:Configure()
	self:Finish("Settings changed")
	table.clear(self.mainZones)
	table.clear(self.skipZones)
	if not self:Managed() then self.mainDebug="Main: Disabled" end
	if self:Managed() and self.installObserver then self:installObserver() end
end

function comboController:Start()
	if self.started then return end
	self.started=true
	local fx=gameApi.Events and gameApi.Events:FindFirstChild("LocalFX")
	if fx and fx:IsA("RemoteEvent") then
		connections:Add("comboComboFX",fx.OnClientEvent:Connect(function(name,data)
			if type(data)=="table" then pcall(function()self:Observe(name,data)end) end
		end))
		self.observesRemote=true
	end
	local elapsed,uiElapsed=0,0
	connections:Add("comboComboTick",RunService.Heartbeat:Connect(function(dt)
		local hasActivity=self.active or #self.records>0 or (self.disks and next(self.disks)~=nil)
		elapsed+=dt
		if not hasActivity and elapsed<0.25 then return end
		elapsed=0
		local ok,err=pcall(function()self:Tick()end)
		if not ok then self:Finish("Combo movement stopped by error");self.status=tostring(err) end
		uiElapsed+=dt
		if uiElapsed>=0.1 then
			uiElapsed=0
			if self.statusLabel then self.statusLabel.Text="Combo: "..self.status end
			if self.mainLabel then self.mainLabel.Text=self.mainDebug end
			if self.effectLabel then self.effectLabel.Text="Tracking: "..(self.effectStatus or "waiting for combo") end
		end
	end))
	local particles=workspace:FindFirstChild("Particles")
	if particles then
		for _,disk in ipairs(particles:GetChildren()) do
			if disk.Name=="WarningDisk" and disk:IsA("BasePart") and disk.Size.X>20 and disk.Size.X<=38 then self:TrackDisk(disk) end
		end
	end
	self:Configure()
end

function comboController:Shutdown()
	self.closed=true
	connections:Cancel("comboComboTick")
	connections:Cancel("comboComboFX")
	connections:Cancel("comboPlayerAdded")
	self:Finish("Unloaded")
	if self.disks then table.clear(self.disks) end
	self.atlasTargets=nil
	self.taskTravel=nil
	table.clear(self.records);table.clear(self.byKey);table.clear(self.chains);table.clear(self.mainZones);table.clear(self.skipZones);self.chainCount=0
	self.mainDebug="Main: Disabled"
end

function comboController:BuildMenu(tab)
	local folder=tab.AddFolder("Coconut Combo")
	folder.AddSwitch("Enable Coconut Combo",function()self:Configure()end,"coconutcombo","enabled")
	folder.AddSwitch("Catch All Combos in Field",function()self:Configure()end,"coconutcombo","catchall",{Tooltip="Catches every combo in your current field regardless of owner and ignores Main Account exit rules (for Coconut Field alts)."})
	local playersService=getService("Players")
	local names,seen={"None"},{None=true}
	local savedMain=cfg.coconutcombo.main
	if type(savedMain)=="string" and savedMain~="" and not seen[savedMain] then
		seen[savedMain]=true
		names[#names+1]=savedMain
	end
	for _,p in ipairs(playersService:GetPlayers()) do
		if p and type(p.Name)=="string" and not seen[p.Name] then
			seen[p.Name]=true
			names[#names+1]=p.Name
		end
	end
	local mainDropdown=folder.AddDropdown("Main Account",names,nil,function()self:Configure()end,"coconutcombo","main")
	local initialMain=(type(savedMain)=="string" and savedMain~="" and savedMain~="None") and savedMain or nil
	folder.AddTextBox("Main Account Username",function(text)
		local trimmed=string.match(tostring(text or ""),"^%s*(.-)%s*$")
		local value=(trimmed and trimmed~="") and trimmed or "None"
		cfg.coconutcombo.main=value
		if not seen[value] then
			seen[value]=true
			pcall(function() mainDropdown.Add(value) end)
		end
		pcall(function() mainDropdown.SetValue(value) end)
		saveConfig()
		self:Configure()
	end,initialMain,true)
	if playersService.PlayerAdded then
		connections:Add("comboPlayerAdded",playersService.PlayerAdded:Connect(function(player)
			local pname=player and player.Name
			if type(pname)=="string" and pname~="" and not seen[pname] then
				seen[pname]=true
				pcall(function() mainDropdown.Add(pname) end)
			end
		end))
	end
	folder.AddSlider("Fast Combo Maximum Speed",function()self:Configure()end,30,240,"coconutcombo","maxspeed",{Left=true})
	folder.AddSlider("Main: Catch Every Nth Drop",function()self:Configure()end,0,10,"coconutcombo","mainevery",{Left=true})
	self.statusLabel=folder.AddLabel("Combo: Disabled")
	self.mainLabel=folder.AddLabel(self.mainDebug or "Main: Disabled")
	self.effectLabel=folder.AddLabel("Tracking: waiting for combo")
	folder.AddLabel("Alts chase only their own combo + Main's combo, letting Main catch every Nth drop.")
	folder.AddLabel("Main catches own + alts' combos on every Nth drop (e.g. 3x, 6x, 9x); no circle scanning.")
	folder.AddLabel("Coconut Field alts: turn ON Catch All Combos in Field to catch everything in that field.")
	folder.Toggle(true,true)
end


-- RBC Edition's updated shower bridge.allowed gate & collectObject comboSession exit:
showerController.allowed = function()
	return not showerController.shuttingDown and cfg and state and not state.stop
		and not comboController.comboPriority and not comboController:TravelBlocked() and cfg.autofarm.enabled and cfg.autofarm.farmshowers and state.activityStatus == 1
		and currentField ~= nil and getHumanoid().Health > 0 and getFieldAt(getRootPart().Position) == currentField
end

local function collectObject(object, trackedKey, reachDistance, longTimeout, keepMoving, useTween, cloudMode, hasId, comboSession)
	if not useTween and (reachDistance or 5) < distanceTo(object.Position, true) then
		getHumanoid():MoveTo(object.Position)
	end
	while true do
		if comboSession and (comboController.session ~= comboSession or state.stop or os.clock() > object.ExpiresAt + 0.12) then
			return true
		end
		if not RunService.Heartbeat:Wait() then return end
		if not useTween and keepMoving then
			getHumanoid():MoveTo(object.Position)
		end
	end
end

threads.Add = function(manager, threadId, callback, delaySeconds, ...)
	if manager.closed then return end
	local exclusive = (smoothMovement.comboController and smoothMovement.comboController.active and smoothMovement.comboController) or smoothMovement.showerController
	if exclusive and exclusive.active and exclusive:IsMovementJob(threadId) then
		local pending = exclusive.paused or smoothMovement.showerController.paused
		pending[threadId] = { callback = callback, args = table.pack(...), delaySeconds = delaySeconds }
		return
	end
	local args = table.pack(...)
	local thread = coroutine.create(function() callback(table.unpack(args, 1, args.n)) end)
	manager.list[threadId] = thread
	task.spawn(thread)
	return thread
end
threads.Get = function(manager, threadId) return manager.list[threadId] end
threads.Cancel = function(manager, threadId)
	local t = manager.list[threadId]
	if t then pcall(task.cancel, t); manager.list[threadId] = nil end
end
connections.Add = function(manager, id, conn)
	manager:Cancel(id); manager.list[id] = conn
end
connections.Cancel = function(manager, id)
	local c = manager.list[id]
	if c then pcall(function() c:Disconnect() end); manager.list[id] = nil end
end

local function waitForLanding() end
local tweenTo = function() end
local travelTo = function() end
comboController.awaitLanding = waitForLanding
local tweenTaskTravel, graphTaskTravel = tweenTo, travelTo
tweenTo = function(...) return comboController:WithTaskTravel(tweenTaskTravel, ...) end
travelTo = function(...) return comboController:WithTaskTravel(graphTaskTravel, ...) end

local tracked = { combococonuts = {} }
local atlasTargets = tracked.combococonuts
comboController.atlasTargets = function() return atlasTargets end
comboController.atlasCatch = function(target, session)
	return collectObject(target, nil, 0.5, true, true, false, nil, nil, session)
end

-- 1. BuildMenu wires all Atlas+ Coconut Combo widgets and PlayerAdded listener cleanly
local uiCreated = { switches = {}, sliders = {}, dropdowns = {}, textboxes = {}, labels = {} }
local fakeTab = {
	AddFolder = function(name)
		uiCreated.folder = name
		local dd = { Add = function(v) uiCreated.ddAdded = v end, SetValue = function(v) uiCreated.ddVal = v end }
		return {
			AddSwitch = function(n) uiCreated.switches[n] = true end,
			AddSlider = function(n) uiCreated.sliders[n] = true end,
			AddDropdown = function(n) uiCreated.dropdowns[n] = true; return dd end,
			AddTextBox = function(n, fn) uiCreated.textboxes[n] = fn; return {} end,
			AddLabel = function(n) uiCreated.labels[#uiCreated.labels + 1] = n; return { Text = n } end,
			Toggle = function() end,
		}
	end,
}
comboController:BuildMenu(fakeTab)
assert(uiCreated.folder == "Coconut Combo", "Coconut Combo folder missing")
assert(uiCreated.switches["Enable Coconut Combo"] and uiCreated.switches["Catch All Combos in Field"], "combo switches missing")
assert(uiCreated.dropdowns["Main Account"] and uiCreated.textboxes["Main Account Username"], "Main account controls missing")
assert(uiCreated.sliders["Fast Combo Maximum Speed"] and uiCreated.sliders["Main: Catch Every Nth Drop"], "combo sliders missing")
uiCreated.textboxes["Main Account Username"]("  MainBee  ")
assert(cfg.coconutcombo.main == "MainBee" and uiCreated.ddVal == "MainBee", "Main Account Username trimming/sync failed")

-- 2. Alt catches own 0x/1x/2x and yields 3rd drop ONLY when Main is in the same field; also preempts showerController
cfg.coconutcombo.enabled = true; cfg.coconutcombo.catchall = false; cfg.coconutcombo.main = "MainBee"; cfg.coconutcombo.mainevery = 3
comboController:Start()
showerController.active = true
assert(showerController.allowed() == true, "shower allowed baseline failed")

fx.OnClientEvent:Fire("FallingCoconut", { Friendly = true, Combo = 0, Pos = vector(24, 3, 0), Dur = 2, ID = "c1", Radius = 13 })
comboController:Tick()
assert(comboController.active and comboController.comboPriority and comboController.privatePriority, "alt missed own 0x drop")
assert(showerController.active == false and showerController.cancelledReason == "Coconut Combo has priority", "combo did not cancel lower-priority shower")
assert(showerController.allowed() == false, "shower bridge allowed while comboPriority active")
assert(root.CustomPhysicalProperties.Density == 7 and root.Massless == false, "10x combo root density not applied")
assert(controlsObj.controlsEnabled == false, "controls not disabled during combo")
for _ = 1, 10 do step(0.03) end
assert(root.Position.X > 18, "fast combo movement did not move to landing")

-- Drop 3 (3x) when Main is away -> alt still catches; when Main enters Pepper Patch -> alt yields
fx.OnClientEvent:Fire("FallingCoconut", { Friendly = true, Combo = 3, ComboOwner = "AltOne", Pos = vector(32, 3, 0), Dur = 2, ID = "c1", Radius = 13 })
comboController:Tick()
assert(comboController.active, "alt skipped own 3x when Main was away")
mainRoot.Position = vector(5, 3, 0)
comboController:Tick()
assert(not comboController.active, "alt did not yield 3rd drop when Main entered Pepper Patch")
assert(root.Massless == false and root.CustomPhysicalProperties == nil and controlsObj.controlsEnabled == true, "density/controls not restored on yield")

-- Drop 4 (4x) even while Main is in field -> alt catches again
fx.OnClientEvent:Fire("FallingCoconut", { Friendly = true, Combo = 4, ComboOwner = "AltOne", Pos = vector(20, 3, 0), Dur = 2, ID = "c1", Radius = 13 })
comboController:Tick()
assert(comboController.active, "alt did not resume catching 4x drop")

-- 3. Main account intercepts alt's 3rd drop
localPlayer.Name = "MainBee"
fx.OnClientEvent:Fire("FallingCoconut", { Friendly = true, Combo = 3, ComboOwner = "AltOne", Pos = vector(40, 3, 0), Dur = 2, ID = "cAlt", Radius = 13 })
comboController:Tick()
assert(comboController.active and string.find(comboController.status, "Intercepting AltOne", 1, true), "Main did not intercept alt 3rd drop")

-- 4. Catch All ignores Main rules
localPlayer.Name = "AltOne"; cfg.coconutcombo.catchall = true
fx.OnClientEvent:Fire("FallingCoconut", { Friendly = true, Combo = 3, ComboOwner = "AltTwo", Pos = vector(-20, 3, 0), Dur = 2, ID = "cAny", Radius = 13 })
comboController:Tick()
assert(comboController.active, "Catch All did not catch other player's combo")

-- 5. WithTaskTravel finishes active combo and protects travel from combo ticks; collectObject exits on session mismatch
local sawBlockedInsideTravel = false
local okTravel = pcall(function()
	local origTravel = travelTo
	local co = coroutine.create(function()
		comboController:WithTaskTravel(function()
			sawBlockedInsideTravel = comboController:TravelBlocked()
			assert(not comboController.active, "WithTaskTravel did not finish active combo")
		end)
	end)
	local ok, err = coroutine.resume(co)
	assert(ok, err)
end)
assert(okTravel and sawBlockedInsideTravel and not comboController:TravelBlocked(), "WithTaskTravel protection failed")

local prevSession = comboController.session
local staleSession = {}
comboController.session = { leaseKey = "stale" }
assert(collectObject({ Position = vector(0, 3, 0), ExpiresAt = now + 5 }, nil, 0.5, true, true, false, nil, nil, staleSession) == true, "collectObject did not exit on mismatched comboSession")
comboController.session = prevSession

-- 6. Config mergeTable & overlaySupportedConfig preserve coconutcombo settings and unknown keys
do
local function copyConfig(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for key, item in pairs(value) do result[key] = copyConfig(item) end
	return result
end
local configSchema = copyConfig(cfg)
local mergeTable
mergeTable = function(target, source, schema)
	if type(source) ~= "table" then return end
	schema = schema or configSchema
	for key, default in pairs(schema) do
		local incoming = source[key]
		if incoming == nil then continue end
		-- Original Atlas uses false as the unset value for dropdowns and modals.
		if default == false then
			if type(incoming)=="boolean" or type(incoming)=="string" or type(incoming)=="number" or type(incoming)=="table" then
				target[key] = copyConfig(incoming)
			end
		elseif type(default)=="table" and type(incoming)=="table" then
			if type(target[key])~="table" then target[key]=copyConfig(default) end
			mergeTable(target[key], incoming, default)
		elseif type(incoming)==type(default) then target[key]=incoming end
	end
end

-- Preserve unsupported Atlas+ settings, but replace selections so deselections persist.
local function overlaySupportedConfig(saved, supported, schema)
	schema = schema or configSchema
	for key, value in pairs(supported) do
		if type(value)=="table" and type(schema[key])=="table" then
			if type(saved[key])~="table" then saved[key]={} end
			overlaySupportedConfig(saved[key],value,schema[key])
		else saved[key]=copyConfig(value) end
	end
	return saved
end

	local saved = { coconutcombo = { enabled = true, catchall = true, main = "MainBee", mainevery = 5, maxspeed = 210 }, customKey = "preserveMe" }
	mergeTable(cfg, saved)
	assert(cfg.coconutcombo.enabled and cfg.coconutcombo.catchall and cfg.coconutcombo.main == "MainBee" and cfg.coconutcombo.mainevery == 5 and cfg.coconutcombo.maxspeed == 210, "coconutcombo mergeTable failed")
	local overlaid = overlaySupportedConfig({ customKey = "preserveMe" }, cfg)
	assert(overlaid.customKey == "preserveMe" and overlaid.coconutcombo.enabled and overlaid.coconutcombo.main == "MainBee", "overlaySupportedConfig lost coconutcombo or unknown key")
end

-- 7. Shutdown clears all connections, records, disks, and restores state
comboController:Shutdown()
assert(comboController.closed == true and not comboController.active and liveConnections == 0 and #comboController.records == 0, "Shutdown leaked connections/records")

print("PASS: Atlas+ RBC Edition Coconut Combo (controller, Menu, Main 3rd-drop yield/intercept, Catch All, Shower/Travel gates, Config, Shutdown)")
