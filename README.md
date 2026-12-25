# JSON for Lyric

The `ly` build tool uses this library to read project manifests. You can
also use it directly with the Lyric compiler. The [construction chapter](book/01-summary.md)
explains how to build the reader and writer and try the summary client.

The [manifest](lyric.json) asks `ly` to fetch [UTF-8 v0.1.0](https://github.com/lyric-lang-org/lyric-utf8/tree/v0.1.0).
An application using JSON through `ly` need not declare UTF-8 itself.
For the direct compiler and grader commands below, place `lyric-json` and
`lyric-utf8` side by side. Those commands use `../lyric-utf8/utf8`.

## First experiment: summarize a document

Run the two clients from the repository root with a native Lyric compiler
that supports `--bind FROM NAME TO`, dotted imports and structural equality. Keep its matching
`stdlib/` beside the executable.

```sh
python3 -B graders/run.py /absolute/path/to/lyric "$PWD/../lyric-utf8/utf8"
```

The [summary client](examples/summary/main.ly) reads `input.json` in its
working directory. Given:

```json
{"library":"json","edition":2,"modules":["reader","writer"]}
```

it writes a new document to standard output:

```json
{"library":"json","edition":2,"moduleCount":2}
```

The application requires exactly those three input fields, in any order:
a string, an unsigned 64-bit integer and an array of strings, respectively.
It checks decoded keys for duplicates and consumes the whole input before
writing. Append `!` after the closing brace and the client writes no document.
It reports a zero-based byte offset on standard error and returns normally.

The [ownership client](graders/ownership.ly) overwrites and releases the input
before using a decoded string. It also checks that quoting invalid UTF-8
leaves an existing output buffer and its capacity unchanged.

## Scope

This is an experiment, not a release or a general JSON parser. The library
handles whitespace, punctuation checks, unsigned integers, Unicode strings
and quoting. The reader consumes delimiters and separators. Begin and next operations
return false after consuming the closing delimiter. On true, the client must
read one item (a name and value for objects) before advancing. A comma
requires another item.

`json.ObjectWriter()` builds a flat object. The caller supplies unique names;
the writer doesn't track duplicates. `add_string` and `add_unsigned` validate
all text before writing even a comma. A bad key or value leaves the writer
ready for the next field. `take()` transfers the completed bytes and resets
the writer. With no accepted fields it returns `{}`. The ownership client
checks recovery, escaped keys and reuse without changing the first document.

Each client imports `json.common` to see the API and `json` to load the
implementations. [The assembly module](json/assemble.ly) lists those modules
once for both clients. Imports are file-local: loading the implementations
alone does not make the declarations in Common visible.

The runner compiles each client in a fresh application directory against
this checkout, without copying the library. To build the example directly:

```sh
/path/to/lyric examples/summary/main.ly --bind examples/summary json "$PWD/json" \
    --bind "$PWD/json" utf8 "$PWD/../lyric-utf8/utf8" -o summary
```

The first binding lets the application import `json`. The second gives JSON the
name `utf8`. JSON combines surrogate pairs and interprets escapes; the UTF-8
library checks byte sequences and encodes Unicode scalars. Giving `utf8`
only to the application cannot satisfy JSON's imports.

The ownership test also imports the same tree as `unicode` and calls
`utf8.validate`: the local import name does not rename the package. Each
project resolves `common` in its own root. No search path, downloads or
version selection are involved. See [guidance](GUIDANCE.md).

## License

[Apache License, Version 2.0](LICENSE).
