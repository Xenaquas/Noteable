import sys, re
data = sys.stdin.read()
for m in re.finditer(r'text="([^"]+)"', data):
    print(m.group(1))
for m in re.finditer(r'content-desc="([^"]+)"', data):
    print("[desc] " + m.group(1))
