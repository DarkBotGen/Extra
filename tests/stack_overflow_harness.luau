local queue, head = {}, 1
local maxResumeDepth, resumeDepth, ticks = 0, 0, 0
local task = {}
local function resume(thread, ...)
    if coroutine.status(thread) == "dead" then return end
    resumeDepth += 1
    maxResumeDepth = math.max(maxResumeDepth, resumeDepth)
    local ok, err = coroutine.resume(thread, ...)
    resumeDepth -= 1
    assert(ok, tostring(err))
end
function task.spawn(thread, ...) resume(thread, ...) end
function task.delay(_, thread) queue[#queue + 1] = thread end
function task.wait()
    queue[#queue + 1] = coroutine.running()
    return coroutine.yield()
end
function task.cancel(thread) coroutine.close(thread) end
local function run(fn)
    local failure, completed
    task.delay(0, coroutine.create(function()
        local ok, err = pcall(fn)
        if not ok then failure = err end
        completed = true
    end))
    while head <= #queue do
        local thread = queue[head]
        head += 1
        ticks += 1
        assert(ticks < 2000000, "scheduler did not quiesce")
        resume(thread)
    end
    queue, head = {}, 1
    assert(completed, "caller hung")
    assert(not failure, tostring(failure))
end
local warnings = {}
local function warn(err) warnings[#warnings + 1] = err end
local smoothMovement = {}
local threads = {list = {}, closed = false}
local gameApi = {}
local secureCall, threadCount = nil, 0
local identityFailure = false
local function setthreadidentity(value)
    assert(value == 5)
    if identityFailure then error("identity failure") end
end
local now, serverNow = 100, 100
local os = {time = function() return now end}
local timers = {}
local function getTimer(name) return timers[name] end
local function setTimer(name, value) timers[name] = value end
local workspace = {GetServerTimeNow = function() return serverNow end}
gameApi.Cache = function() return 90 end
gameApi.ClientMonsterTools = function() return 30 end

-- INSERT_PRODUCTION

gameApi.SetupSecureCall()
local original = secureCall
gameApi.SetupSecureCall()
assert(original == secureCall, "setup must be idempotent")
run(function()
    local values = table.pack(secureCall(function(...) return ... end, nil, false, 7, nil))
    assert(values.n == 4 and values[1] == nil and values[2] == false and values[3] == 7 and values[4] == nil)
    assert(table.pack(secureCall(function() end)).n == 0)
    assert(secureCall(function() task.wait(); return "yielded" end) == "yielded")
    local marker = {}
    local ok, err = pcall(secureCall, function() error(marker, 0) end)
    assert(not ok and err == marker, "error object must survive")
    identityFailure = true
    ok, err = pcall(secureCall, function() error("must not execute") end)
    identityFailure = false
    assert(not ok and tostring(err):find("identity failure", 1, true))
    for i = 1, 10000 do
        assert(secureCall(function(v) return v end, i) == i)
    end
    local nested
    nested = function(n)
        if n == 0 then return 0 end
        return secureCall(nested, n - 1) + 1
    end
    assert(secureCall(nested, 300) == 300)
end)
assert(maxResumeDepth == 1, "workers must not resume inline")
assert(next(threads.list) == nil, "completed workers leaked")
assert(#warnings == 0, "unexpected worker failure")
print("PASS: 10,000 calls, 300 nested callbacks, nils, yields, errors, cleanup")

run(function()
    local steps = 0
    local job = stackSafeSteps(function(value, trailing)
        assert(trailing == nil)
        steps += 1
        if value < 100000 then return stackRetry, table.pack(value + 1, nil) end
        return false, nil, value, nil
    end)
    local result = table.pack(job(0, nil))
    assert(steps == 100001 and result.n == 4 and result[1] == false and result[3] == 100000)
    local ok, err = pcall(stackSafeSteps(function() error("return", 0) end))
    assert(not ok and err == "return")
end)
print("PASS: 100,000 iterative restarts, return tuples, cancellation sentinel")

local input = {}
input.self = input
input.a = {value = 42}
input.b = input.a
local cursor = input
for i = 1, 20000 do cursor.child = {}; cursor = cursor.child end
local cloned = copyConfig(input)
assert(cloned ~= input and cloned.self == cloned and cloned.a == cloned.b and cloned.a ~= input.a)
cursor = cloned
for i = 1, 20000 do cursor = cursor.child end
assert(cursor)
print("PASS: cyclic/shared tables and 20,000 nested tables")

run(function()
    local spawner = {Name = "Spider", MonsterType = "Spider", timer = {Visible = true}}
    assert(mobCooldown(spawner) == true)
    assert(mobCooldown(spawner, true) == "02:50")
    now = 1000
    serverNow = 1000
    assert(mobCooldown(spawner) == nil)
    assert(timers.Spider == nil)
    timers.Spider = 1000 + 3661
    assert(mobCooldown(spawner, true) == "01:01:01")
end)
print("PASS: cooldown refresh, expired visible timer, formatted durations")

-- Stop a worker between scheduling and execution; the caller must wake and fail.
run(function()
    task.delay(0, coroutine.create(function()
        for id, thread in pairs(threads.list) do task.cancel(thread); threads.list[id] = nil end
    end))
    local ok, err = pcall(secureCall, function() return "must not execute" end)
    assert(not ok and tostring(err):find("worker stopped", 1, true))
end)
threads.closed = true
local ok, err = pcall(secureCall, function() end)
assert(not ok and tostring(err):find("runtime closed", 1, true))
assert(next(threads.list) == nil)
print("PASS: cancelled workers and closed runtime fail without hanging")
