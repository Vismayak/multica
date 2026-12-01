# Multica agent configuration

Skills, agents, squads and autopilots for Multica, kept as code. Prompts live in plain
Markdown so changes show up as readable diffs.

    base/                         template for new workspaces, with {{ws.<key>}} placeholders
    base/variables.json           placeholder defaults
    workspaces/<name>/            full, concrete configuration of one Multica workspace
    workspaces/<name>/workspace.json  Multica workspace (id or slug), runtime match, variables used

Inside `base/` and each `workspaces/<name>/`:

    skills/<name>/SKILL.md        skill content (plus skill.json, files/)
    agents/<name>/instructions.md agent prompt
    agents/<name>/agent.json      runtime provider, model, access, skills
    squads/<name>/instructions.md squad (leader) instructions
    squads/<name>/squad.json      leader and members by agent name
    autopilots/<name>/prompt.md   autopilot prompt
    autopilots/<name>/autopilot.json  mode, agent, project, schedule triggers

Workspaces: `illinois-chat` (the Illinois Chat workspace, formerly `ncsa`).

Requires `multica` (logged in) and `jq`. Run from the repo root. Run a script
without arguments to list the workspace folders. <runtime match> is text only
the VM's runtimes contain, such as its hostname; it can also be stored as
`runtime_match` in `workspace.json`. Leave both out to see the runtime list.

Create a folder for a new workspace from `base/` (values not given come from `base/variables.json`):

    ./new_workspace.sh <name> <workspace id or slug> [pr_assignee=<member>]

Dump a workspace into its folder (overwrites the files there):

    ./dump.sh <name>

Apply a folder to its workspace (creates what is missing, updates the rest):

    ./apply.sh <name> [runtime match]

A workspace folder is a full copy: a change to `base/` does not reach existing
workspaces. Make shared fixes in `base/` and in every workspace that should get them.

After connecting a workspace to the GitHub App, existing PRs are not linked until GitHub sends a new event for them. On the Multica server, replay the latest event per PR (dry run without `--apply`):

    python3 redeliver_pr_events.py <owner/repo> [--days 14] [--apply]

Files in `skills/<name>/files/` are uploaded as the skill's supporting files.

Not stored here: custom environment variables and MCP configs (secrets),
and human squad members (people differ per workspace). Set those in the UI.
New autopilots are created paused so they never run in two workspaces at
once: pause the old one, then activate the new one. Webhook triggers get a new
URL, and their signing secret and event filters must be set in the UI.
Agents, squads and autopilots are matched by name, so renaming one creates a new one.

Layout in Multica: one workspace per GitHub repository (added under Settings → Code, exactly one per workspace). Projects are made by hand, one per feature. The GitHub Issue Sync autopilot finds the repo with `multica repo list`, puts new issues in the default project `<owner>/<repo>` (creating it if missing) and attaches the repo to every project; move issues to feature projects by hand.
