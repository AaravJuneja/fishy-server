set -p fish_function_path (path dirname -- (status filename))/functions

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

    http_response_headers "$code" "$reason" "$content_type" (http_byte_length "$body")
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
    printf 'Content-Type: %s\r\nContent-Length: %s\r\nConnection: close\r\n' "$content_type" "$content_length"
    if test "$code" = 405
        printf 'Allow: GET, HEAD\r\n'
    end
    printf '\r\n'
end

function http_handle_request
    set -l response_version HTTP/1.1
    set -l method -
    set -l request_target -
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
        switch (string lower -- "$header[1]")
            case host
                set -l host_value (string trim --chars ' '\t -- "$header[2]")
                if set -q host[1]; or not string match --quiet --regex "^$authority_pattern\z" -- "$host_value"
                    http_respond 400 'Bad Request'
                    return
                end
                set host "$host_value"
            case content-length
                set -l length_value (string trim --chars ' '\t -- "$header[2]")
                if set -q content_length[1]; or not string match --quiet --regex '^[0-9]+$' -- "$length_value"
                    http_respond 400 'Bad Request'
                    return
                end
                set content_length (string replace --regex '^0+(?=[0-9])' '' -- "$length_value")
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
        case GET HEAD
            if not string match --quiet --regex '^/[^#]*$' -- "$target"
                http_respond 400 'Bad Request'
                return
            end
            set -l parts (string split --max 1 '?' -- "$target")
            if test "$parts[1]" = /health
                http_respond 200 OK 'text/plain; charset=utf-8' ok\n
            else
                set -l public_dir "$FISHY_ROOT"
                if test -z "$public_dir"
                    set public_dir (path dirname -- (status filename))/../public
                end
                http_serve_static "$public_dir" "$parts[1]"
            end
        case POST PUT PATCH DELETE OPTIONS CONNECT TRACE
            http_respond 405 'Method Not Allowed'
        case '*'
            http_respond 501 'Not Implemented'
    end
end

http_handle_request