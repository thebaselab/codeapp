## Workflow actions

The actions these workflows use are locked in `actions.lock`, GitHub's [workflow dependency lockfile](https://docs.github.com/en/actions/concepts/security/workflow-dependency-lockfiles). After adding or changing a `uses:` line, regenerate it at the repository root and commit it with the change:

```sh
gh extension install github/gh-actions-lock   # once
gh actions-lock
```
