import re, glob, sys
KW_OPEN = {'if','for','while','switch','try','function','parfor'}
def check(f):
    errs = []; stack = []; depth = 0; brk = []
    for ln, line in enumerate(open(f).read().split('\n'), 1):
        i = 0; toks = []; prev = ''
        while i < len(line):
            c = line[i]
            if c == '%': break
            if c == '"':
                j = line.find('"', i+1)
                if j < 0: errs.append((ln, 'unterminated "')); break
                i = j+1; prev = 'S'; continue
            if c == "'":
                if prev and (prev[-1].isalnum() or prev[-1] in "_)]}'." ):
                    i += 1; prev = "'"; continue
                j = i+1
                while True:
                    j = line.find("'", j)
                    if j < 0: errs.append((ln, "unterminated '")); j = len(line); break
                    if j+1 < len(line) and line[j+1] == "'": j += 2; continue
                    break
                i = j+1; prev = 'S'; continue
            if c in '([{': brk.append((c, ln))
            if c in ')]}':
                if not brk: errs.append((ln, 'extra '+c))
                else:
                    o, _ = brk.pop()
                    if '([{'.index(o) != ')]}'.index(c): errs.append((ln, 'mismatch '+o+c))
            m = re.match(r'[A-Za-z_]\w*', line[i:])
            if m:
                w = m.group(0)
                if not brk and not (prev == '.'):
                    if w in KW_OPEN: stack.append((w, ln))
                    elif w == 'end':
                        if not stack: errs.append((ln, 'extra end'))
                        else: stack.pop()
                i += len(w); prev = w; continue
            if not c.isspace(): prev = c
            i += 1
        if brk and not line.rstrip().endswith('...') and brk[-1][0] in '(':
            if not re.search(r'\.\.\.\s*(%.*)?$', line):
                errs.append((ln, 'unclosed ( at line end')); brk.clear()
    for w, ln in stack:
        errs.append((ln, 'unclosed '+w))
    if brk: errs.append((brk[-1][1], 'unclosed '+brk[-1][0]))
    return errs
bad = 0
for f in sorted(glob.glob('**/*.m', recursive=True)):
    e = check(f)
    if e: bad += 1; print(f, e)
print('files with issues:', bad)
