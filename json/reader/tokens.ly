package json
import common

pub func spaces(const input: [u8], var at: u64) {
    while at < len(input) {
        let c = input[at]
        if c != 32u8 && c != 9u8 && c != 10u8 && c != 13u8 {
            return
        }
        at += 1u64
    }
}

pub func expect(const input: [u8], var at: u64, token: u8) -> Status {
    spaces(input, at)
    if at >= len(input) || input[at] != token {
        return Status.error(StatusCode.InvalidArgument, f"expected {[token]}")
    }
    at += 1u64
    return Status.ok()
}

pub func finish(const input: [u8], var at: u64) -> Status {
    spaces(input, at)
    if at != len(input) {
        return Status.error(StatusCode.InvalidArgument, "unexpected trailing input")
    }
    return Status.ok()
}

func digit(c: u8) -> bool {
    return c >= '0' && c <= '9'
}

pub func unsigned_value(const input: [u8], var at: u64) -> Result<u64> {
    spaces(input, at)
    if at >= len(input) || !digit(input[at]) {
        return Result<u64>.Err(Status.error(StatusCode.InvalidArgument, "expected unsigned integer"))
    }
    let start = at
    var value = 0u64
    while at < len(input) && digit(input[at]) {
        if at != start && input[start] == '0' {
            return Result<u64>.Err(Status.error(StatusCode.InvalidArgument, "leading zero"))
        }
        let next = (input[at] - '0') as u64
        // Leave the cursor on the first digit that would overflow.
        if value > (18446744073709551615u64 - next) / 10u64 {
            return Result<u64>.Err(Status.error(StatusCode.OutOfRange, "integer exceeds u64"))
        }
        value = value * 10u64 + next
        at += 1u64
    }
    return Result<u64>.Ok(value)
}
