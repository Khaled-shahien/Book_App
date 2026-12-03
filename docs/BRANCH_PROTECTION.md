# Branch Protection Setup

Optional settings to apply manually on GitHub (they cannot be stored in the repository).

## For `main` branch
Settings -> Branches -> Add rule -> Branch name: main

- [x] Require a pull request before merging
- [ ] Require approvals: 1 (skip for solo development)
- [x] Require status checks to pass before merging
  - Required check: "Format, analyze, test" (workflow `Flutter CI`)
- [x] Require branches to be up to date before merging
- [x] Do not allow bypassing the above settings
