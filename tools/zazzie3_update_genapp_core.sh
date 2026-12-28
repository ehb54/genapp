#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
default_host="zazzie"
default_container="zazzie3"
default_core_dir="/src/genapp"
default_gz_dir="/opt/genapp/sassie3"
host="${GENAPP_ZAZZIE_HOST:-$default_host}"
container="${GENAPP_ZAZZIE_CONTAINER:-$default_container}"
core_dir="${GENAPP_ZAZZIE_CORE_DIR:-$default_core_dir}"
gz_dir="${GENAPP_ZAZZIE_GZ_DIR:-$default_gz_dir}"
branch="${GENAPP_ZAZZIE_CORE_BRANCH:-ui2-react}"
ref="${GENAPP_ZAZZIE_CORE_REF:-HEAD}"
generate_mode=""
generate_language=""
stash_dirty=0
allow_branch_switch=0
allow_nonstandard_target=0

usage() {
    cat <<EOF
Usage: tools/zazzie3_update_genapp_core.sh [options]

Safely update the GenApp core checkout inside the zazzie3 container and
regenerate the configured GZ app.

Default:
  host:      $host
  container: $container
  core dir:  $core_dir
  app dir:   $gz_dir
  branch:    $branch
  ref:       $ref

Options:
  --host HOST          SSH host alias or name
  --container NAME     Docker container on the host
  --core-dir PATH      GenApp core checkout inside the container
  --gz-dir PATH        GZ app directory inside the container
  --branch NAME        Core branch to update
  --ref REF            Local ref/commit to require, default HEAD
  --check-only         Check/update core but do not run genapp
  --generate-all       Regenerate every language listed in app directives
  --generate-language LANG
                       Regenerate only one language target, e.g. ui2 or html5
  --stash-dirty        Stash dirty server core changes before updating
  --allow-branch-switch
                       Permit switching the container core checkout to --branch
  --allow-nonstandard-target
                       Permit a host, container, core dir, or app dir other than
                       the established Zazzie3 target
  -h, --help           Show this help

Environment:
  GENAPP_ZAZZIE_HOST, GENAPP_ZAZZIE_CONTAINER, GENAPP_ZAZZIE_CORE_DIR,
  GENAPP_ZAZZIE_GZ_DIR, GENAPP_ZAZZIE_CORE_BRANCH, GENAPP_ZAZZIE_CORE_REF
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --host)
            host="$2"
            shift 2
            ;;
        --container)
            container="$2"
            shift 2
            ;;
        --core-dir)
            core_dir="$2"
            shift 2
            ;;
        --gz-dir)
            gz_dir="$2"
            shift 2
            ;;
        --branch)
            branch="$2"
            shift 2
            ;;
        --ref)
            ref="$2"
            shift 2
            ;;
        --check-only)
            generate_mode="check"
            shift
            ;;
        --generate-all)
            generate_mode="all"
            shift
            ;;
        --generate-language)
            if [[ $# -lt 2 ]]; then
                echo "--generate-language requires a language name" >&2
                exit 2
            fi
            generate_mode="language"
            generate_language="$2"
            shift 2
            ;;
        --stash-dirty)
            stash_dirty=1
            shift
            ;;
        --allow-branch-switch)
            allow_branch_switch=1
            shift
            ;;
        --allow-nonstandard-target)
            allow_nonstandard_target=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [[ -z "$generate_mode" ]]; then
    cat >&2 <<EOF
Choose an explicit generation mode:
  --check-only
  --generate-language ui2
  --generate-language html5
  --generate-all
EOF
    exit 2
fi

if [[ "$generate_mode" = "language" && -z "$generate_language" ]]; then
    echo "--generate-language requires a language name" >&2
    exit 2
fi

if [[ "$allow_nonstandard_target" != "1" ]] &&
   [[ "$host" != "$default_host" || "$container" != "$default_container" ||
      "$core_dir" != "$default_core_dir" || "$gz_dir" != "$default_gz_dir" ]]; then
    cat >&2 <<EOF
Refusing a nonstandard Zazzie3 deployment target.
Rerun with --allow-nonstandard-target only after explicitly approving the exact target.
EOF
    exit 1
fi

deployment_failed() {
    status=$?
    if [[ "$status" -ne 0 ]]; then
        echo "GACPU stopped. Do not repair, replace, or recreate the container; report the failed command and output." >&2
    fi
}
trap deployment_failed EXIT

required_commit="$(git -C "$repo_root" rev-parse --verify "${ref}^{commit}")"

echo "Updating $host:$container:$core_dir to $branch @ $required_commit"

container_id_before="$(ssh "$host" docker inspect --format '{{.Id}}' "$container")"
container_running="$(ssh "$host" docker inspect --format '{{.State.Running}}' "$container")"
if [[ -z "$container_id_before" || "$container_running" != "true" ]]; then
    echo "Refusing to update an absent or stopped container: $host:$container" >&2
    exit 1
fi

lock_conflict_status=75
set +e
# Send the reviewed helper from the Mini, even when the old checkout lacks it.
# Pass positional arguments as Bash literals so check-only retains its empty language.
send_update() {
    printf 'set --'
    printf ' %q' "$core_dir" "$gz_dir" "$branch" "$required_commit" "$generate_mode" "$stash_dirty" "$generate_language" "$allow_branch_switch"
    printf '\n'
    echo 'overlay() {'
    echo "python3 - \"\$@\" <<'OVERLAY_PY'"
    cat "$repo_root/tools/zazzie3_overlay.py" || return 1
    echo 'OVERLAY_PY'
    echo '}'
    cat <<'REMOTE'
set -euo pipefail

core_dir="$1"
gz_dir="$2"
branch="$3"
required_commit="$4"
generate_mode="$5"
stash_dirty="$6"
generate_language="${7:-}"
allow_branch_switch="${8:-0}"

stamp() {
    printf '\n== %s ==\n' "$1"
}

stamp "Preflight"
test -d "$core_dir/.git"
test -d "$gz_dir"
cd "$core_dir"

current_branch="$(git branch --show-current)"
if [[ "$current_branch" != "$branch" && "$allow_branch_switch" != "1" ]]; then
    cat >&2 <<EOF
Refusing to switch GenApp core branch from '$current_branch' to '$branch'.
Rerun with --allow-branch-switch only after explicitly approving that server branch change.
EOF
    exit 1
fi

dirty="$(git status --porcelain)"
if [[ -n "$dirty" ]]; then
    echo "Container GenApp core has local changes:"
    git status --short
    if [[ "$stash_dirty" != "1" ]]; then
        cat >&2 <<EOF
Refusing to update a dirty server core checkout.
Rerun with --stash-dirty to preserve those changes in a git stash and continue.
EOF
        exit 1
    fi
fi

stamp "Fetch"
git fetch origin "refs/heads/$branch"

if ! git merge-base --is-ancestor "$required_commit" FETCH_HEAD; then
    echo "Required commit $required_commit is outside the fetched origin/$branch history or unavailable." >&2
    exit 1
fi

if [[ -n "$dirty" ]]; then
    echo "Preserving dirty server core changes in a stash."
    git stash push -u -m "zazzie3 core update $(date -u +%Y-%m-%dT%H:%M:%SZ)"
fi

if [[ "$current_branch" != "$branch" ]]; then
    echo "Switching GenApp core branch: $current_branch -> $branch"
fi

stamp "Verify boot manifest and preserve rollback copy"
previous_commit="$(git rev-parse HEAD)"
overlay prepare "$required_commit"

stamp "Fast-forward"
git checkout "$branch"
git merge --ff-only "$required_commit"

stamp "Core verification"
core_head="$(git rev-parse HEAD)"
echo "GenApp core HEAD: $core_head"
test "$core_head" = "$required_commit"
overlay install "$required_commit" --previous "$previous_commit"
sha256sum --quiet -c /opt/pin/overlay.sha256
test -f languages/html5/js/dynamic_output.js
grep -q 'ga.dynamicOutput' languages/html5/add/js/ga.min.js

if [[ "$generate_mode" = "check" ]]; then
    echo "Check-only requested; not regenerating $gz_dir"
    exit 0
fi

stamp "Generate"
cd "$gz_dir"
. /etc/profile

html5_index_before=""
ui2_index_before=""
if [[ "$generate_mode" = "language" && "$generate_language" != "html5" && -f output/html5/index.html ]]; then
    html5_index_before="$(stat -c '%Y:%s' output/html5/index.html)"
fi
if [[ "$generate_mode" = "language" && "$generate_language" != "ui2" && -f output/ui2/index.html ]]; then
    ui2_index_before="$(stat -c '%Y:%s' output/ui2/index.html)"
fi

case "$generate_mode" in
    all)
        GENAPP="$core_dir" genapp
        ;;
    language)
        GENAPP="$core_dir" genapp --language "$generate_language"
        ;;
    *)
        echo "Unsupported generation mode: $generate_mode" >&2
        exit 2
        ;;
esac

stamp "Generated runtime verification"
if [[ "$generate_mode" = "all" || "$generate_language" = "html5" ]]; then
    test -f output/html5/js/ga.min.js
    grep -q 'ga.dynamicOutput' output/html5/js/ga.min.js
fi
if [[ "$generate_mode" = "all" || "$generate_language" = "ui2" ]]; then
    test -f output/ui2/index.html
    test -f output/ui2/js/ui2.js
    test -f output/ui2/css/ui2.css
    test -f output/ui2/react/ui2-react.js
    test -f output/ui2/react/ui2-react.css
    if [[ -d output/html5 ]]; then
        ln -sfn ../ui2 output/html5/ui2
        test -f output/html5/ui2/index.html
    fi
fi
if [[ -n "$html5_index_before" ]]; then
    html5_index_after="$(stat -c '%Y:%s' output/html5/index.html)"
    if [[ "$html5_index_after" != "$html5_index_before" ]]; then
        echo "output/html5/index.html changed during $generate_language-only generation" >&2
        exit 1
    fi
fi
if [[ -n "$ui2_index_before" ]]; then
    ui2_index_after="$(stat -c '%Y:%s' output/ui2/index.html)"
    if [[ "$ui2_index_after" != "$ui2_index_before" ]]; then
        echo "output/ui2/index.html changed during $generate_language-only generation" >&2
        exit 1
    fi
fi

stamp "Generated module handler syntax"
module_handler_root="output/html5/ajax"
php_bin="$(command -v php || true)"
if [[ ! -d "$module_handler_root" ]]; then
    echo "Generated module handler directory is missing: $gz_dir/$module_handler_root" >&2
    exit 1
fi
if [[ -z "$php_bin" ]]; then
    echo "PHP is unavailable; generated module handlers cannot be syntax-checked." >&2
    exit 1
fi

module_handler_count=0
while IFS= read -r -d '' module_handler; do
    ((module_handler_count += 1))
    if ! lint_output="$("$php_bin" -l "$module_handler" 2>&1)"; then
        echo "Generated module handler has invalid PHP syntax: $gz_dir/$module_handler" >&2
        echo "$lint_output" >&2
        exit 1
    fi
done < <(find "$module_handler_root" -mindepth 2 -maxdepth 2 -type f -name '*.php' -print0)

if (( module_handler_count == 0 )); then
    echo "No generated module handlers were found under $gz_dir/$module_handler_root" >&2
    exit 1
fi
echo "Validated PHP syntax for $module_handler_count generated module handlers"

stamp "Generated module metadata decode"
module_info_root="output/html5/etc"
if [[ ! -d "$module_info_root" ]]; then
    echo "Generated module metadata directory is missing: $gz_dir/$module_info_root" >&2
    exit 1
fi

module_info_count=0
while IFS= read -r -d '' module_info; do
    ((module_info_count += 1))
    if ! decode_output="$("$php_bin" -r 'require $argv[1]; if (!isset($GLOBALS["modulejson"]) || !is_array($GLOBALS["modulejson"]) || count($GLOBALS["modulejson"]) !== 1) { fwrite(STDERR, "missing module metadata" . PHP_EOL); exit(1); } foreach ($GLOBALS["modulejson"] as $module_id => $module_json) { if (!is_object($module_json)) { fwrite(STDERR, "module " . $module_id . " JSON decode failed: " . json_last_error_msg() . PHP_EOL); exit(1); } }' "$module_info" 2>&1)"; then
        echo "Generated module metadata does not decode at runtime: $gz_dir/$module_info" >&2
        echo "$decode_output" >&2
        exit 1
    fi
done < <(find "$module_info_root" -mindepth 1 -maxdepth 1 -type f -name 'module_*.php' -print0)

if (( module_info_count == 0 )); then
    echo "No generated module metadata files were found under $gz_dir/$module_info_root" >&2
    exit 1
fi
echo "Validated runtime JSON decoding for $module_info_count generated module metadata files"

if [[ -d "$core_dir/tools/ai_helper_service" ]]; then
    stamp "AI Helper service deployment"
    service_source="$core_dir/tools/ai_helper_service"
    service_dir="$gz_dir/.local/ai_helper_service"
    mkdir -p "$service_dir"
    find "$service_source" -maxdepth 1 -type f \
        ! -name ".env" \
        ! -name "usage.json" \
        ! -name "ai_helper.log" \
        ! -name "ai_helper.pid" \
        ! -name "ai_helper_supervisor.pid" \
        -exec cp {} "$service_dir"/ \;
    provider_source="$core_dir/tools/ai_provider_client"
    if [[ -d "$provider_source" ]]; then
        provider_dir="$service_dir/ai_provider_client"
        mkdir -p "$provider_dir"
        find "$provider_source" -maxdepth 1 -type f -name '*.py' -exec cp {} "$provider_dir"/ \;
    fi
    chmod +x "$service_dir/ai_helper_server.py" \
        "$service_dir/run_forever.sh" \
        "$service_dir/start.sh" \
        "$service_dir/stop.sh" \
        "$service_dir/restart_if_needed.sh" \
        "$service_dir/install_service.sh"
    "$service_dir/install_service.sh" --service-dir "$service_dir"
    /etc/init.d/ai-helper-service status
fi

stamp "Post-generate core cleanup"
cd "$core_dir"
core_dirty="$(git status --porcelain)"
if [[ "$core_dirty" = " M languages/html5/add/js/ga.min.js" ]]; then
    echo "Restoring generated ga.min.js drift in the GenApp core checkout."
    git restore languages/html5/add/js/ga.min.js
elif [[ -n "$core_dirty" ]]; then
    echo "GenApp core checkout became dirty during generation:" >&2
    git status --short >&2
    exit 1
fi

cd "$gz_dir"
version_dir="output/$generate_language/etc"
if [[ "$generate_mode" = "all" ]]; then
    version_dir="output/html5/etc"
fi
mkdir -p "$version_dir"
cat > "$version_dir/genapp_core_version.json" <<EOF
{
  "core_dir": "$core_dir",
  "branch": "$branch",
  "commit": "$required_commit",
  "generate_mode": "$generate_mode",
  "generate_language": "$generate_language",
  "generated_at_utc": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF

cd "$core_dir"
overlay verify "$required_commit"
sha256sum --quiet -c /opt/pin/overlay.sha256
echo "Generated $gz_dir with GenApp core $required_commit"
REMOTE
}
send_update | ssh "$host" docker exec -i "$container_id_before" \
    flock -n -o -E "$lock_conflict_status" "$core_dir/.git/zazzie3-update.lock" \
    bash -s --
remote_status=$?
set -e

if [[ "$remote_status" -eq "$lock_conflict_status" ]]; then
    echo "Another Zazzie3 core update is already running; refusing concurrent deployment." >&2
    exit 1
fi
if [[ "$remote_status" -ne 0 ]]; then
    exit "$remote_status"
fi

container_id_after="$(ssh "$host" docker inspect --format '{{.Id}}' "$container")"
if [[ "$container_id_after" != "$container_id_before" ]]; then
    echo "Container identity changed during GACPU; before=$container_id_before after=$container_id_after" >&2
    exit 1
fi

echo "Verified unchanged container identity: $container_id_after"
trap - EXIT
