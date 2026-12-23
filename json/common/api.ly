package json

// The client owns the input. At failure, at is the zero-based byte offset
// of the unexpected byte (or the input length for unexpected EOF).
// A complete escape in the wrong surrogate role points back to the first
// hex digit of that code unit, not past the digits needed to diagnose it.
// Begin consumes the opening delimiter. Next follows a complete value.
// False means the closing delimiter was consumed; true requires an item.
pub func begin_array(const input: [u8], var at: u64) -> Result<bool>;
pub func next_element(const input: [u8], var at: u64) -> Result<bool>;
pub func begin_object(const input: [u8], var at: u64) -> Result<bool>;
pub func next_member(const input: [u8], var at: u64) -> Result<bool>;
// Decode the key and consume its colon, leaving the value for the caller.
pub func member_name(const input: [u8], var at: u64) -> Result<[u8]>;

pub func spaces(const input: [u8], var at: u64);
pub func expect(const input: [u8], var at: u64, token: u8) -> Status;
pub func string_value(const input: [u8], var at: u64) -> Result<[u8]>;
pub func unsigned_value(const input: [u8], var at: u64) -> Result<u64>;
pub func finish(const input: [u8], var at: u64) -> Status;

// Append to a separate buffer. Invalid UTF-8 leaves both bytes and capacity unchanged.
pub func quote(var output: [u8], const text: [u8]) -> Status;

// Value-like writer with one owned buffer. Validate before growing it.
// Construct with ObjectWriter(). Supply unique keys. Invalid UTF-8 in
// either argument leaves all previously accepted fields intact.
pub struct ObjectWriter {
    bytes: [u8] = []
    pub func add_string(self, const key: [u8], const value: [u8]) -> Status;
    pub func add_unsigned(self, const key: [u8], value: u64) -> Status;
    // Transfer the complete document to the caller and start a new object.
    pub func take(self) -> [u8];
}
