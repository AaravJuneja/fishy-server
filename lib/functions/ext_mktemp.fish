function ext_mktemp
    command -q mktemp; or return 127
    command mktemp $argv
end