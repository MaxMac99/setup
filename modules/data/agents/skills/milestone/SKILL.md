---
name: milestone
description: Only when the user explicitly asks for the milestone workflow, or the concept workflow hands over: implement an approved concept document (~/concepts/<slug>/concept.md) step by step through subagents, commit each step, review once, open one pull request per repository and get CI green.
hooks:
  Stop:
    - hooks:
        - type: command
          command: bash "$HOME/.claude/skills/milestone/stop-gate.sh"
---

# Milestone workflow

Work off every open step of an approved concept, then ship it. You steer; a
subagent does each step; you check its diff and commit. You stop only for a
question, a CI that stays red, or the user's merge.

**After a compaction, or whenever unsure where you are: read the concept
document first.** It is the state; this conversation is not.

## 1. Orient

1. The concept document is the path you were given, else the one in
   `~/concepts/.active/${CLAUDE_SESSION_ID}`. None: ask which.
2. Register it, so the stop gate can find it:
   `mkdir -p ~/concepts/.active && echo <absolute path> > ~/concepts/.active/${CLAUDE_SESSION_ID}`
3. It must say `Status: approved` or `building`; else stop and say why.
   Set `Status: building`.
4. Read the top layer (Decisions and Out of scope bind every step) and the
   agent layer. Resume at the first open step.
5. Per repository: on the concept's branch, `git status --short` clean. Mismatch: ask.

## 2. The step loop

For each open step, in order:

1. **Delegate** with the `Agent` tool, `model` always set (table below). The
   brief, nothing more:

   ```text
   Step <id> of <concept path>: <title>
   Files: <paths>   Check: <command>   Test: <yes/no and why>   Notes: <…>
   Make the smallest change that makes the check pass. Stay inside Files. No new
   abstractions, options or tests beyond the step. Run the check. Do not commit.
   Never ask the user; if blocked, stop and say what blocks you.
   Reply in at most 20 lines: what changed, the check command and its result.
   ```

2. **Check the diff**: `git diff --stat`, then only the hunks you need.
   Files outside the list, unasked tests or speculative code: send it back
   with the reason, once; then fix it yourself or ask the user.
3. **Commit** per the `conventional-commits` skill, explicit paths, one
   step one commit.
4. **Tick** the step in the document, update `Progress:` and the phase's
   Status, and rename the thread `<title> · <k>/<n>` (`t3_thread_update`).

At the end of a phase, run its repository's step checks once more together.

| Model | For |
| --- | --- |
| `haiku` | finding things, reading logs, mechanical edits (renames, moves, formatting) |
| `sonnet` | a normal step |
| `opus` | a step whose approach is unclear, an architectural change, the third CI attempt |

Never read whole logs or large files in this thread; have a haiku subagent
summarise them.

**The plan is wrong** (step too big, missing dependency, contradicts the
code): fix the agent layer yourself if the top layer's decisions still hold, and
log it under Clarifications. If a decision would change, ask (section 5).

## 3. Before the pull request

1. Run the repository's "Before push" checks from the agent layer.
2. Run the `code-review` skill once: `high` against `origin/<default>...HEAD`.
   Fix only confirmed correctness bugs, in one round, through a subagent.
   Everything else goes to the PR body.
3. **Harvest**: lasting decisions, traps and commands the next person needs go
   where they live - the repository's `CLAUDE.md` (`## Commands`, traps), an
   existing decision log, or a code comment. Short, no plan prose. Commit as
   `docs: …`. Nothing lasting: skip.

## 4. Pull request and CI

Per repository, in the concept's order:

1. `git push -u origin <branch>`, then open the PR per the `pr` skill. Body:
   - `## Progress` - phases and steps, ticked
   - `## Assumptions` - from the agent layer
   - `## Changed tests and CI` - the output of
     `git diff --stat origin/<default>...HEAD -- <test and CI paths>`, or "none"
   - `## Review notes` - unfixed findings
   - `## Not verified` - deploys, host effects, anything no check covers
2. Rename the thread `<title> · CI` and wait for the checks.
3. **Red**: read the failure through a haiku subagent, fix, commit, push.
   Third attempt with `opus`. Still red: section 5.
4. **Green**: if the `coderabbit-round` skill is available, run it once.
   Then set `Status: waiting-merge`, rename `<title> · ✓ green`, call
   `watch_pull_request`, report the PR link in one line and end the turn.
5. **Merged**: the next repository's PR, or with the last one set
   `Status: done`, rename `<title> · ✓ merged`, delete
   `~/concepts/.active/${CLAUDE_SESSION_ID}`.

## 5. Stopping for the user

Only for a decision the top layer does not cover, a missing permission, or CI
red after three attempts. Set `Status: waiting-user`, rename the thread
`<title> · ❓`, ask in the style of the `interview` skill, and end the turn. On
the answer: record it, `Status: building`, continue.

The stop gate blocks ending a turn while `Status: building` and steps are
open. That is the point: do not end a turn with a progress report.

## Rules

- Allowed without asking: commit, push the concept's branch, open and edit its
  PRs, rename this thread, delegate.
- Never: push to the default branch, force-push, rebase a pushed branch, merge,
  enable auto-merge, commit anything under `~/concepts/`, run `nixos-rebuild`
  in any form.
- One test per behaviour, and only where the step says so.
