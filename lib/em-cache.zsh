#!/usr/bin/env zsh
# ══════════════════════════════════════════════════════════════════════════════
# Email Cache Manager — TTL-based AI result caching
# ══════════════════════════════════════════════════════════════════════════════
#
# File:         lib/em-cache.zsh
# Version:      0.2
# Date:         2026-02-10
#
# Used by:      lib/em-ai.zsh, lib/dispatchers/email-dispatcher.zsh
#
# Structure:
#   .flow/email-cache/          (project-local, gitignored)
#     summaries/<hash>.txt      1-line summary
#     classifications/<hash>.txt category name
#     drafts/<hash>.txt         draft response
#     schedules/<hash>.json     extracted dates
#
# ══════════════════════════════════════════════════════════════════════════════

# TTL values (seconds)
typeset -gA _EM_CACHE_TTL=(
    [summaries]=86400       # 24 hours — summaries don't change
    [classifications]=86400 # 24 hours — classification is stable
    [drafts]=3600           # 1 hour — drafts might need refreshing
    [schedules]=86400       # 24 hours
    [unread]=60             # 1 minute — unread count changes often
    [undo_state]=3600       # 1 hour — undo window for last star/flag/move action
    [recent_folders]=2592000 # 30 days — recently-used move destinations persist
)

# ═══════════════════════════════════════════════════════════════════
# CACHE DIRECTORY
# ═══════════════════════════════════════════════════════════════════

_em_cache_dir() {
    # Get cache directory (project-local if in project, else global)
    local project_root=""
    if typeset -f _flow_find_project_root &>/dev/null; then
        project_root=$(_flow_find_project_root 2>/dev/null)
    fi

    if [[ -n "$project_root" && -d "$project_root/.flow" ]]; then
        echo "$project_root/.flow/email-cache"
    else
        echo "${FLOW_DATA_DIR}/email-cache"
    fi
}

# ═══════════════════════════════════════════════════════════════════
# CACHE KEY GENERATION
# ═══════════════════════════════════════════════════════════════════

_em_cache_key() {
    # Generate filesystem-safe cache key from message ID
    # Uses md5 hash to avoid special characters
    local msg_id="$1"
    echo "$msg_id" | md5 -q 2>/dev/null || echo "$msg_id" | md5sum 2>/dev/null | cut -d' ' -f1
}

_em_cache_msg_id() {
    # IDs repeat across folders, so outside INBOX the folder is part of the name
    # Args: message_id, folder (default: the folder em reads)
    local folder="${2:-${FLOW_EMAIL_FOLDER:-INBOX}}"
    [[ "$folder" == INBOX ]] && print -r -- "$1" || print -r -- "$folder/$1"
}

_em_cache_mtime() {
    # Portable file mtime in epoch seconds. GNU `stat -c %Y` (Linux) is tried
    # FIRST, BSD `stat -f %m` (macOS) second — order matters: on Linux
    # `stat -f %m FILE` treats `-f` as --file-system and prints a filesystem
    # block for FILE to stdout while erroring on `%m`, so a BSD-first chain
    # captures BOTH outputs and corrupts the mtime (cache then looks expired —
    # the email cache silently never worked on Linux). `stat -c %Y` fails
    # cleanly on macOS (illegal option, empty stdout), so GNU-first is safe
    # on both platforms.
    stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0
}

# ═══════════════════════════════════════════════════════════════════
# CACHE READ/WRITE
# ═══════════════════════════════════════════════════════════════════

_em_cache_get() {
    # Get cached result if fresh (within TTL)
    # Args: operation (summaries|classifications|drafts|schedules|unread), key
    # Returns: cached content on stdout, exit 0 if hit, 1 if miss
    local operation="$1" cache_id="$2"
    local cache_base="$(_em_cache_dir)/$operation"
    local key=$(_em_cache_key "$cache_id")
    local cache_file="$cache_base/$key.txt"

    [[ ! -f "$cache_file" ]] && return 1

    # Check TTL
    local ttl="${_EM_CACHE_TTL[$operation]:-3600}"
    local file_mod
    file_mod=$(_em_cache_mtime "$cache_file")
    local now=$(date +%s)
    local file_age=$(( now - file_mod ))

    if (( file_age > ttl )); then
        rm -f "$cache_file"
        return 1
    fi

    cat "$cache_file"
    return 0
}

_em_cache_set() {
    # Write result to cache
    # Args: operation, key, content
    local operation="$1" cache_id="$2" content="$3"
    local cache_base="$(_em_cache_dir)/$operation"
    local key=$(_em_cache_key "$cache_id")

    [[ ! -d "$cache_base" ]] && mkdir -p "$cache_base"
    print -r -- "$content" > "$cache_base/$key.txt"

    # Enforce size cap after write (background, non-blocking)
    _em_cache_enforce_cap &>/dev/null &
}

# ═══════════════════════════════════════════════════════════════════
# CACHE INVALIDATION
# ═══════════════════════════════════════════════════════════════════

_em_cache_invalidate() {
    # Invalidate cache for a message (all operations)
    local cache_id="$1"
    local cache_base="$(_em_cache_dir)"
    local key=$(_em_cache_key "$cache_id")

    for op_dir in "$cache_base"/*(N/); do
        rm -f "$op_dir/$key.txt"
    done
}

# ═══════════════════════════════════════════════════════════════════
# UNDO STATE — single-step undo of the last star/flag/move action
# ═══════════════════════════════════════════════════════════════════
#
# Record format (pipe-delimited, one line): action|arg1|arg2|... (ids are space-separated)
#   star|<ids>|<folder>       undo = re-toggle same ids (symmetric)
#   flag|<ids>|<folder>       undo = unflag same ids
#   unflag|<ids>|<folder>     undo = flag same ids
#   move|<src>|<dst>|<ids>    undo = move dst->src; ids are Message-IDs
#
# Explicitly capped at one step — recording a new action overwrites the
# previous one, no multi-level stack.

_em_undo_record() {
    # Args: action, ...args, then a literal "--" separator, then ids...
    # Simpler form used by callers: _em_undo_record "star" "$ids_string" "$folder"
    #                                _em_undo_record "move" "$src" "$dst" "$ids_string"
    local action="$1"; shift
    local payload="$action"
    local part
    for part in "$@"; do
        payload="${payload}|${part}"
    done
    _em_cache_set "undo_state" "last" "$payload"
}

_em_undo_get() {
    _em_cache_get "undo_state" "last"
}

_em_undo_clear() {
    local cache_base="$(_em_cache_dir)/undo_state"
    local key=$(_em_cache_key "last")
    rm -f "$cache_base/$key.txt"
}

# ═══════════════════════════════════════════════════════════════════
# RECENT FOLDERS — last N=3 move destinations, most-recent-first
# ═══════════════════════════════════════════════════════════════════

_em_recent_folders_add() {
    # Args: folder — push to front, dedup, cap at 3
    local folder="$1"
    [[ -z "$folder" ]] && return 0

    local existing
    existing=$(_em_cache_get "recent_folders" "list" 2>/dev/null)

    local -a folders=("$folder")
    local line
    while IFS= read -r line; do
        [[ -z "$line" || "$line" == "$folder" ]] && continue
        folders+=("$line")
    done <<< "$existing"

    # Cap at 3
    (( ${#folders[@]} > 3 )) && folders=("${folders[@]:0:3}")

    local joined
    joined=$(printf '%s\n' "${folders[@]}")
    _em_cache_set "recent_folders" "list" "$joined"
}

_em_recent_folders_get() {
    _em_cache_get "recent_folders" "list" 2>/dev/null
}

_em_cache_clear() {
    # Clear entire cache (AI results + version cache)
    local cache_base="$(_em_cache_dir)"
    if [[ -d "$cache_base" ]]; then
        local size
        size=$(du -sh "$cache_base" 2>/dev/null | awk '{print $1}')
        rm -rf "$cache_base"
        _flow_log_success "Email cache cleared ($size freed)"
    else
        _flow_log_info "No email cache to clear"
    fi

    # Also clear himalaya version cache (adapter layer)
    if typeset -f _em_hml_version_clear_cache &>/dev/null; then
        _em_hml_version_clear_cache
    fi
}

# ═══════════════════════════════════════════════════════════════════
# CACHE PRUNING — remove expired entries
# ═══════════════════════════════════════════════════════════════════

_em_cache_prune() {
    # Sweep all expired entries across all categories
    # Returns: number of files pruned
    local cache_base="$(_em_cache_dir)"
    [[ ! -d "$cache_base" ]] && return 0

    local pruned=0
    local now=$(date +%s)
    local op_name ttl file_mod

    for op_dir in "$cache_base"/*(N/); do
        op_name="${op_dir:t}"
        ttl="${_EM_CACHE_TTL[$op_name]:-3600}"

        for cache_file in "$op_dir"/*.txt(N); do
            file_mod=$(_em_cache_mtime "$cache_file")
            if (( (now - file_mod) > ttl )); then
                rm -f "$cache_file"
                (( pruned++ ))
            fi
        done
    done

    echo "$pruned"
}

# ═══════════════════════════════════════════════════════════════════
# CACHE SIZE CAP — LRU eviction when over limit
# ═══════════════════════════════════════════════════════════════════

_em_cache_enforce_cap() {
    # Evict oldest files when cache exceeds FLOW_EMAIL_CACHE_MAX_MB
    # Default: 50 MB. Set to 0 to disable.
    local max_mb="${FLOW_EMAIL_CACHE_MAX_MB:-50}"
    (( max_mb == 0 )) && return 0

    local cache_base="$(_em_cache_dir)"
    [[ ! -d "$cache_base" ]] && return 0

    local max_kb=$(( max_mb * 1024 ))
    local current_kb
    current_kb=$(du -sk "$cache_base" 2>/dev/null | awk '{print $1}')
    (( current_kb <= max_kb )) && return 0

    # Evict oldest files first (LRU)
    local evicted=0
    local files_by_age
    # Null-delimited find/read + tab-separated mtime<TAB>path + `cut -f2-` so
    # paths containing spaces survive the sort (the prior `awk '{print $2}'`
    # truncated them). Cache files are hash-named .txt, so this is defensive.
    files_by_age=("${(@f)$(
        find "$cache_base" -name '*.txt' -print0 2>/dev/null | while IFS= read -r -d '' _f; do
            print -r -- "$(_em_cache_mtime "$_f")"$'\t'"$_f"
        done | sort -n | cut -f2-)}")

    for old_file in "${files_by_age[@]}"; do
        [[ -z "$old_file" ]] && continue
        rm -f "$old_file"
        (( evicted++ ))
        current_kb=$(du -sk "$cache_base" 2>/dev/null | awk '{print $1}')
        (( current_kb <= max_kb )) && break
    done

    (( evicted > 0 )) && _flow_log_info "Cache cap: evicted $evicted old entries (limit: ${max_mb}MB)"
}

# ═══════════════════════════════════════════════════════════════════
# CACHE STATS — enhanced with age/expiry info
# ═══════════════════════════════════════════════════════════════════

_em_cache_stats() {
    # Show cache statistics with expiry and cap info
    local cache_base="$(_em_cache_dir)"
    if [[ ! -d "$cache_base" ]]; then
        echo -e "  ${_C_DIM}No cache${_C_NC}"
        return
    fi

    local total_size
    total_size=$(du -sh "$cache_base" 2>/dev/null | awk '{print $1}')
    local max_mb="${FLOW_EMAIL_CACHE_MAX_MB:-50}"
    local now=$(date +%s)

    echo -e "${_C_BOLD}Email Cache${_C_NC}  ($total_size total, ${max_mb}MB cap)"
    echo ""

    local grand_total=0 grand_expired=0
    local op_name ttl count expired size file_mod ttl_label expired_str

    for op_dir in "$cache_base"/*(N/); do
        op_name="${op_dir:t}"
        ttl="${_EM_CACHE_TTL[$op_name]:-3600}"
        count=0 expired=0
        size=$(du -sh "$op_dir" 2>/dev/null | awk '{print $1}')

        for cache_file in "$op_dir"/*.txt(N); do
            (( count++ ))
            file_mod=$(_em_cache_mtime "$cache_file")
            (( (now - file_mod) > ttl )) && (( expired++ ))
        done

        if (( ttl >= 86400 )); then
            ttl_label="$(( ttl / 86400 ))d"
        elif (( ttl >= 3600 )); then
            ttl_label="$(( ttl / 3600 ))h"
        else
            ttl_label="${ttl}s"
        fi

        expired_str=""
        (( expired > 0 )) && expired_str="  ${_C_YELLOW}${expired} expired${_C_NC}"

        printf "  %-16s %3s items  %5s  TTL=%s%s\n" "$op_name" "$count" "$size" "$ttl_label" "$expired_str"
        (( grand_total += count ))
        (( grand_expired += expired ))
    done

    echo ""
    if (( grand_expired > 0 )); then
        echo -e "  ${_C_DIM}Run${_C_NC} em cache prune ${_C_DIM}to remove ${grand_expired} expired entries${_C_NC}"
    fi
    echo -e "  ${_C_DIM}Location: $cache_base${_C_NC}"
}

# ═══════════════════════════════════════════════════════════════════
# CACHE WARMING (background)
# ═══════════════════════════════════════════════════════════════════

_em_cache_warm() {
    # Background-warm cache for latest N messages
    # Called by: em dash, em inbox (background)
    # Only warms if AI is available
    local count="${1:-10}"

    # Bail if no AI available
    typeset -f _em_ai_available &>/dev/null || return 0
    [[ -z "$(_em_ai_available)" ]] && return 0

    # Get latest message IDs
    local msg_ids
    msg_ids=($(_em_hml_list INBOX "$count" 2>/dev/null | jq -r '.[].id' 2>/dev/null))

    for msg_id in "${msg_ids[@]}"; do
        # Skip if already cached
        _em_cache_get "summaries" "$msg_id" &>/dev/null && continue

        # Background: classify + summarize
        {
            local content
            content=$(_em_hml_read "$msg_id" plain INBOX 2>/dev/null)
            [[ -z "$content" ]] && continue
            _em_ai_query "classify" "$(_em_ai_classify_prompt)" "$content" "" "$msg_id" &>/dev/null
            _em_ai_query "summarize" "$(_em_ai_summarize_prompt)" "$content" "" "$msg_id" &>/dev/null
        } &
    done
    # Don't wait — let it run in background
}
