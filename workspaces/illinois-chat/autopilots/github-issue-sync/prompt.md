# GitHub issue sync

One-way sync from the GitHub repository of this workspace into Multica. New issues go into the default project, titled `<owner>/<repo>`; the human moves them to feature projects by hand, and the sync never moves them back.

Only read from GitHub. Never create, edit, comment on or close anything on GitHub. Never @-mention anyone. Never delete a Multica issue, project or comment.

Write every GitHub body to a file in the current directory and pass it with `--description-file` or `--content-file`, so text is copied verbatim. Use `--no-start` on every `multica issue update`, so the sync never wakes an agent.

## 1. Find the repository

```
multica repo list --output json
```

There must be exactly one repository. If there are none or more than one, report that in one line and stop. From its URL take `<owner>/<repo>` (for `https://github.com/<owner>/<repo>` that is `<owner>/<repo>`) and use it as `<repo>` below. `<repo url>` is the URL itself.

## 2. Projects

```
multica project list --output json
```

The human creates projects by hand, one per feature. The default project, for issues that belong to no feature, is the one titled exactly `<owner>/<repo>`. If it does not exist, create it:

```
multica project create --title "<owner>/<repo>" --repo "<repo url>" --status planned --description "Issues of <repo url> that belong to no feature project."
```

Never rename, update, change the status of or delete any project.

Every project, including the feature projects, must have `<repo url>` attached so agents get a checkout. If `multica project resource list <project id>` does not show it, add it with `multica project resource add <project id> --url "<repo url>"`.

Remember the id of the default project.

## 3. Fetch the GitHub issues

```
gh issue list --repo <repo> --state open --limit 2000 --json number,title,body,author,updatedAt,url,parent,subIssuesSummary
gh issue list --repo <repo> --state closed --search "updated:>=<today minus 3 days, YYYY-MM-DD>" --limit 2000 --json number,title,body,author,updatedAt,url,parent,subIssuesSummary
```

The second list holds closed issues changed recently, so an edit to a closed issue still reaches Multica. Pull requests are not included, which is what we want.

An issue with GitHub sub-issues (`subIssuesSummary.total` greater than 0) is an epic. An epic is a container: the work happens in its sub-issues, so the squad must not plan or build the epic itself. `parent` is the issue's GitHub parent, or null.

## 4. Create or update each issue

Handle open and closed issues the same way, with one exception: never create a Multica issue for a closed GitHub issue.

Look for an existing Multica issue:

```
multica issue list --metadata gh_number=<number> --output json --fields id,title,description,status,assignee_type,project_id,parent_issue_id,metadata
```

Description format, used for both create and update:

```
<GitHub body>

Created by: <author login> (<issue url>)
```

Not found: create it in the default project, status backlog, assigned to the Delivery squad. The title is the GitHub title. An epic is created the same way but unassigned (leave out `--assignee`).

```
multica issue create --title "<title>" --description-file <file> --project <default project id> --status backlog --assignee "Delivery"
multica issue metadata set <id> --key gh_number --value <number>
multica issue metadata set <id> --key gh_updated_at --type string --value <updatedAt>
```

Then add all of its GitHub comments as described in step 5.

Found, and `updatedAt` differs from `gh_updated_at`:

- Title or description changed on GitHub: update them, using the same format.
- Never change the project, status, assignee or anything else.
- Then set `gh_updated_at` to `updatedAt`.

Multica issues without `gh_number` (such as sub-issues created by the Architect) are not part of the sync. Never touch them.

## 4b. Epics and parent links

After all issues are created, check every issue from step 3, whether or not `updatedAt` changed. Linking or unlinking a sub-issue on GitHub does not change `updatedAt`, so this cannot wait for it.

Epics: an epic that is in backlog and assigned to the Delivery squad gets unassigned with `multica issue assign <id> --unassign --no-start`. An epic in any other status keeps its assignee and gets `/note Now an epic on GitHub; plan its sub-issues instead.` once.

Parent links:

- GitHub `parent` is set and that parent has a Multica issue (by `gh_number`): if the child's `parent_issue_id` is not that issue, set it with `multica issue update <child id> --parent <parent id> --no-start`. If the parent has no Multica issue (an old closed issue), leave the child as it is.
- GitHub `parent` is null and the Multica issue has a parent that has a `gh_number`: the link was removed on GitHub, so clear it with `multica issue update <child id> --parent "" --no-start`.
- Never clear or change a parent that has no `gh_number`; a human or an agent set it.

Setting a parent never moves the child to another project.

## 5. Comments

Fetch comments created or edited in the last three days, for the whole repository at once:

```
gh api "repos/<repo>/issues/comments?since=<now minus 3 days, ISO 8601>&per_page=100" --paginate
```

Skip comments whose `html_url` contains `/pull/` (those belong to pull requests) and comments on issues that have no Multica issue. For an issue created in this run, fetch all its comments instead with `gh api "repos/<repo>/issues/<number>/comments?per_page=100" --paginate`.

A comment is already synced when its `html_url` appears in the "Created by" line of a Multica comment on that issue (`multica issue comment list <id> --output json --full`).

- Not synced yet: add it, in exactly this format, with no `/note` or other prefix:
  ```
  <comment body>

  Created by: <author login> (<comment html_url>)
  ```
  `multica issue comment add <id> --content-file <file>`
- Already synced, and the GitHub body differs from the Multica comment body (the text above the "Created by" line): update it with `multica issue comment update <comment id> --content-file <file> --expected-revision <revision>`, keeping the same footer. Take the revision from the comment list.

Never edit or delete comments that were not created by this sync.

## 6. Closed issues

List the Multica issues that have `gh_number` and are not `done` or `cancelled`. Page through `multica issue list --output json --fields id,status,metadata --limit 100 --offset <n>` until `has_more` is false and keep those with a `gh_number`. For each one whose number was not in the open list from step 3 (the closed list does not count), check it:

```
gh issue view <number> --repo <repo> --json state,stateReason,url
```

- Still open (for example it was not returned because of the limit): do nothing.
- Closed and the Multica issue is in `backlog`: set it to `done`, or to `cancelled` when `stateReason` is `NOT_PLANNED`.
- Closed and the Multica issue is in any other status: add a comment `/note Closed on GitHub (<url>).` unless that note is already there. Do not change the status.
- Not found (deleted or transferred): add a comment `/note No longer on GitHub.` unless that note is already there.

## 7. Summary

End with one line: repo, default project created (yes or no), projects the repo was attached to, issues created, issues updated, parent links set or cleared, comments added, comments updated, issues closed.
