#!/bin/bash
# Global pre-push hook to prevent dangerous operations
protected_branches="master main"
current_branch=$(git symbolic-ref HEAD | sed -e 's,.*/\(.*\),\1,')

# Check for protected branch push
for branch in $protected_branches; do
  if [[ "$current_branch" == "$branch" ]]; then
    echo "🚫 ERROR: Direct push to protected branch '$branch' is forbidden!"
    echo "🔀 Please create a feature branch and use a pull request."
    exit 1
  fi
done