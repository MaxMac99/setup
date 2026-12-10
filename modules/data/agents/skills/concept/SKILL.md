---
name: concept
description: Only when the user explicitly asks for the concept workflow: turn an idea, or a loose list of points, into a local concept document (~/concepts/<slug>/concept.md, never committed) through sorting and an interview, and after one approval write its steps and hand over to the milestone workflow, which implements it milestone by milestone or all at once.
---

# Concept workflow

Turn the user's message into one document that serves two readers: the user,
who reads the top layer in a minute, and the agent, who works off the bottom
layer without asking. The user approves once; everything after that runs in
this thread.

**Too small?** An idea that fits about three steps in one area with no open
decision needs no concept. Say so in one line, with the steps, and offer to do
it directly. Continue only if the user still wants the concept.

Three levels below the concept, never a fourth:

| Level | Is | Size |
| --- | --- | --- |
| Phase | a group of milestones with one theme | what the user plans a day around |
| Milestone | one checkable outcome that leaves everything working | one short run, 10-60 min |
| Step | one commit with one check | one subagent call |

## 1. Start or resume

The document is `~/concepts/<slug>/concept.md`, slug lowercase and hyphenated.
It lives outside every repository and is **never committed**. If it exists,
read it and continue where its `Status:` says.

Otherwise write the skeleton right away, so every answer has a home:

```markdown
- Status: draft
- Progress: —
- Until: —
- Repos: <owner/name>, …
- Mode: —

# <title>

## Summary

## Out of scope

## Design

## Phases

---

## Agent

### Decisions

### Clarifications
```

The header is a list so each field renders on its own line; the stop gate
reads it. Everything above `## Agent` is the **top layer**: at most about one
screen, bullets, no checkboxes, plain language. It shows what the concept
does, not why: the user knows their decisions. Everything below is the
**agent layer**.

## 2. Overview, then sort

Ask about the whole first, at most three questions, one at a time per the
`interview` skill, and only what the message does not already say:

- What should be different when it is done?
- What matters most, what can wait?
- What is certainly not part of it?

Record the answers in Summary and Out of scope. A single idea skips the
sorting below.

A message with several loose points - improvements, bugs, wishes - is then
sorted against these answers. Read just enough of the code to place each
point, then propose, in one message:

- the points merged where they are the same thing,
- grouped into phases and milestones in the order of the user's priorities,
  each with the points it covers,
- points that do not serve the goal, or belong elsewhere, listed as
  **separate**, with a suggestion: own concept, or do it directly.

Ask "Does the grouping fit?" and continue only on yes.

## 3. Interview and explore

Explore first, in parallel, each subagent with an explicit `model`: `Explore`
(haiku) for where things are, `codebase-pattern-finder` (sonnet) for existing
patterns, `analyst-architecture` (sonnet) for decisions and risks. Load the
`architecture` skill when the design moves boundaries.

Then load the `interview` skill and follow it, theme by theme in the order of
the grouping. Record into this document: each answer becomes a numbered entry
under `### Decisions`, or a bullet under Out of scope, plus a line under
`### Clarifications` (`#### Session <date>`). The decisions you take yourself
go under `### Decisions` too, marked `(default)`, once the user has seen them.

## 4. Write the top layer

`example.md` next to this file is a finished concept in this format; read it
before writing the top layer.

- **Summary**: three to five bullets - what is different when it is done, and
  which repositories it touches.
- **Design**: mermaid diagrams - as many as help, each answering one question
  (what changes, how something flows, which states exist), each with a bold
  one-line caption above, at most ~15 nodes, and one to three bullets below
  that explain it or say what it does not show at once (a threshold, a
  reason, a trap). Load the `diagram` skill for the type. Colour structure
  diagrams green new, orange changed, grey unchanged, and name the colours in
  the first bullet:

  ```text
  classDef new fill:#d3f9d8,stroke:#2b8a3e,color:#1b4332
  classDef changed fill:#ffe8cc,stroke:#e8590c,color:#5c2b00
  classDef same fill:#f1f3f5,stroke:#adb5bd,color:#495057
  ```

- **Phases**: start with the legend line
  `✅ fertig · 🔨 läuft · ⏳ wartet auf dich · ⬜ offen` (in the document's
  language). Per phase a `### <emoji> Phase <p>: <theme>` heading with one or
  two bullets on what it achieves. Under it each milestone is its own
  blockquote, so it reads as nested in the phase:

  ```markdown
  > ⏳ **M2.2 <outcome>** · <repo>
  > - <what changes>
  > - 👉 Du: <what the user must do>
  ```

  One to three bullets per milestone; a blank line between milestones.
- **Emojis** only where they carry a status or a kind, never as decoration.
  The header fields stay plain text: the stop gate reads them.
- **Pull requests**: one per repository for the whole concept. Name a second PR
  in the same repository only when an order is forced across a merge or deploy
  (migration before code, library release before consumer), and record why
  under `### Decisions`. Several repositories: name their order there.

## 5. Approve

Open questions must be resolved or recorded under Out of scope. Show the top
layer and ask, in one message, for approval and the mode:

| Mode | When | What happens |
| --- | --- | --- |
| **Here** | one repository | this thread moves into a worktree and builds |
| **Project** | several repositories | a T3 project with the repositories as tracked folders, one new thread builds |

On approval set `Status: approved` and `Mode:`.

## 6. Write the agent layer

Still on the current model, with the whole interview in context. Prepare in
enough detail that an evening run needs nobody. Write below `## Agent`,
between `### Decisions` and `### Clarifications`:

```markdown
### Checks

| Repo | Step (targeted, ≤ ~2 min) | Before push | CI only |
| --- | --- | --- | --- |

### Phase 1: <theme>

#### M1.1 <outcome>

- Depends on: — | M<p>.<m>

- [ ] **1.1.1 <imperative title>**
  - Files: <paths>
  - Check: `<command>`
  - Test: no - <why the check suffices> | yes - <bugfix | new logic | contract>, write it first, it must fail
  - Needs user: <exactly what the user runs or decides, and what to paste back>   (omit if none)
  - Notes: <only what the code does not tell; omit otherwise>

### Assumptions
```

- **Step ids** are `<phase>.<milestone>.<step>` and every step line starts with
  `- [ ] **<id> `: the stop gate counts them by id.
- **Checks are derived, never assumed**: read `## Commands` in the
  repository's `CLAUDE.md`, its CI workflows and build files (`flake.nix`,
  `Cargo.toml`, `package.json`, `pom.xml`, …). A step check is targeted to the
  module, class or file and runs in about two minutes; the full suite is CI's.
- **Needs user** marks a step only the user can do: sudo, a rebuild or deploy,
  a manual test, a credential, a decision not yet recorded. Put it in its
  own step, so the rest of the milestone stays automatable. Never use it for
  something a subagent could find out.
- **Each step** is one commit, verifiable by its check, and leaves the
  repository working. Files is the limit of the change. Steps in a milestone
  run in order; `Depends on` names milestones that must be done first.
- **Tests** only for a bugfix (regression test first), new logic with
  branches or computation, or a public contract (API, CLI, parser, data
  format). One test per behaviour; extend existing test files.
- **Self-contained**: a subagent gets the step and nothing else, so a step
  that depends on an interview answer carries it in Notes.
- **Assumptions**: every gap you filled yourself, and everything only a host
  or deploy can verify.

Set `Progress: 0/<n> · next: 1.1.1 <title>`.

## 7. Hand over

- **Here**: `t3_worktree_handoff` this thread into a worktree of the
  repository on a new branch `<type>/<slug>` from `origin/<default-branch>`
  (only possible once per thread). Then switch this thread to Sonnet with
  `t3_thread_configure` (same provider instance; exact ids from
  `orchestrator_capabilities`).
- **Project**: `t3_project_create` with `workspaceRoot` `~/concepts/<slug>`
  and every repository as a tracked folder, then `t3_thread_launch` in it with
  `workspaceStrategy: {type: "worktree", branch: "<type>/<slug>", baseRef:
  "origin/<default-branch>", startFromOrigin: true}` and a Sonnet
  `modelSelection`, without a message. Report the thread link.

Without the T3 tools: create the worktree with `wt new <repo> <branch>` and
say which model to switch to.

Then stop and tell the user how to run it, in that thread:

```text
/milestone <slug> M1.1      one milestone, then pause
/milestone <slug> phase 1   one phase, then pause
/milestone <slug> all       everything that needs nobody, e.g. after hours
```

## Rules

- Never commit the concept document or anything under `~/concepts/`.
- The document is the source of truth: save after every answer.
- A later change of goals or phases comes back through this workflow.
- Write in the user's language unless the repository's docs use another.
