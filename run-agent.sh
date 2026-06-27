#!/usr/bin/env bash
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ENGINE="${LOOP_AGENT_ENGINE:-auto}"
TEMPLATE="loop"
WORKSPACE="${LOOP_AGENT_WORKSPACE:-$PWD}"
STATE_FILE="${LOOP_AGENT_STATE_FILE:-$KIT_DIR/state/loop-state.md}"
MODEL=""
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage:
  run-agent.sh [options] "prompt"
  echo "prompt" | run-agent.sh [options]

Options:
  --engine auto|codex|claude   Agent CLI to use. Default: auto.
  --template NAME              Template in templates/ without .md. Default: loop.
  --workspace DIR              Working directory for the agent. Default: current directory.
  --state FILE                 Durable loop state file. Default: state/loop-state.md.
  --model MODEL                Optional model passed to the selected CLI.
  --dry-run                    Print the rendered prompt and exit.
  --help                       Show this help.
EOF
}

prompt_parts=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --engine)
      ENGINE="${2:-}"
      shift 2
      ;;
    --template)
      TEMPLATE="${2:-}"
      shift 2
      ;;
    --workspace)
      WORKSPACE="${2:-}"
      shift 2
      ;;
    --state)
      STATE_FILE="${2:-}"
      shift 2
      ;;
    --model)
      MODEL="${2:-}"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    --)
      shift
      while [[ $# -gt 0 ]]; do
        prompt_parts+=("$1")
        shift
      done
      ;;
    -*)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
    *)
      prompt_parts+=("$1")
      shift
      ;;
  esac
done

case "$ENGINE" in
  auto|codex|claude) ;;
  *)
    echo "Unsupported engine: $ENGINE" >&2
    exit 2
    ;;
esac

TEMPLATE_FILE="$KIT_DIR/templates/$TEMPLATE.md"
if [[ ! -f "$TEMPLATE_FILE" ]]; then
  echo "Template not found: $TEMPLATE_FILE" >&2
  echo "Available templates:" >&2
  find "$KIT_DIR/templates" -maxdepth 1 -type f -name '*.md' -exec basename {} .md \; | sort >&2
  exit 2
fi

if [[ ! -d "$WORKSPACE" ]]; then
  echo "Workspace does not exist: $WORKSPACE" >&2
  exit 2
fi

mkdir -p "$(dirname "$STATE_FILE")"
if [[ ! -f "$STATE_FILE" ]]; then
  cp "$KIT_DIR/templates/state-template.md" "$STATE_FILE"
fi

tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/loop-agent-kit.XXXXXX")"
trap 'rm -rf "$tmp_dir"' EXIT

PROMPT_FILE="$tmp_dir/user-prompt.txt"
RENDERED_PROMPT="$tmp_dir/rendered-prompt.md"

if [[ ${#prompt_parts[@]} -gt 0 ]]; then
  printf '%s\n' "${prompt_parts[*]}" > "$PROMPT_FILE"
elif [[ ! -t 0 ]]; then
  cat > "$PROMPT_FILE"
else
  echo "No prompt provided." >&2
  usage >&2
  exit 2
fi

DATE_UTC="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

awk \
  -v prompt_file="$PROMPT_FILE" \
  -v workspace="$WORKSPACE" \
  -v state_file="$STATE_FILE" \
  -v date_utc="$DATE_UTC" '
  function escaped(s) {
    gsub(/\\/, "\\\\", s)
    gsub(/&/, "\\\\&", s)
    return s
  }
  function emit_prompt(line) {
    while ((getline line < prompt_file) > 0) {
      print line
    }
    close(prompt_file)
  }
  BEGIN {
    workspace = escaped(workspace)
    state_file = escaped(state_file)
    date_utc = escaped(date_utc)
  }
  {
    gsub(/\{\{WORKSPACE\}\}/, workspace)
    gsub(/\{\{STATE_FILE\}\}/, state_file)
    gsub(/\{\{DATE_UTC\}\}/, date_utc)
    if ($0 ~ /\{\{USER_PROMPT\}\}/) {
      before = $0
      sub(/\{\{USER_PROMPT\}\}.*/, "", before)
      after = $0
      sub(/.*\{\{USER_PROMPT\}\}/, "", after)
      if (before != "") {
        printf "%s", before
      }
      emit_prompt()
      if (after != "") {
        print after
      }
      next
    }
    print
  }
' "$TEMPLATE_FILE" > "$RENDERED_PROMPT"

if [[ "$DRY_RUN" -eq 1 ]]; then
  cat "$RENDERED_PROMPT"
  exit 0
fi

if [[ "$ENGINE" == "auto" ]]; then
  if command -v codex >/dev/null 2>&1; then
    ENGINE="codex"
  elif command -v claude >/dev/null 2>&1; then
    ENGINE="claude"
  else
    echo "No supported agent CLI found. Install codex or claude, or use --dry-run." >&2
    exit 127
  fi
fi

case "$ENGINE" in
  codex)
    if ! command -v codex >/dev/null 2>&1; then
      echo "codex CLI not found." >&2
      exit 127
    fi
    codex_args=(exec --cd "$WORKSPACE" --sandbox workspace-write --skip-git-repo-check)
    if [[ -n "$MODEL" ]]; then
      codex_args+=(--model "$MODEL")
    fi
    codex "${codex_args[@]}" - < "$RENDERED_PROMPT"
    ;;
  claude)
    if ! command -v claude >/dev/null 2>&1; then
      echo "claude CLI not found." >&2
      exit 127
    fi
    claude_args=(--print)
    if [[ -n "$MODEL" ]]; then
      claude_args+=(--model "$MODEL")
    fi
    (
      cd "$WORKSPACE"
      claude "${claude_args[@]}" < "$RENDERED_PROMPT"
    )
    ;;
esac
