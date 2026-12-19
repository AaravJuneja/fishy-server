function http_serve_page --no-scope-shadowing --argument-names decoded raw_query
    set -l route (path normalize -- "$decoded")
    set -l page (http_page_path "$fishy_lib/../pages" "$route" | string split0); or return 1

    source "$fishy_lib/page.fish"
    source "$fishy_lib/storage.fish"
    set -g req_method "$method"
    set -g req_path "$route"
    set -g req_body ''
    set -g req_query
    set -g fishy_query_names
    set -g fishy_form
    set -g fishy_form_names
    if not http_decode_fields "$raw_query" fishy_query_names req_query
        http_respond 400 'Bad Request'
        return 0
    end

    functions --erase GET POST PUT PATCH DELETE
    if not source "$page" </dev/null >/dev/null
        http_page_failed "$route"
        return 0
    end

    set -l declared
    for candidate in GET POST PUT PATCH DELETE
        if functions --query "$candidate"
            set -a declared "$candidate"
        end
    end
    set -l allow (http_page_allow $declared)
    if test "$method" = OPTIONS
        http_respond 204 'No Content'
        return 0
    end
    set -l page_method "$method"
    if test "$method" = HEAD
        set page_method GET
    end
    if not contains -- "$page_method" $declared
        http_respond 405 'Method Not Allowed'
        return 0
    end

    if set -q content_length[1]; and test "$content_length" -gt 0
        set -l media (string split --max 1 ';' -- "$(req_header content-type)")
        set -l media_type (string lower -- (string trim -- "$media[1]"))
        if not contains -- "$media_type" application/x-www-form-urlencoded application/json
            http_respond 415 'Unsupported Media Type'
            return 0
        end
        set -l read_status
        set req_body (begin
            http_read_body "$content_length"
            set read_status $status
        end | string collect --no-trim-newlines --allow-empty)
        if test "$read_status" -ne 0
            http_respond 400 'Bad Request'
            return 0
        end
        if test "$media_type" = application/x-www-form-urlencoded; and not http_decode_fields "$req_body" fishy_form_names fishy_form
            http_respond 400 'Bad Request'
            return 0
        end
    end

    set -g fishy_page_response 200 OK 'text/html; charset=utf-8'
    set -l page_status
    set -l body (begin
        $page_method </dev/null
        set page_status $status
    end | string collect --no-trim-newlines --allow-empty)
    if test "$page_status" -ne 0
        http_page_failed "$route"
    else
        http_respond "$fishy_page_response[1]" "$fishy_page_response[2]" "$fishy_page_response[3]" "$body" $fishy_page_response[4..-1]
    end
    return 0
end