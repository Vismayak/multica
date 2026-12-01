# Daily mutation testing run

Run the Monkey on the whole repository of this workspace with 20 mutants. Pick a new random seed and do not limit the scope to any paths.

This issue is created without a project. Before you start, move it to the default project, titled exactly `<owner>/<repo>` (the repository from `multica repo list --output json`), with `multica issue update <this issue key> --project <project id> --no-start`, so it and every finding you file land there. If that project does not exist yet, create it with `multica project create --title "<owner>/<repo>" --repo "<repo url>" --status planned`. Do not create a GitHub issue for this run or its findings.
