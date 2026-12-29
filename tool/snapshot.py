#!/usr/bin/env python3
"""Compact architectural snapshot of the pomodoro_tracker repo.

Prints four sections to stdout for architect review:
  1. ## Git           — HEAD oneline + working-tree status
  2. ## Dependencies  — direct entries under `dependencies:` in pubspec.yaml
  3. ## lib/ API      — per-file line count + one-line public declarations
  4. ## tests/        — per-file line count + test/testWidgets counts

Standard library only; deterministic (sorted paths); read-only.
"""

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# --- regexes -------------------------------------------------------------

CLASS_RE = re.compile(
    r'^(?:abstract\s+|base\s+|final\s+|sealed\s+|interface\s+|macro\s+)*'
    r'(class|enum|mixin|extension)\s+([\w<]+)'
)
TOPLEVEL_FUNC_RE = re.compile(
    r'^(?:abstract\s+|external\s+|covariant\s+)*[\w<>, ?\[\]]+\s+(\w+)\s*\('
)
TOPLEVEL_GETTER_RE = re.compile(r'^[\w<>, ?\[\]]+\s+get\s+(\w+)')
MEMBER_RE = re.compile(
    r'^  (?:(?:static|FutureOr<[^>]*>|Future<[^>]*>|[\w<>, ?\[\]]+)\s+)+'
    r'(\w+)\s*\('
)
GETTER_MEMBER_RE = re.compile(
    r'^  (?:static\s+)?(?:[\w<>, ?\[\]]+\s+)?get\s+(\w+)'
)
DEP_RE = re.compile(r'^  ([A-Za-z_][\w]*):\s*(.*)$')

# First words that look like declarations but are not.
TOPLEVEL_SKIP = {
    'import', 'export', 'part', 'library', 'typedef', 'final', 'const',
    'var', 'late', 'operator', 'assert', 'return', 'throw', 'if', 'for',
    'while', 'switch', 'do', 'else', 'case', 'default', 'yield', 'await',
    'rethrow', 'try', 'catch', 'finally', 'on', 'is', 'as', 'in', 'new',
    'this', 'super',
}
# Member names excluded from the outline: lifecycle overrides that carry no
# architectural signal, plus the `void Function(...)?` field false-positive.
SKIP_NAMES = {'build', 'dispose', 'createState', 'Function'}

# --- scanning helpers ----------------------------------------------------


def _scan(line: str):
    """Yield (index, char, paren_depth) outside string literals."""
    depth = 0
    quote = None
    i = 0
    while i < len(line):
        c = line[i]
        if quote is not None:
            if c == '\\':
                i += 2
                continue
            if c == quote:
                quote = None
        elif c in '"\'':
            quote = c
        elif c == '(':
            depth += 1
        elif c == ')':
            depth -= 1
        yield i, c, depth
        i += 1


def paren_depth(line: str) -> int:
    """Unbalanced open-paren count of a (partial) signature line."""
    depth = 0
    for _, _, d in _scan(line):
        depth = d
    return depth


def strip_body(line: str) -> str:
    """Trim a declaration line to its signature (drop `{...}`/`=> ...`)."""
    line = line.strip()
    if '=>' in line:
        return line.split('=>', 1)[0].rstrip()
    for i, c, depth in _scan(line):
        if c == '{' and depth == 0:
            return line[:i].rstrip()
    return re.sub(r'\s+(async|sync\*?)$', '', line).rstrip()


def join_signature(lines, i, limit=24):
    """Join a multi-line signature (lines[i]...) until parens balance.

    Returns (joined_line, last_consumed_index).
    """
    parts = [lines[i].strip()]
    j = i
    while paren_depth(' '.join(parts)) > 0 and j + 1 < len(lines):
        if j - i >= limit:
            break
        j += 1
        nxt = lines[j].strip()
        if nxt.startswith('//'):
            continue
        parts.append(nxt)
    joined = re.sub(r'\s+', ' ', ' '.join(parts))
    joined = re.sub(r',\s*([}\)])', r'\1', joined)
    joined = re.sub(r'[\(\{]\s+', lambda m: m.group(0)[0], joined)
    joined = joined.rstrip()
    if joined.endswith(','):
        joined = joined[:-1].rstrip()
    return strip_body(joined), j


def read_lines(path: Path) -> list:
    return path.read_text(encoding='utf-8', errors='replace').splitlines()


# --- sections ------------------------------------------------------------


def git_section() -> list:
    try:
        log = subprocess.run(
            ['git', 'log', '-1', '--oneline'],
            cwd=str(ROOT), capture_output=True, text=True, timeout=15,
        )
        status = subprocess.run(
            ['git', 'status', '--short'],
            cwd=str(ROOT), capture_output=True, text=True, timeout=15,
        )
        if log.returncode != 0 or status.returncode != 0:
            return ['(git unavailable)']
    except (OSError, subprocess.SubprocessError):
        return ['(git unavailable)']
    out = [log.stdout.strip() or '(no commits)']
    short = status.stdout.strip()
    out.append(short if short else '(clean)')
    return out


def dependencies_section() -> list:
    pubspec = ROOT / 'pubspec.yaml'
    if not pubspec.exists():
        return ['(pubspec.yaml missing)']
    deps = []
    in_block = False
    for line in read_lines(pubspec):
        if line and not line.startswith((' ', '\t', '#')):
            in_block = line.rstrip() == 'dependencies:'
            continue
        if not in_block:
            continue
        stripped = line.strip()
        if not stripped or stripped.startswith('#'):
            continue
        if line.startswith(('    ', '\t')):
            continue  # continuation, e.g. `sdk: flutter`
        m = DEP_RE.match(line)
        if not m:
            continue
        name, constraint = m.group(1), m.group(2).strip()
        if name == 'flutter' and not constraint:
            continue  # `flutter: sdk: flutter` boilerplate
        deps.append(f'{name}: {constraint}' if constraint else name)
    return [f'- {d}' for d in deps] or ['- (none)']


def extract_member(line: str, class_name: str):
    """One-line public member declaration at class-body indent, or None."""
    if not line.startswith('  ') or line.startswith('   '):
        return None
    stripped = line.strip()
    if stripped.startswith(('@', '}', '{', ']', ')', '/', '#', ':', "'")):
        return None
    # Public constructor of this class (skips `ClassName._private`).
    ctor = re.match(
        r'^(?:(?:const|factory|external)\s+)?%s(\.[\w$]+)?\s*[\(\{]'
        % re.escape(class_name),
        stripped,
    )
    if ctor and not class_name.startswith('_'):
        named = ctor.group(1) or ''
        if not named.startswith('._'):
            return strip_body(line)
    # Public getter.
    g = GETTER_MEMBER_RE.match(line)
    if g and not g.group(1).startswith('_'):
        return strip_body(line)
    # Public method.
    m = MEMBER_RE.match(line)
    if m:
        name = m.group(1)
        first = stripped.split()[0]
        if (
            name.startswith('_')
            or name in SKIP_NAMES
            or first in TOPLEVEL_SKIP
        ):
            return None
        return strip_body(line)
    return None


def extract_toplevel(line: str):
    """One-line public top-level declaration, or None."""
    if line.startswith((' ', '\t', '}', ')', ']', '@', '/', '#')):
        return None
    parts = line.split()
    if not parts or parts[0] in TOPLEVEL_SKIP:
        return None
    g = TOPLEVEL_GETTER_RE.match(line)
    if g:
        if g.group(1).startswith('_'):
            return None
        return strip_body(line)
    m = TOPLEVEL_FUNC_RE.match(line)
    if m and not m.group(1).startswith('_'):
        return strip_body(line)
    return None


def api_section() -> list:
    lib = ROOT / 'lib'
    if not lib.is_dir():
        return ['(lib/ missing)']
    out = []
    for path in sorted(lib.rglob('*.dart'), key=lambda p: p.relative_to(ROOT)):
        rel = path.relative_to(ROOT).as_posix()
        lines = read_lines(path)
        out.append(f'{rel} ({len(lines)}L)')
        in_class = False
        class_name = ''
        public_class = False
        i = 0
        while i < len(lines):
            line = lines[i]
            i += 1
            if not line.strip():
                continue
            if not line.startswith((' ', '\t')):
                m = CLASS_RE.match(line)
                if m:
                    class_name = m.group(2)
                    # Single-line declarations (`enum X { a, b }`) do not
                    # open a class body.
                    in_class = '}' not in line.split('{', 1)[-1]
                    # Public-API outline: skip private types.
                    public_class = not class_name.startswith('_')
                    if public_class:
                        out.append('  ' + strip_body(line))
                    continue
                if line.startswith('}'):
                    in_class = False
                    continue
                if not in_class:
                    decl = extract_toplevel(line)
                    if decl and paren_depth(line) > 0:
                        decl, last = join_signature(lines, i - 1)
                        i = last + 1
                    if decl:
                        out.append('  ' + decl)
                continue
            # Indented line: only public class bodies contribute members.
            if in_class:
                if line.rstrip() == '}':
                    in_class = False
                    continue
                member = extract_member(line, class_name)
                if member is not None and public_class:
                    if paren_depth(line) > 0:
                        member, last = join_signature(lines, i - 1)
                        i = last + 1
                    out.append('    ' + member)
    return out


def tests_section() -> list:
    test_dir = ROOT / 'test'
    if not test_dir.is_dir():
        return ['(test/ missing)']
    out = []
    for path in sorted(
        test_dir.rglob('*.dart'), key=lambda p: p.relative_to(ROOT)
    ):
        rel = path.relative_to(ROOT).as_posix()
        lines = read_lines(path)
        n = '\n'.join(lines).count('test(') + '\n'.join(lines).count(
            'testWidgets('
        )
        out.append(f'{rel} ({len(lines)}L, {n} tests)')
    return out or ['(none)']


# --- main ----------------------------------------------------------------


def main() -> int:
    print('## Git')
    for line in git_section():
        print(line)
    print()
    print('## Dependencies')
    for line in dependencies_section():
        print(line)
    print()
    print('## lib/ API')
    for line in api_section():
        print(line)
    print()
    print('## tests/')
    for line in tests_section():
        print(line)
    return 0


if __name__ == '__main__':
    sys.exit(main())
