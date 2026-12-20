# Issue tracker: GitHub

Track issues and specs in GitHub Issues for `SamErde/PSPreworkout`. Use the `gh` CLI for tracker operations.

## Conventions

- **Create an issue**: `gh issue create --title "..." --body "..."`. Use a heredoc for multi-line bodies.
- **Read an issue**: `gh issue view <number> --json number,title,body,labels,comments`.
- **List issues**: Use `gh issue list` with the relevant `--label` and `--state` filters.

  ```sh
  gh issue list --state open --json number,title,body,labels,comments \
    --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'
  ```

- **Make an issue a sub-issue of a parent**: Use `gh issue create --parent <parent> ...` or
  `gh issue edit <parent> --add-sub-issue <child>` with `gh` 2.94+. With older versions, use the API
  with the child's numeric database ID. When sub-issues are unavailable, put `Part of #<parent>`
  at the top of the child issue body.

  ```sh
  gh api --method POST "repos/$owner/$repo/issues/$parent/sub_issues" -F "sub_issue_id=$child_db_id"
  ```

- **Blocking**: Use GitHub's native issue dependencies. Use `gh issue create --blocked-by <n>,<n> ...` or
  `gh issue edit <child> --add-blocked-by <blocker>` with `gh` 2.94+. With older versions, get the
  blocker's numeric database ID and add the dependency via the API. When dependencies are unavailable,
  put `Blocked by: #<n>, #<n>` at the top of the child issue body. A ticket is unblocked once all
  blockers are closed.

  ```sh
  blocker_db_id=$(gh api "repos/$owner/$repo/issues/$blocker" --jq .id)
  gh api --method POST "repos/$owner/$repo/issues/$child/dependencies/blocked_by" -F "issue_id=$blocker_db_id"
  ```

- **Count open blockers**: Run the first command for the count from the REST API. With a `gh` version
  that supports the `blockedBy` field, the second command also filters the results to open blockers.

  ```sh
  gh api "repos/$owner/$repo/issues/$number" --jq .issue_dependencies_summary.blocked_by
  gh issue view "$number" --json blockedBy --jq '[.blockedBy.nodes[] | select(.state == "OPEN")] | length'
  ```

- **Comment on an issue**: `gh issue comment <number> --body "..."`.
- **Apply or remove labels**: Use `gh issue edit <number> --add-label "..."` or `--remove-label "..."`.
- **Close**: Post the explanation with `gh issue comment <number> --body "..."`, then run
  `gh issue close <number>`. The `gh issue close --comment` command skips the comment if the issue is
  already closed.

Check the target with `gh repo view --json nameWithOwner` before opening an issue. In a fork, `gh`
can default to the upstream repository. Confirm with the user if the target differs from the expected
repository.

## Pull requests as a triage surface

**PRs as a request surface: no.**

Set this to `yes` if the repo treats external PRs as feature requests. Then apply the same triage labels
and states to PRs using `gh pr comment`, `gh pr edit --add-label` or `--remove-label`, and `gh pr close`.

- **Read a PR**: Use `gh pr view <number>` for the description, `gh pr view <number> --comments` for
  comments, and `gh pr diff <number>` for the diff.
- **List external PRs**: Filter out PRs from owners, members, and collaborators.

  ```sh
  gh api --paginate 'repos/{owner}/{repo}/pulls?state=open' --jq '
    .[] | select(.author_association | IN("OWNER", "MEMBER", "COLLABORATOR") | not)
    | {number, title, author: .user.login, author_association, labels: [.labels[].name]}'
  ```

GitHub issues and PRs share a number space. Resolve an ambiguous reference with `gh pr view <number>`,
then try `gh issue view <number>` if needed.

## When a skill says "publish to the issue tracker"

Create a GitHub issue.

## When a skill says "fetch the relevant ticket"

Read it with `gh issue view` as described above.

## Wayfinding operations

The `/wayfinder` skill uses one map issue with sub-issues for tickets.

Before the first use, run `gh label list --search 'wayfinder:'`. Create any missing labels with
`gh label create <label>`: `wayfinder:map`, `wayfinder:research`, `wayfinder:prototype`,
`wayfinder:grilling`, and `wayfinder:task`. Use an account with permission to manage labels.

- **Map**: Create an issue with `gh issue create --label wayfinder:map` and include sections for
  Notes, Decisions so far, and Fog.
- **Child ticket**: Link the ticket to the map as a sub-issue. When sub-issues are unavailable, put
  `Part of #<map>` at the top of the ticket and add it to a task list in the map. Label it
  `wayfinder:<type>`, where the type is `research`, `prototype`, `grilling`, or `task`.
- **Blocking**: Use the issue dependencies described above.
- **Frontier query**: Choose the first open, unassigned sub-issue without open blockers, in map order.
  Use the query below when native dependencies are available. If sub-issues exist but native
  dependencies are unavailable, list open, unassigned sub-issues without the native blocker filter.
  If sub-issues are unavailable, read the map's task list and check each ticket's status and assignees.
  In either fallback, read each candidate's `Blocked by` line and skip it if any listed issue is open.

  ```sh
  gh api --paginate "repos/$owner/$repo/issues/$map/sub_issues" --jq '
    .[] | select(.state == "open" and (.assignees | length) == 0)
    | select(.issue_dependencies_summary.blocked_by == 0)
    | "#\(.number) \(.title)"'
  ```

- **Claim**: Assign the ticket to yourself with `gh issue edit <n> --add-assignee @me` before working on it.
- **Resolve**: Comment with the answer and close the ticket. Add a brief summary and link under
  `## Decisions so far` in the map.
