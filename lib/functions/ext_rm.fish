function ext_rm
    command -q rm; or return 127
    command rm $argv
end