#!/usr/bin/env bash
# .agent/scripts/sitrep_background.sh
# The nightly background checks' results for one root, for the sit-rep
# (issue #644 part (c)). Read-only: it reads the root's result file,
# <background_results>/<root>/results.json, written by
# background_checks.sh, and never runs a check, fetches or writes.
#
#   sitrep_background.sh --root <dir>
#       The root is the session root of <dir> (sitrep_root.sh --dir <dir>):
#       the workspace is `_workspace` in the store, a project its registered
#       name. Prints key=value lines, first `background=<state>`:
#         background=off            no check is switched on for the root
#                                   (`background_checks` absent or `none`;
#                                   the workspace's in .agent/settings.local,
#                                   a project's in .agent/projects.d/<name>),
#                                   or the root is a parent root, which the
#                                   runner never runs; nothing else follows,
#                                   even when an old file is there
#         background=none (no background run recorded)
#                                   checks are on and the root has no
#                                   results.json
#         background=unknown (<why>)
#                                   the root, its settings or the file could
#                                   not be read (a root not decided, an
#                                   invalid project settings file, a
#                                   malformed registry, jq missing,
#                                   background_results not set, results.json
#                                   unreadable, not JSON, schema not 1,
#                                   checks not an object, or a switched-on
#                                   check's entry malformed); no finding
#                                   follows, never read as "no findings"
#         background=ok             then the lines below
#       With ok:
#         background_root=<_workspace or the project's name>
#         background_script=<absolute path of the main checkout's background_checks.sh>
#         background_run=<finished>             the file's newest run end
#         background_age_hours=<n|unknown>      whole hours since then
#         background_stale=yes                  only when that is more than
#                                               STALE_SECONDS (48 hours)
#         background_check=<name>\t<status>\t<started>\t<age hours>\t<reason>
#             one per check switched on now, in the settings' order; status
#             ran, skipped, failed, or missing (switched on, not in the
#             file: added after the last run). A --check run refreshes one
#             check only, so each check has its own start and age.
#         background_finding=<check>\t<id>\t<verdict>\t<first_seen>\t<run date>\t<new|old>\t<title>\t<summary>\t<url>\t<evidence>\t<fingerprint>
#             one per finding of a switched-on check whose status is ran
#             (a skipped or failed check's findings are not this night's).
#             <run date> is the check's start date; new when first_seen is
#             on or after it (a run crossing midnight included), else old.
#             Order: new first, then newest first_seen, ties by id. New ones
#             are always printed; old ones fill up to MAX_FINDINGS (20)
#             lines in all, and `background_findings_more=<k>` counts the
#             rest. <evidence> is the first two entries, `repo@ref: note`,
#             joined by ` | `, with ` (+<k> more)`.
#         background_finding_note=no mark-wrong offer: <why>
#             right after a finding whose id is empty, not a string or holds
#             a control character, or whose fingerprint is not 64 hex
#             digits: its <id> and <fingerprint> are then printed empty.
#         background_findings_more=<k>
#         background_measure=<check>\t<shown>\t<marked_wrong>\t<closed_after>
#             for a switched-on check that wrote a measure of those three
#             whole numbers; any other measure is `<check>\tunknown`.
#       <id> and <fingerprint> are printed exactly as in the file, so the
#       mark-wrong offer matches. Every other value is text from a model and
#       from issue text anyone can write: tabs, newlines and U+2028/U+2029
#       become blanks, other control characters are dropped, and each field
#       is cut at a word at 300 characters (summary 600) with "…". Counts
#       are not printed; they stay in the file.
#
#   sitrep_background.sh --root <dir> --finding <owner/repo#N>
#       The findings of the same file, under the same rules, whose id is
#       <owner/repo>#<N> (the repo compared without regard to case):
#         finding=<check>\t<verdict>\t<run date>\t<summary>
#       Nothing at all for no match, a root with nothing on, or any state
#       that could not be read (--root reports that once, in Problems).
#
# Settings are read from the main checkout (registry_main_checkout), as
# background_checks.sh reads them. SITREP_BACKGROUND_NOW (epoch seconds)
# stands in for the clock, for tests only.
#
# Exit: 0 whenever a state is printed (or, with --finding, nothing); 1 on
# usage.
#
# user-tier: inert -- read-only: prints on stdout and writes nothing, no
# temporary file either; no network call.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
WS_COPY="$(dirname "$(dirname "$SCRIPT_DIR")")"
STALE_SECONDS=172800
MAX_FINDINGS=20
WORKSPACE_ROOT_NAME="_workspace"

usage() {
    echo "usage: sitrep_background.sh --root <dir> [--finding <owner/repo#N>]" >&2
    [[ -n "${1:-}" ]] && echo "  $1" >&2
    exit 1
}

DIR="" FINDING=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --root) [[ $# -ge 2 && -n "$2" ]] || usage "--root needs a directory"; DIR="$2"; shift 2 ;;
        --finding) [[ $# -ge 2 ]] || usage "--finding needs a value"; FINDING="$2"; shift 2 ;;
        -h|--help) usage ;;
        *) usage "unknown argument: $1" ;;
    esac
done
[[ -n "$DIR" ]] || usage "--root is required"
if [[ -n "$FINDING" ]]; then
    [[ "$FINDING" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+#[0-9]+$ ]] \
        || usage "--finding takes owner/repo#N (got '$FINDING')"
fi

# say <state line>: --root prints it; --finding prints nothing for any state
# but a readable file.
say() { [[ -n "$FINDING" ]] || printf '%s\n' "$1"; exit 0; }

# shellcheck source=_settings.sh
source "$SCRIPT_DIR/_settings.sh" 2>/dev/null || say "background=unknown (_settings.sh could not be loaded)"
# shellcheck source=_project_registry.sh
source "$SCRIPT_DIR/_project_registry.sh" 2>/dev/null || say "background=unknown (_project_registry.sh could not be loaded)"

WS_MAIN="$(registry_main_checkout "$WS_COPY")"
WS_MAIN="$(cd "$WS_MAIN" 2>/dev/null && pwd -P)" || WS_MAIN="$WS_COPY"
BG_SCRIPT="$WS_MAIN/.agent/scripts/background_checks.sh"

r="$(bash "$SCRIPT_DIR/sitrep_root.sh" --dir "$DIR" 2>/dev/null)" \
    || say "background=unknown (no root could be decided for $DIR)"
TYPE="$(sed -n 's/^type=//p' <<< "$r")"
PROJECT="$(sed -n 's/^project=//p' <<< "$r")"

# The checks switched on now, as the runner's list_roots reads them.
words=""
if [[ "$TYPE" == workspace ]]; then
    NAME="$WORKSPACE_ROOT_NAME"
    words="$(settings_get "$WS_MAIN" background_checks)" || words=""
elif [[ "$TYPE" == project && -n "$PROJECT" ]]; then
    NAME="$PROJECT"
    rc=0
    entry="$(registry_lookup "$WS_MAIN" "$PROJECT" 2>/dev/null)" || rc=$?
    [[ $rc -eq 2 ]] && say "background=unknown (the project registry is malformed)"
    [[ $rc -eq 0 ]] || say "background=unknown (project $PROJECT is not in the registry)"
    # A parent root is never run (its instances are), whatever its file says.
    [[ "$(cut -f1 <<< "$entry")" == "$REGISTRY_PARENT_TYPE" ]] && say "background=off"
    rc=0
    words="$(project_file_get "$WS_MAIN" "$PROJECT" background_checks 2>/dev/null)" || rc=$?
    [[ $rc -eq 2 ]] && say "background=unknown (the settings file of project $PROJECT is invalid)"
    [[ $rc -eq 0 ]] || words=""
else
    say "background=unknown (the root of $DIR has no type)"
fi
[[ -n "$words" && "$words" != none ]] || say "background=off"

# Split on blanks only (no glob), each name once, in the settings' order.
read -r -a list <<< "$words"
on=()
for c in "${list[@]}"; do
    [[ " ${on[*]-} " == *" $c "* ]] || on+=("$c")
done

command -v jq >/dev/null 2>&1 || say "background=unknown (jq is not installed)"
STORE="$(settings_get "$WS_MAIN" background_results)" || say "background=unknown (background_results is not set)"
[[ "$STORE" == /* ]] || say "background=unknown (background_results is not an absolute path)"
FILE="$STORE/$NAME/results.json"
[[ -e "$FILE" || -L "$FILE" ]] || say "background=none (no background run recorded)"
[[ -f "$FILE" && -r "$FILE" ]] || say "background=unknown (results.json: cannot be read)"

NOW="${SITREP_BACKGROUND_NOW:-}"
[[ "$NOW" =~ ^[0-9]{1,12}$ ]] || NOW="$(date +%s)"
ON_JSON="$(printf '%s\n' "${on[@]}" | jq -R . | jq -sc .)" || say "background=unknown (jq failed)"
WANT_REPO="" WANT_NUM=""
if [[ -n "$FINDING" ]]; then
    WANT_REPO="${FINDING%#*}" WANT_NUM="${FINDING##*#}"
fi

read -r -d '' PROGRAM <<'JQ'
# Text from a model or an issue: tabs, newlines, U+2028/9 to blanks, other
# control characters dropped.
def clean:
  (if type == "string" then . elif . == null then "" else tojson end)
  | explode
  | map(if . == 9 or . == 10 or . == 13 or . == 8232 or . == 8233 then 32
        elif . < 32 or (. >= 127 and . < 160) then empty else . end)
  | implode;
# Cut at a word past $n characters, with an ellipsis.
def cut($n):
  if length > $n then
    (.[:$n] | explode) as $e
    | ([range(0; $e | length) | select($e[.] == 32)] | last) as $i
    | (if $i != null and $i > 0 then $e[:$i] else $e end | implode | sub(" +$"; "")) + "…"
  else . end;
def txt($n): clean | cut($n);
def has_control:
  explode | any(. < 32 or (. >= 127 and . < 160) or . == 8232 or . == 8233);
# Epoch seconds of the runner's ISO time (YYYY-MM-DDTHH:MM:SS with Z or an
# offset), else null.
def epoch:
  if type != "string" then null else
    (capture("^(?<d>[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})(?<z>Z|(?<s>[+-])(?<h>[0-9]{2}):?(?<m>[0-9]{2}))$") // null) as $c
    | if $c == null then null else
        (try (($c.d + "Z") | fromdateiso8601) catch null) as $t
        | if $t == null then null
          elif $c.z == "Z" then $t
          else $t - (if $c.s == "+" then 1 else -1 end) * (($c.h | tonumber) * 3600 + ($c.m | tonumber) * 60)
          end
      end
  end;
def hours: epoch as $t | if $t == null then "unknown" else ((($now - $t) / 3600) | floor | if . < 0 then 0 else . end | tostring) end;
def day: if type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T") then .[:10] else "" end;
def problem:
  if length != 1 then "results.json: not one JSON value"
  else .[0] as $d
    | if ($d | type) != "object" then "results.json: not a JSON object"
      elif $d.schema != 1 then "results.json: schema \($d.schema | tojson | txt(40)), not 1"
      elif ($d.checks | type) != "object" then "results.json: checks is not an object"
      else
        ([$on[] as $c | $d.checks[$c] // empty | select(
            (type != "object") or ((.status | type) != "string")
            or ((.findings // []) | (type != "array") or any(.[]; type != "object")))] | length) as $bad
        | if $bad > 0 then "results.json: a switched-on check's entry is malformed" else null end
      end
  end;

problem as $p
| if $p != null then
    if $finding then empty else "background=unknown (\($p))" end
  else
    .[0] as $d
    # Findings of switched-on checks that ran this night.
    | [ $on[] as $c | ($d.checks[$c] // null) | select(. != null and .status == "ran")
        | (.started | day) as $run
        | (.findings // [])[] | {check: $c, run: $run, f: .} ] as $all
    | if $finding then
        $all[]
        | select((.f.id | type) == "string")
        | (.f.id | capture("^(?<r>.+)#(?<n>[0-9]+)$") // null) as $m
        | select($m != null and ($m.r | ascii_downcase) == ($want_repo | ascii_downcase)
                 and ($m.n | tonumber) == ($want_num | tonumber))
        | "finding=" + ([(.check | txt(300)), (.f.verdict | txt(300)), .run, (.f.summary | txt(600))] | join("\t"))
      else
        "background=ok",
        "background_root=\($root)",
        "background_script=\($script)",
        "background_run=\($d.finished | txt(300))",
        "background_age_hours=\($d.finished | hours)",
        (($d.finished | epoch) as $t | select($t != null and ($now - $t) > $stale) | "background_stale=yes"),
        ( $on[] as $c | ($d.checks[$c] // null) as $e
          | if $e == null then
              "background_check=" + ([($c | txt(100)), "missing", "", "", "switched on, not yet run"] | join("\t"))
            else
              "background_check=" + ([($c | txt(100)), ($e.status | txt(40)), ($e.started | txt(60)),
                                      ($e.started | hours), ($e.reason | txt(300))] | join("\t"))
            end ),
        ( $all
          | map(. + {new: ((.f.first_seen | type) == "string" and .run != "" and .f.first_seen >= .run)})
          | sort_by([(if .new then 0 else 1 end), ((.f.first_seen | clean) | explode | map(-.)),
                     (.f.id | clean)])
          | (map(select(.new)) | length) as $nnew
          | (if $nnew >= $max then $nnew else $max end) as $keep
          | (.[:$keep][]
              | .f as $f
              | (if ($f.id | type) != "string" then "id is not a string"
                 elif $f.id == "" then "id is empty"
                 elif ($f.id | has_control) then "id has a control character"
                 elif ($f | has("fingerprint")) and $f.fingerprint != null
                      and (($f.fingerprint | type) != "string" or ($f.fingerprint | test("^[0-9a-f]{64}$") | not))
                   then "fingerprint is not 64 hex digits"
                 else null end) as $why
              | (if ($f.evidence | type) == "array" then $f.evidence else [] end) as $ev
              | ([$ev[:2][] | ((if type == "object" then "\(.repo | clean)@\(.ref | clean): \(.note | clean)" else clean end) | cut(300))]
                 | join(" | ")) as $evtext
              | ("background_finding=" + ([
                    (.check | txt(100)),
                    (if $why == null then $f.id else "" end),
                    ($f.verdict | txt(300)), ($f.first_seen | txt(300)), .run,
                    (if .new then "new" else "old" end),
                    ($f.title | txt(300)), ($f.summary | txt(600)), ($f.url | txt(300)),
                    ($evtext + (if ($ev | length) > 2 then " (+\(($ev | length) - 2) more)" else "" end)),
                    (if $why == null and ($f.fingerprint | type) == "string" then $f.fingerprint else "" end)
                  ] | join("\t"))),
                (select($why != null) | "background_finding_note=no mark-wrong offer: \($why)")),
            (length - $keep | select(. > 0) | "background_findings_more=\(.)") ),
        ( $on[] as $c | ($d.checks[$c] // null) | select(type == "object" and has("measure")) | .measure as $m
          | if ($m | type) == "object"
               and all(["shown", "marked_wrong", "closed_after"][]; ($m[.] | type) == "number" and $m[.] >= 0 and $m[.] == ($m[.] | floor))
            then "background_measure=" + ([($c | txt(100)), ($m.shown | tostring), ($m.marked_wrong | tostring), ($m.closed_after | tostring)] | join("\t"))
            else "background_measure=\($c | txt(100))\tunknown" end )
      end
  end
JQ

out="$(jq -rs --argjson on "$ON_JSON" --argjson now "$NOW" --argjson stale "$STALE_SECONDS" \
    --argjson max "$MAX_FINDINGS" --arg root "$NAME" --arg script "$BG_SCRIPT" \
    --argjson finding "$([[ -n "$FINDING" ]] && echo true || echo false)" \
    --arg want_repo "$WANT_REPO" --arg want_num "${WANT_NUM:-0}" "$PROGRAM" "$FILE" 2>/dev/null)" \
    || say "background=unknown (results.json: not JSON)"
[[ -z "$out" ]] || printf '%s\n' "$out"
exit 0
