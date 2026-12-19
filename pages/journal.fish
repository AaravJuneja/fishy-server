function GET
    set -l entries_status
    set -l entries (begin
        journal_entries
        set entries_status $status
    end | string split0)
    test "$entries_status" -eq 0; or return 1

    printf '%s\n' '<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Build journal | fishy</title>
<style>
    :root { color-scheme: dark; background: #171612; color: #eee6d6; font: 1rem/1.55 ui-monospace, monospace; }
    main { max-inline-size: 64ch; margin: 3rem auto; padding: 0 1rem; }
    h1 { font-size: 1.75rem; line-height: 1.2; }
    form { display: grid; gap: .65rem; }
    textarea { min-block-size: 5rem; padding: .65rem; resize: vertical; background: #211f19; color: inherit; }
    textarea, li { border: 1px solid #554a36; }
    textarea, button { font: inherit; }
    button { justify-self: start; background: #d4a24e; color: #171612; border: 0; padding: .4rem .9rem; cursor: pointer; }
    :focus-visible { outline: 2px solid #d4a24e; outline-offset: 3px; }
    ol { padding-inline-start: 3ch; }
    li { border-width: 1px 0 0; padding: .6rem .4rem; white-space: pre-wrap; overflow-wrap: anywhere; }
    li::marker { color: #d4a24e; }
    .empty { color: #aaa08e; }
</style>
<main>
<h1>Build journal</h1>
<form method="post" action="/journal">
    <label for="entry">New entry</label>
    <textarea id="entry" name="entry" required></textarea>
    <button type="submit">Add entry</button>
</form>'
    if set -q entries[1]
        printf '%s\n' '<ol aria-label="Journal entries">'
        for entry in $entries
            printf '<li>'
            html_escape "$entry"
            printf '</li>\n'
        end
        printf '%s\n' '</ol>'
    else
        printf '%s\n' '<p class="empty">No entries yet.</p>'
    end
    printf '%s\n' '</main>' '</html>'
end

function POST
    set -l field (form entry | string collect --no-trim-newlines)
    set -l entry (string split --right --max 1 \n -- "$field")
    if test -z "$entry[1]"
        respond 422 'Unprocessable Content' 'text/plain; charset=utf-8' 'Required field: entry'\n
        return
    end
    journal_append "$entry[1]"; or return 1
    redirect /journal
end