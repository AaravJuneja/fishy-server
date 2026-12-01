function ext_cat
    command -q cat; or return 127
    command cat $argv
end