function ext_flock
    if not command -q flock
        printf 'Install flock to write Fishy storage.\n' >&2
        return 127
    end
    command flock $argv
end