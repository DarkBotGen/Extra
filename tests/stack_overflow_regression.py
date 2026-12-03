"""Extract production functions and run them with a deterministic Luau scheduler.

Usage: python tests/stack_overflow_regression.py --luau /path/to/luau
"""
import argparse
from pathlib import Path
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--luau", default="luau")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
source = (root / "atlasbss-showers-smileys.lua").read_text(encoding="utf-8")
def section(start, end):
    return source[source.index(start):source.index(end, source.index(start))]

helper = section("local stackRetry = {}", "\ngameApi.Setup = function(api)")
copy = section("local function copyConfig(value)", "\nlocal configSchema")
manager = section("threads.Add = function", "\nconnections.Add = function")
cooldown = section("mobCooldown = function", "\nend\n") + "\nend\n"
test = (root / "tests/stack_overflow_harness.luau").read_text(encoding="utf-8")
test = test.replace("-- INSERT_PRODUCTION", helper + "\n" + copy + "\n" + manager + "\nlocal mobCooldown\n" + cooldown)
# Prevent accidental reintroduction of recursive restarts at the audited sites.
for name, expected in {
    "planterRewards": 1, "shouldConvert": 2, "farmPuffshroom": 1,
    "stickBugChallenge": 1, "farmSprouts": 1, "killCommando": 2,
    "v127": 12, "rbcAmuletCheck": 5, "doRoboParty": 1,
}.items():
    marker = name + " = stackSafeSteps(function("
    assert marker in source, name
assert source.count("return stackRetry, table.pack(") == 26
assert "secureCall = newcclosure" not in source
assert 'dependencies.depth >= 32' in source
assert "nil, dependencies)" in source
with tempfile.TemporaryDirectory(dir=root / "tests") as directory:
    path = Path(directory) / "stack_overflow_test.luau"
    path.write_text(test, encoding="utf-8")
    subprocess.run([args.luau, str(path)], check=True)
print("PASS: production source restart guards")
