function ext_socat
    command -q socat; or return 127
    exec socat $argv
end