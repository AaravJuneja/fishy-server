function http_static_type --argument-names requested snapshot
    switch (string lower -- "$(path extension -- "$requested")")
        case .html .htm
            printf '%s\n' text/html
        case .css
            printf '%s\n' text/css
        case .js .mjs
            printf '%s\n' text/javascript
        case .txt
            printf '%s\n' text/plain
        case .json
            printf '%s\n' application/json
        case .xml
            printf '%s\n' application/xml
        case .svg
            printf '%s\n' image/svg+xml
        case .png
            printf '%s\n' image/png
        case .jpg .jpeg
            printf '%s\n' image/jpeg
        case .gif
            printf '%s\n' image/gif
        case .webp
            printf '%s\n' image/webp
        case .wasm
            printf '%s\n' application/wasm
        case '*'
            ext_file -b --mime-type -- "$snapshot" 2>/dev/null; or printf '%s\n' application/octet-stream
    end
end