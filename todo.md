# TODO

- [ ] Merge PR #63 (Steps, v0.8.0). The delete-me tests need it.
- [ ] Run the delete-me test issues on GitHub (label `testing`). See `tests/README.md` ("delete-me repo").
  - #3: AFTER on a branch, report in a file. No GitHub needed.
  - #4, then #5, then #6: one chain on one ticket.
  - #7: fallbacks.
  - #64 to #66: the planted bugs (export, recent, XSS).
- [ ] #8 to #11: Azure DevOps. They need an Azure DevOps login and org.

Test rule: a run checks the pass rules. Fix a step only when it changes a result or makes a pass rule fail.
