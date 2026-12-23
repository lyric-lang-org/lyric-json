"""Build two consumers independently of the library checkout and of each other."""
from pathlib import Path
import subprocess
import sys
import tempfile

import observations
import summary

ROOT = Path(__file__).resolve().parents[1]


def check_ownership(client):
    result = subprocess.run([client], cwd=client.parent, capture_output=True, timeout=5)
    if result.returncode or result.stderr:
        raise AssertionError(result)
    observations.check_ownership(result.stdout)


def exercise(compiler, source, check):
    with tempfile.TemporaryDirectory(prefix='lyric-json-') as directory:
        work = Path(directory)
        options = ['--bind', library, 'utf8', codec, '--bind', '.', 'json', library]
        text = (ROOT / source).read_text()
        if source == 'graders/ownership.ly':
            # Both trees must resolve import common to their own declarations.
            (work / 'common').mkdir()
            (work / 'common/customer.ly').write_text(
                'package customer\npub func edition() -> u64 { return 42u64 }\n')
            options.extend(['--bind', '.', 'unicode', codec])
        (work / 'main.ly').write_text(text)
        client = work / 'client'
        subprocess.run([compiler, 'main.ly', *options, '-o', client], cwd=work,
                       check=True, timeout=120)
        check(client)
        if source == 'examples/summary/main.ly':
            # The app's own binding cannot satisfy JSON's import.
            refused = work / 'wrong_owner'
            failure = subprocess.run(
                [compiler, 'main.ly', '--bind', '.', 'json', library,
                 '--bind', '.', 'utf8', codec, '-o', refused],
                cwd=work, capture_output=True, timeout=120)
            assert failure.returncode == 1 and not failure.stdout, failure
            assert b'LYC009:' in failure.stderr, failure
            assert bytes(library / 'utf8') in failure.stderr, failure
            assert not refused.exists()
            print('PASS binding isolation')
        print('PASS', source)


if __name__ == '__main__':
    if not __debug__ or len(sys.argv) not in (3, 4):
        sys.exit('Usage: python3 -B graders/run.py /path/to/lyric /path/to/lyric-utf8/utf8 [JSON_SOURCE] (without -O)')
    compiler = Path(sys.argv[1]).resolve(strict=True)
    codec = Path(sys.argv[2]).resolve(strict=True)
    library = (Path(sys.argv[3]) if len(sys.argv) == 4 else ROOT / 'json').resolve(strict=True)
    exercise(compiler, 'examples/summary/main.ly', summary.check)
    exercise(compiler, 'graders/ownership.ly', check_ownership)
