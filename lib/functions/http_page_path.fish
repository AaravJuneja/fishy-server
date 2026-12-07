function http_page_path --argument-names directory route
    set -l pages (path resolve --null-out -- "$directory" | string split0)
    set -l requested "$pages$route.fish"
    if test "$route" = /
        set requested "$pages/index.fish"
    end
    test -f "$requested"; or return 1
    set -l page (path resolve --null-out -- "$requested" | string split0)
    string match --quiet --regex "^$(string escape --style=regex -- "$pages")/" -- "$page"; or return 1
    printf '%s\0' "$page"
end