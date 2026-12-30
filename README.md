# fishy-server

A local HTTP/1.1 server written in [Fish](https://fishshell.com/). Serve static files, write pages in Fish, or replay raw HTTP requests from the terminal.

From the checkout, with Fish 4.6.0 or newer:

```sh
./bin/fishy replay --route /health   # HTTP/1.1 200 OK
```

## How it works

The goal was to see how much of a web server could run in Fish. Fish parses HTTP requests, routes them, and writes responses. The pure-Fish experiment stopped at the socket listener: `socat` accepts TCP or Unix socket connections and starts one [Fish handler](lib/handler.fish) per connection. `replay` feeds that same handler directly, so it needs no `socat`.

---

## Setup

Listening requires Fish 4.6.0 or newer, `socat`, and `mkdir`. Serving static files also requires `cat`, `mktemp`, `rm`, and `wc`.

From the project checkout:

```sh
./bin/fishy
```

Fishy listens on `127.0.0.1:8080` by default. In another terminal, check that it's running:

```sh
curl http://127.0.0.1:8080/health
```

The response is `ok`. Press Ctrl+C in the server terminal to stop it. Live requests are logged to `state/access.log`.

---

## Serve files

Create `public/` in the checkout and put your files there. A request for a directory serves its `index.html` if present. For example, `public/index.html` is available at `http://127.0.0.1:8080/`.

For a different directory or port, restart with `--root` or `--port`:

```sh
./bin/fishy --root ./dist --port 8000
```

**Unix socket.** Start with `./bin/fishy --socket ./fishy.sock`, then run:

```sh
curl --unix-socket ./fishy.sock http://localhost/health
```

Run `./bin/fishy --help` for all listener options.

---

## Serve Fish pages

Create `pages/hello.fish` in the checkout:

```fish
function GET
    set -l name "$(query name)"
    respond 200 OK 'text/plain; charset=utf-8' "Hello, $name!"\n
end
```

With Fishy running, `curl 'http://127.0.0.1:8080/hello?name=Fish'` returns `Hello, Fish!`. Use `pages/index.fish` for `/`. Fishy picks up changes on the next request. Only put Fish code you trust in `pages/`.

Pages can also define `POST`, `PUT`, `PATCH`, and `DELETE`. Use `curl -i -X OPTIONS http://127.0.0.1:8080/hello` to see the methods a page supports. Page failures are logged to `state/error.log`.

Use `form NAME` for a submitted URL-encoded value or read JSON from `$req_body`. `redirect PATH` sends a `303` after a form submission. Use `respond_json BODY` to send JSON or `render_template FILE NAME VALUE...` to fill placeholders such as `{{name}}` in HTML text and quoted attributes.

---

## Find a route

```sh
./bin/fishy routes
./bin/fishy explain /hello
```

`routes` lists `/health` and Fish page URLs. The first comment line in a page supplies its description. `explain` shows which page or static file handles a path. It reads literal method declarations without running the page. Set `FISHY_ROOT` to inspect files under a different document root.

In Fish, run `source completions/fishy.fish` from the checkout. Press Tab after `./bin/fishy explain ` or `./bin/fishy replay --route ` to complete a URL path.

---

## Use the build journal

```sh
./bin/fishy journal 'Verified static file replay'
```

Open `http://127.0.0.1:8080/journal` while Fishy is running to read the entry or add another one. The CLI and the form share the same journal in `state/storage/`. Writing to it requires `flock`; the CLI can append entries with the listener stopped.

Visit `/_fishy/hits` to try the persistent counter. Page functions can call `counter_hit NAME` and `counter_count NAME`, or use `kv_set`, `kv_get`, and `kv_del` to store text by key. Replaying a request runs the page, so a replay can write to storage too.

---

## Replay a request

Save a raw request with CRLF line endings and a blank line after the headers:

```sh
printf 'GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n' > health.request
./bin/fishy replay health.request > health.response
```

`replay` writes the raw response, including headers and body, to stdout without writing an access log. Set `FISHY_ROOT` to replay against a different document root.

To write Fish command timings to a separate file, pass `--profile OUT`:

```sh
./bin/fishy replay --profile health.profile health.request > health.response
```