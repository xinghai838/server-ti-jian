import sys

PATH = 'README.md'
NEW_LINE = 'bash server-ti-jian.sh --verbose   # 只读体检时连原始命令输出一起打印'

with open(PATH, 'r', encoding='utf-8') as f:
    text = f.read()

if '--verbose' in text:
    print('already contains --verbose, skip')
    sys.exit(0)

lines = text.split('\n')
out = []
inserted = False
for ln in lines:
    out.append(ln)
    if (not inserted) and ln.startswith('bash server-ti-jian.sh') and ln.rstrip().endswith('# \u53ea\u8bfb\u4f53\u68c0'):
        out.append(NEW_LINE)
        inserted = True

if not inserted:
    print('anchor not found, abort')
    sys.exit(1)

text = '\n'.join(out)

with open(PATH, 'w', encoding='utf-8', newline='\n') as f:
    f.write(text)

print('patched ok')
