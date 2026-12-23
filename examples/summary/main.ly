import json.common
import json

func count_modules(const input: [u8], var at: u64) -> Result<u64> {
    var count = 0u64
    var more = json.begin_array(input, at)?
    while more {
        let module_name = json.string_value(input, at)?
        count += 1u64
        more = json.next_element(input, at)?
    }
    return Result<u64>.Ok(count)
}

func summary(const input: [u8], var at: u64) -> Result<[u8]> {
    var name: [u8] = []
    var edition = 0u64
    var count = 0u64
    var has_name = false
    var has_edition = false
    var has_modules = false
    var more = json.begin_object(input, at)?
    while more {
        let start = at
        let key = json.member_name(input, at)?
        if key == "library" && !has_name {
            name = json.string_value(input, at)?
            has_name = true
        } else if key == "edition" && !has_edition {
            edition = json.unsigned_value(input, at)?
            has_edition = true
        } else if key == "modules" && !has_modules {
            count = count_modules(input, at)?
            has_modules = true
        } else {
            at = start
            return Result<[u8]>.Err(Status.error(StatusCode.InvalidArgument, "duplicate or unknown member"))
        }
        more = json.next_member(input, at)?
    }
    json.finish(input, at)?
    if !has_name || !has_edition || !has_modules {
        return Result<[u8]>.Err(Status.error(StatusCode.InvalidArgument, "expected library, edition and modules"))
    }
    // Nothing reaches stdout until both the input and the response are complete.
    var output = json.ObjectWriter()
    output.add_string("library", name)?
    output.add_unsigned("edition", edition)?
    output.add_unsigned("moduleCount", count)?
    return Result<[u8]>.Ok(output.take())
}

func load() -> Result<[u8]> {
    let file = std.io.open_file("input.json")?
    var input: [u8] = []
    var buffer: [u8] = []
    buffer.resize(4096)
    do {
        let count = file.read(buffer)?
    } while count != 0u64 {
        var i = 0u64
        while i < count {
            input.push(buffer[i])
            i += 1u64
        }
    }
    file.close()?
    return Result<[u8]>.Ok(input)
}

func report(message: [u8]) {
    while len(message) != 0u64 {
        match std.io.write_once(2, message) {
            Err(error) => { return }
            Ok(sent) => {
                if sent == 0u64 { return }
                var i = sent
                while i < len(message) {
                    message[i - sent] = message[i]
                    i += 1u64
                }
                message.truncate(len(message) - sent)
            }
        }
    }
}

func main() {
    match load() {
        Err(error) => { report(f"input.json: {error.message()}\n") }
        Ok(input) => {
            var at = 0u64
            match summary(input, at) {
                Ok(output) => { println(output) }
                Err(error) => { report(f"JSON byte {at}: {error.message()}\n") }
            }
        }
    }
}
