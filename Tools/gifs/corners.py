# corners.py <file.gif>: makes the magenta corners of the first picture see-through. The later pictures never touch them.
# Doing it here keeps the file small: ffmpeg writes every picture completely when something in it is see-through.
import os, sys
path = sys.argv[1]
data = bytearray(open(path, 'rb').read())
size = 2 << (data[10] & 7)
table = data[13:13 + 3 * size]
key = next(k for k in range(size) if table[3 * k:3 * k + 3] == b'\xff\x00\xff')

i, first, delays = 13 + 3 * size, None, []
while data[i] != 0x3B:
    if data[i] == 0x21:
        if data[i + 1] == 0xF9:
            first = first or i
            delays.append(data[i + 4] | data[i + 5] << 8)
        i += 2
    else:
        i += 11 + (3 * (2 << (data[i + 9] & 7)) if data[i + 9] & 0x80 else 0)
    while data[i]:
        i += data[i] + 1
    i += 1
data[first + 3] |= 1
data[first + 6] = key
open(path, 'wb').write(data)
print(f'{os.path.basename(path)}: {data[6] | data[7] << 8} x {data[8] | data[9] << 8}, {len(delays)} pictures in {sum(delays) / 100} s, {len(data) / 1000:.0f} KB')
