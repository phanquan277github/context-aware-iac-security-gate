"""Observe tool results without changing the accepted CLI's behavior or return values."""
import argparse
import json
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO))
from scripts import run_prototype_gate_v1 as cli
from scripts.prototype_v1 import terraform_checkov as tools


def main():
    boundary = sys.argv.index('--')
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence-dir', required=True, type=Path)
    args = parser.parse_args(sys.argv[1:boundary])
    original = tools._run
    counter = 0

    def observe(*values, **kwargs):
        nonlocal counter
        result = original(*values, **kwargs)
        counter += 1
        with (args.evidence_dir / f'tool-{counter:02d}.json').open('x') as stream:
            json.dump(result, stream, indent=2)
        if '-o' in result['command'] and 'json' in result['command']:
            with (args.evidence_dir / 'checkov.stdout.json').open('x') as stream:
                stream.write(result['stdout'])
            with (args.evidence_dir / 'checkov.stderr.log').open('x') as stream:
                stream.write(result['stderr'])
        return result  # Same object, no replacement/fallback or exception swallowing.

    tools._run = observe
    try:
        return cli.main(sys.argv[boundary + 1:])
    finally:
        tools._run = original


if __name__ == '__main__':
    raise SystemExit(main())
