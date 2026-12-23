# 1. Read the whole input before printing the answer

## Introduction

```json
{"library":"json","edition":2,"modules":["reader","writer"]}
```

The last bracket tells us there are two modules. The last brace tells us
there are no more members. Neither tells us that the document is good.
Try adding one more byte: `!`.

If we've already printed the summary, it's too late. Propagating an error
with `?` can't take back a write. Our first customer, `examples/summary/main.ly`,
reads **one whole document** and builds a different one before printing it:

```json
{"library":"json","edition":2,"moduleCount":2}
```

## TL;DR

Build the reader and writer behind `json/common/api.ly`. The caller keeps
an input byte array and a zero-based byte offset. Decode strings into owned
arrays, consume unsigned integers exactly and let the caller drive containers.
The writer accumulates a flat object privately. Validate a field before
committing even its comma. Transfer the result rather than copying it.

This is an RFC 8259 subset, not a general document validator. No signed or
fractional numbers, exponents, null or Boolean reader, arbitrary value skip,
recursive tree, or nested writer. The client supplies the nesting and schema.
It holds the whole input; there is no streaming or resource-limit guarantee.

## Start with the customer

Start at the supplied project root. Read the complete Lyric cheat sheet,
`json/common/api.ly`, the summary client and `graders/`. Keep these inputs
unchanged. You also need Python 3 with assertions enabled, native build tools,
a native Lyric compiler supporting `--bind FROM NAME TO` with its
adjacent `stdlib`, and the accepted `lyric-utf8` module (commit `b835209`).
Set `LYRIC` to the absolute compiler **file** and `UTF8` to the absolute
`utf8` **directory**, not the repository. No installed `ly` is needed.
Use the spec-execution procedure if working as a student agent. Ask about
unclear contracts. Don't consult existing JSON solutions or repair history.

The summary client is a worked example, not a second implementation task.
It reads only the number of bytes returned by each read; a short read needn't
mean EOF. It needs one name, one exact integer and a count. A document tree
would retain every module name just to count them. Here each decoded module
name can die as soon as the client counts it. The input stays with the caller;
the library borrows it anew on each call. The cursor is a number, not a
pointer into storage that might move.

Look at the three presence flags. Zero is a legitimate edition, not a missing
edition. An explicit null at that position fails the integer read; an absent
member is a schema error. Compare **decoded** names: `edition` and
`\u0065dition` are the same key. Save the opening quote's offset before
reading the key so the client can blame the second spelling. The library
doesn't know which members are mandatory or unique.

## Connect the modules

Create `json/assemble.ly` in package `json` with imports of `reader` and
`writer`. Put the implementations under `json/reader/` and `json/writer/`,
also in package `json`. Import `common` in each file using the declarations
and `utf8` in each file using the codec. Imports are file-local. Neither
implementation imports the other. Do not change Common or add algorithms to it.

The client imports `json.common` for visibility and `json` for assembly.
Loading a body doesn't re-export its declaration. Conversely, importing
Common obliges the program to supply **every** declared body, even unused
ones (LYC342). Match names, argument names, acquisition modes, visibility
and results exactly. Implement each struct method outside the struct with the
qualified name, for example `ObjectWriter.take`. Don't redeclare the fields.

Why not `import json.common` inside the library? The application calls this
tree `json`; the tree itself starts at the directory containing `assemble.ly`.
Its `common` is local even when the app has another `common`. The compiler
option `--bind "$PWD/json" utf8 "$UTF8"` belongs to the JSON tree. Giving
only the application an `utf8` binding must not work. A second application
binding named `unicode` can point to the same codec; its package is still `utf8`.

## Move the cursor only as far as the evidence permits

Implement `spaces`, `expect` and `finish` first. Skip just space, tab, CR
and LF (32, 9, 13, 10). Check the length before every access. Return from
`spaces` at the first other byte, leaving it for the caller. Lyric reserves
`break` but doesn't implement it.

`expect` skips
spaces and consumes the requested byte or reports what was expected. `finish`
skips spaces and requires EOF. It checks the suffix, **not** whether the
caller read a complete value. Call it after the outer close. Use
`Status.error(StatusCode.InvalidArgument, message)` for bad input, wrapped
in the appropriate `Result.Err` for value operations. Propagate with `?`.
Never print or terminate in the library. Leave the offset at the offending
byte, or the length for a required byte missing at EOF.

For `unsigned_value`, skip spaces and require an ASCII digit. A single zero
is fine; reject another digit following that zero at the second digit. For each
digit `d` widened to `u64`, reject **before** multiplication if the running
value exceeds `(18446744073709551615u64 - d) / 10u64`. Otherwise multiply
by ten, add the digit and advance. Don't consume the following delimiter.
`9007199254740993` would round if routed through a double. A checked integer
trap isn't a parse diagnostic either.

### Two ways to spell a character

`string_value` expects a quote after whitespace. Start an empty owned byte
array. A closing quote ends the token; consume it. Reject unescaped control
bytes below 32. Copy ordinary ASCII. For other raw bytes save the start,
call `utf8.decode(input, at)` and copy the validated interval from the start
up to but excluding the new offset. The codec already advances `at`; don't
increment it again. Preserve its error and offset. On failure the unfinished
local buffer is cleaned up automatically. Return independent storage on
success, not an alias of the input.

After a backslash, accept quote, backslash and slash literally, or `b`, `f`,
`n`, `r`, `t` for bytes 8, 12, 10, 13, 9. Reject anything else except `u`.
For `u`, read exactly four hex digits, either case, multiplying a `u32` by
16 and adding each digit. Reject bad digits before advancing. These four
digits describe a UTF-16 code unit, **not** four UTF-8 bytes. Name the helper
`read_code_unit`, not `unit`: the built-in type already has that name.

A high surrogate (55296–56319) requires another `\u` and a low surrogate
(56320–57343). Save the start of each group of digits. For a lone low surrogate or a
complete second unit that isn't low, restore `at` to that unit's first hex
digit before returning the error. If the partner is missing at the closing
quote, leave `at` on the quote. The client prints `at` directly; putting the
saved position in the message won't correct the prefix. Combine a pair as `65536 + (high - 55296) * 1024 + (low - 56320)`.
Pass the scalar to `utf8.append`; leave UTF-8 encoding to that library.
`"Bill\u0000\uD834\uDD1E"` occupies 24 input bytes including quotes, but
produces nine bytes: four letters, a zero and a four-byte musical symbol.
The zero doesn't terminate a Lyric byte array.

### A comma is a promise

Use the same algorithm for both kinds of container. A begin operation expects
its opening delimiter and skips spaces. If the close follows, consume it and
return false. Otherwise return true, leaving the first item to the caller.
For an object, `member_name` reads a string and consumes the colon before
returning the name. The caller must then consume exactly one value.

After a value, `next_element` or `next_member` skips spaces and consumes a
close (false), or requires a comma and skips spaces (true). If a close follows
a comma, fail **at the close**, not at the comma. Only an opening can be
followed by an empty sequence. The array reader mustn't assume that the next
element is a string just because this customer reads module names.

The supplied client reports `JSON byte N: ` followed by the reason on stderr.
Use these diagnostic fragments (case sensitive); read `graders/summary.py`
for the exact fixtures. The client handles these errors and returns normally.

| Problem | Offset | Reason contains |
|---|---|---|
| Missing separator or close after a value | unexpected byte or EOF | `]` or `}` as appropriate |
| Close immediately after a comma and spaces | close | `after comma` |
| Junk after document | first nonspace | `trailing` |
| Expected unsigned value | first nondigit at start | `integer` |
| Extra digit after initial zero | second digit | `leading zero` |
| Overflow | first impossible digit | `u64` |
| Invalid raw UTF-8 | codec offset | `UTF-8` |
| High surrogate followed by closing quote | quote | `surrogate` |
| Lone low surrogate or complete non-low partner | first hex digit of offending unit | `surrogate` |

Missing `edition` and `duplicate` come from the client. Do not put either
policy in the reader.

## Make a refused field invisible

`quote` appends a quoted string to a **separate** buffer. Call
`utf8.validate` on the entire text first. On error return without even
reserving space. Rolling back the length after a push might restore the
bytes but leave a different capacity. On success write surrounding quotes,
escape quote and backslash with a backslash, encode controls as `\u00XX`
(two hex digits), and preserve other bytes including valid UTF-8.

`ObjectWriter` is a value-like struct with one owned byte array. It knows
whether a field has been accepted: an empty buffer means the first field.
Don't add a counter. Validate **both** key and string value before changing
the buffer. Factor out an emission helper for already validated text. Emit
`{` for the first field or `,` thereafter, then the quoted key, `:` and the
quoted value or exact decimal `u64` digits. No spaces. The caller supplies
unique keys. There is no need to maintain a closing brace between calls;
the client can't see the private buffer.

`take` returns `{}` if empty. Otherwise append `}` and transfer the buffer
with `replace(self.bytes, [])`. Now the writer can start again while the
caller keeps the first document. Test a rejected key and a rejected value
**between** successful fields: a stray comma or half a key will show up.

## Exercises and completion

1. Implement the assembly and reader. Trace the cursor through `[ ]` and
   `["x", ]`. Which call consumes the close, and which must refuse it?
2. Implement the writer. Explain why validating the value inside `quote`
   after emitting the key is too late. Explain who owns the first document
   after the writer is reused.
3. Trace the two spellings of `edition` through the client. Explain why
   converting pairs to a Python dictionary before checking duplicates could
   conceal a faulty writer.
4. Run **JSON-1**, the sole required retained suite, from the supplied root:

```sh
python3 -B graders/run.py "$LYRIC" "$UTF8" "$PWD/json"
```

The third argument selects the implementation independently of the grader.
The checks are Python, not Lyric. Lyric clients exercise the public API and
report observations; don't move grading into them. Personal diagnostic tests
are optional and do not replace JSON-1. No chapter-only checks apply.

* Each positive compilation must succeed within 120 seconds. Each client
  must exit zero within five seconds. On valid input the summary has empty
  stderr and stdout decodes as one UTF-8 JSON object with the expected unique
  keys, string and exact integers. Formatting and member order don't matter.
  On handled errors stdout is empty and stderr starts with the byte prefix
  and includes the required reason. A crash is never a valid rejection.
* The ownership client has empty stderr. `graders/observations.py` checks
  raw stdout, including NUL, newlines, compact writer spelling and field
  order. The prior capacity must cover `prefix:` and be unchanged after
  rejection. The client overwrites and releases input before reporting the
  decoded string and retains both documents across reuse.
* With the binding assigned to the wrong owner the compiler must exit 1
  within 120 seconds, leave no executable, emit no stdout and include
  `LYC009:` and the missing library-local `utf8` path on stderr.

Expect exit zero and these three lines from the runner:

```text
PASS binding isolation
PASS examples/summary/main.ly
PASS graders/ownership.ly
```

Submit your implementation, exercise answers, command, status, streams and
any assistance or unclear instructions. Passing these examples does not
establish full JSON support, performance, or distribution readiness.

## Take it for a Spin

Run this from the `lyric-json` project root with `LYRIC` and `UTF8` set as
above. The first binding lets the summary program import JSON. The second
lets JSON import UTF-8. The program reads `input.json` in its working directory,
so we'll run it in a temporary directory that is removed on exit.

Expect **two summaries with one deliberate error between them**. The second
run adds `!` after the closing `}`. The valid document occupies 60 bytes,
numbered 0 through 59, so `JSON byte 60: unexpected trailing input` points
to that extra `!`. You don't need to edit anything: the last step restores
the original input and runs the program again.

```sh
(
set -eu
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
"$LYRIC" examples/summary/main.ly --bind examples/summary json json \
    --bind json utf8 "$UTF8" -o "$d/summary"
cd "$d"
printf '%s' '{"library":"json","edition":2,"modules":["reader","writer"]}' > input.json
cp input.json original.json
echo '1. Valid input:'
./summary
echo '2. Adding ! after the object. Expect an error at byte 60:'
printf '!' >> input.json
./summary > answer
echo 'Bytes of summary output (expect 0):'
wc -c < answer
echo '3. Restoring the valid input:'
cp original.json input.json
./summary
)
```

The first and last runs should both print:

```json
{"library":"json","edition":2,"moduleCount":2}
```

Why zero bytes in `answer`? The program knows the module count when it
reaches `}`, but it hasn't yet checked what follows. `finish` accepts trailing
whitespace and rejects the `!`. The diagnostic goes to standard error. By
waiting for `finish` before printing anything to standard output, the program
avoids giving the next command a plausible answer for an invalid document.
