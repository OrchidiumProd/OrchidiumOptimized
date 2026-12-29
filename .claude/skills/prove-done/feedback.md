# Reporting friction with O2

End the report with an "O2 feedback" section: one dated line per problem, what happened and the
change you suggest. Never write these lines to a file of the project.

Then offer to open them as an issue on the O2 repo, and do it only if the user says yes, each
time. The O2 repo is public: the issue must name nothing of the project (no names, paths, code or
data), only the O2 file at fault and what went wrong. To open it:
`gh api repos/OrchidiumProd/OrchidiumOptimized/issues -f title="O2 feedback: <summary>" -f body="<lines>" -f "labels[]=o2-feedback"`.
If `gh` can't reach that repo (a Projects thread only reaches its own repos), give the user a
prefilled link instead:
`https://github.com/OrchidiumProd/OrchidiumOptimized/issues/new?template=o2-feedback.yml`
followed by URL-encoded `&title=O2 feedback: <summary>&feedback=<lines>`.
