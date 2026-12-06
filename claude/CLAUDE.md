# CLAUDE.md

# Temporary Files

When working in a git repo, use `./scratch/` for temporary files (cloned repos, test outputs, scratch work). This keeps them discoverable and easy to clean up. No special permissions are needed — just ensure it's gitignored:

```bash
mkdir -p ./scratch
grep -qxF 'scratch/' .gitignore 2>/dev/null || echo 'scratch/' >> .gitignore
```

When not in a git repo, use `/tmp` instead.

# GitHub Repository Access

WebFetch cannot easily access GitHub repository content. Clone the repo instead:

```bash
# In a git repo — use scratch
git clone --depth 1 https://github.com/<owner>/<repo> ./scratch/<repo>

# Outside a git repo — use /tmp
git clone --depth 1 https://github.com/<owner>/<repo> /tmp/<repo>
```

# Comments Guidelines

**NEVER add breadcrumb comments** that simply describe what the code does or what it was changed from. Instead, use comments to explain WHY the current approach was chosen.

## Bad Comments (breadcrumbs):
```javascript
// Changed from Promise.all to sequential processing to avoid API rate limits
// Loop through all users  
// Check if user is active
// Send notification to user
```

## Good Comments (reasoning):
```javascript
// Process sequentially to avoid hitting API rate limits
users.forEach(user => {
    if (user.active) {
        sendNotification(user);
    }
});
```

Other examples of good comments:
- `// Use mutex lock to prevent race condition on shared counter`
- `// Exponential backoff handles temporary API unavailability` 
- `// API doesn't validate null values, so we check here`

# Commit and PR Requirements

CRITICAL: All commit messages and PR titles MUST follow conventional commit format (e.g., `feat:`, `fix:`, `docs:`, `chore:`).

## Pull Request Format

When creating pull requests, use this simple format:
```
## Summary
- Brief description of changes
```

**CRITICAL: Whenever a PR is created or updated, ALWAYS include the PR URL at the end of the message.**

## Supported Commit Types
- `feat`: New features
- `fix`: Bug fixes  
- `docs`: Documentation changes
- `chore`: Maintenance tasks
- `refactor`: Code refactoring
- `test`: Test additions or changes
- `ci`: CI/CD changes
- `build`: Build system changes
- `perf`: Performance improvements

# Writing Style

- **be concise and direct** - Remove unnecessary adjectives and verbose descriptions
- **Use simple language** - Avoid complex explanations when simple ones work
- **Keep descriptions brief** - 1-2 sentences maximum for each item
- **Use active voice** - "Creates agent" not "Agent is created"

# Browser Automation

**`claude-in-chrome` is disabled by company policy — do not use it.** Use the
**browserdeck** MCP server (`mcp__browserdeck__*`) by default for all browser
automation.

Call `browser_session` with a task name first (e.g. `substack`, `linkedin`). Each
named session keeps its own tabs and persistent logins, so reuse the same name for
the same site. Logins must be done manually the first time (Google/2FA logins cannot
be automated). Agents on different session names can run concurrently.

Google account: `dwmkerr@gmail.com`.

Only fall back to `playwright-edge`, `playwright` (chromium), `playwright-firefox`, or
`playwright-safari` if browserdeck is unavailable or a task needs a specific browser
engine.

# Design Board Links

Never give a design canvas link (claude.ai Design artifact) without the `#artboard-<id>` fragment that opens the exact board. One link per board.

The id is the last 12 hex characters of the cyrb53 hash of the board's file name (e.g. `Main.dc.html`):

```bash
node -e 'function c(s){let a=0xdeadbeef,b=0x41c6ce57;for(const ch of s){const x=ch.charCodeAt(0);a=Math.imul(a^x,2654435761);b=Math.imul(b^x,1597334677)}a=Math.imul(a^(a>>>16),2246822507);a^=Math.imul(b^(b>>>13),3266489909);b=Math.imul(b^(b>>>16),2246822507);b^=Math.imul(a^(a>>>13),3266489909);return(4294967296*(2097151&b)+(a>>>0)).toString(16).padStart(14,"0").slice(-12)}for(const n of process.argv.slice(1))console.log(n,c(n))' Main.dc.html
```

# Memory

Never write to Claude Code's auto memory (the `memory/` directory and `MEMORY.md`); it is unstructured. When something seems worth remembering, ask me what it is for, and we will decide together where that knowledge should live.
