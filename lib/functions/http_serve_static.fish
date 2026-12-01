function http_serve_static --no-scope-shadowing --argument-names public_dir request_path
    if string match --quiet --regex --ignore-case '%(?:[01][0-9a-f]|7f)' -- "$request_path"
        http_respond 400 'Bad Request'
        return
    end
    set -l decoded (string unescape --style=url -- "$request_path")
    if not set -q decoded[1]
        http_respond 400 'Bad Request'
        return
    end
    if string match --quiet --regex '/\.\.(?:/|\z)' -- "$decoded"
        http_respond 404 'Not Found'
        return
    end

    set -l root (path resolve --null-out -- "$public_dir" | string split0)
    set -l root_prefix (string escape --style=regex -- "$root")
    set -l requested "$root$decoded"
    if test -d "$requested"
        set requested "$requested/index.html"
    end
    set -l asset (path resolve --null-out -- "$requested" | string split0)
    if test "$root" != /; and not string match --quiet --regex "^$root_prefix/" -- "$asset"
        http_respond 404 'Not Found'
        return
    end
    if not test -f "$requested"; or not test -r "$asset"; or test "$asset" -ef "$FISHY_ACCESS_LOG"
        http_respond 404 'Not Found'
        return
    end

    set -l snapshot
    if not command -q rm; or not set snapshot "$(ext_mktemp)"
        http_respond 500 'Internal Server Error'
        return
    end

    set -l size (ext_cat < "$asset" > "$snapshot"; and ext_wc -c < "$snapshot")
    if test $status -ne 0
        ext_rm -f -- "$snapshot"
        http_respond 500 'Internal Server Error'
        return
    end
    set size (string trim -- "$size")
    set -l content_type (http_static_type "$requested" "$snapshot")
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