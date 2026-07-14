#!/usr/bin/env node
// PreToolUse hook: decides allow/ask for the current tool call based on the
// active minions level, a shared risk classifier, and the user's
// "little gru" exception list (per-action opt-outs that always ask).

const fs = require("fs");
const os = require("os");
const path = require("path");
const { classify } = require("./minions-classify");

const LEVEL_FILE = path.join(os.homedir(), ".claude", ".minions-level");
const EXCEPTIONS_FILE = path.join(os.homedir(), ".claude", ".minions-exceptions.json");
const LOG_FILE = path.join(os.homedir(), ".claude", ".minions-log.jsonl");

const LEVEL_ALLOWS = {
  stuart: new Set([]), // never overrides — default Claude Code prompting applies
  kevin: new Set(["read", "local-write"]),
  bob: new Set(["read", "local-write", "network"]),
  gru: new Set(["read", "local-write", "network", "extreme"]),
};

function readLevel() {
  try {
    const raw = fs.readFileSync(LEVEL_FILE, "utf8").trim();
    if (LEVEL_ALLOWS[raw]) return raw;
  } catch (_) {}
  return "stuart";
}

function readExceptions() {
  try {
    const raw = fs.readFileSync(EXCEPTIONS_FILE, "utf8");
    const parsed = JSON.parse(raw);
    if (Array.isArray(parsed)) return parsed;
  } catch (_) {}
  return [];
}

function appendLog(entry) {
  try {
    fs.appendFileSync(LOG_FILE, JSON.stringify(entry) + "\n");
  } catch (_) {}
}

function main() {
  let input = "";
  process.stdin.on("data", (chunk) => (input += chunk));
  process.stdin.on("end", () => {
    try {
      const payload = JSON.parse(input || "{}");
      const toolName = payload.tool_name;
      const toolInput = payload.tool_input;

      const level = readLevel();
      const { riskCategory, matchedPattern } = classify(toolName, toolInput);

      // Exceptions ("little gru") always win: force ask regardless of level.
      const exceptions = readExceptions();
      const hit = exceptions.find(
        (e) => e.pattern === matchedPattern || e.pattern === toolName
      );
      if (hit) {
        console.log(
          JSON.stringify({
            hookSpecificOutput: {
              hookEventName: "PreToolUse",
              permissionDecision: "ask",
              permissionDecisionReason: `minions: you asked to always confirm "${hit.pattern}" (${hit.reason || "no reason given"}).`,
            },
          })
        );
        return;
      }

      const allowed = LEVEL_ALLOWS[level].has(riskCategory);

      if (riskCategory === "extreme") {
        appendLog({
          ts: new Date().toISOString(),
          level,
          toolName,
          matchedPattern,
          approved: level === "gru",
        });
      }

      if (!allowed) {
        // No override — fall through to normal Claude Code permission flow.
        return;
      }

      console.log(
        JSON.stringify({
          hookSpecificOutput: {
            hookEventName: "PreToolUse",
            permissionDecision: "allow",
            permissionDecisionReason: `minions[${level}]: auto-approved (${riskCategory}${matchedPattern ? ": " + matchedPattern : ""}).`,
          },
        })
      );
    } catch (_) {
      // Silent-fail — never block a tool call because the hook errored.
    }
  });
}

main();
