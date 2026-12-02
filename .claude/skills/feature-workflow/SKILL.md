---
name: feature-workflow
description: The required pipeline for every Crack A Geode feature or issue - grill the user, split into ~150k-token slices, implement on feature branches with subagents, review, then merge into dev. Use whenever the user starts a new feature, bug or issue.
---

# Feature workflow

**Main Claude is the manager.** It grills the user, writes the split, and delegates every slice to agents. It does
not write feature code itself. Every slice gets its own `implementer` agent and its own `reviewer` agent; one
`merger` agent merges all approved slices into `dev` at the end. The manager relays review findings, tracks
status in `docs/ROADMAP.md`, and reports to the user. Dependent slices run in order; a later slice branches off
the earlier slice's approved branch so it can build on that code before the final merge.

## 1. Grill
Before any code, interrogate the user about the feature: behavior, edge cases, numbers, UI, how it interacts with
existing systems, what "done" looks like. Check `docs/GAME_DESIGN.md` first and don't re-ask settled decisions.
Ask in rounds; stop when every acceptance criterion is concrete. Record new decisions in `docs/GAME_DESIGN.md`.

## 2. Split
Break the feature into slices of roughly 150k tokens of agent work each. Each slice gets:
- A branch name `feature/<kebab-name>` (off `dev`; sub-slices may be `feature/<name>-<part>`)
- Goal, files/areas it owns, acceptance criteria, dependencies on other slices
- Whether it needs Studio MCP (map/workspace) or Blender MCP (assets)
Present the split to the user for approval before spawning agents. Slices touching the same files or the place
file's Workspace must run sequentially, not in parallel.

## 3. Implement
Spawn one `implementer` agent per slice (worktree isolation for code-only slices). Pass it the slice spec and the
docs to read. It commits on its feature branch.

## 4. Review
When an implementer finishes, spawn a `reviewer` agent on that branch. If it requests changes, send them back to
the implementer (SendMessage) and re-review. Only approved slices proceed.

## 5. Merge
When all slices of the feature are approved, spawn the `merger` agent to merge each branch into `dev`, resolve
conflicts, and verify the build. `dev` → `main` only when the user approves a milestone.

## 6. Report
Tell the user what shipped, what was built in Studio (not visible in git), and any follow-ups.
