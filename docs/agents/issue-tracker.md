# Issue tracker: GitHub (MCP)

Issues and specs for this repo live as GitHub issues in `audioscavenger/9router-reborn` (this fork), operated through the official GitHub MCP server tools rather than the `gh` CLI.

## Tool surface

- **Create an issue**: `tools.github.issue_write({ method: "create", owner: "audioscavenger", repo: "9router", title: "...", body: "..." })`
- **Read an issue**: `tools.github.issue_read({ method: "read", owner: "audioscavenger", repo: "9router", issue_number: <n> })`
- **List issues**: `tools.github.issue_read({ method: "list", owner: "audioscavenger", repo: "9router", state: "open", labels: [...] })`
- **Make an issue a sub-issue of a parent**: GitHub native sub-issues via `issue_write({ method: "add_dependency", dependency_type: "blocked_by", ... })` for blocking relationships. Parent-child structure without native sub-issues: put `Part of #<parent>` at the top of the child body.
- **Blocking**: GitHub's native issue dependencies. A ticket is unblocked when every blocker is closed.
- **Comment on an issue**: `tools.github.issue_write({ method: "add_comment", owner: "audioscavenger", repo: "9router", issue_number: <n>, body: "..." })`
- **Apply / remove labels**: `tools.github.issue_write({ method: "add_labels" | "replace_labels", ... })`
- **Close**: post the reason comment with `add_comment`, then `tools.github.issue_write({ method: "update", state: "closed", ... })`.

## Pull requests as a triage surface

**PRs as a request surface: no.** External PRs do not run through the triage label queue.

## Conventions

- Infer the repo from `git remote -v`: `origin` → `audioscavenger/9router-reborn`.
- File issues only into `audioscavenger/9router-reborn`. Before creating issues, confirm the target repo with `repos_read` (`owner: "audioscavenger", repo: "9router-reborn"`).
- Close reasons: never close without a reason comment. Close reasons pair with terminal labels:
  - `Reason: completed` → `done`
  - `Reason: not planned` → `wontfix`
  - `Reason: duplicate` → no terminal label (link the canonical issue in the comment)

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue labelled `wayfinder:map`, holding Notes / Decisions-so-far / Fog body.

- **Map**: a single issue labelled `wayfinder:map`.
- **Child ticket**: an issue linked to the map as a GitHub sub-issue (native dependency or `Part of #<map>` line). Labels: `wayfinder:<type>` (`research`/`prototype`/`grilling`/`task`). Once claimed, the ticket is assigned to the driving dev.
- **Blocking**: GitHub native issue dependencies.
- **Frontier query**: list the map's open children, drop any with an open blocker or an assignee; first in map order wins.
- **Claim**: assign the ticket to the driving dev (session's first write).
- **Resolve**: post the answer as a resolution comment, close the issue, then append a context pointer (gist + link) to the map's Decisions-so-far.

## When a skill says "publish to the issue tracker"

Create a GitHub issue in `audioscavenger/9router-reborn`.

## When a skill says "fetch the relevant ticket"

Read it via `issue_read` with `method: "read"`.
