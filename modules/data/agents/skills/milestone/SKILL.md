---
name: milestone
description: Only when the user explicitly asks for the milestone workflow: implement an approved concept document (~/concepts/<slug>/concept.md) through subagents - one milestone (M1.2), one phase (phase 1) or everything that needs nobody (all) - committing each step, then review once and open one pull request per repository when the concept is done.
hooks:
  Stop:
    - hooks:
        - type: command
          command: bash "$HOME/.claude/skills/milestone/stop-gate.sh"
---

# Milestone workflow

Work off the open steps of an approved concept within the scope the user named,
then pause, or ship when nothing is left. You steer; a subagent does each step;
you check its diff and commit.

**After a compaction, or whenever unsure where you are: read the concept
document first.** It is the state; this conversation is not.

## 1. Orient

1. Arguments: `<slug or path> [M<p>.<m> | phase <p> | all]`, scope `all` when
   omitted. The document is `~/concepts/<slug>/concept.md`, else the one in
   `~/concepts/.active/${CLAUDE_SESSION_ID}`. None: ask which.
2. Register it, so the stop gate can find it:
   `mkdir -p ~/concepts/.active && echo <absolute path> > ~/concepts/.active/${CLAUDE_SESSION_ID}`
3. It must say `Status: approved`, `paused` or `building`; else stop and say
   why. Write the scope as `Until: M1.2 | phase 1 | all` and set
   `Status: building`.
4. Read Out of scope and `### Decisions` (both bind every step) and the
   agent layer. Per repository: on the concept's branch, `git status --short`
   clean. Mismatch: ask.
5. Say in one line what this run covers. With `all`, also list the steps it
   will skip because they need the user (section 3).

## 2. The step loop

Work the steps in scope in order: `[ ]` and `[~]` are open, `[x]` is done. A
milestone whose `Depends on` is not done is skipped like a `Needs user` step.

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
4. **Tick** the step `[x]`, update `Progress:` and the status emoji of the
   milestone and its phase under Phases (✅ done, 🔨 in progress, ⏳ waiting
   on the user, ⬜ open), rename the thread `<title> · <k>/<n>`
   (`t3_thread_update`).
5. **After each milestone**: run its step checks once more together, push the
   branch, then **sharpen** the next milestone's steps with what you learned
   (files, checks, notes). Change the top layer only through the user. After
   the first milestone in a repository, open its PR as a **draft** per the
   `pr` skill (CI often runs only on pull requests), with `## Progress` first
   in the body; later pushes update it.

| Model | For |
| --- | --- |
| `haiku` | finding things, reading logs, mechanical edits (renames, moves, formatting) |
| `sonnet` | a normal step |
| `opus` | a step whose approach is unclear, an architectural change, the third CI attempt |

Never read whole logs or large files in this thread; have a haiku subagent
summarise them.

**The plan is wrong** (step too big, missing dependency, contradicts the
code): fix the agent layer yourself if `### Decisions` still hold, and
log it under `### Clarifications`. If a decision would change, ask (section 6).

## 3. Steps that need the user

- **Scope is a milestone or a phase**: the user is around. Ask exactly what
  the step's `Needs user` says, set `Status: waiting-user`, end the turn, and
  continue on the answer.
- **Scope is `all`**: nobody is around. Mark the step `[~]`, and every later
  step of its milestone and every milestone depending on it, then go on with
  the next independent milestone.

## 4. End of the scope

When no `[ ]` step is left in scope:

- **`[ ]` steps remain outside the scope** (a milestone or phase run): push,
  set `Status: paused`, rename `<title> · ⏸ <k>/<n>`, and report in at most
  five lines: what was done, CI state of the push, what comes next and which
  of it needs the user.
- **No `[ ]` step is left anywhere**: ship it (section 5), listing `[~]` steps
  in the PR body under `## Waiting on the user`. With `[~]` steps left, the
  final report names each with its `Needs user`, and the thread is renamed
  `<title> · ⏸ <n> waiting` after CI is green.

## 5. Ship

1. Run the repository's "Before push" checks from the agent layer.
2. Run the `code-review` skill once: `high` against `origin/<default>...HEAD`.
   Fix only confirmed correctness bugs, in one round, through a subagent.
   Everything else goes to the PR body.
3. **Harvest**: lasting decisions, traps and commands the next person needs go
   where they live - the repository's `CLAUDE.md` (`## Commands`, traps), an
   existing decision log, or a code comment. Short, no plan prose. Commit as
   `docs: …`. Nothing lasting: skip.
4. Per repository, in the concept's order: `git push -u origin <branch>`, then
   rewrite the draft PR's body (or open the PR, if there is none) and mark it
   ready. Body: `## Progress` (milestones and steps,
   ticked), `## Waiting on the user`, `## Assumptions`, `## Changed tests and
   CI` (`git diff --stat origin/<default>...HEAD -- <test and CI paths>`, or
   "none"), `## Review notes`, `## Not verified`.
5. Rename `<title> · CI` and wait for the checks. **Red**: read the failure
   through a haiku subagent, fix, commit, push; the third attempt with
   `opus`; still red: section 6. **Green**: set `Status: waiting-merge`,
   rename `<title> · ✓ green`, call `watch_pull_request`, report the link and
   end the turn.
6. **Merged**: the next repository's PR, or with the last one set
   `Status: done`, rename `<title> · ✓ merged`, delete
   `~/concepts/.active/${CLAUDE_SESSION_ID}`.

## 6. Stopping for the user

Only for a decision `### Decisions` does not cover, a missing permission, or CI
red after three attempts. Set `Status: waiting-user`, rename the thread
`<title> · ❓`, ask in the style of the `interview` skill, and end the turn. On
the answer: record it, `Status: building`, continue.

The stop gate blocks ending a turn while `Status: building` and steps in scope
are open. That is the point: do not end a turn with a progress report.

## Rules

- Allowed without asking: commit, push the concept's branch, open its PRs as
  drafts, edit them and mark them ready, rename this thread, delegate.
- Never: push to the default branch, force-push, rebase a pushed branch, merge,
  enable auto-merge, commit anything under `~/concepts/`, run `nixos-rebuild`
  in any form.
- One test per behaviour, and only where the step says so.
