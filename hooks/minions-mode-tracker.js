#!/usr/bin/env node
// UserPromptSubmit hook: parses "/minions <level>" and updates the level flag file.

const fs = require("fs");
const os = require("os");
const path = require("path");

const LEVEL_FILE = path.join(os.homedir(), ".claude", ".minions-level");
const VALID_LEVELS = ["stuart", "kevin", "bob", "gru"];

function writeLevel(level) {
  try {
    fs.mkdirSync(path.dirname(LEVEL_FILE), { recursive: true });
    fs.writeFileSync(LEVEL_FILE, level);
  } catch (_) {}
}

function main() {
  let input = "";
  process.stdin.on("data", (chunk) => (input += chunk));
  process.stdin.on("end", () => {
    try {
      const payload = JSON.parse(input || "{}");
      const prompt = (payload.prompt || "").trim();

      const match = prompt.match(/^\/minions\s*(\w*)/i);
      if (match) {
        const arg = (match[1] || "").toLowerCase();
        if (VALID_LEVELS.includes(arg)) {
          writeLevel(arg);
        } else if (!arg) {
          writeLevel("kevin"); // bare /minions defaults to kevin (cautious auto-approve)
        }
        // "review"/"status"/"help" args are handled by their own slash commands,
        // not the level flag file.
        return;
      }

      if (/\b(stop minions|minions off)\b/i.test(prompt)) {
        writeLevel("stuart");
      }
    } catch (_) {}
  });
}

main();
