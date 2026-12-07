set -g fishy_lib (path dirname -- (status filename))
set -p fish_function_path "$fishy_lib/functions"

function http_read_line --argument-names limit
    set -l line ''
    set -l max_chars (math "$limit + 1")
    while read --local --null --delimiter '' --nchars 1 char
        switch "$char"
            case \n
                string match --quiet -- '*'\r "$line"; or return 1
                set line (string replace --regex '\r\z' '' -- "$line")
                test (http_byte_length "$line") -le "$limit"; or return 122
                printf '%s' "$line"
                return 0
            case ''
                return 1
        end
        set line "$line$char"
        test (string length -- "$line") -le "$max_chars"; or return 122
    end

    if test -z "$line"
        return 2
    end
    return 1
end

function http_respond --no-scope-shadowing --argument-names code reason content_type body
    if not set -q argv[4]
        set content_type 'text/plain; charset=utf-8'
        set body "$reason"\n
    end

    switch "$code"
        case 204 205 304
            set body ''
    end
    http_response_headers "$code" "$reason" "$content_type" (http_byte_length "$body") $argv[5..-1]
    if test "$method" != HEAD
        printf '%s' "$body"
    end
end

function http_response_headers --no-scope-shadowing --argument-names code reason content_type content_length
    set -l now "$FISHY_NOW"
    if not string match --quiet --regex '^[0-9]{1,11}$' -- "$now"
        set -l script (status filename)
        set now (math (path mtime -- "$script") + (path mtime --relative -- "$script"))
    end

    set -l dates (http_date "$now" --include-iso)
    if test -n "$FISHY_ACCESS_LOG"
        set -l body_bytes "$content_length"
        if test "$method" = HEAD
            set body_bytes 0
        end
        printf '%s\t%s\t%s\t%s\t%s\n' "$dates[2]" "$method" "$request_target" "$code" "$body_bytes" >> "$FISHY_ACCESS_LOG"
    end

    printf '%s %s %s\r\n' "$response_version" "$code" "$reason"
    printf 'Date: %s\r\nServer: fishy\r\n' "$dates[1]"
    printf 'Content-Type: %s\r\n' "$content_type"
    if not contains -- "$code" 204 304
        printf 'Content-Length: %s\r\n' "$content_length"
    end
    printf 'Connection: close\r\n'
    if test "$code" = 405; or test "$code" = 204 -a "$method" = OPTIONS
        printf 'Allow: %s\r\n' "$allow"
    end
    if set -q argv[5]
        printf '%s\r\n' $argv[5..-1]
    end
    printf '\r\n'
end

function http_handle_request
    set -l response_version HTTP/1.1
    set -l method -
    set -l request_target -
    set -l allow 'GET, HEAD, OPTIONS'
    set -l line_limit 8192
    set -l header_limit 32768
    set -l header_count_limit 100
    set -l body_limit 1048576
    set -l token '[!#$%&\x27*+.^_`|~0-9A-Za-z-]+'
    set -l authority_pattern '(?:\[[0-9A-Fa-f:.]+\]|[A-Za-z0-9._~-]+)(?::[0-9]*)?'

    set -l request (http_read_line "$line_limit")
    switch $status
        case 2
            return 0
        case 122
            http_respond 414 'URI Too Long'
            return
        case 1
            http_respond 400 'Bad Request'
            return
    end

    set -l fields (string match --regex --groups-only "^($token) ([\x21-\x7e]+) (HTTP/[0-9]\.[0-9])\z" -- "$request")
    if not set -q fields[3]
        http_respond 400 'Bad Request'
        return
    end
    set method "$fields[1]"
    set request_target "$fields[2]"
    set -l target "$request_target"
    switch "$fields[3]"
        case HTTP/1.0 HTTP/1.1
            set response_version "$fields[3]"
        case '*'
            http_respond 505 'HTTP Version Not Supported'
            return
    end

    set -l header_bytes 0
    set -l header_count 0
    set -l host
    set -l content_length
    set -l transfer_encoding
    set -g req_headers
    while true
        set -l line (http_read_line "$line_limit")
        switch $status
            case 122
                http_respond 431 'Request Header Fields Too Large'
                return
            case 1 2
                http_respond 400 'Bad Request'
                return
        end
        if test -z "$line"
            break
        end
        set header_bytes (math "$header_bytes + 2 + "(http_byte_length "$line"))
        set header_count (math "$header_count + 1")
        if test "$header_bytes" -gt "$header_limit"; or test "$header_count" -gt "$header_count_limit"
            http_respond 431 'Request Header Fields Too Large'
            return
        end

        set -l header (string match --regex --groups-only "^($token):([^\x00-\x08\x0a-\x1f\x7f]*)\z" -- "$line")
        if not set -q header[1]
            http_respond 400 'Bad Request'
            return
        end
        set -l name (string lower -- "$header[1]")
        set -l value (string trim --chars ' '\t -- "$header[2]")
        set -a req_headers "$name: $value"
        switch "$name"
            case host
                if set -q host[1]; or not string match --quiet --regex "^$authority_pattern\z" -- "$value"
                    http_respond 400 'Bad Request'
                    return
                end
                set host "$value"
            case content-length
                if set -q content_length[1]; or not string match --quiet --regex '^[0-9]+$' -- "$value"
                    http_respond 400 'Bad Request'
                    return
                end
                set content_length (string replace --regex '^0+(?=[0-9])' '' -- "$value")
            case transfer-encoding
                set transfer_encoding present
        end
    end

    if test "$response_version" = HTTP/1.1; and not set -q host[1]
        http_respond 400 'Bad Request'
        return
    end
    if set -q transfer_encoding[1]
        if set -q content_length[1]
            http_respond 400 'Bad Request'
        else
            http_respond 501 'Not Implemented'
        end
        return
    end
    if set -q content_length[1]
        if test (string length -- "$content_length") -gt (string length -- "$body_limit"); or test "$content_length" -gt "$body_limit"
            http_respond 413 'Content Too Large'
            return
        end
    else if contains -- "$method" POST PUT PATCH
        http_respond 411 'Length Required'
        return
    end

    set -l absolute (string match --ignore-case --regex --groups-only '^https?://([^/?#]*)(.*)\z' -- "$target")
    if set -q absolute[1]
        set host "$absolute[1]"
        set -l path_char '(?:[A-Za-z0-9._~!$&\x27()*+,;=:@/-]|%[0-9A-Fa-f]{2})'
        set -l path_query_pattern "$path_char*(?:\?(?:$path_char|[?])*)?"
        if not string match --quiet --regex "^$authority_pattern\z" -- "$host"
            or not string match --quiet --regex "^$path_query_pattern\z" -- "$absolute[2]"
            http_respond 400 'Bad Request'
            return
        end
        set target (string replace --regex '^/?' / -- "$absolute[2]")
    end

    switch "$method"
        case GET HEAD POST PUT PATCH DELETE OPTIONS CONNECT TRACE
        case '*'
            http_respond 501 'Not Implemented'
            return
    end
    if test "$method" = OPTIONS -a "$target" = '*'
        set allow 'GET, HEAD, POST, PUT, PATCH, DELETE, OPTIONS'
        http_respond 204 'No Content'
        return
    end

    if not string match --quiet --regex '^/[^#]*$' -- "$target"
        if contains -- "$method" GET HEAD
            http_respond 400 'Bad Request'
        else
            http_respond 405 'Method Not Allowed'
        end
        return
    end
    set -l parts (string split --max 1 '?' -- "$target")
    if test "$parts[1]" = /health
        switch "$method"
            case GET HEAD
                http_respond 200 OK 'text/plain; charset=utf-8' ok\n
            case OPTIONS
                http_respond 204 'No Content'
            case '*'
                http_respond 405 'Method Not Allowed'
        end
        return
    end

    if string match --quiet --regex --ignore-case '%(?:[01][0-9a-f]|7f)' -- "$parts[1]"
        http_respond 400 'Bad Request'
        return
    end
    set -l decoded (string unescape --style=url -- "$parts[1]")
    if not set -q decoded[1]
        http_respond 400 'Bad Request'
        return
    end
    if string match --quiet --regex '/\.\.(?:/|\z)' -- "$decoded"
        http_respond 404 'Not Found'
        return
    end

    if test -d "$fishy_lib/../pages"; and http_serve_page "$decoded" "$parts[2]"
        return 0
    end
    if not contains -- "$method" GET HEAD OPTIONS
        http_respond 405 'Method Not Allowed'
        return
    end
    set -l public_dir "$FISHY_ROOT"
    if test -z "$public_dir"
        set public_dir "$fishy_lib/../public"
    end
    http_serve_static "$public_dir" "$decoded"
end

http_handle_request