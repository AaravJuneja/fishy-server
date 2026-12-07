function http_page_failed --no-scope-shadowing --argument-names page_path
    set -l message "Fish page failed: $(string escape -- "$page_path")"
    if test -n "$FISHY_ERROR_LOG"
        printf '%s\n' "$message" >> "$FISHY_ERROR_LOG"
    else
        printf '%s\n' "$message" >&2
    end
    http_respond 500 'Internal Server Error'
end