function http_serve_static --no-scope-shadowing --argument-names public_dir decoded
    set -l files (http_static_path "$public_dir" "$decoded" "$fishy_lib/../state/storage" | string split0)
    if not set -q files[2]
        http_respond 404 'Not Found'
        return
    end
    if test "$method" = OPTIONS
        http_respond 204 'No Content'
        return
    end

    set -l snapshot
    if not command -q rm; or not set snapshot "$(ext_mktemp)"
        http_respond 500 'Internal Server Error'
        return
    end

    set -l size (ext_cat < "$files[2]" > "$snapshot"; and ext_wc -c < "$snapshot")
    if test $status -ne 0
        ext_rm -f -- "$snapshot"
        http_respond 500 'Internal Server Error'
        return
    end
    set size (string trim -- "$size")
    set -l content_type (http_static_type "$files[1]" "$snapshot")
    set -l text
    if test "$method" != HEAD; and test "$size" -le 65536; and string match --quiet --regex '^(text/|application/(json|xml)\z|image/svg\+xml\z)' -- "$content_type"
        read --null --delimiter '' text < "$snapshot"
    end

    begin
        if not ext_rm -f -- "$snapshot"
            http_respond 500 'Internal Server Error'
            return
        end
        http_response_headers 200 OK "$content_type" "$size"
        if test "$method" = HEAD
            return
        end
        if set -q text[1]; and test (http_byte_length "$text") = "$size"
            printf '%s' "$text"
        else
            ext_cat
        end
    end < "$snapshot"
end