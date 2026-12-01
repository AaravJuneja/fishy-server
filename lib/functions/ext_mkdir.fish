function ext_mkdir
    command -q mkdir; or return 127
    command mkdir $argv
end