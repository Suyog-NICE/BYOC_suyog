#!/bin/bash

# Update Repository Skills Script
# Synchronizes repository-specific skills with global skills directory
#
# Usage: update-repository-skills.sh [--quiet|--interactive]
#   --quiet        Force quiet mode (suppresses git output, prevents SSH password prompts)
#   --interactive  Force interactive mode (allows SSH password prompts)
#   (auto-detect)  Default behavior: quiet in CI/non-TTY environments, interactive otherwise

set -e

# Smart default mode detection with manual overrides
detect_default_mode() {
    # Auto-detect appropriate mode based on environment
    if [[ "$CI" == "true" ]] || [[ "$GITHUB_ACTIONS" == "true" ]] || [[ "$JENKINS_URL" != "" ]] || [[ ! -t 0 ]] || [[ ! -t 1 ]]; then
        # In CI environment or non-interactive terminal → quiet mode
        echo "true"
    else
        # Interactive terminal → interactive mode (allows SSH prompts)
        echo "false"
    fi
}

# Parse command line arguments and determine mode
QUIET_MODE=$(detect_default_mode)
while [[ $# -gt 0 ]]; do
    case $1 in
        --quiet)
            QUIET_MODE=true
            shift
            ;;
        --interactive)
            QUIET_MODE=false
            shift
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--quiet|--interactive]"
            exit 1
            ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DX_CLAUDE_DIR="$(dirname "$SCRIPT_DIR")"
REPOS_DIR="$DX_CLAUDE_DIR/repos"
GLOBAL_SKILLS_DIR="$DX_CLAUDE_DIR/skills"

echo "🔄 Updating repository skills..."
echo "   DX Claude: $DX_CLAUDE_DIR"
echo "   Repos: $REPOS_DIR"
echo "   Global Skills: $GLOBAL_SKILLS_DIR"
if [[ "$QUIET_MODE" == "true" ]]; then
    echo "   Mode: Quiet (git output suppressed)"
else
    echo "   Mode: Interactive (SSH password prompts enabled)"
fi

# Create global skills directory if it doesn't exist
mkdir -p "$GLOBAL_SKILLS_DIR"

# Function to update a repository to latest master
update_repo() {
    local repo_path="$1"
    local repo_name="$(basename "$repo_path")"

    echo "📡 Updating $repo_name to latest master..."

    if [[ ! -d "$repo_path/.git" ]]; then
        echo "   ⚠️  Skipping $repo_name (not a git repository)"
        return
    fi

    cd "$repo_path"

    # Fetch latest changes with timeout
    local fetch_cmd="git fetch --all"
    if [[ "$QUIET_MODE" == true ]]; then
        fetch_cmd="$fetch_cmd --quiet"
    fi

    if ! timeout 30 $fetch_cmd; then
        echo "   ⚠️  $repo_name fetch timed out. Skipping update."
        return
    fi

    # Check if we're on master/main
    current_branch=$(git branch --show-current)
    if [[ "$current_branch" != "master" && "$current_branch" != "main" ]]; then
        echo "   ⚠️  $repo_name is on branch '$current_branch', not master/main. Skipping update."
        return
    fi

    # Pull latest changes with timeout
    local pull_cmd="git pull origin $current_branch"
    if [[ "$QUIET_MODE" == true ]]; then
        pull_cmd="$pull_cmd --quiet"
    fi

    if ! timeout 30 $pull_cmd; then
        echo "   ⚠️  $repo_name pull timed out. Skipping update."
        return
    fi
    echo "   ✅ $repo_name updated to latest $current_branch"
}

# Function to create symlink for repository skill
create_skill_symlink() {
    local repo_skill_path="$1"
    local skill_name="$2"
    local repo_name="$3"
    local prefixed_skill_name="$repo_name-$skill_name"
    local global_skill_path="$GLOBAL_SKILLS_DIR/$prefixed_skill_name"

    # Check if target already exists
    if [[ -e "$global_skill_path" ]]; then
        if [[ -L "$global_skill_path" ]]; then
            # It's a symlink - check if it points to the right place
            if [[ "$(readlink "$global_skill_path")" == "$repo_skill_path" ]]; then
                echo "   ↗️  $prefixed_skill_name (already linked)"
                return 0
            else
                echo "   🔄 $prefixed_skill_name (updating symlink)"
                rm "$global_skill_path"
            fi
        else
            echo "   ❌ Collision: $prefixed_skill_name exists as regular directory/file"
            return 1
        fi
    fi

    # Create the symlink
    ln -s "$repo_skill_path" "$global_skill_path"
    echo "   ✅ $prefixed_skill_name (linked from $skill_name)"
    return 0
}

# Function to process skills from a repository
process_repo_skills() {
    local repo_path="$1"
    local repo_name="$(basename "$repo_path")"
    local repo_skills_dir="$repo_path/skills"

    if [[ ! -d "$repo_skills_dir" ]]; then
        echo "   📂 No skills directory in $repo_name"
        return
    fi

    echo "   📂 Processing skills in $repo_name..."

    local skill_count=0
    local success_count=0

    # Process each skill directory
    for skill_dir in "$repo_skills_dir"/*; do
        if [[ ! -d "$skill_dir" ]]; then
            continue
        fi

        local skill_name="$(basename "$skill_dir")"
        skill_count=$((skill_count + 1))

        # Check if SKILL.md exists
        if [[ ! -f "$skill_dir/SKILL.md" ]]; then
            echo "   ⚠️  Skipping $skill_name (no SKILL.md file)"
            continue
        fi

        # Create symlink
        if create_skill_symlink "$skill_dir" "$skill_name" "$repo_name"; then
            success_count=$((success_count + 1))
        fi
    done

    if [[ $skill_count -eq 0 ]]; then
        echo "   📂 No skills found in $repo_name"
    else
        echo "   📊 $repo_name: $success_count/$skill_count skills linked successfully"
    fi
}

# Function to clean up broken symlinks
cleanup_broken_symlinks() {
    echo "🧹 Cleaning up broken symlinks..."

    local cleaned=0
    for skill_path in "$GLOBAL_SKILLS_DIR"/*; do
        # Skip if not a file/directory (e.g., no matching files)
        [[ -e "$skill_path" || -L "$skill_path" ]] || continue

        local skill_name="$(basename "$skill_path")"

        # Only process symlinks
        if [[ -L "$skill_path" ]]; then
            # Check if symlink is broken
            if [[ ! -e "$skill_path" ]]; then
                # Additional safety: only remove repository skill symlinks
                # Repository skills follow pattern: <repo-name>-<skill-name>
                local is_repo_skill=false

                # Check if symlink matches repository skill pattern
                for repo_path in "$REPOS_DIR"/*; do
                    if [[ -d "$repo_path" ]]; then
                        local repo_name="$(basename "$repo_path")"
                        if [[ "$skill_name" == "$repo_name"-* ]]; then
                            is_repo_skill=true
                            break
                        fi
                    fi
                done

                if [[ "$is_repo_skill" == true ]]; then
                    echo "   🗑️  Removing broken symlink: $skill_name"
                    rm "$skill_path"
                    cleaned=$((cleaned + 1))
                else
                    echo "   ⚠️  Skipping broken symlink (not repository skill): $skill_name"
                fi
            fi
        fi
    done

    if [[ $cleaned -eq 0 ]]; then
        echo "   ✅ No broken symlinks found"
    else
        echo "   🧹 Cleaned up $cleaned broken symlinks"
    fi
}

# Main execution
main() {
    # Check if repos directory exists
    if [[ ! -d "$REPOS_DIR" ]]; then
        echo "❌ Repos directory not found: $REPOS_DIR"
        exit 1
    fi

    # Update all repositories
    echo ""
    echo "📡 Step 1: Updating repositories to latest master..."
    for repo_path in "$REPOS_DIR"/*; do
        if [[ -d "$repo_path" ]]; then
            update_repo "$repo_path"
        fi
    done

    # Process skills from all repositories
    echo ""
    echo "🔗 Step 2: Creating skill symlinks..."
    for repo_path in "$REPOS_DIR"/*; do
        if [[ -d "$repo_path" ]]; then
            process_repo_skills "$repo_path"
        fi
    done

    # Clean up broken symlinks
    echo ""
    echo "🧹 Step 3: Cleaning up..."
    cleanup_broken_symlinks

    # Summary
    echo ""
    echo "✅ Repository skills update complete!"
    echo ""
    echo "📊 Current skills:"
    if [[ -d "$GLOBAL_SKILLS_DIR" ]]; then
        for skill_path in "$GLOBAL_SKILLS_DIR"/*; do
            if [[ -d "$skill_path" ]]; then
                local skill_name="$(basename "$skill_path")"
                if [[ -L "$skill_path" ]]; then
                    local target="$(readlink "$skill_path")"
                    local repo_name="$(basename "$(dirname "$(dirname "$target")")")"
                    echo "   🔗 $skill_name → $repo_name"
                else
                    echo "   📁 $skill_name (global)"
                fi
            fi
        done
    fi

    echo ""
    echo "💡 To add repository-specific skills:"
    echo "   1. Create skills/skill-name/ in your repository"
    echo "   2. Add SKILL.md file with proper YAML frontmatter"
    echo "   3. Run this script to sync: $0"
    echo "   4. Skill will appear as repo-name-skill-name in global skills"
    echo ""
    echo "🔧 Script options:"
    echo "   --quiet        Force quiet mode (suppresses git output, prevents SSH password prompts)"
    echo "   --interactive  Force interactive mode (allows SSH password prompts)"
    echo "   (auto-detect)  Default: quiet in CI/non-TTY environments, interactive otherwise"
}

# Run main function
main "$@"