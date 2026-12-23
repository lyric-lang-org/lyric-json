"""Run a standalone summary client outside the project, with input.json in its cwd."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

sample = b'{"library":"json","edition":2,"modules":["reader","writer"]}'


def run(client, data):
    with tempfile.TemporaryDirectory() as directory:
        Path(directory, 'input.json').write_bytes(data)
        return subprocess.run([client], cwd=directory, capture_output=True, timeout=5)


def unique_object(pairs):
    # A last-wins decoder would hide duplicate output keys, even escaped ones.
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError('duplicate output key')
    return obj


def check(client):
    for data, name, edition, count in [
        (sample, 'json', 2, 2),
        (sample.replace(b'["reader","writer"]', b'[  ]'), 'json', 2, 0),
        (sample.replace(b'json', b'x'*4097), 'x'*4097, 2, 2),
        (sample.replace(b'json', br'\uD834\uDD1E\u0000'), '𝄞\0', 2, 2),
        (sample.replace(b'2', b'18446744073709551615'), 'json', 2**64-1, 2),
        (br'{"modules":[],"edition":9007199254740993,"library":"a\"b"}', 'a"b', 9007199254740993, 0),
    ]:
        result = run(client, data)
        assert result.returncode == 0 and not result.stderr, result
        expected = {'library': name, 'edition': edition, 'moduleCount': count}
        actual = json.loads(result.stdout.decode('utf-8'), object_pairs_hook=unique_object)
        assert actual == expected and type(actual['edition']) is int and type(actual['moduleCount']) is int, result

    missing = sample.replace(b'"edition":2,', b'')
    number = sample.index(b'2')
    name_start = sample.index(b'json')
    array_gap = sample.replace(b',"writer"', b' "writer"')
    object_gap = sample.replace(b',"edition"', b' "edition"')
    array_tail = sample.replace(b']', b',  ]')
    object_tail = sample.replace(b'}', b',  }')
    for data, offset, reason in [
        (array_gap, array_gap.index(b'"writer"'), b']'),
        (object_gap, object_gap.index(b'"edition"'), b'}'),
        (array_tail, array_tail.index(b']'), b'after comma'),
        (object_tail, object_tail.index(b'}'), b'after comma'),
        (b'{}', 2, b'edition'),
        (sample[:-2], len(sample)-2, b']'),
        (sample+b'!', len(sample), b'trailing'),
        (missing, len(missing), b'edition'),
        (sample[:-1]+br',"\u0065dition":3}', len(sample), b'duplicate'),
        (sample.replace(b'2', b'18446744073709551616'), number+19, b'u64'),
        (sample.replace(b'2', b'02'), number+1, b'leading zero'),
        (sample.replace(b'2', b'null'), number, b'integer'),
        (sample.replace(b'2', b'"2"'), number, b'integer'),
        (sample.replace(b'json', b'\xc0\x80'), name_start, b'UTF-8'),
        (sample.replace(b'json', br'\uD800'), name_start+6, b'surrogate'),
        # Complete but invalid units point to their first hex digit.
        (sample.replace(b'json', br'\uDC00'), name_start+2, b'surrogate'),
        (sample.replace(b'json', br'\uD800\u0041'), name_start+8, b'surrogate'),
    ]:
        result = run(client, data)
        # This Lyric client handles parse errors and returns normally from main.
        assert result.returncode == 0 and not result.stdout, result
        prefix = f'JSON byte {offset}: '.encode()
        assert result.stderr.startswith(prefix), result
        assert reason in result.stderr[len(prefix):], result


if __name__ == '__main__':
    check(Path(sys.argv[1]).resolve(strict=True))
