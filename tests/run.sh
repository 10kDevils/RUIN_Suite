#!/usr/bin/env sh
# Runs the RUIN test suites against the addon folders in this repo.
# Needs a Lua 5.1 interpreter: set LUA=/path/to/lua5.1 if it isn't on PATH as lua5.1.
# Exits non-zero when any check fails or a suite stops early.
cd "$(dirname "$0")"
# Without lua5.1, texlua (Lua 5.3) runs the suites through the Lua 5.1 shim.
if [ -z "$LUA" ] && ! command -v lua5.1 >/dev/null 2>&1 && command -v texlua >/dev/null 2>&1; then
  LUA="texlua qa/run51.lua"
fi
LUA="${LUA:-lua5.1}"
status=0
for t in run.lua run_modules.lua run_features.lua run_security.lua run_rosters.lua run_off_guild.lua run_reconnect.lua qa/sim_org.lua qa/sim_org_live.lua; do
  echo "== $t"
  # the live org runs encrypted and with WoW Forever's names (UnitName gives only
  # the first word), as real orgs do
  if [ "$t" = qa/sim_org_live.lua ]; then out=$(RUIN_ENCRYPT=1 RUIN_FOREVER_NAMES=1 $LUA "$t" 2>&1) || status=1; else out=$($LUA "$t" 2>&1) || status=1; fi
  printf '%s\n' "$out" | grep -E "FAIL|passed|^       " || status=1
  if printf '%s\n' "$out" | grep -q "FAIL"; then status=1; fi
  # a suite that stopped early: show how it ended
  if ! printf '%s\n' "$out" | grep -qE "^[0-9]+ passed, [0-9]+ failed"; then status=1; printf "%s\n" "$out" | grep -E "lua5|\.lua:[0-9]+:|traceback|^\s+\[C\]|in function" | head -n 20; printf "%s\n" "$out" | tail -n 4; fi
done
exit $status
