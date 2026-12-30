# names.py <file>...: looks for the name and the home folder of the user, also as UTF-16 and inside compressed data (zlib and LZFSE).
import os, pwd, re, subprocess, sys, zlib
me = pwd.getpwuid(os.getuid())
words = [word.lower().encode(code) for word in (me.pw_name, me.pw_gecos, me.pw_dir) for code in ('utf-8', 'utf-16-le', 'utf-16-be')]

def count(data):
    data = data.lower()
    return sum(data.count(word) for word in words)

found = 0
for path in sys.argv[1:]:
    data = open(path, 'rb').read()
    plain, packed, pieces = count(data), 0, 0
    for start in re.finditer(rb'\x78[\x01\x5e\x9c\xda]', data):
        try:
            piece = zlib.decompressobj().decompress(data[start.start():], 1 << 24)
        except zlib.error:
            continue
        pieces += len(piece) > 8
        packed += count(piece)
    for start in re.finditer(rb'bvx[12n-]', data):
        # The tool stops at the end of the piece and complains about what comes after it.
        piece = subprocess.run(['compression_tool', '-decode', '-a', 'lzfse'], input=data[start.start():], capture_output=True).stdout
        pieces += len(piece) > 0
        packed += count(piece)
    found += plain + packed
    print(f'{os.path.basename(path)}: the name is {plain} times in it, and {packed} times in its {pieces} compressed pieces')
sys.exit(found > 0)
