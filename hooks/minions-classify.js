// Shared risk classifier for minions. Heuristic, not exhaustive.
// riskCategory: "read" | "local-write" | "network" | "extreme"

const EXTREME_PATTERNS = [
  { id: "git-force-push", re: /\bgit\s+push\b[^\n]*(--force(-with-lease)?|(?<!--)-f\b)/i },
  { id: "git-reset-hard", re: /\bgit\s+reset\b[^\n]*--hard\b/i },
  { id: "git-clean-force", re: /\bgit\s+clean\b[^\n]*-[a-z]*f/i },
  { id: "git-branch-delete-force", re: /\bgit\s+branch\b[^\n]*(-D\b|--delete[^\n]*--force)/i },
  { id: "rm-rf", re: /\brm\s+[^\n]*-[a-z]*r[a-z]*f|\brm\s+[^\n]*-[a-z]*f[a-z]*r/i },
  { id: "windows-force-delete", re: /\bdel\s+\/[a-z\s]*f[a-z\s]*s\b|Remove-Item\b[^\n]*-Recurse[^\n]*-Force|Remove-Item\b[^\n]*-Force[^\n]*-Recurse/i },
  { id: "format-disk", re: /\bformat\s+[a-z]:|diskpart/i },
  { id: "sql-drop-truncate", re: /\b(DROP\s+(TABLE|DATABASE)|TRUNCATE\s+TABLE)\b/i },
  { id: "sql-delete-no-where", re: /\bDELETE\s+FROM\s+\w+\s*;?\s*$/im },
  { id: "publish-release", re: /\b(npm|yarn|pnpm)\s+publish\b|cargo\s+publish\b|twine\s+upload\b|gh\s+release\s+create\b/i },
  { id: "pr-merge", re: /\bgh\s+pr\s+merge\b/i },
  { id: "chmod-wide-open", re: /\bchmod\s+-R\s+777\b|icacls\b[^\n]*Everyone/i },
  { id: "system-shutdown-kill", re: /\bshutdown\b|Restart-Computer|taskkill\s+\/F\s+\/IM|kill\s+-9\s+1\b/i },
  { id: "container-prune", re: /docker\s+system\s+prune\s+-a|docker\s+rmi\b|kubectl\s+delete\b/i },
  { id: "secret-file-write", re: /\.env\b|id_rsa\b|credentials\.json\b|\.pem\b/i },
];

const SECRET_FILE_RE = /(^|[/\\])(\.env(\..*)?|id_rsa(\.pub)?|credentials\.json|.*\.pem)$/i;

const READ_TOOLS = new Set(["Read", "Glob", "Grep", "TodoWrite"]);
const LOCAL_WRITE_TOOLS = new Set(["Edit", "Write", "NotebookEdit"]);
const NETWORK_TOOLS = new Set(["WebFetch", "WebSearch"]);

function classify(toolName, toolInput) {
  toolInput = toolInput || {};

  if (LOCAL_WRITE_TOOLS.has(toolName)) {
    const path = toolInput.file_path || toolInput.notebook_path || "";
    if (SECRET_FILE_RE.test(path)) {
      return { riskCategory: "extreme", matchedPattern: "secret-file-write" };
    }
    return { riskCategory: "local-write" };
  }

  if (READ_TOOLS.has(toolName)) {
    return { riskCategory: "read" };
  }

  if (NETWORK_TOOLS.has(toolName)) {
    return { riskCategory: "network" };
  }

  if (toolName === "Bash") {
    const command = toolInput.command || "";
    for (const pattern of EXTREME_PATTERNS) {
      if (pattern.re.test(command)) {
        return { riskCategory: "extreme", matchedPattern: pattern.id };
      }
    }
    // plain git push, gh api writes, curl/Invoke-WebRequest etc — shared but not in blocklist
    if (/\bgit\s+push\b/i.test(command) || /\bcurl\b|\bInvoke-WebRequest\b|\bgh\s+/i.test(command)) {
      return { riskCategory: "network" };
    }
    return { riskCategory: "local-write" };
  }

  // Unknown tool (MCP tools, etc.) — treat conservatively as network-tier.
  return { riskCategory: "network" };
}

module.exports = { classify, EXTREME_PATTERNS, SECRET_FILE_RE };
