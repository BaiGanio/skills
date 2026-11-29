# TODO

- [ ] Merge PR #63 (Steps, v0.8.0). The delete-me flows need it.
- [ ] Run the delete-me flows. Each one has a tracking issue (label `testing`):
  - #4, then #5, then #6: delete-me #1 (tags).
  - #3: delete-me #5 (ask before delete), report in a file.
  - #7: delete-me #6 (404 text), fallbacks.
  - #64, #65, #66: delete-me #2, #3, #4 (the planted bugs).
- [ ] #8 to #11: Azure DevOps. They need an Azure DevOps login and org.

Test rule: a run checks the pass rules. Fix a step only when it changes a result or makes a pass rule fail.
