#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

usage() {
  cat <<'EOF'
Usage: ./scripts/bump-version.sh [OPTIONS] [major|minor|patch]

Incrementally calculate the next SemVer version based on the current version
in RPQuest.txt and Conventional Commits in the target git range, and update
version metadata across RPQuest.txt, src/Constants.lua, README.md, and README.es.md.

Options:
  --dry-run                  Preview the calculated version and file diffs without writing
  --release                  Promote to X.(Y+1).0 (or (X+1).0.0 on breaking changes in <stable_tag>..HEAD)
  --range <revspec>          Git revision range for commit/file inspection
                             (default: merge-base(origin/dev, HEAD)..HEAD + working tree)
  --only-if-packaged         Skip bump (exit 0) if no packaged addon files changed
  --has-package-changes [R]  Exit 0 if packaged addon files changed in R (or --range), else 1
  --version <X.Y.Z>          Set an explicit target SemVer (e.g. 1.7.0)
  -h, --help                 Show this help message

Positional override:
  major | minor | patch      Force a specific SemVer component bump
EOF
}

DRY_RUN=0
RELEASE_MODE=0
ONLY_IF_PACKAGED=0
CHECK_PACKAGE_ONLY=0
LOG_RANGE=""
EXPLICIT_VERSION=""
OVERRIDE_BUMP=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --release)
      RELEASE_MODE=1
      shift
      ;;
    --only-if-packaged)
      ONLY_IF_PACKAGED=1
      shift
      ;;
    --has-package-changes)
      CHECK_PACKAGE_ONLY=1
      if [[ $# -ge 2 && ! "${2:-}" =~ ^- && "${2:-}" != "major" && "${2:-}" != "minor" && "${2:-}" != "patch" ]]; then
        LOG_RANGE="$2"
        shift 2
      else
        shift
      fi
      ;;
    --range)
      if [[ $# -lt 2 || -z "${2:-}" ]]; then
        echo "Error: --range requires a git revision range (e.g. ORIG_HEAD..HEAD)." >&2
        exit 1
      fi
      LOG_RANGE="$2"
      shift 2
      ;;
    --version)
      if [[ $# -lt 2 || -z "${2:-}" ]]; then
        echo "Error: --version requires a SemVer argument (e.g. 1.7.0)." >&2
        exit 1
      fi
      EXPLICIT_VERSION="${2#v}"
      shift 2
      ;;
    major|minor|patch)
      if [[ -n "$OVERRIDE_BUMP" ]]; then
        echo "Error: multiple bump types specified ('$OVERRIDE_BUMP' and '$1')." >&2
        exit 1
      fi
      OVERRIDE_BUMP="$1"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown argument '$1'." >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "$RELEASE_MODE" -eq 1 && ( -n "$EXPLICIT_VERSION" || -n "$OVERRIDE_BUMP" ) ]]; then
  echo "Error: cannot combine --release with --version or '$OVERRIDE_BUMP'." >&2
  exit 1
fi

if [[ -n "$EXPLICIT_VERSION" && -n "$OVERRIDE_BUMP" ]]; then
  echo "Error: cannot combine --version with '$OVERRIDE_BUMP'." >&2
  exit 1
fi

SEMVER_REGEX='^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$'
if [[ -n "$EXPLICIT_VERSION" && ! "$EXPLICIT_VERSION" =~ $SEMVER_REGEX ]]; then
  echo "Error: invalid SemVer '$EXPLICIT_VERSION' (expected X.Y.Z or X.Y.Z-prerelease)." >&2
  exit 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Error: must be run inside a git repository." >&2
  exit 1
fi

EXPLICIT_RANGE="$LOG_RANGE"
if [[ -z "$LOG_RANGE" ]]; then
  if git rev-parse --verify origin/dev >/dev/null 2>&1; then
    MERGE_BASE="$(git merge-base origin/dev HEAD 2>/dev/null || true)"
    if [[ -n "$MERGE_BASE" && "$MERGE_BASE" != "$(git rev-parse HEAD)" ]]; then
      LOG_RANGE="${MERGE_BASE}..HEAD"
    elif git rev-parse --verify HEAD~1 >/dev/null 2>&1; then
      LOG_RANGE="HEAD~1..HEAD"
    else
      LOG_RANGE="HEAD"
    fi
  elif git rev-parse --verify HEAD~1 >/dev/null 2>&1; then
    LOG_RANGE="HEAD~1..HEAD"
  else
    LOG_RANGE="HEAD"
  fi
fi

is_packaged_file() {
  case "$1" in
    RPQuest.lua|RPQuest.txt|Bindings.xml|readme.txt|README.md|LICENSE|src/*|lang/*)
      return 0
      ;;
  esac
  return 1
}

has_package_changes() {
  local range="$1"
  local include_worktree="${2:-0}"
  local changed_files=""

  if [[ "$include_worktree" -eq 1 ]]; then
    local worktree_files
    worktree_files="$(git diff --name-only HEAD 2>/dev/null || true)"
    if [[ -n "$worktree_files" ]]; then
      changed_files="$worktree_files"
    fi
    local untracked_files
    untracked_files="$(git ls-files --others --exclude-standard 2>/dev/null || true)"
    if [[ -n "$untracked_files" ]]; then
      changed_files="${changed_files}"$'\n'"${untracked_files}"
    fi
  fi

  if [[ -n "$range" ]]; then
    local range_files=""
    if [[ "$range" == *".."* ]]; then
      range_files="$(git diff --name-only "$range" || true)"
    else
      range_files="$(git diff-tree --root --no-commit-id --name-only -r "$range" || true)"
    fi
    if [[ -n "$range_files" ]]; then
      changed_files="${changed_files}"$'\n'"${range_files}"
    fi
  fi

  if [[ -z "$changed_files" ]]; then
    return 1
  fi

  local file
  while IFS= read -r file; do
    [[ -z "$file" ]] && continue
    if is_packaged_file "$file"; then
      return 0
    fi
  done <<< "$changed_files"

  return 1
}

if [[ "$CHECK_PACKAGE_ONLY" -eq 1 ]]; then
  if has_package_changes "$LOG_RANGE" 0; then
    exit 0
  else
    exit 1
  fi
fi

if [[ "$ONLY_IF_PACKAGED" -eq 1 ]]; then
  if [[ -n "$EXPLICIT_RANGE" ]]; then
    if ! has_package_changes "$EXPLICIT_RANGE" 0; then
      echo "No packaged addon files changed in '$EXPLICIT_RANGE'; skipping version bump."
      exit 0
    fi
  else
    BRANCH_RANGE=""
    if git rev-parse --verify origin/dev >/dev/null 2>&1; then
      MERGE_BASE="$(git merge-base origin/dev HEAD 2>/dev/null || true)"
      if [[ -n "$MERGE_BASE" && "$MERGE_BASE" != "$(git rev-parse HEAD)" ]]; then
        BRANCH_RANGE="${MERGE_BASE}..HEAD"
      fi
    fi
    if ! has_package_changes "$BRANCH_RANGE" 1; then
      echo "No packaged addon files changed in branch or working tree; skipping version bump."
      exit 0
    fi
  fi
fi

if [[ ! -f "RPQuest.txt" ]]; then
  echo "Error: required file 'RPQuest.txt' not found." >&2
  exit 1
fi

CURRENT_VERSION="$(awk -F': *' '/^## Version:/{print $2; exit}' RPQuest.txt | tr -d '\r')"
if [[ -z "$CURRENT_VERSION" || ! "$CURRENT_VERSION" =~ $SEMVER_REGEX ]]; then
  echo "Error: invalid or missing '## Version:' in RPQuest.txt ('$CURRENT_VERSION')." >&2
  exit 1
fi

BASE_CORE="${CURRENT_VERSION%%-*}"

resolve_stable_tag() {
  local tag=""
  tag="$(git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*' origin/main 2>/dev/null || true)"
  if [[ -z "$tag" ]]; then
    tag="$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1 || true)"
  fi
  printf '%s' "$tag"
}

detect_bump_from_range() {
  local range="$1"
  local commit_count
  local commit_subjects
  local commit_bodies

  commit_count="$(git rev-list --count --no-merges "$range")"
  if [[ "$commit_count" -eq 0 ]]; then
    commit_subjects="$(git log "$range" --pretty=format:"%s")"
    commit_bodies="$(git log "$range" --pretty=format:"%b")"
  else
    commit_subjects="$(git log "$range" --no-merges --pretty=format:"%s")"
    commit_bodies="$(git log "$range" --no-merges --pretty=format:"%b")"
  fi

  if [[ -z "$commit_subjects" ]]; then
    BUMP_TYPE="patch"
    BUMP_REASON="no commits in $range (default patch)"
  elif printf '%s\n' "$commit_subjects" | grep -qE '^[a-zA-Z0-9_-]+(\([^)]+\))?!:' \
    || printf '%s\n%s\n' "$commit_subjects" "$commit_bodies" | grep -qE 'BREAKING[ -]CHANGE:'; then
    BUMP_TYPE="major"
    BUMP_REASON="Conventional Commits (breaking change detected in $range)"
  elif printf '%s\n' "$commit_subjects" | grep -qE '^feat(\([^)]+\))?:'; then
    BUMP_TYPE="minor"
    BUMP_REASON="Conventional Commits (feat detected in $range)"
  else
    BUMP_TYPE="patch"
    BUMP_REASON="Conventional Commits (no feat/breaking in $range)"
  fi
}

compute_next_core() {
  local core="$1"
  local bump="$2"
  local maj min pat
  IFS='.' read -r maj min pat <<< "$core"
  case "$bump" in
    major) printf '%s.0.0' "$((maj + 1))" ;;
    minor) printf '%s.%s.0' "$maj" "$((min + 1))" ;;
    patch) printf '%s.%s.%s' "$maj" "$min" "$((pat + 1))" ;;
  esac
}

STABLE_TAG="$(resolve_stable_tag)"

if [[ "$RELEASE_MODE" -eq 1 ]]; then
  if [[ -n "$STABLE_TAG" ]]; then
    STABLE_CORE="${STABLE_TAG#v}"
    COMMITS_SINCE_TAG="$(git rev-list --count "${STABLE_TAG}..HEAD" 2>/dev/null || echo 0)"
    if [[ "$COMMITS_SINCE_TAG" -gt 0 ]]; then
      detect_bump_from_range "${STABLE_TAG}..HEAD"
      if [[ "$BUMP_TYPE" == "major" ]]; then
        TARGET_VERSION="$(compute_next_core "$STABLE_CORE" "major")"
        BUMP_REASON="release major promotion from $STABLE_TAG (breaking change detected in ${STABLE_TAG}..HEAD)"
      else
        TARGET_VERSION="$(compute_next_core "$STABLE_CORE" "minor")"
        BUMP_REASON="release minor promotion from $STABLE_TAG (default)"
      fi
    else
      TARGET_VERSION="$(compute_next_core "$STABLE_CORE" "minor")"
      BUMP_REASON="release minor promotion from $STABLE_TAG (no commits since tag)"
    fi
  else
    detect_bump_from_range "$LOG_RANGE"
    if [[ "$BUMP_TYPE" == "major" ]]; then
      TARGET_VERSION="$(compute_next_core "$BASE_CORE" "major")"
      BUMP_REASON="release major promotion from $BASE_CORE (breaking change detected)"
    else
      TARGET_VERSION="$(compute_next_core "$BASE_CORE" "minor")"
      BUMP_REASON="release minor promotion from $BASE_CORE (default)"
    fi
  fi
elif [[ -n "$EXPLICIT_VERSION" ]]; then
  TARGET_VERSION="$EXPLICIT_VERSION"
  BUMP_REASON="explicit --version"
else
  if [[ -n "$OVERRIDE_BUMP" ]]; then
    BUMP_TYPE="$OVERRIDE_BUMP"
    BUMP_REASON="manual override ($OVERRIDE_BUMP)"
  else
    BUMP_TYPE="patch"
    BUMP_REASON="development patch bump on RPQuest.txt"
  fi
  TARGET_VERSION="$(compute_next_core "$BASE_CORE" "$BUMP_TYPE")"
fi

BADGE_VERSION="${TARGET_VERSION//-/--}"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

apply_transform() {
  local src="$1"
  local tmp_out="${TMP_DIR}/$(basename "$src")"

  if [[ ! -f "$src" ]]; then
    echo "Error: required file '$src' not found." >&2
    exit 1
  fi

  case "$src" in
    RPQuest.txt)
      awk -v ver="$TARGET_VERSION" '
        BEGIN { seen_ver = 0; seen_desc = 0 }
        /^## Version:/ {
          print "## Version: " ver
          seen_ver = 1
          next
        }
        /^## Description:/ {
          if ($0 ~ /\(v[0-9]+\.[0-9]+\.[0-9]+[^)]*\)/) {
            sub(/\(v[0-9]+\.[0-9]+\.[0-9]+[^)]*\)/, "(v" ver ")")
          } else {
            $0 = $0 " (v" ver ")"
          }
          print
          seen_desc = 1
          next
        }
        { print }
        END {
          if (!seen_ver || !seen_desc) exit 2
        }
      ' "$src" > "$tmp_out" || {
        echo "Error: failed to update Version/Description in '$src'." >&2
        exit 1
      }
      ;;
    src/Constants.lua)
      awk -v ver="$TARGET_VERSION" '
        BEGIN { in_meta = 0; updated = 0 }
        /^[[:space:]]*METADATA[[:space:]]*=[[:space:]]*\{/ {
          in_meta = 1
        }
        in_meta && /^[[:space:]]*VERSION[[:space:]]*=[[:space:]]*"[^"]*"/ {
          sub(/"[^"]*"/, "\"" ver "\"")
          updated = 1
        }
        in_meta && /^[[:space:]]*\},/ {
          in_meta = 0
        }
        { print }
        END {
          if (!updated) exit 2
        }
      ' "$src" > "$tmp_out" || {
        echo "Error: failed to update METADATA.VERSION in '$src'." >&2
        exit 1
      }
      ;;
    README.md|README.es.md)
      awk -v ver="$BADGE_VERSION" '
        BEGIN { updated = 0 }
        /!\[Version\]\(https:\/\/img\.shields\.io\/badge\/version-[^)]+-blue\)/ {
          sub(/badge\/version-[^)]+-blue/, "badge/version-" ver "-blue")
          updated = 1
        }
        { print }
        END {
          if (!updated) exit 2
        }
      ' "$src" > "$tmp_out" || {
        echo "Error: failed to update version badge in '$src'." >&2
        exit 1
      }
      ;;
  esac

  if [[ "$DRY_RUN" -eq 1 ]]; then
    if cmp -s "$src" "$tmp_out"; then
      echo "UNCHANGED: $src"
    else
      echo "WOULD UPDATE: $src"
      diff -u --label "a/$src" --label "b/$src" "$src" "$tmp_out" || true
    fi
  else
    if cmp -s "$src" "$tmp_out"; then
      echo "UNCHANGED: $src"
    else
      mv "$tmp_out" "$src"
      echo "UPDATED:   $src"
    fi
  fi
}

echo "Base version:   $CURRENT_VERSION (from RPQuest.txt)"
echo "Git range:      $LOG_RANGE"
echo "Target version: $TARGET_VERSION ($BUMP_REASON)"
if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "Mode:           dry-run (no files modified)"
fi
echo ""

TARGET_FILES=(RPQuest.txt src/Constants.lua README.md README.es.md)
for f in "${TARGET_FILES[@]}"; do
  apply_transform "$f"
done
