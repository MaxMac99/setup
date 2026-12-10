---
name: concept
description: Only when the user explicitly asks for the concept workflow: turn an idea into a local concept document (~/concepts/<slug>/concept.md, never committed) through an interview, and after one approval write its steps and hand over to the milestone workflow, which implements it as one pull request per repository.
---

# Concept workflow

Turn the idea in the user's message into one document that serves two readers:
the user, who reads the top layer in a minute, and the agent, who works off the
bottom layer without asking. The user approves once; everything after that runs
in this thread.

**Too small?** An idea that fits about three steps in one area with no open
decision needs no concept. Say so in one line, with the steps, and offer to do
it directly. Continue only if the user still wants the concept.

## 1. Start or resume

The document is `~/concepts/<slug>/concept.md`, slug lowercase and hyphenated.
It lives outside every repository and is **never committed**. If it exists,
read it and continue where its `Status:` says.

Otherwise write the skeleton right away, so every answer has a home:

```markdown
Status: draft
Progress: —
Repos: <owner/name>, …
Mode: —

# <title>

<two or three sentences: the problem, for whom, what done looks like>

## Decisions

## Out of scope

## Design

## Phases

| # | Outcome | Repo | Status |
| --- | --- | --- | --- |

## Clarifications

---

## Agent
```

Everything above `## Agent` is the **top layer**: at most about one screen, no
checkboxes, plain language. Everything below is the **agent layer**.

## 2. Interview and explore

Load the `interview` skill and follow it, recording into this document: each
answer becomes a numbered entry under Decisions or Out of scope, plus a line
under Clarifications (`### Session <date>`). First round: intent only. Then
explore what the idea touches - in parallel, each subagent with an explicit
`model`: `Explore` (haiku) for where things are, `codebase-pattern-finder`
(sonnet) for existing patterns, `analyst-architecture` (sonnet) for decisions
and risks. Load the `architecture` skill when the design moves boundaries. Up to
two more rounds, grounded in what was found; stop as soon as your confidence is
high.

## 3. Write the top layer

- **Design**: one mermaid diagram (at most ~15 nodes) of what changes, plus at
  most five bullets. Only what the user needs to judge the approach.
- **Phases**: each phase delivers one checkable outcome and leaves everything
  working. Phases are not pull requests.
- **Pull requests**: one per repository for the whole concept. Name a second PR
  in the same repository only when an order is forced across a merge or deploy
  (migration before code, library release before consumer), and say why under
  Decisions. Several repositories: name their order.

## 4. Approve

Open questions must be resolved or recorded under Out of scope. Show the top
layer and ask, in one message, for approval and the mode:

| Mode | When | What happens |
| --- | --- | --- |
| **Here** | one repository | this thread moves into a worktree and builds |
| **Project** | several repositories | a T3 project with the repositories as tracked folders, one new thread builds |

On approval set `Status: approved` and `Mode:`.

## 5. Write the agent layer

Still on the current model, with the whole interview in context. Write below
`## Agent`:

```markdown
### Checks

| Repo | Step (targeted, ≤ ~2 min) | Before push | CI only |
| --- | --- | --- | --- |

### Phase 1: <outcome>

- [ ] **1.1 <imperative title>**
  - Files: <paths>
  - Check: `<command>`
  - Test: no - <why the check suffices> | yes - <bugfix | new logic | contract>, write it first, it must fail
  - Notes: <only what the code does not tell; omit otherwise>

### Assumptions
```

- **Checks are derived, never assumed**: read `## Commands` in the
  repository's `CLAUDE.md`, its CI workflows and build files (`flake.nix`,
  `Cargo.toml`, `package.json`, `pom.xml`, …). A step check is targeted to the
  module, class or file and runs in about two minutes; the full suite is CI's.
  Deploys and anything only verifiable on a host are never a check - they go
  under Assumptions as "not verified".
- **Each step** is one commit, verifiable by its check, and leaves the
  repository working. Files is the limit of the change.
- **Tests** only for a bugfix (regression test first), new logic with
  branches or computation, or a public contract (API, CLI, parser, data
  format). One test per behaviour; extend existing test files. Configuration,
  wiring, renames and Nix modules are covered by their check.
- **Self-contained**: a subagent gets the step and nothing else, so a step
  that depends on an interview answer carries it in Notes.
- **Assumptions**: every gap the interview left that you filled yourself.

Set `Progress: 0/<n> · next: 1.1 <title>`.

## 6. Hand over

- **Here**: `t3_worktree_handoff` this thread into a worktree of the
  repository on a new branch `<type>/<slug>` from `origin/<default-branch>`
  (only possible once per thread). Then switch this thread to Sonnet with
  `t3_thread_configure` (same provider instance; exact ids from
  `orchestrator_capabilities`), and load the `milestone` skill with the
  document's absolute path.
- **Project**: `t3_project_create` with `workspaceRoot` `~/concepts/<slug>`
  and every repository as a tracked folder, then `t3_thread_launch` in it with
  `workspaceStrategy: {type: "worktree", branch: "<type>/<slug>", baseRef:
  "origin/<default-branch>", startFromOrigin: true}`, a Sonnet
  `modelSelection`, and the message `Run the milestone workflow for
  <absolute path of concept.md>.` Report the thread link and stop.

Without the T3 tools: create the worktree with `wt new <repo> <branch>`, say
which model to switch to, and stop.

## Rules

- Never commit the concept document or anything under `~/concepts/`.
- The document is the source of truth: save after every answer.
- A later change of goals or phases comes back through this workflow.
- Write in the user's language unless the repository's docs use another.
