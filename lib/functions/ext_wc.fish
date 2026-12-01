function ext_wc
    command -q wc; or return 127
    command wc $argv
end