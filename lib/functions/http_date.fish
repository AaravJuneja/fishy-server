function http_date --argument-names epoch
    set -l days (math --scale=0 "floor($epoch / 86400)")
    set -l seconds (math "$epoch - $days * 86400")
    set -l weekday (math "(($days + 3) % 7 + 7) % 7 + 1")
    set -l shifted (math "$days + 719468")
    set -l era (math --scale=0 "floor($shifted / 146097)")
    set -l day_of_era (math "$shifted - $era * 146097")
    set -l year_of_era (math --scale=0 "($day_of_era - floor($day_of_era / 1460) + floor($day_of_era / 36524) - floor($day_of_era / 146096)) / 365")
    set -l year (math "$year_of_era + $era * 400")
    set -l day_of_year (math "$day_of_era - $year_of_era * 365 - floor($year_of_era / 4) + floor($year_of_era / 100)")
    set -l march_month (math --scale=0 "(5 * $day_of_year + 2) / 153")
    set -l day (math "$day_of_year - floor((153 * $march_month + 2) / 5) + 1")
    set -l month (math "($march_month + 2) % 12 + 1")
    if test "$month" -le 2
        set year (math "$year + 1")
    end

    set -l weekdays Mon Tue Wed Thu Fri Sat Sun
    set -l months Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec
    printf '%s, %02d %s %04d %02d:%02d:%02d GMT\n' "$weekdays[$weekday]" "$day" "$months[$month]" "$year" \
        (math --scale=0 "$seconds / 3600") (math --scale=0 "($seconds % 3600) / 60") (math "$seconds % 60")
end