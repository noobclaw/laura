#!/usr/bin/env python3
"""Read-only lexical screening. Results require human review, not legal interpretation."""
from __future__ import annotations

import argparse
from bisect import bisect_right
import hashlib
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

EXTENSIONS = {'.js', '.mjs', '.cjs', '.jsx', '.ts', '.tsx', '.java', '.kt', '.cs', '.swift'}
IGNORED = {'node_modules', '.git', '.cache', 'vendor', 'coverage'}
LEXEMES = re.compile(
    r'//[^\n]*|/\*[\s\S]*?\*/|'
    r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|`(?:\\.|[^`\\])*`|'
    r'[A-Za-z_$][\w$]*|(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?|'
    r'===|!==|=>|\*\*|&&|\|\||\?\?|\?\.|==|!=|<=|>=|\+\+|--|[^\s]'
)
WORDS = set('async await break case catch class const continue debugger default delete do else export extends '
            'false finally for from function get if import in instanceof let new null of return set static super '
            'switch this throw true try typeof undefined var void while with yield'.split())


def files_in(root: Path):
    candidates = [root] if root.is_file() else root.rglob('*')
    return sorted(p for p in candidates if p.is_file() and p.suffix in EXTENSIONS
                  and not any(part in IGNORED for part in p.relative_to(root.parent if root.is_file() else root).parts))


def read_code(path: Path):
    content = path.read_text(encoding='utf-8', errors='replace')
    newlines = [match.start() for match in re.finditer('\n', content)]
    tokens = [(m.group(), bisect_right(newlines, m.start()) + 1)
              for m in LEXEMES.finditer(content)
              if not m.group().startswith(('//', '/*'))]
    return content, tokens


def fingerprints(tokens, size):
    for offset in range(max(0, len(tokens) - size + 1)):
        digest = hashlib.blake2b('\0'.join(word for word, _ in tokens[offset:offset + size]).encode(), digest_size=16).hexdigest()
        yield digest, offset


def examine(reference: Path, candidate: Path, forbidden: list[str], window: int):
    original_index = defaultdict(list)
    exact_files = defaultdict(list)
    original_names = Counter()
    reference_files = files_in(reference)
    for path in reference_files:
        _, tokens = read_code(path)
        exact_files[hashlib.sha256(path.read_bytes()).hexdigest()].append(str(path))
        original_names.update(word for word, _ in tokens if re.fullmatch(r'[A-Za-z_$][\w$]*', word) and word not in WORDS)
        for digest, offset in fingerprints(tokens, window):
            if len(original_index[digest]) < 3:
                original_index[digest].append({'file': str(path), 'line': tokens[offset][1]})

    matches, duplicated, names, fragments = [], [], Counter(), []
    candidate_files = files_in(candidate)
    matching_windows = 0
    for path in candidate_files:
        content, tokens = read_code(path)
        names.update(word for word, _ in tokens if re.fullmatch(r'[A-Za-z_$][\w$]*', word) and word not in WORDS)
        for term in forbidden:
            if not term:
                continue
            for occurrence in re.finditer(re.escape(term), content, re.IGNORECASE):
                matches.append({'file': str(path), 'line': content.count('\n', 0, occurrence.start()) + 1, 'term': term})
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        if digest in exact_files:
            duplicated.append({'file': str(path), 'reference_files': exact_files[digest]})
        previous_end = -1
        for digest, offset in fingerprints(tokens, window):
            if digest not in original_index:
                continue
            matching_windows += 1
            if offset < previous_end or len(fragments) >= 100:
                continue
            previous_end = offset + window
            fragments.append({'file': str(path), 'line': tokens[offset][1],
                              'tokens': window, 'reference_locations': original_index[digest]})
    shared = [{'identifier': name, 'candidate_occurrences': names[name], 'reference_occurrences': original_names[name]}
              for name in sorted(names.keys() & original_names.keys(), key=lambda name: (-names[name], name))]
    hard_failure = bool(matches or duplicated or not candidate_files or not reference_files)
    return {
        'ok': not hard_failure,
        'reference_file_count': len(reference_files), 'candidate_file_count': len(candidate_files),
        'forbidden_terms': forbidden, 'forbidden_matches': matches,
        'identical_files': duplicated, 'window_tokens': window,
        'matching_windows': matching_windows, 'fragment_examples': fragments,
        'shared_identifiers': shared,
        'manual_review_required': bool(shared or matching_windows),
        'limits': ['Lexical screening only; no AST/control-flow equivalence analysis.',
                   'Renaming, no matches, or any numeric score does not establish independent authorship or non-infringement.',
                   'Reports locations and identifiers, never matched source strings or literal contents.'],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference', type=Path, required=True)
    parser.add_argument('--candidate', type=Path, required=True)
    parser.add_argument('--forbidden', action='append', default=[])
    parser.add_argument('--window', type=int, default=50)
    parser.add_argument('--out', type=Path, required=True)
    options = parser.parse_args()
    if options.window < 8:
        parser.error('--window must be at least 8 tokens')
    for root in (options.reference, options.candidate):
        if not root.exists():
            parser.error(f'Path does not exist: {root}')
    report = examine(options.reference.resolve(), options.candidate.resolve(), options.forbidden, options.window)
    options.out.parent.mkdir(parents=True, exist_ok=True)
    options.out.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'ok': report['ok'], 'manual_review_required': report['manual_review_required'],
                      'files': report['candidate_file_count'], 'report': str(options.out.resolve())}, ensure_ascii=False))
    return 0 if report['ok'] else 2


if __name__ == '__main__':
    raise SystemExit(main())
