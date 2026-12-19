function fishy_routes --argument-names pages
    printf '/health\tHealth check\n'
    set -l prefix (string escape --style=regex -- (string escape --style=url -- "$pages"))
    for file in "$pages"/**.fish
        set -l route (string match --regex --groups-only "^$prefix(.*)\.fish\z" -- (string escape --style=url -- "$file")); or continue
        switch "$route"
            case /index
                set route /
            case /health
                continue
        end
        set -l decoded "$(http_decode_path "$route")"; or continue
        set -l page (http_page_path "$pages" "$decoded" | string split0); or continue
        set -l description (string match --regex --groups-only --max-matches 1 '^\h*#\h*(.*)' < "$page")
        set description (string trim -- (string replace --all --regex '[[:cntrl:]]' ' ' -- "$description"))
        if test -z "$description"
            set description 'Fish page'
        end
        printf '%s\t%s\n' "$route" "$description"
    end
end

function fishy_declared_methods --argument-names page
    read --local --null --tokenize-raw --array tokens < "$page"
    set -l first_token yes
    for token in $tokens
        switch "$first_token:$token"
            case yes:function
                set first_token method
            case '*:'\n '*:;'
                set first_token yes
            case 'method:*'
                string match --regex --groups-only "^(?|([A-Z]+)|'([A-Z]+)'|\"([A-Z]+)\")\z" -- "$token"
                set first_token no
            case '*'
                set first_token no
        end
    end
end

function fishy_explain --argument-names checkout target
    set -l parts (string split --max 1 '?' -- "$target")
    set -l decoded "$(http_decode_path "$parts[1]")"
    switch $status
        case 1
            fishy_error 'explain needs a URL path such as /health.'
        case 2
            printf 'No route: %s\n' (string escape -- "$target") >&2
            return 1
    end
    if test "$parts[1]" = /health
        printf 'Built-in: /health\nAllow: GET, HEAD, OPTIONS\n'
        return 0
    end

    set -l route (path normalize -- "$decoded")
    set -l page (http_page_path "$checkout/pages" "$route" | string split0)
    if set -q page[1]
        printf 'Page: %s\nDeclared Allow: %s\n' (string escape -- "$page") (http_page_allow (fishy_declared_methods "$page"))
        return 0
    end

    set -l public_dir "$FISHY_ROOT"
    if test -z "$public_dir"
        set public_dir "$checkout/public"
    end
    set -l FISHY_ACCESS_LOG "$checkout/state/access.log"
    set -l FISHY_ERROR_LOG "$checkout/state/error.log"
    set -l files (http_static_path "$public_dir" "$decoded" "$checkout/state/storage" | string split0)
    if set -q files[2]
        printf 'File: %s\nAllow: GET, HEAD, OPTIONS\n' (string escape -- "$files[2]")
        return 0
    end
    printf 'No route: %s\n' (string escape -- "$target") >&2
    return 1
end