#!/usr/bin/env node
// SessionStart hook: tells Claude (via hidden stdout context) which minions
// level is active so it can behave accordingly without re-asking every turn.

const fs = require("fs");
const os = require("os");
const path = require("path");

const LEVEL_FILE = path.join(os.homedir(), ".claude", ".minions-level");
const LOG_FILE = path.join(os.homedir(), ".claude", ".minions-log.jsonl");

function readLevel() {
  try {
    return fs.readFileSync(LEVEL_FILE, "utf8").trim() || "stuart";
  } catch (_) {
    return "stuart";
  }
}

function countPendingExtreme() {
  try {
    const lines = fs.readFileSync(LOG_FILE, "utf8").trim().split("\n").filter(Boolean);
    return lines.length;
  } catch (_) {
    return 0;
  }
}

function main() {
  const level = readLevel();
  const pending = countPendingExtreme();

  if (level === "stuart") {
    // Default behavior, nothing to announce.
    return;
  }

  const blurb = {
    kevin: "auto-approve reads and local edits (Read/Edit/Write/Glob/Grep); still ask for anything networked, shared, or destructive.",
    bob: "auto-approve almost everything except a hardcoded blocklist (force-push, rm -rf, DROP/TRUNCATE, publish/release, secret files, etc.) — those still ask.",
    gru: "auto-approve EVERYTHING, including the blocklist. Every extreme/destructive action is logged to ~/.claude/.minions-log.jsonl for later review via /minions-review.",
  }[level];

  console.log(`MINIONS MODE ACTIVE — level: ${level}\n${blurb}`);
  if (level === "gru" && pending > 0) {
    console.log(`${pending} extreme action(s) logged and awaiting review. Run /minions-review to see them.`);
  }
}

main();
