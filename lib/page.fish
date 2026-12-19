function req_header --argument-names name
    set -l prefix "$(string lower -- "$name"): "
    for header in $req_headers
        if string match --quiet --regex "^$(string escape --style=regex -- "$prefix")" -- "$header"
            string replace -- "$prefix" '' "$header"
            return 0
        end
    end
    return 1
end

function http_decode_fields --argument-names encoded names fields
    for field in (string split '&' -- "$encoded")
        test -n "$field"; or continue
        set -l pair (string split --max 1 '=' -- "$field")
        set -l decoded
        for part in "$pair[1]" "$pair[2]"
            string match --quiet --regex '%(?:00|(?![0-9A-Fa-f]{2}))' -- "$part"; and return 1
            set -l spaced "$(string replace --all -- + ' ' "$part"X)"
            set -l value "$(string unescape --style=url -- "$spaced")"; or return 1
            set -l trimmed (string split --right --max 1 X -- "$value")
            set -a decoded "$trimmed[1]"
        end
        set -a $names "$decoded[1]"
        set -a $fields "$decoded[1]=$decoded[2]"
    end
    return 0
end

function http_field --argument-names name names fields
    set -l index (contains --index -- "$name" $$names); or return 1
    set -l entries $$fields
    string replace -- "$name=" '' "$entries[$index]"
    return 0
end

function query --argument-names name
    http_field "$name" fishy_query_names req_query
end

function form --argument-names name
    http_field "$name" fishy_form_names fishy_form
end

function respond --argument-names code reason content_type body
    test (count $argv) -eq 4; or return 2
    string match --quiet --regex '^[2-5][0-9]{2}\z' -- "$code"; or return 2
    string match --quiet --regex '^[\x20-\x7e]+\z' -- "$reason"; or return 2
    string match --quiet --regex '^[\x20-\x7e]+\z' -- "$content_type"; or return 2
    set -g fishy_page_response "$code" "$reason" "$content_type"
    printf '%s' "$body"
end

function respond_json --argument-names body
    respond 200 OK application/json "$body"
end

function redirect --argument-names location
    string match --quiet --regex '^[\x21-\x7e]+\z' -- "$location"; or return 2
    respond 303 'See Other' 'text/plain; charset=utf-8' ''
    set -a fishy_page_response "Location: $location"
end

function form_require
    set -l missing
    for name in $argv
        if test -z "$(form "$name")"
            set -a missing "$name"
        end
    end
    if set -q missing[1]
        respond 422 'Unprocessable Content' 'text/plain; charset=utf-8' "Required fields: $(string join ', ' -- $missing)"\n
        return 1
    end
    return 0
end

function json_string --argument-names value
    set -l escaped "$(string replace --all -- \\ '\\\\' "$value"X)"
    set escaped "$(string replace --all -- '"' '\\"' "$escaped")"
    if string match --quiet --regex '[\x01-\x1f]' -- "$escaped"
        for hex in 01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 10 11 12 13 14 15 16 17 18 19 1a 1b 1c 1d 1e 1f
            set escaped "$(string replace --all --regex '\x'$hex '\\\\u00'$hex -- "$escaped")"
        end
    end
    set escaped (string split --right --max 1 X -- "$escaped")
    printf '"%s"' "$escaped[1]"
end

function html_escape --argument-names text
    set -l value "$text"X
    for pair in '& &amp;' '< &lt;' '> &gt;' '" &quot;' "' &#39;" '{ &#123;'
        set -l entity (string split ' ' -- "$pair")
        set value "$(string replace --all -- "$entity[1]" "$entity[2]" "$value")"
    end
    set value (string split --right --max 1 X -- "$value")
    printf '%s' "$value[1]"
end

function render_template --argument-names file
    test (math "( "(count $argv)" - 1 ) % 2") -eq 0; or return 2
    set -l template (string collect --no-trim-newlines --allow-empty < "$file")
    set -q template[1]; or return 1
    set template "$template"X
    set -e argv[1]
    while set -q argv[1]
        set -l value (html_escape "$argv[2]" | string collect --no-trim-newlines --allow-empty)
        set template "$(string replace --all -- "{{$argv[1]}}" "$value" "$template")"
        set -e argv[1..2]
    end
    set template (string split --right --max 1 X -- "$template")
    printf '%s' "$template[1]"
end