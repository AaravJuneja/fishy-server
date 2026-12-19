function __fishy_subcommand
    set -l words (commandline --current-process --cut-at-cursor --tokens-expanded)
    contains -- "$words[2]" $argv
end

function __fishy_complete_routes
    set -l words (commandline --current-process --cut-at-cursor --tokens-expanded)
    command "$words[1]" routes
end

set -l listener 'not __fishy_subcommand routes explain replay journal'
complete -c fishy -n '__fish_use_subcommand' -f -a routes -d 'List Fish page routes'
complete -c fishy -n '__fish_use_subcommand' -f -a explain -d 'Show what handles a URL path'
complete -c fishy -n '__fish_use_subcommand' -f -a replay -d 'Replay a request without listening'
complete -c fishy -n '__fish_use_subcommand' -f -a journal -d 'Append a build journal entry'
complete -c fishy -s h -l help -d 'Show help'
complete -c fishy -n "$listener" -l port -x -d 'TCP port'
complete -c fishy -n "$listener" -l bind -x -d 'IPv4 or IPv6 address'
complete -c fishy -n "$listener" -l socket -r -F -d 'Unix socket path'
complete -c fishy -n "$listener" -l root -x -a '(__fish_complete_directories)' -d 'Document root'
complete -c fishy -n "$listener" -l max-connection-time -x -d 'Idle timeout in seconds'
complete -c fishy -n "$listener" -l check-runtime -d 'Check the Fish version'
complete -c fishy -n '__fishy_subcommand routes' -f
complete -c fishy -n '__fishy_subcommand journal' -f
complete -c fishy -n '__fishy_subcommand explain' -f -a '(__fishy_complete_routes)'
complete -c fishy -n '__fishy_subcommand replay; and __fish_seen_argument -l route' -f
complete -c fishy -n '__fishy_subcommand replay' -l profile -r -F -d 'Write Fish command timings'
complete -c fishy -n '__fishy_subcommand replay' -l route -x -a '(__fishy_complete_routes)' -d 'Replay a GET for a URL path'