function http_static_path --no-scope-shadowing --argument-names public_dir decoded storage_dir
    set -l root (path resolve --null-out -- "$public_dir" | string split0)
    set -l requested "$root$decoded"
    if test -d "$requested"
        set requested "$requested/index.html"
    end
    set -l asset (path resolve --null-out -- "$requested" | string split0)
    if test "$root" != /; and not string match --quiet --regex "^$(string escape --style=regex -- "$root")/" -- "$asset"
        return 1
    end
    if not test -f "$requested"; or not test -r "$asset"; or test "$asset" -ef "$FISHY_ACCESS_LOG"; or test "$asset" -ef "$FISHY_ERROR_LOG"
        return 1
    end
    set -l storage (path resolve --null-out -- "$storage_dir" | string split0)
    string match --quiet --regex "^$(string escape --style=regex -- "$storage")/" -- "$asset"; and return 1
    printf '%s\0' "$requested" "$asset"
end