map(select(.merged_at and .merge_commit_sha == $sha and .base.ref == "main")) |
length == 1 and .[0].head.repo.full_name == $repo and .[0].head.ref == "release/next"
