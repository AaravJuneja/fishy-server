function GET
    if test "$req_method" = GET
        counter_hit hits; or return 1
    end
    set -l hits (counter_count hits); or return 1
    respond 200 OK 'text/plain; charset=utf-8' "$hits"\n
end