"""Source-derived quest selection, active-round exit and reward flow regression."""
import argparse
from pathlib import Path
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--luau", default="luau")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
source = (root / "atlasbss-showers-smileys.lua").read_text(encoding="utf-8")
driver = source[source.index("local stackRetry = {}"):source.index("gameApi.SetupSecureCall = function()")]
start = source.index("\tlocal function lateHiveConversion(")
end = source.index("\n\tlocal function findPartyMob(", start)
production = source[start:end]
harness = r'''
local now = 0
local os = {clock = function() return now end}
local task = {wait = function(seconds) now += seconds or .1 end}
local RunService = {Heartbeat = {Wait = function() now += .1; assert(now < 100, "flow stalled"); return true end}}
local cfg = {rbc = {enabled = true, preset = "Blue", usedrives = {}}}
local logger = {log = function() end}
local calls = {}
local box = {
    EndScreen = {Visible = false, InfoLbl = {Text = "Rounds Completed: 3"}},
    StartRoundButton = {Visible = false},
    QuestSelectScreen = {Visible = true},
    BeeSelectScreen = {Visible = false},
    UpgradeSelectScreen = {Visible = false},
    RerollButton = {Visible = false, BackgroundTransparency = 1},
}
local function button(index, text)
    return {Name = "Button" .. index, Visible = true, RewardLbl = {Text = "10 Cogs"},
        GetChildren = function() return {{Name = "TaskLbl1", Visible = true, Text = text}} end}
end
box.QuestSelectScreen.ButtonFrame = {GetChildren = function()
    return {button(1, "Convert 100 Pollen"), button(2, "Convert 200 Pollen at Hive")}
end}
local rbc = {
    frame = {Visible = true, MainFrame = {Box = box}},
    challenge = {Visible = false, Position = {X = {Scale = 0}}, MainFrame = {RoundLabel = {Text = "Round 14"}}},
}
local localPlayer = {PlayerGui = {ScreenGui = {RewardsPopUp = {Visible = false}}}}
local function secureCall(fn, ...) return fn(...) end
local gameApi = {RoboBearGuiClose = function() end}
function gameApi:Event(name, value)
    calls[#calls + 1] = name
    if name == "RoboBearQuestSelect" then
        assert(value == 2, "prefer the explicit hive quest")
        box.QuestSelectScreen.Visible = false
        box.StartRoundButton.Visible = true
    elseif name == "RoboBearRoundStart" then
        assert(not box.QuestSelectScreen.Visible)
        rbc.frame.Visible = false
        rbc.challenge.Visible = true
        box.StartRoundButton.Visible = false
    elseif name == "RoboBearRoundEnd" then
        assert(rbc.challenge.Visible, "must not end before the round is active")
        assert(value == true)
        rbc.challenge.Visible = false
        rbc.frame.Visible = true
        box.EndScreen.Visible = true
        box.StartRoundButton.Visible = true
    elseif name == "RoboBearClaimRewards" then
        assert(rbc.quitConversionRound == nil, "clear pending state after acknowledgement")
        assert(cfg.rbc.enabled, "automatic RBC must remain enabled")
        error("rewards reached", 0)
    else error("unexpected event " .. name) end
end

-- INSERT_PRODUCTION

local quests = {
    {index = 1, tasks = {"Convert 100 Pollen"}},
    {index = 2, tasks = {"Convert 200 Pollen at Hive"}},
}
for _, round in ipairs({5, 14, 25}) do
    local choices, action = rbcConversionChoices(round, quests, false)
    assert(action == "select-and-end" and #choices == 1 and choices[1].index == 2)
end
local choices, action = rbcConversionChoices(14, quests, true)
assert(action == "reroll" and #choices == 0)
choices, action = rbcConversionChoices(5, quests, true)
assert(action == "select" and #choices == 2)
choices, action = rbcConversionChoices(14, {quests[1], {index = 3, tasks = {"Collect 100 Blue Pollen"}}}, false)
assert(action == "select" and #choices == 1 and choices[1].index == 3)
choices, action = rbcConversionChoices(14, {}, false)
assert(action == "wait" and #choices == 0)

for _, scenario in ipairs({{5, false}, {14, false}, {25, false}, {14, true}}) do
    local round, exhausted = scenario[1], scenario[2]
    now = 0
    calls = {}
    rbc.quitConversionRound = nil
    rbc.lateConvertReroll = exhausted and round or nil
    box.RerollButton.Visible = exhausted
    box.RerollButton.BackgroundTransparency = exhausted and 0 or 1
    rbc.challenge.MainFrame.RoundLabel.Text = "Round " .. round
    rbc.challenge.Visible = false
    rbc.frame.Visible = true
    box.EndScreen.Visible = false
    box.QuestSelectScreen.Visible = true
    box.StartRoundButton.Visible = false
    local ok, err = pcall(rbcAmuletCheck)
    assert(not ok and err == "return", tostring(err))
    assert(table.concat(calls, ",") == "RoboBearQuestSelect,RoboBearRoundStart,RoboBearRoundEnd")
    assert(rbc.quitConversionRound == round, "keep pending state until acknowledged")
    ok, err = pcall(rbcAmuletCheck)
    assert(not ok and err == "rewards reached", tostring(err))
    assert(calls[4] == "RoboBearClaimRewards")
end
rbc.quitConversionRound = 14
assert(not endPendingConversionRound(15) and rbc.quitConversionRound == nil)
print("PASS: unavailable/exhausted reroll, mixed/empty choices and rounds 5/14/25")
print("PASS: select hive quest -> start round -> end challenge -> claim rewards, Auto RBC remains enabled")
'''
harness = harness.replace("-- INSERT_PRODUCTION", driver + production)
with tempfile.TemporaryDirectory(dir=root / "tests") as directory:
    path = Path(directory) / "rbc_conversion_test.luau"
    path.write_text(harness, encoding="utf-8")
    subprocess.run([args.luau, str(path)], check=True)
