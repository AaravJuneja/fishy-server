function ext_mv
    command -q mv; or return 127
    command mv $argv
end