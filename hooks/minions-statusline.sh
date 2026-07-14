#!/usr/bin/env bash
LEVEL_FILE="$HOME/.claude/.minions-level"
LEVEL="stuart"
if [ -f "$LEVEL_FILE" ]; then
  LEVEL="$(cat "$LEVEL_FILE")"
fi

if [ "$LEVEL" = "stuart" ] || [ -z "$LEVEL" ]; then
  exit 0
fi

UPPER=$(echo "$LEVEL" | tr '[:lower:]' '[:upper:]')
printf '\033[33m[MINIONS:%s]\033[0m' "$UPPER"
