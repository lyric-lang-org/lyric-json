package json
import common
import utf8

const HEX: [u8] = "0123456789ABCDEF"

pub func quote(var output: [u8], const text: [u8]) -> Status {
    validate_text(text)?
    emit_string(output, text)
    return Status.ok()
}

func validate_text(const text: [u8]) -> Status {
    // Check the whole string before even growing the caller's buffer.
    var at = 0u64
    return utf8.validate(text, at)
}

// Call only after validating all text for the operation.
func emit_string(var output: [u8], const text: [u8]) {
    output.push('"')
    for c in text {
        if c < 32u8 {
            output.push('\\')
            output.push('u')
            output.push('0')
            output.push('0')
            output.push(HEX[c / 16u8])
            output.push(HEX[c % 16u8])
        } else {
            if c == '"' || c == '\\' {
                output.push('\\')
            }
            output.push(c)
        }
    }
    output.push('"')
}

// No separate field count: an empty buffer means no field was accepted.
func emit_key(var output: [u8], const key: [u8]) {
    if len(output) == 0u64 {
        output.push('{')
    } else {
        output.push(',')
    }
    emit_string(output, key)
    output.push(':')
}

pub func ObjectWriter.add_string(self, const key: [u8], const value: [u8]) -> Status {
    validate_text(key)?
    validate_text(value)?
    emit_key(self.bytes, key)
    emit_string(self.bytes, value)
    return Status.ok()
}

pub func ObjectWriter.add_unsigned(self, const key: [u8], value: u64) -> Status {
    validate_text(key)?
    emit_key(self.bytes, key)
    let digits = to_string(value)
    for decimal_byte in digits {
        self.bytes.push(decimal_byte)
    }
    return Status.ok()
}

pub func ObjectWriter.take(self) -> [u8] {
    if len(self.bytes) == 0u64 {
        return "{}"
    }
    self.bytes.push('}')
    return replace(self.bytes, [])
}
