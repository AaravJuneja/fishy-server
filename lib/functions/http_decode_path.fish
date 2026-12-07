function http_decode_path --argument-names encoded
    string match --quiet --regex '^/[\x21-\x22\x24-\x3e\x40-\x7e]*\z' -- "$encoded"; or return 1
    string match --quiet --regex --ignore-case '%(?:[01][0-9a-f]|7f)' -- "$encoded"; and return 1
    set -l decoded "$(string unescape --style=url -- "$encoded")"; or return 1
    string match --quiet --regex '/\.\.(?:/|\z)' -- "$decoded"; and return 2
    printf '%s' "$decoded"
end