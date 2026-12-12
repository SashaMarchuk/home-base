# Contributing

Thanks for helping. open-home stays small, plain and agent-neutral: markdown, bash and git, no daemon, no database.

- One change, one branch, one pull request.
- Add a release note `release/notes/<branch>.md` (format in [release/notes/README.md](release/notes/README.md)). Do not edit `VERSION` or `CHANGELOG.md`; the release step writes them.
- Run `scripts/tests/run.sh` and `scripts/checks/run` before you open the pull request.
- Keep the base free of personal values, names of people or companies, and anything tied to one tool or one person's setup. A personal preference belongs in a home, or in the base as an optional recommendation (`recommendations.md`).
- A new file in the base needs a line in `base.manifest`.

Questions and ideas: open a pull request with a short description, or start a discussion in it.
