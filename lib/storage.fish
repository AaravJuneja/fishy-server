set -g fishy_storage_dir (path resolve --null-out -- (path dirname -- (status filename))/../state/storage | string split0)
set -g fishy_storage_token '(?:[A-Za-z0-9/._~-]|%(?!00)[0-9A-F]{2})'

function storage_path --argument-names kind name
    string match --quiet --regex '^[A-Za-z0-9][A-Za-z0-9_-]{0,63}\z' -- "$name"; or return 2
    printf '%s/%s-%s.log' "$fishy_storage_dir" "$kind" "$name"
end

function storage_locked --argument-names log action
    test -d "$fishy_storage_dir"; or ext_mkdir -p -m 700 -- "$fishy_storage_dir"; or return 2
    if test -L "$log"; or test -L "$log.lock"
        return 2
    end
    if test -e "$log"; and not test -f "$log"
        return 2
    end
    if test -e "$log.lock"; and not test -f "$log.lock"
        return 2
    end
    begin
        ext_flock --exclusive 9; or return 2
        $action "$log" $argv[3..-1]; or return 2
        return 0
    end 9>> "$log.lock"
    return 2
end

function storage_append --argument-names log record
    printf '\n%s\t.\n' "$record" >> "$log"
end

function storage_records --argument-names log pattern
    if not test -e "$log"
        return 0
    end
    test -f "$log"; or return 2
    begin
        while true
            read --local --line record
            switch $status
                case 0
                    string match --regex -- "$pattern" "$record"
                    test $status -le 1; or return 2
                case 1
                    return 0
                case '*'
                    return 2
            end
        end
    end < "$log"
    return 2
end

function storage_decode --argument-names token
    set -l decoded "$(string unescape --style=url -- "$token"X)"; or return 2
    set decoded (string split --right --max 1 X -- "$decoded")
    printf '%s' "$decoded[1]"
end

function counter_hit --argument-names name
    set -l log "$(storage_path counter "$name")"; or return 2
    storage_locked "$log" storage_append hit
end

function counter_count --argument-names name
    set -l log "$(storage_path counter "$name")"; or return 2
    set -l hits (storage_records "$log" '^hit\t\.\z'); or return 2
    count $hits
    return 0
end

function kv_set --argument-names name key value
    test (count $argv) -eq 3; and test -n "$key"; or return 2
    set -l log "$(storage_path kv "$name")"; or return 2
    storage_locked "$log" storage_append set\t"$(string escape --style=url -- "$key")"\t"$(string escape --style=url -- "$value")"
end

function kv_del --argument-names name key
    test -n "$key"; or return 2
    set -l log "$(storage_path kv "$name")"; or return 2
    storage_locked "$log" storage_append del\t"$(string escape --style=url -- "$key")"\t
end

function storage_kv_snapshot --argument-names log only_key
    set -l pattern "^(?:set\t$fishy_storage_token+\t$fishy_storage_token*|del\t$fishy_storage_token+\t)\t\.\z"
    set -l rows (storage_records "$log" "$pattern"); or return 2
    set -l keys
    set -l latest
    for row in $rows
        set -l fields (string split \t -- "$row")
        set -l key "$fields[2]"
        if test -n "$only_key"; and test "$only_key" != "$key"
            continue
        end
        set -l index (contains --index -- "$key" $keys)
        if not set -q index[1]
            set -a keys "$key"
            set index (count $keys)
        end
        if test "$fields[1]" = del
            set latest[$index] ''
        else
            set latest[$index] "$row"
        end
    end
    for row in $latest
        test -n "$row"; or continue
        printf '%s\n' "$row"; or return 2
    end
    return 0
end

function kv_get --argument-names name key
    test -n "$key"; or return 2
    set -l log "$(storage_path kv "$name")"; or return 2
    set -l row (storage_kv_snapshot "$log" (string escape --style=url -- "$key")); or return 2
    set -q row[1]; or return 1
    set -l fields (string split \t -- "$row")
    storage_decode "$fields[3]"
end

function storage_compact --argument-names log
    command -q rm; or return 2
    set -l snapshot "$(ext_mktemp "$log.XXXXXX")"; or return 2
    if storage_kv_snapshot "$log" > "$snapshot"; and ext_mv -f -- "$snapshot" "$log"
        return 0
    end
    ext_rm -f -- "$snapshot"
    return 2
end

function kv_compact --argument-names name
    set -l log "$(storage_path kv "$name")"; or return 2
    storage_locked "$log" storage_compact
end

function journal_append --argument-names text
    test -n "$text"; or return 2
    storage_locked "$fishy_storage_dir/journal.log" storage_append entry\t"$(string escape --style=url -- "$text")"
end

function journal_entries
    set -l rows (storage_records "$fishy_storage_dir/journal.log" "^entry\t$fishy_storage_token+\t\.\z"); or return 2
    for row in $rows
        set -l fields (string split \t -- "$row")
        storage_decode "$fields[2]"; or return 2
        printf '\0'
    end
end