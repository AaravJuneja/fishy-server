function ext_file
    command -q file; or return 127
    command file $argv
end