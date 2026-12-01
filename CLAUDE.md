# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

@AGENTS.md

## What this repo is

Multica squad configuration kept as code: agent prompts, squad rules, autopilot prompts and skills for a coding-agent squad running on a Multica workspace. There is no application, build or test suite. The "code" is Markdown prompts plus small JSON settings files, synced to a live workspace by shell scripts. `AGENTS.md` (imported above) is the authoritative description of the workflow and its pitfalls; read it before changing any prompt.

## Commands

Requires `multica` (logged in) and `jq`. Run from the repo root. `<name>` is a folder under `workspaces/`; each script lists them when run without arguments.

```bash
./new_workspace.sh <name> <workspace id or slug> [key=value ...]   # copy base/ to workspaces/<name>/, filling {{ws.<key>}} placeholders
./dump.sh <name>                   # overwrite workspaces/<name>/ with what is in its workspace
./apply.sh <name> [runtime match]  # create what is missing, update the rest
python3 redeliver_pr_events.py <owner/repo> [--days 14] [--apply]   # on the Multica server only; dry run without --apply
```

`<runtime match>` is text only the VM's runtimes contain (e.g. its hostname), or `runtime_match` in `workspace.json`; `apply.sh` checks every agent resolves to exactly one runtime before changing anything.

No tests exist. Quick local sanity checks after editing:

```bash
bash -n apply.sh dump.sh new_workspace.sh && find base workspaces -name '*.json' -exec jq empty {} \;
```

## Workspaces and the base template

- `base/` is the template for new workspaces. It must stay workspace-neutral: workspace-specific values are `{{ws.<key>}}` placeholders with defaults in `base/variables.json` (Multica's own `{{date}}` in autopilot titles is not one of ours). A new placeholder needs a default there, or `new_workspace.sh` refuses to run.
- `workspaces/<name>/` is a full, concrete copy for one Multica workspace; `workspace.json` names that workspace. `apply.sh` and `dump.sh` only ever touch one workspace folder, never `base/`.
- Copies do not follow `base/`. A shared fix goes in `base/` and in each workspace that should get it; check with `diff -r base workspaces/<name>`.

## Layout and how it maps to Multica

These paths are relative to `base/` or `workspaces/<name>/`.

- `agents/<slug>/instructions.md` is the agent's prompt; `agent.json` holds `name`, `provider` (`claude` or `opencode`), `model`, `skills` (by skill name) and settings. The runtime is resolved at apply time from `provider` + runtime match, so files stay portable across VMs.
- `squads/<slug>/instructions.md` is the squad leader's routing rules; `squad.json` names the leader and members by agent name. Human members are recorded but must be added by hand.
- `autopilots/<slug>/prompt.md` is the autopilot prompt; `autopilot.json` holds mode, agent, schedule triggers (cron with `TZ=` prefix). Webhook URLs/secrets are not exported.
- `skills/<slug>/SKILL.md` plus `skill.json`; anything under `files/` is uploaded as the skill's supporting files.
- Everything is matched by **name** (the `name`/`title` inside the JSON, not the directory slug). Directory slugs are derived from names by `dump.sh`.

Two squads share most agents:
- **Delivery** (leader `Lead`): Planner → Plan Checker → human → Architect (sub-issues) → Builder (stacked PRs) → Reviewer A + B → Senior Reviewer.
- **Implement** (leader `Implement Lead`): single-PR flow reusing Planner, Builder, both Reviewers and Senior Reviewer; each of their prompts has an "Implement issues" section.

Autopilots: GitHub Issue Sync (Lead, every 4h), PR Comment (Lead, every 15 min), Daily Monkey (Monkey, 01:00 Chicago).

## Editing prompts

- Hand-off lines are a protocol between agents and the leaders. When an agent prompt's hand-off line changes, update `squads/delivery/instructions.md` and `squads/implement/instructions.md` in the same change (see Pitfalls in `AGENTS.md`).
- Rules that appear in several places (default project title `<owner>/<repo>`, sync behaviour, CI/conflict reporting, mention format) must be changed everywhere they appear; grep across `agents/`, `squads/` and `autopilots/` before editing one.
- Keep autopilots repo-agnostic (`project: null`).
- If prompts may have been edited in the Multica UI, dump before editing here, or `apply.sh` will overwrite those UI edits.
