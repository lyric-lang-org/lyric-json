import common
import unicode
import json.common
import json

func main() {
    println(customer.edition())
    var offset = 0u64
    let valid = utf8.validate("€", offset)
    println(f"{valid.is_ok()} {offset}")
    var input = "\"Bill\\u0000\\uD834\\uDD1E\""
    var at = 0u64
    let decoded = json.string_value(input, at)
    println(at)
    input[1] = 'J'
    input.resize(0)
    match decoded {
        Ok(text) => {
            println(text)
            var output = "prefix:"
            let written = json.quote(output, text)
            println(written.is_ok())
            println(output)
        }
        Err(error) => {
            println(error.message())
            return
        }
    }
    var destination = "prefix:"
    let before = capacity(destination)
    let failed = json.quote(destination, [65u8, 237u8, 160u8, 128u8])
    println(f"{failed.is_ok()} {before} {capacity(destination)}")
    println(destination)
    var writer = json.ObjectWriter()
    let empty = writer.take()
    println(empty)
    let first = writer.add_string("a\"b", "yes")
    println(first.is_ok())
    let invalid = [65u8, 255u8]
    let bad_value = writer.add_string("unfinished field", invalid)
    println(bad_value.is_ok())
    let bad_key = writer.add_unsigned(invalid, 1u64)
    println(bad_key.is_ok())
    let last = writer.add_unsigned("n", 9007199254740993u64)
    println(last.is_ok())
    let result = writer.take()
    let again = writer.add_unsigned("x", 0u64)
    println(again.is_ok())
    let second = writer.take()
    println(second)
    println(result)
}
