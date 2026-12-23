"""Independent byte expectations for the public ownership client."""
import json


def check_ownership(stdout):
    literal = br'"Bill\u0000\uD834\uDD1E"'
    decoded = json.loads(literal)
    quoted = json.dumps(decoded, ensure_ascii=False).encode()
    prefix = b'\n'.join([b'42', b'true 3', str(len(literal)).encode(), decoded.encode(), b'true',
                         b'prefix:' + quoted, b''])
    assert stdout.startswith(prefix), stdout
    capacity, newline, rest = stdout[len(prefix):].partition(b'\n')
    failed, before, after = capacity.split(b' ')
    assert newline and failed == b'false' and before.isdigit(), capacity
    assert int(before) >= len(b'prefix:') and before == after, capacity
    expected = [b'prefix:', b'{}', b'true', b'false', b'false', b'true', b'true',
                b'{"x":0}', br'{"a\"b":"yes","n":9007199254740993}', b'']
    assert rest == b'\n'.join(expected), rest
