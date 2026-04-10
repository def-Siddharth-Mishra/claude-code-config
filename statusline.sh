#!/bin/bash
input=$(cat)

MODEL=$(echo "$input" | jq -r '.model.display_name')
CWD=$(echo "$input" | jq -r '.workspace.current_dir')
PCT_RAW=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
REMAINING_RAW=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')

# ANSI colors
CYAN='\033[36m'
GREEN='\033[32m'
YELLOW='\033[33m'
RED='\033[31m'
BLUE='\033[34m'
MAGENTA='\033[35m'
DIM='\033[2m'
BOLD='\033[1m'
RESET='\033[0m'

make_bar() {
  local pct=$1
  local filled=$((pct / 10))
  [ "$filled" -gt 10 ] && filled=10
  local empty=$((10 - filled))
  local fill_str pad_str
  printf -v fill_str "%${filled}s"
  printf -v pad_str "%${empty}s"
  printf "%s" "${fill_str// /█}${pad_str// /░}"
}

pct_color() {
  local pct=$1
  if [ "$pct" -ge 90 ]; then printf "%b" "$RED"
  elif [ "$pct" -ge 70 ]; then printf "%b" "$YELLOW"
  else printf "%b" "$GREEN"; fi
}

# --- Line 1: dir + git branch (p10k-style) ---
DIR_DISPLAY=$(echo "$CWD" | sed "s|^$HOME|~|")
BRANCH=""
if git -C "$CWD" rev-parse --git-dir > /dev/null 2>&1; then
  BRANCH_NAME=$(git -C "$CWD" branch --show-current 2>/dev/null)
  [ -n "$BRANCH_NAME" ] && BRANCH="  🌿 ${GREEN}${BRANCH_NAME}${RESET}"
fi

printf "${BLUE}${BOLD}📁 ${DIR_DISPLAY}${RESET}${BRANCH}\n"

# --- Line 2: model + context bar ---
if [ -n "$PCT_RAW" ]; then
  PCT=$(echo "$PCT_RAW" | cut -d. -f1)
  BAR=$(make_bar "$PCT")
  BAR_COLOR=$(pct_color "$PCT")

  REMAINING=""
  if [ -n "$REMAINING_RAW" ]; then
    REM=$(echo "$REMAINING_RAW" | cut -d. -f1)
    REMAINING=" (${REM}%% left)"
  fi

  printf "🤖 ${CYAN}${MODEL}${RESET}  🧠 ${BAR_COLOR}${BAR}${RESET} ${PCT}%%${REMAINING}\n"
else
  printf "🤖 ${CYAN}${MODEL}${RESET}\n"
fi

# --- Line 3: 5-hour session window (via ccusage) ---
CACHE_FILE="/tmp/claude-statusline-ccusage.json"
CACHE_MAX_AGE=30

now_ts=$(date +%s)
cache_mtime=0
[ -f "$CACHE_FILE" ] && cache_mtime=$(stat -f %m "$CACHE_FILE" 2>/dev/null || echo 0)
cache_age=$((now_ts - cache_mtime))

if [ ! -s "$CACHE_FILE" ] || [ "$cache_age" -gt "$CACHE_MAX_AGE" ]; then
  # Refresh in background — never block the statusline render.
  # First call will show no 5h line; subsequent calls read the cached JSON.
  ( bunx -q ccusage@latest blocks --active --json > "${CACHE_FILE}.new" 2>/dev/null \
    && mv "${CACHE_FILE}.new" "$CACHE_FILE" ) </dev/null >/dev/null 2>&1 &
  disown 2>/dev/null
fi

if [ -s "$CACHE_FILE" ]; then
  START=$(jq -r '.blocks[0].startTime // empty' "$CACHE_FILE" 2>/dev/null)
  END=$(jq -r '.blocks[0].endTime // empty' "$CACHE_FILE" 2>/dev/null)
  IS_ACTIVE=$(jq -r '.blocks[0].isActive // false' "$CACHE_FILE" 2>/dev/null)

  if [ "$IS_ACTIVE" = "true" ] && [ -n "$START" ] && [ -n "$END" ]; then
    START_CLEAN=$(printf "%s" "$START" | sed -E 's/\.[0-9]+Z?$//; s/Z$//')
    END_CLEAN=$(printf "%s" "$END"   | sed -E 's/\.[0-9]+Z?$//; s/Z$//')
    START_TS=$(date -j -u -f "%Y-%m-%dT%H:%M:%S" "$START_CLEAN" +%s 2>/dev/null)
    END_TS=$(date -j -u -f "%Y-%m-%dT%H:%M:%S" "$END_CLEAN" +%s 2>/dev/null)
    NOW_TS=$(date +%s)

    if [ -n "$START_TS" ] && [ -n "$END_TS" ] && [ "$END_TS" -gt "$START_TS" ]; then
      TOTAL=$((END_TS - START_TS))
      ELAPSED=$((NOW_TS - START_TS))
      [ "$ELAPSED" -lt 0 ] && ELAPSED=0
      [ "$ELAPSED" -gt "$TOTAL" ] && ELAPSED=$TOTAL
      REMAINING_SEC=$((END_TS - NOW_TS))
      PCT=$((ELAPSED * 100 / TOTAL))
      SESS_BAR=$(make_bar "$PCT")
      SESS_COLOR=$(pct_color "$PCT")

      if [ "$REMAINING_SEC" -gt 0 ]; then
        H=$((REMAINING_SEC / 3600))
        M=$(( (REMAINING_SEC % 3600) / 60 ))
        printf "⏱  ${MAGENTA}5h${RESET} ${SESS_COLOR}${SESS_BAR}${RESET} ${PCT}%% ${DIM}· 🔄 resets in ${H}h ${M}m${RESET}\n"
      else
        printf "⏱  ${MAGENTA}5h${RESET} ${SESS_COLOR}${SESS_BAR}${RESET} ${DIM}· ✅ window reset${RESET}\n"
      fi
    fi
  fi
fi