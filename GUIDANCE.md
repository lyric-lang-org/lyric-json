# Guidance for JSON contributors

## Start with a reader, not a representation

Imagine a tool reading this small document:

```json
{"library":"json","edition":2,"modules":["reader","writer"]}
```

The tool needs a name, an integer and a sequence of strings. It should be able
to explain a failure to the person who wrote the file. A missing closing bracket
is a JSON problem. A missing edition is the tool's problem. A recommendation
changing tomorrow is neither. Keep registry policy out of the library.

This is an example, not a proposed manifest format or a real release.

## First experiment

Build a small independent Lyric client alongside the library. Have it read the
example, use the values and write a document another reader can consume. Feed it
a truncated array and a valid document followed by junk. Check where parsing
failed and that the client did not act on a partial success. Name any subset we
implement; don't advertise a complete JSON reader on the strength of one example.

Use RFC 8259 as the starting point for interoperability. Settle these choices
with examples before relying on them:

- Can a caller distinguish an absent member, explicit null and the wrong type?
- What happens to duplicate names, including `"a"` and `"\u0061"`? A manifest
  must not silently acquire different meanings in different tools.
- Can `9007199254740993` survive a read and write without rounding? Which
  conversions are explicit, and how do they report range errors?
- How do we handle invalid UTF-8, escaped surrogate pairs, lone surrogates,
  excessive nesting and input size limits? What unit does an error offset use?

## Who keeps the bytes alive?

Try reading a string containing an escape, then reusing the input buffer.
A slice of the original bytes is not always the decoded string. Before choosing
an API, show who owns input, decoded data and output, how long a selected value
remains usable, and what is released after a failure halfway through a document.
Compare a document representation with reading only what this client needs.
Measure allocations, copies, peak memory and time on equivalent validated work.
Don't commit to two APIs before demonstrating a reason for both.

## What travels with a release

Develop independent, readable graders alongside the client. Check expected
values directly: a reader and writer with the same bug can pass a round trip.
Check intended diagnostics, not just unsuccessful exits. Keep public examples,
fixtures and graders usable against a different implementation. Teach the actual
algorithms, lifetimes, mistakes and corrections in the executable specification.
A change proposal should explain what somebody reconstructing the library needs
to learn, with the failing example or measurement where possible.

Pin the accepted source, book, grader inputs, dependencies, license notices,
credit and verification evidence. Report reconstruction separately from running
checks on the reference code. A new accepted execution and edition defines a
new major release, not every experimental rebuild. Consumers get working code.

Test distribution from outside this checkout. A new `ly` builder needs the
pinned JSON input without first running `ly`. An existing locked consumer must
still get these bytes after the catalog recommends another release.
