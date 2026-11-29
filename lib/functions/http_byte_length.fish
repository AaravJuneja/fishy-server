function http_byte_length --argument-names text
    set -l escaped (string escape --style=url -- "$text")
    set -l octets (string replace --all --regex '%[[:xdigit:]]{2}' x -- "$escaped")
    string length -- "$octets"
    return 0
end