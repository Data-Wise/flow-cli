#!/usr/bin/env zsh
# ══════════════════════════════════════════════════════════════════════════════
# himalaya Adapter Layer — Isolates all himalaya CLI specifics
# ══════════════════════════════════════════════════════════════════════════════
#
# File:         lib/em-himalaya.zsh
# Version:      0.1
# Date:         2026-02-10
#
# Used by:      lib/dispatchers/email-dispatcher.zsh
# Backend:      himalaya CLI v3; v2.2.1 best effort; v1 refused
# Exit codes:   69 = not available or not supported here
#
# Design:       All himalaya-specific command syntax lives HERE.
#               The dispatcher and helpers call _em_hml_* functions only.
#               If himalaya changes CLI args, fix only this file.
#
# ══════════════════════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════════
# CONNECTION CHECK
# ═══════════════════════════════════════════════════════════════════

_em_hml_check() {
    # Verify himalaya is installed and can connect
    # Returns: 0 on success, 1 on failure
    if ! command -v himalaya &>/dev/null; then
        _flow_log_error "himalaya not installed"
        echo "Install: ${_C_CYAN}brew install himalaya${_C_NC} or ${_C_CYAN}cargo install himalaya${_C_NC}"
        return 1
    fi

    # Quick connectivity test (list 1 message)
    if ! himalaya envelope list --page-size 1 &>/dev/null; then
        _flow_log_error "himalaya cannot connect to mailbox"
        echo "Check config: ${_C_CYAN}himalaya account list${_C_NC}"
        return 1
    fi
    return 0
}

# ═══════════════════════════════════════════════════════════════════
# INPUT VALIDATION — MESSAGE ID & FOLDER NAME
# ═══════════════════════════════════════════════════════════════════

_em_validate_msg_id() {
    # Validate message ID is numeric only (Finding 2 — prevents arg injection)
    # Args: message_id
    # Returns: 0 if valid, 1 if invalid
    local msg_id="$1"
    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Message ID is required"
        return 1
    fi
    if [[ ! "$msg_id" =~ ^[0-9]+$ ]]; then
        _flow_log_error "Invalid message ID: must be numeric only"
        return 1
    fi
    return 0
}

_em_validate_folder_name() {
    # Validate folder name to prevent argument injection (Finding 7)
    # Rejects: empty, leading dash, path separators, control chars, >255 chars
    # Args: folder_name
    # Returns: 0 if valid, 1 if invalid
    local name="$1"

    if [[ -z "$name" ]]; then
        _flow_log_error "Folder name cannot be empty"
        return 1
    fi

    if [[ "${#name}" -gt 255 ]]; then
        _flow_log_error "Folder name too long (max 255 chars)"
        return 1
    fi

    # Reject leading dash (would be interpreted as a flag)
    if [[ "$name" == -* ]]; then
        _flow_log_error "Folder name cannot start with a dash"
        return 1
    fi

    # Reject path separators and control characters
    if [[ "$name" == */* || "$name" == *\\* ]]; then
        _flow_log_error "Folder name cannot contain path separators"
        return 1
    fi

    # Reject null bytes (0x00)
    if [[ "$name" == *$'\x00'* ]]; then
        _flow_log_error "Folder name cannot contain control characters"
        return 1
    fi

    # Reject control characters (0x01–0x1F) by checking each byte
    # ZSH regex alternation with literal $'...' requires a variable
    local _ctrl_re=$'[\x01-\x1f]'
    if [[ "$name" =~ $_ctrl_re ]]; then
        _flow_log_error "Folder name cannot contain control characters"
        return 1
    fi

    return 0
}

# ═══════════════════════════════════════════════════════════════════
# VERSION DETECTION — PROGRESSIVE ENHANCEMENT
# ═══════════════════════════════════════════════════════════════════

# Oldest himalaya em works with
typeset -g _EM_HML_MIN_VERSION="2.0.0"

# Session-scoped cache, valid while the binary's path and file time are the same
typeset -g _EM_HML_VERSION=""
typeset -g _EM_HML_VERSION_KEY=""

_em_hml_parse_version() {
    # Read the version out of `himalaya --version` text
    # Args: text, e.g. "himalaya v3.0.0 +imap +smtp" (first line counts)
    # Returns: version on stdout; 1 if the text is not himalaya's
    local line="${1%%$'\n'*}"
    [[ "$line" =~ '^himalaya v?([0-9]+(\.[0-9]+)*)([-+ ]|$)' ]] || return 1
    print -r -- "${match[1]}"
}

_em_hml_version_load() {
    # Set $_EM_HML_VERSION for the himalaya on PATH, asking it only when the
    # binary changed. Call directly, not in $(...), or the cache is lost.
    # Returns: 0 on success, 1 if himalaya is missing, 2 if its version is unreadable
    local bin
    bin=$(whence -p himalaya) || { _em_hml_version_clear_cache; return 1; }

    zmodload -F zsh/stat b:zstat 2>/dev/null
    local -a mtime
    zstat -A mtime +mtime -- "$bin" 2>/dev/null
    local key="${bin}:${mtime[1]}"
    [[ -n "$_EM_HML_VERSION" && "$_EM_HML_VERSION_KEY" == "$key" ]] && return 0

    _em_hml_version_clear_cache
    local version
    version=$(_em_hml_parse_version "$("$bin" --version 2>/dev/null)") || return 2
    _EM_HML_VERSION="$version"
    _EM_HML_VERSION_KEY="$key"
}

_em_hml_version() {
    # Returns: version string (e.g. "3.0.0") on stdout
    _em_hml_version_load || return 1
    echo "$_EM_HML_VERSION"
}

_em_hml_version_gte() {
    # Compare current himalaya version >= min_version (semver, numeric)
    # Correctly handles 1.9.0 vs 1.10.0 (numeric comparison per segment)
    # Args: min_version (e.g. "1.2.0")
    # Returns: 0 if installed version >= min_version, 1 otherwise
    local min_version="$1"
    _em_hml_version_load || return 1
    local current="$_EM_HML_VERSION"

    # Split on '.' into arrays
    local -a cur_parts=( ${(s:.:)current} )
    local -a min_parts=( ${(s:.:)min_version} )

    # Pad shorter array with zeros
    local max_len=$(( ${#cur_parts} > ${#min_parts} ? ${#cur_parts} : ${#min_parts} ))
    local i
    for (( i=1; i<=max_len; i++ )); do
        local cur_seg="${cur_parts[$i]:-0}"
        local min_seg="${min_parts[$i]:-0}"
        if (( cur_seg > min_seg )); then
            return 0
        elif (( cur_seg < min_seg )); then
            return 1
        fi
    done

    # All segments equal — versions are identical, satisfies >=
    return 0
}

_em_require_version() {
    # Gate a feature behind a minimum version requirement
    # Args: min_version, feature_name (for user-friendly error)
    # Returns: 0 if requirement met, 69 with error message if not
    local min_version="$1" feature="$2"
    if ! _em_hml_version_gte "$min_version"; then
        _flow_log_error "em: '$feature' requires himalaya >= $min_version (installed: ${_EM_HML_VERSION:-unknown})"
        echo "Upgrade: ${_C_CYAN}brew upgrade himalaya${_C_NC} or ${_C_CYAN}cargo install --force himalaya${_C_NC}"
        return 69
    fi
    return 0
}

_em_hml_version_clear_cache() {
    # Clear the cached version (called by em doctor --fix or after upgrade)
    _EM_HML_VERSION=""
    _EM_HML_VERSION_KEY=""
}

# ═══════════════════════════════════════════════════════════════════
# ERRORS
# ═══════════════════════════════════════════════════════════════════

# himalaya's two ways to say the account has no IMAP settings
typeset -g _EM_HML_NO_IMAP='has no `imap` block|IMAP config is missing'

_em_hml_problems() {
    # Args: himalaya's JSON output
    # Returns: its error messages, one per line; nothing if it reports none.
    #          `error` + `sources` on failure, `errors` for a partial reply
    print -r -- "$1" | jq -r '
        [.error // empty, (.sources[]?), (.errors[]? | if type == "string" then . else (.error // tojson) end)]
        | .[]' 2>/dev/null
}

_em_hml_run() {
    # Run a himalaya command that changes something. himalaya prints its errors
    # on stdout, so show that output on stderr when the command fails.
    # Args: himalaya arguments...
    # Returns: himalaya's exit code, or 69 (silently) if the account has no IMAP
    local out rc problems
    out=$(himalaya "$@"); rc=$?
    (( rc == 0 )) && return 0
    [[ "$out" =~ $_EM_HML_NO_IMAP ]] && return 69
    problems=$(_em_hml_problems "$out")
    [[ -n "$out" ]] && print -r -- "${problems:-$out}" >&2
    return $rc
}

_em_hml_no_backend() {
    # Args: what was attempted
    # Returns: 69
    _flow_log_error "$1 is not supported on this backend (it needs IMAP)" >&2
    return 69
}

# ═══════════════════════════════════════════════════════════════════
# MESSAGE LISTING
# ═══════════════════════════════════════════════════════════════════

_em_hml_json() {
    # Run a himalaya command with --json and print its reply. himalaya puts
    # errors on stdout too; they go to stderr here, so a caller never mistakes
    # a failure for an empty reply.
    # Args: jq test that a good reply passes, himalaya arguments...
    # Returns: himalaya's exit code (3 = some backends failed, reply is partial),
    #          or 1 if the reply is not what was expected
    local good="$1"; shift
    if ! command -v jq &>/dev/null; then
        _flow_log_error "em needs jq to read himalaya's replies" >&2
        return 1
    fi

    local json rc
    json=$(himalaya "$@"); rc=$?

    local problems
    problems=$(_em_hml_problems "$json")
    [[ -n "$problems" ]] && print -r -- "$problems" >&2

    if ! print -r -- "$json" | jq -e "$good" &>/dev/null; then
        if (( rc == 0 )); then
            _flow_log_error "unexpected output from himalaya $1 $2" >&2
            return 1
        fi
        [[ -z "$problems" && -n "$json" ]] && print -r -- "$json" >&2
        return $rc
    fi
    print -r -- "$json"
    return $rc
}

# Envelopes in the shape the rest of em reads. v2 writes has-attachment and
# message-id, v3 hasAttachment and messageId.
typeset -g _EM_HML_JQ_ENVELOPES='
    def pick(a; b): if has(a) then .[a] else .[b] end;
    [.envelopes[] | {
        id: (.id | tonumber? // .),
        flags: [.flags[]? | (.iana // .raw // "") | ltrimstr("\\") | ltrimstr("$") | select(. != "")
                | (.[:1] | ascii_upcase) + .[1:]],
        subject: (.subject // ""),
        from: {name: .from[0]?.name, addr: .from[0]?.email},
        to: {name: .to[0]?.name, addr: .to[0]?.email},
        date: ((.date // "") | sub("T"; " ")),
        has_attachment: (pick("hasAttachment"; "has-attachment") // false),
        message_id: pick("messageId"; "message-id")
    }]'

_em_hml_envelopes() {
    # Args: himalaya arguments of an envelope command
    # Returns: JSON array of envelopes; exit code of _em_hml_json
    local json rc
    json=$(_em_hml_json '.envelopes | type == "array"' "$@"); rc=$?
    [[ -n "$json" ]] && { print -r -- "$json" | jq "$_EM_HML_JQ_ENVELOPES" || return 1; }
    return $rc
}

_em_hml_list() {
    # List messages in a folder
    # Args: folder (default: INBOX), count (default: 25)
    # Returns: JSON array of envelope objects
    local folder="${1:-INBOX}" count="${2:-25}"
    _em_hml_envelopes envelope list -m "$folder" -s "$count" --has-attachment --json
}

# ═══════════════════════════════════════════════════════════════════
# MESSAGE READING
# ═══════════════════════════════════════════════════════════════════

# Parts of a `message read --json` reply. v3 gives decoded text and html; v2
# gives the MIME tree. No single quotes in here: the fzf preview script puts it
# between single quotes.
typeset -g _EM_HML_JQ_MESSAGE='
    def part(ids; kind): [ids[] as $i | .parts[$i].body | objects | .[kind] // empty] | join("\n");
    def text: if has("text_body") then part(.text_body; "Text") else (.text // "") end;
    def html: if has("text_body") then part(.html_body; "Html") else (.html // "") end;
    def people: map((.email // .address // "") as $a
        | if (.name // "") == "" then $a else "\(.name) <\($a)>" end) | join(", ");
    def two: tostring | if length < 2 then "0" + . else . end;
    def field(n): first(.parts[0].headers[]? | select(.name == n) | .value) // {};
    def headers:
        if has("text_body") then {
            from: (field("from") | .Address?.List? // [] | people),
            to: (field("to") | .Address?.List? // [] | people),
            subject: (field("subject") | .Text? // ""),
            date: (field("date") | .DateTime? // null
                | if . then "\(.year)-\(.month | two)-\(.day | two) \(.hour | two):\(.minute | two)" else "" end)
        } else {
            from: (.headers.from // [] | people),
            to: (.headers.to // [] | people),
            subject: (.headers.subject // .subject // ""),
            date: (.headers.date // .date // "" | sub("T"; " "))
        } end
        | "From: \(.from)\nTo: \(.to)\nSubject: \(.subject)\nDate: \(.date)\n";
    def strip: gsub("<(?<t>script|style|head)\\b.*?</\\k<t>>"; ""; "gix")
        | gsub("<br[^>]*>|</(p|div|tr|li|h[1-6])>"; "\n"; "i") | gsub("<[^>]*>"; "")
        | gsub("&nbsp;"; " ") | gsub("&lt;"; "<") | gsub("&gt;"; ">") | gsub("&quot;"; "\"")
        | gsub("&#39;"; "\u0027") | gsub("&amp;"; "&");
'

_em_hml_html_to_text() {
    # Convert HTML on stdin to plain text on stdout
    if command -v w3m &>/dev/null; then
        w3m -dump -T text/html -I UTF-8 -O UTF-8
    elif command -v lynx &>/dev/null; then
        lynx -stdin -dump -nolist -assume_charset=UTF-8 -display_charset=UTF-8
    elif command -v pandoc &>/dev/null; then
        pandoc -f html -t plain
    else
        jq -Rrs "$_EM_HML_JQ_MESSAGE strip"
    fi
}

_em_hml_raw() {
    # Print a message's source, byte for byte
    # Args: message_id, folder
    local out rc
    # The dot keeps $(...) from dropping the last newlines
    out=$(himalaya message read -m "$2" --raw -- "$1"; rc=$?; print -n .; exit $rc); rc=$?
    if (( rc != 0 )); then
        print -r -- "${out%.}" >&2
        return $rc
    fi
    print -rn -- "${out%.}"
}

_em_hml_read() {
    # Read a single message
    # Args: message_id, format, folder (default: the current one), "seen" to
    #       mark it as read
    #   text   body only; HTML-only mail is converted
    #   plain  From, To, Subject and Date lines, then the same body
    #   html   HTML part, empty if there is none
    #   raw    message source
    # Returns: message content on stdout; himalaya's exit code
    local msg_id="$1" fmt="${2:-plain}" folder="${3:-${FLOW_EMAIL_FOLDER:-INBOX}}"
    if [[ "$fmt" == raw ]]; then
        _em_hml_raw "$msg_id" "$folder"
        return
    fi

    local -a seen=()
    [[ "$4" == seen ]] && seen=(--seen)
    local json rc
    json=$(_em_hml_json 'has("text_body") or has("text")' \
        message read -m "$folder" "${seen[@]}" --json -- "$msg_id"); rc=$?
    [[ -z "$json" ]] && return $rc

    if [[ "$fmt" == html ]]; then
        print -r -- "$json" | jq -r "$_EM_HML_JQ_MESSAGE html"
        return
    fi
    [[ "$fmt" == plain ]] && print -r -- "$json" | jq -r "$_EM_HML_JQ_MESSAGE headers"
    local body
    body=$(print -r -- "$json" | jq -r "$_EM_HML_JQ_MESSAGE text")
    if [[ -z "${body//[[:space:]]/}" ]]; then
        body=$(print -r -- "$json" | jq -r "$_EM_HML_JQ_MESSAGE html" | _em_hml_html_to_text)
    fi
    print -r -- "$body"
}

# ═══════════════════════════════════════════════════════════════════
# COMPOSE & REPLY — INTERACTIVE (opens $EDITOR)
# ═══════════════════════════════════════════════════════════════════

_em_hml_send() {
    # Compose new message interactively (opens $EDITOR)
    # Args: body_lines... (optional, pre-fills body via [BODY] positional arg)
    # If body provided, $EDITOR opens with body pre-populated
    # If no args, $EDITOR opens with blank body
    if [[ $# -gt 0 ]]; then
        himalaya message write "$@"
    else
        himalaya message write
    fi
}

_em_hml_reply() {
    # Reply to message interactively (opens $EDITOR)
    # Args: message_id, body (optional AI draft), reply_all (bool)
    # Returns: 0 = sent, 1 = error, 2 = user discarded
    #
    # himalaya exits 0 for both "Send" and "Discard" — we use script(1)
    # to capture terminal output and detect which action the user chose.
    #
    # Security (Finding 2): validate msg_id is numeric before use
    # Security (Finding 5): body passed via temp file, not positional arg
    # Security (Finding 14): tmplog via mktemp + chmod 0600 + trap cleanup
    local msg_id="$1" body="$2" reply_all="${3:-false}"

    # Finding 2: validate message ID
    if ! _em_validate_msg_id "$msg_id"; then
        return 1
    fi

    local -a flags=()
    [[ "$reply_all" == "true" ]] && flags+=(--all)

    # Finding 14: use mktemp for log file, restrict permissions
    # Uses ZSH always block for cleanup (trap RETURN is not supported in ZSH)
    local tmplog
    tmplog=$(mktemp "${TMPDIR:-/tmp}/em-reply-XXXXXX.log")
    chmod 0600 "$tmplog"

    {
        if [[ -n "$body" ]]; then
            # Finding 5: pass body via temp file instead of positional arg
            # Prevents body content from being interpreted as himalaya flags
            local tmpbody
            tmpbody=$(mktemp "${TMPDIR:-/tmp}/em-body-XXXXXX")
            chmod 0600 "$tmpbody"
            printf '%s' "$body" > "$tmpbody"
            # himalaya reads body from stdin when no positional body arg is given
            script -q "$tmplog" sh -c "himalaya message reply ${(j: :)${(@q)flags}} '$msg_id' < '$tmpbody'"
            rm -f "$tmpbody"
        else
            script -q "$tmplog" himalaya message reply "${flags[@]}" "$msg_id"
        fi
    } always {
        local _reply_discard=false
        if grep -aq "Discard" "$tmplog" 2>/dev/null; then
            _reply_discard=true
        fi
        rm -f "$tmplog"
        if [[ "$_reply_discard" == true ]]; then
            return 2
        fi
    }
}

_em_hml_forward() {
    # Forward message interactively (opens $EDITOR)
    # Args: message_id, body (optional forwarding note)
    # Returns: 0 = sent, 1 = error, 2 = user discarded
    #
    # Uses same script(1) + always-block pattern as _em_hml_reply
    local msg_id="$1" body="$2"

    if ! _em_validate_msg_id "$msg_id"; then
        return 1
    fi

    local tmplog
    tmplog=$(mktemp "${TMPDIR:-/tmp}/em-forward-XXXXXX.log")
    chmod 0600 "$tmplog"

    {
        if [[ -n "$body" ]]; then
            local tmpbody
            tmpbody=$(mktemp "${TMPDIR:-/tmp}/em-fwd-body-XXXXXX")
            chmod 0600 "$tmpbody"
            printf '%s' "$body" > "$tmpbody"
            script -q "$tmplog" sh -c "himalaya message forward '$msg_id' < '$tmpbody'"
            rm -f "$tmpbody"
        else
            script -q "$tmplog" himalaya message forward "$msg_id"
        fi
    } always {
        local _fwd_discard=false
        if grep -aq "Discard" "$tmplog" 2>/dev/null; then
            _fwd_discard=true
        fi
        rm -f "$tmplog"
        if [[ "$_fwd_discard" == true ]]; then
            return 2
        fi
    }
}

# ═══════════════════════════════════════════════════════════════════
# TEMPLATE SUBSYSTEM — NON-INTERACTIVE (for scripting/batch)
# ═══════════════════════════════════════════════════════════════════

_em_hml_template_reply() {
    # Get reply template as MML (no $EDITOR, for scripting/batch)
    # Args: message_id, reply_all (bool)
    # Returns: MML template on stdout (headers + empty body)
    local msg_id="$1" reply_all="${2:-false}"
    if [[ "$reply_all" == "true" ]]; then
        himalaya template reply --all "$msg_id" 2>/dev/null
    else
        himalaya template reply "$msg_id" 2>/dev/null
    fi
}

_em_hml_template_write() {
    # Get compose template as MML (no $EDITOR, for scripting)
    # Returns: MML template on stdout
    himalaya template write 2>/dev/null
}

_em_hml_template_forward() {
    # Get forward template as MML (no $EDITOR, for scripting/batch)
    # Args: message_id
    # Returns: MML template on stdout (headers + forwarded content)
    local msg_id="$1"
    himalaya template forward "$msg_id" 2>/dev/null
}

_em_hml_template_send() {
    # Send MML template from stdin (no $EDITOR)
    # Used for batch/non-interactive send after AI draft + user confirm
    himalaya template send 2>/dev/null
}

# ═══════════════════════════════════════════════════════════════════
# SEARCH
# ═══════════════════════════════════════════════════════════════════

_em_hml_search() {
    # Search message subjects on the server
    # Args: query (matched as one phrase), folder (default: INBOX)
    # Returns: JSON array of matching envelopes, 100 at most
    local query="${1//$'\n'/ }" folder="${2:-INBOX}"
    query="${query//\\/\\\\}"
    query="${query//\"/\\\"}"
    if _em_hml_version_gte "3.0.0"; then
        query="subject:\"$query\""
    else
        # v2 reads a lowercase "order by" as its sort clause, even in quotes
        query="subject \"${query//order by/Order by}\""
    fi
    # The query goes last: v2 takes any option after it as part of the query
    _em_hml_envelopes envelope search -m "$folder" -s 100 --has-attachment --json "$query"
}

# ═══════════════════════════════════════════════════════════════════
# FOLDER MANAGEMENT
# ═══════════════════════════════════════════════════════════════════

_em_hml_mailboxes() {
    # List mailboxes as himalaya's JSON; exit code of _em_hml_json
    _em_hml_json '.mailboxes | type == "array"' mailbox list --json
}

_em_hml_folders() {
    # List available mail folders
    # Returns: folder names on stdout, one per line; exit code of _em_hml_mailboxes
    local json rc
    json=$(_em_hml_mailboxes); rc=$?
    [[ -n "$json" ]] && print -r -- "$json" | jq -r '.mailboxes[].name'
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# HEADERS
# ═══════════════════════════════════════════════════════════════════

_em_hml_headers() {
    # Print a message's headers, without the body
    # Args: message_id, folder (default: INBOX)
    local raw rc
    raw=$(_em_hml_raw "$1" "${2:-INBOX}"); rc=$?
    (( rc == 0 )) || return $rc
    # Mail from a server ends its lines with CRLF
    print -r -- "$raw" | awk '{ sub(/\r$/, "") } /^$/ { exit } { print }'
}

# ═══════════════════════════════════════════════════════════════════
# QUICK COUNTS
# ═══════════════════════════════════════════════════════════════════

_em_hml_unread_count() {
    # Get unread count for a folder
    # Args: folder (default: INBOX)
    # Returns: integer count on stdout (1000 at most); nothing on failure
    local folder="${1:-INBOX}" json rc
    local query="not flag seen"
    _em_hml_version_gte "3.0.0" && query="is:unread"
    json=$(_em_hml_envelopes envelope search -m "$folder" -s 1000 --json "$query"); rc=$?
    [[ -n "$json" ]] && print -r -- "$json" | jq length
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# ATTACHMENTS
# ═══════════════════════════════════════════════════════════════════

_em_hml_attachments() {
    # Download attachments from a message in the current folder
    # Args: message_id, output_dir (default: .), attachment ids (default: all)
    # Returns: the saved paths, one per line; 1 if there was nothing to save.
    #          himalaya renames a file whose name is taken ("a (1).pdf").
    local msg_id="$1" out_dir="${2:-.}"; shift; (( $# )) && shift
    _em_validate_msg_id "$msg_id" >&2 || return 1
    out_dir="${out_dir:A}"

    local json rc
    json=$(_em_hml_json '.attachments | type == "array"' \
        attachment download -m "${FLOW_EMAIL_FOLDER:-INBOX}" -d "$out_dir" --json -- "$msg_id" "$@"); rc=$?
    [[ -n "$json" ]] || return $rc

    local -a saved
    saved=("${(@f)$(print -r -- "$json" | jq -r '.attachments[].path // empty')}")
    saved=("${(@)saved:#}")
    if [[ ${#saved} -eq 0 ]]; then
        (( rc )) && return $rc
        _flow_log_error "No attachments on email #${msg_id}" >&2
        return 1
    fi
    # The names come from the sender
    local file
    for file in "${saved[@]}"; do
        if [[ "${file:A}" != "${out_dir%/}"/* ]]; then
            _flow_log_error "himalaya saved a file outside $out_dir: $file" >&2
            return 1
        fi
    done
    print -rl -- "${saved[@]}"
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# FLAGS
# ═══════════════════════════════════════════════════════════════════

_em_hml_flags() {
    # Add or remove a flag on a message in the current folder
    # Args: action (add|remove), message_id, flag
    # Returns: himalaya's exit code; its error goes to stderr
    local action="$1" msg_id="$2" flag="${(L)3}"
    _em_hml_run flag "$action" -m "${FLOW_EMAIL_FOLDER:-INBOX}" -f "$flag" -- "$msg_id"
}

# ═══════════════════════════════════════════════════════════════════
# DELETE / MOVE / EXPUNGE
# ═══════════════════════════════════════════════════════════════════

_em_hml_message_ids_ok() {
    # himalaya hands ids to the server as given, and there "1:*" means every message
    # Args: IDs...
    [[ $# -gt 0 ]] || return 1
    local id
    for id in "$@"; do
        _em_validate_msg_id "$id" >&2 || return 1
    done
}

_em_hml_trash_folder() {
    # Find the account's trash folder: $FLOW_EMAIL_TRASH_FOLDER, else the folder
    # the server marks as trash, else one named "Trash"
    # Returns: name on stdout; 69 if there is none to be found
    if [[ -n "$FLOW_EMAIL_TRASH_FOLDER" ]]; then
        print -r -- "$FLOW_EMAIL_TRASH_FOLDER"
        return 0
    fi
    local json name
    json=$(_em_hml_mailboxes) || return $?
    name=$(print -r -- "$json" | jq -r '
        [(.mailboxes[] | select((.role // "" | ascii_downcase) == "trash")),
         (.mailboxes[] | select(.name == "Trash"))][0].name // empty')
    if [[ -z "$name" ]]; then
        _flow_log_error "Cannot tell which folder is the trash" >&2
        echo "Set it: export FLOW_EMAIL_TRASH_FOLDER=\"<folder>\" (em folders lists them)" >&2
        return 69
    fi
    print -r -- "$name"
}

_em_hml_delete() {
    # Move message(s) to the trash folder. Not `himalaya message delete`: that
    # erases for good when the message is already in the trash.
    # Args: folder, IDs...
    local folder="$1" trash; shift
    _em_hml_message_ids_ok "$@" || return 1
    if [[ "$folder" == "INBOX" && -z "$FLOW_EMAIL_TRASH_FOLDER" ]] && _em_hml_version_gte "3.0.0"; then
        # v3 finds the trash itself, which saves a call; v2 needs the name
        trash="trash"
    else
        trash=$(_em_hml_trash_folder) || return $?
        if [[ "$folder" == "$trash" ]]; then
            _flow_log_error "Already in the trash. To erase for good: em delete --folder \"$trash\" --purge" >&2
            return 1
        elif [[ "${(L)folder}" == "${(L)trash}" || "${(L)folder}" == "trash" ]]; then
            # Same folder or another one? IDs differ between folders, so do not
            # suggest a purge
            _flow_log_error "Not deleted: the trash folder is \"$trash\", and \"$folder\" may be another name for it" >&2
            return 1
        fi
    fi
    _em_hml_move "$folder" "$trash" "$@"
}

_em_hml_purge() {
    # Erase message(s) in the trash folder for good
    # Args: trash folder, IDs...
    # Returns: 0 only if himalaya says it deleted them. Outside the trash it
    #          moves them there instead.
    local folder="$1" json rc action; shift
    _em_hml_message_ids_ok "$@" || return 1
    json=$(_em_hml_json 'has("action")' message delete -m "$folder" --json -- "$@"); rc=$?
    (( rc == 0 )) || return $rc
    action=$(print -r -- "$json" | jq -r .action)
    if [[ "$action" == "deleted" ]]; then
        _em_hml_all_done "Erased" "$folder" "$json" "$@"
        return $?
    fi
    _flow_log_error "Not erased: himalaya reports \"$action\" for $folder" >&2
    return 1
}

_em_hml_all_done() {
    # himalaya exits 0 on IMAP even when no ID matched; its reply has the count
    # (v3 `count`, v2 only the sentence "2 messages successfully moved")
    # Args: verb, folder, reply, IDs...
    # Returns: 1 if the count is known and is 0, 3 if only some were done
    local verb="$1" folder="$2" count; shift 2
    count=$(print -r -- "$1" | jq -r '
        .count // (.message // "" | if startswith("No message") then 0 else (capture("^(?<n>[0-9]+) ").n // empty) end)'); shift
    local -aU ids; ids=("$@")
    [[ "$count" == <-> ]] && (( count < ${#ids} )) || return 0
    _flow_log_error "$verb $count of ${#ids} email(s); the others are not in $folder" >&2
    (( count == 0 )) && return 1
    return 3
}

_em_hml_move() {
    # Move message(s) between folders
    # Args: source_folder, target_folder, IDs...
    # Returns: 0 only if himalaya moved all of them; 3 if it moved some
    local src="$1" dst="$2" json rc; shift 2
    _em_hml_message_ids_ok "$@" || return 1
    json=$(_em_hml_json '(.message // .count) != null' message move -f "$src" -t "$dst" --json -- "$@"); rc=$?
    # v3 exits 3 whether it moved some or none; only the count tells
    (( rc == 0 || rc == 3 )) || return $rc
    [[ -n "$json" ]] || return 1
    _em_hml_all_done "Moved" "$src" "$json" "$@" || return $?
    return $rc
}

_em_hml_expunge() {
    # Permanently remove ALL messages flagged as Deleted from a folder,
    # including those another mail client flagged
    # Args: folder
    # Returns: 69 if the account has no IMAP
    local folder="$1" rc
    _em_hml_run imap expunge -- "$folder"; rc=$?
    (( rc == 69 )) && _em_hml_no_backend "Expunge"
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# IMAP IDLE (WATCH)
# ═══════════════════════════════════════════════════════════════════

_em_hml_idle() {
    # Start IMAP IDLE watch (blocking)
    # Args: folder (default: INBOX)
    local folder="${1:-INBOX}"
    himalaya message watch --folder "$folder" 2>/dev/null
}

# ═══════════════════════════════════════════════════════════════════
# MML INJECTION HELPER
# ═══════════════════════════════════════════════════════════════════

_em_mml_inject_body() {
    # Inject body text into an MML template
    # MML format: headers then blank line then body
    # Args: mml_template, body_text
    local mml="$1" body="$2"

    # Split on first blank line: headers before, existing body after
    # Uses ZSH parameter expansion instead of awk (which breaks on multiline -v)
    local headers="" existing_body="" found_break=false
    while IFS= read -r line; do
        if [[ "$found_break" == false ]]; then
            if [[ -z "$line" ]]; then
                found_break=true
            else
                headers+="$line"$'\n'
            fi
        else
            existing_body+="$line"$'\n'
        fi
    done <<< "$mml"

    # Reconstruct: headers + blank line + injected body + existing body
    printf '%s\n%s\n%s\n' "$headers" "$body" "$existing_body"
}

# ═══════════════════════════════════════════════════════════════════
# FOLDER CRUD — with -- terminator to prevent arg injection (Finding 7)
# ═══════════════════════════════════════════════════════════════════

_em_hml_folder_create() {
    # Create a new mail folder
    # Args: folder_name
    # Security: validates name, uses -- terminator before user-supplied name
    local name="$1"
    if ! _em_validate_folder_name "$name"; then
        return 1
    fi
    local rc
    if _em_hml_version_gte "3.0.0"; then
        _em_hml_run mailbox create -- "$name"; rc=$?
    else
        _em_hml_run imap create -- "$name"; rc=$?
    fi
    (( rc == 69 )) && _em_hml_no_backend "Creating a folder"
    return $rc
}

_em_hml_folder_delete() {
    # Delete a mail folder
    # Args: folder_name
    # Security: validates name, uses -- terminator before user-supplied name
    #
    # Never pass the name to `himalaya mailbox delete`: it looks the name up in
    # the config's mailbox.alias and the server's roles first, so with
    # alias.archive = "All Mail" deleting "Archive" deletes "All Mail".
    # `imap delete` takes the exact name. Without IMAP, v3 deletes by id.
    local name="$1"
    if ! _em_validate_folder_name "$name"; then
        return 1
    fi

    local rc
    _em_hml_run imap delete -- "$name"; rc=$?
    (( rc == 69 )) || return $rc
    if ! _em_hml_version_gte "3.0.0"; then
        _em_hml_no_backend "Deleting a folder"
        return 69
    fi

    local json
    json=$(_em_hml_mailboxes) || return $?
    local -a found
    found=("${(@f)$(print -r -- "$json" | jq -r --arg n "$name" '.mailboxes[] | select(.name == $n) | .id')}")
    if [[ -z "${found[1]}" ]]; then
        _flow_log_error "Folder not found: $name" >&2
        return 1
    fi
    # Two folders with this name, or an id that could be read as an alias
    # (himalaya ignores case when it looks up aliases)
    if (( ${#found} > 1 )) || [[ "${(L)found[1]}" == "${(L)name}" ]]; then
        _flow_log_error "Cannot tell himalaya exactly which folder to delete: $name" >&2
        echo "Delete it in your mail client instead." >&2
        return 69
    fi
    _em_hml_run mailbox delete -- "${found[1]}"
}

# ═══════════════════════════════════════════════════════════════════
# ATTACHMENT OPERATIONS
# ═══════════════════════════════════════════════════════════════════

_em_hml_attachment_list() {
    # List attachments of a message in the current folder
    # Args: message_id
    # Returns: JSON array of {id, filename, mime_type, size}; exit code of _em_hml_json
    local msg_id="$1" json rc
    _em_validate_msg_id "$msg_id" >&2 || return 1
    json=$(_em_hml_json '.attachments | type == "array"' \
        attachment list -m "${FLOW_EMAIL_FOLDER:-INBOX}" --json -- "$msg_id"); rc=$?
    [[ -n "$json" ]] && print -r -- "$json" | jq -c '[.attachments[] | {id, filename, mime_type: .mime, size}]'
    return $rc
}

_em_hml_attachment_download() {
    # Download the attachment(s) with this name to a directory
    # Args: message_id, filename, output_dir
    # Returns: the saved paths, one per line; 1 if the message has no such file
    local msg_id="$1" file="$2" out_dir="${3:-.}" json
    json=$(_em_hml_attachment_list "$msg_id") || return $?
    local -a found
    found=("${(@f)$(print -r -- "$json" | jq -r --arg f "$file" '.[] | select(.filename == $f) | .id')}")
    found=("${(@)found:#}")
    [[ ${#found} -gt 0 ]] || return 1
    _em_hml_attachments "$msg_id" "$out_dir" "${found[@]}"
}

# ═══════════════════════════════════════════════════════════════════
# ENVELOPE WATCH (non-blocking wrapper for IMAP IDLE)
# ═══════════════════════════════════════════════════════════════════

_em_hml_watch() {
    # Watch a folder for new messages via IMAP IDLE (blocking)
    # Args: folder (default: INBOX)
    # Named _em_hml_watch to distinguish from the older _em_hml_idle
    local folder="${1:-INBOX}"
    himalaya envelope watch --folder "$folder" 2>/dev/null
}
