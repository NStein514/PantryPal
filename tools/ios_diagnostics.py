"""Publish bounded, useful simulator diagnostics without long compiler commands."""
from pathlib import Path


def report(message):
    escaped = message.replace('%', '%25').replace('\r', '%0D').replace('\n', '%0A')
    print('::notice::' + escaped, flush=True)


for path in sorted(Path('ios-smoke-results').glob('*.log'), reverse=True):
    lines = path.read_text(errors='replace').splitlines()
    # Always include the end: XCTest launch/install failures need not say "error:".
    useful = [line[:450] for line in lines if len(line) < 1500 and 'appintentsnltrainingprocessor' not in line]
    tail = useful[-80:]
    for start in range(0, len(tail), 10):
        report(path.name + '\n' + '\n'.join(tail[start:start+10])[:3400])
