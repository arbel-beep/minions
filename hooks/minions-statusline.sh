#!/usr/bin/env bash
# minions — statusline badge. Shows the active minion's name in its own
# color for as long as a level above "stuart" is active. Also preserves the
# caveman plugin's badge (if that's active too) by reading its flag file
# directly, so installing minions doesn't silently drop caveman's badge from
# a shared statusLine slot.

LEVEL_FILE="$HOME/.claude/.minions-level"
CAVEMAN_FLAG="$HOME/.claude/.caveman-active"

OUT=""

if [ -f "$CAVEMAN_FLAG" ]; then
  MODE=$(cat "$CAVEMAN_FLAG" 2>/dev/null)
  if [ "$MODE" = "full" ] || [ -z "$MODE" ]; then
    OUT="${OUT}\033[38;5;172m[CAVEMAN]\033[0m"
  else
    SUFFIX=$(echo "$MODE" | tr '[:lower:]' '[:upper:]')
    OUT="${OUT}\033[38;5;172m[CAVEMAN:${SUFFIX}]\033[0m"
  fi
fi

LEVEL="stuart"
[ -f "$LEVEL_FILE" ] && LEVEL=$(cat "$LEVEL_FILE" 2>/dev/null)

case "$LEVEL" in
  kevin) COLOR="\033[1;38;5;33m";  NAME="KEVIN" ;;
  bob)   COLOR="\033[1;38;5;178m"; NAME="BOB"   ;;
  gru)   COLOR="\033[1;38;5;196m"; NAME="GRU"   ;;
  *)     COLOR=""; NAME="" ;;
esac

if [ -n "$NAME" ]; then
  [ -n "$OUT" ] && OUT="${OUT} "
  OUT="${OUT}${COLOR}[${NAME}]\033[0m"
fi

printf "%b" "$OUT"
