#!/usr/bin/env python3
"""M5 experimental extension; default refuses real analysis. See versioned protocol."""
import argparse
import json
import sys
from pathlib import Path
if __package__ in (None, ''):
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from experiments.m5_xgboost_v1 import core


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--preflight', action='store_true')
    mode.add_argument('--run-real', action='store_true')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args(argv)
    if args.preflight:
        result = core.preflight()[-1]
    else:
        if args.output is None:
            parser.error('--output is required for --run-real')
        result = core.execute(args.output)
    print(json.dumps(result, indent=2, ensure_ascii=False, allow_nan=False))
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
