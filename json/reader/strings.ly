package json
import common
import utf8

// UTF-16 surrogate halves: U+D800..DBFF and U+DC00..DFFF.
const HIGH_FIRST: u32 = 55296u32
const HIGH_LAST: u32 = 56319u32
const LOW_FIRST: u32 = 56320u32
const LOW_LAST: u32 = 57343u32
const SUPPLEMENTARY: u32 = 65536u32

func hex_unit(const input: [u8], var at: u64) -> Result<u32> {
    var unit_value = 0u32
    var count = 0u64
    while count < 4u64 {
        if at >= len(input) {
            return Result<u32>.Err(Status.error(StatusCode.InvalidArgument, "incomplete Unicode escape"))
        }
        let c = input[at]
        var nibble = 0u32
        if digit(c) {
            nibble = (c - '0') as u32
        } else if c >= 'A' && c <= 'F' {
            nibble = 10u32 + ((c - 'A') as u32)
        } else if c >= 'a' && c <= 'f' {
            nibble = 10u32 + ((c - 'a') as u32)
        } else {
            return Result<u32>.Err(Status.error(StatusCode.InvalidArgument, "expected hex digit"))
        }
        unit_value = unit_value * 16u32 + nibble
        count += 1u64
        at += 1u64
    }
    return Result<u32>.Ok(unit_value)
}

func unicode_escape(const input: [u8], var at: u64, var output: [u8]) -> Status {
    let start = at
    var scalar = hex_unit(input, at)?
    if scalar >= HIGH_FIRST && scalar <= HIGH_LAST {
        // No whitespace is allowed between the two escapes.
        if at >= len(input) || input[at] != '\\' {
            return Status.error(StatusCode.InvalidArgument, "missing low surrogate")
        }
        at += 1u64
        if at >= len(input) || input[at] != 'u' {
            return Status.error(StatusCode.InvalidArgument, "expected Unicode escape")
        }
        at += 1u64
        let second = at
        let low = hex_unit(input, at)?
        if low < LOW_FIRST || low > LOW_LAST {
            at = second
            return Status.error(StatusCode.InvalidArgument, "expected low surrogate")
        }
        scalar = SUPPLEMENTARY + (scalar - HIGH_FIRST) * 1024u32 + (low - LOW_FIRST)
    } else if scalar >= LOW_FIRST && scalar <= LOW_LAST {
        at = start
        return Status.error(StatusCode.InvalidArgument, "unpaired low surrogate")
    }
    return utf8.append(output, scalar)
}

pub func string_value(const input: [u8], var at: u64) -> Result<[u8]> {
    expect(input, at, '"')?
    var output: [u8] = []
    while at < len(input) {
        let c = input[at]
        if c == '"' {
            at += 1u64
            return Result<[u8]>.Ok(output)
        }
        if c < 32u8 {
            return Result<[u8]>.Err(Status.error(StatusCode.InvalidArgument, "raw control byte"))
        }
        if c == '\\' {
            at += 1u64
            if at == len(input) {
                return Result<[u8]>.Err(Status.error(StatusCode.InvalidArgument, "unfinished escape"))
            }
            let code = input[at]
            at += 1u64
            if code == 'u' {
                unicode_escape(input, at, output)?
            } else if code == '"' || code == '\\' || code == '/' {
                output.push(code)
            } else if code == 'b' {
                output.push(8u8)
            } else if code == 'f' {
                output.push(12u8)
            } else if code == 'n' {
                output.push(10u8)
            } else if code == 'r' {
                output.push(13u8)
            } else if code == 't' {
                output.push(9u8)
            } else {
                at -= 1u64
                return Result<[u8]>.Err(Status.error(StatusCode.InvalidArgument, "unknown escape"))
            }
        } else if c < 128u8 {
            output.push(c)
            at += 1u64
        } else {
            var first = at
            let decoded = utf8.decode(input, at)?
            while first < at {
                output.push(input[first])
                first += 1u64
            }
        }
    }
    return Result<[u8]>.Err(Status.error(StatusCode.InvalidArgument, "unterminated string"))
}
