function http_page_allow
    set -l methods
    for candidate in GET POST PUT PATCH DELETE
        if contains -- "$candidate" $argv
            set -a methods "$candidate"
            if test "$candidate" = GET
                set -a methods HEAD
            end
        end
    end
    string join ', ' -- $methods OPTIONS
end