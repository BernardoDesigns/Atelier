# Offer the checks

Read by the host-setup skill once the owner has said yes to the host file (U128). A new project gets none of Atelier's checks by itself, the nightly hunt for shaky tests included, and nothing else says so.

1. Skip this when the repo has a `.github/atelier/` folder: it has the checks, and a refresh has an offer of its own.
2. Ask once, as one question with the host file's pull request or right after it: "Add Atelier's checks to this project? They run on every pull request, and a nightly run hunts for browser tests that fail now and then. It also turns on one GitHub setting, so the night can open a pull request with what it found." In a private repo, add that the nights use up its GitHub minutes. On a no, write nothing and don't ask again in this setup.
3. On a yes, on a branch in the host repo, run `python3 ~/.claude/atelier/templates/ci/install.py`. If it refuses because the repo has a `checks.yml` of its own, run it with `--keep-checks`. If the repo's own CI has the checks and a pull request check already, run it with `--tests-only`. Commit `.github/`, and open the pull request.
4. The setting is `Allow GitHub Actions to create and approve pull requests`. Try it for them: `gh api -X PUT repos/<owner>/<repo>/actions/permissions/workflow -F can_approve_pull_request_reviews=true`, then read it back with a plain `gh api` on the same path. When that is refused, as it is in a cloud session, give the owner the link `https://github.com/<owner>/<repo>/settings/actions` and the name of the box under Workflow permissions. An organization can lock it, and then its owner turns it on.
5. With no Playwright tests yet, say that the night check isn't in. Once `@playwright/test` is a dependency, the refresh offer at the start of a session names it as a missing file.

Say what was done and what is left for the owner, the setting first if it is still off.
