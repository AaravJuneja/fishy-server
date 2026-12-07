function http_read_body --argument-names remaining
    while test "$remaining" -gt 0
        set -l chars (math --scale=0 "max(1, $remaining / 4)")
        read --local --null --delimiter '' --nchars "$chars" chunk; or return 1
        test (string length -- "$chunk") -eq "$chars"; or return 1
        set remaining (math "$remaining - "(http_byte_length "$chunk"))
        test "$remaining" -ge 0; or return 1
        printf '%s' "$chunk"
    end
    return 0
end