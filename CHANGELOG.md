# Changelog

## 2026-03-01

### Fix bubblewrap (bwrap) sandbox compatibility with skills directory

**Problem:** Claude Code's native sandbox uses bubblewrap (`bwrap`) on Linux. bwrap cannot
handle symlinks that point to directories — it attempts to recreate the symlink target as a
regular file, but if the target already exists as a directory in the sandbox tree, bwrap fails
with: `bwrap: Can't create file at /home/.../dx-claude/.claude/skills: Is a directory`.

This caused all sandboxed Bash commands to fail, requiring `dangerouslyDisableSandbox: true`
as a workaround.

**Root cause:** The previous layout had `.claude/skills` as a symlink pointing to the
top-level `skills/` directory (the physical location). bwrap tried to recreate `.claude/skills`
as a file in the sandbox, conflicting with the actual directory.

**Fix:** Swapped the physical location and the symlink:
- **Before:** `skills/` was the physical directory, `.claude/skills` was a symlink to it
- **After:** `.claude/skills/` is the physical directory, `skills` is a symlink to `.claude/skills`

This works because bwrap can handle a top-level symlink pointing into `.claude/` without
conflict — the `.claude/skills` directory is bind-mounted as a real directory, and the
`skills` symlink simply resolves to it.

**Impact:** No functional change. All skills, the `scripts/update-repository-skills.sh`
script, `.gitignore` rules, and Claude Code skill discovery continue to work identically
since both paths resolve to the same content.
