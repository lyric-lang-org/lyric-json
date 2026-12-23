package json
import common

// Only an opening delimiter can introduce an empty container.
func begin_container(const input: [u8], var at: u64, opening: u8, closing: u8) -> Result<bool> {
    expect(input, at, opening)?
    spaces(input, at)
    if at < len(input) && input[at] == closing {
        at += 1u64
        return Result<bool>.Ok(false)
    }
    return Result<bool>.Ok(true)
}

// Called after one complete value. A comma commits us to another value;
// never reuse the empty-container check here.
func after_value(const input: [u8], var at: u64, closing: u8) -> Result<bool> {
    spaces(input, at)
    if at < len(input) && input[at] == ',' {
        at += 1u64
        spaces(input, at)
        if at >= len(input) || input[at] == closing {
            let expected = if closing == ']' { "array value" } else { "object member name" }
            return Result<bool>.Err(Status.error(StatusCode.InvalidArgument, f"expected {expected} after comma"))
        }
        return Result<bool>.Ok(true)
    }
    expect(input, at, closing)?
    return Result<bool>.Ok(false)
}

pub func begin_array(const input: [u8], var at: u64) -> Result<bool> {
    return begin_container(input, at, '[', ']')
}

pub func next_element(const input: [u8], var at: u64) -> Result<bool> {
    return after_value(input, at, ']')
}

pub func begin_object(const input: [u8], var at: u64) -> Result<bool> {
    return begin_container(input, at, '{', '}')
}

pub func next_member(const input: [u8], var at: u64) -> Result<bool> {
    return after_value(input, at, '}')
}

pub func member_name(const input: [u8], var at: u64) -> Result<[u8]> {
    let name = string_value(input, at)?
    expect(input, at, ':')?
    return Result<[u8]>.Ok(name)
}
