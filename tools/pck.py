#!/usr/bin/env python3
# Godot 4 .pck reader (format v2/v3, unencrypted directory).
#   pck.py list    PCK [GLOB]
#   pck.py extract PCK OUTDIR GLOB...
#   pck.py cat     PCK PATH
import fnmatch
import os
import struct
import sys

PACK_DIR_ENCRYPTED = 1
PACK_REL_FILEBASE = 2
PACK_FILE_ENCRYPTED = 1
PACK_FILE_REMOVAL = 2


def read_dir(f):
	magic, fmt, vmaj, vmin, vpat, flags = struct.unpack("<4s5I", f.read(24))
	if magic != b"GDPC":
		sys.exit("not a pck")
	file_base = struct.unpack("<Q", f.read(8))[0]
	if fmt >= 3:
		dir_ofs = struct.unpack("<Q", f.read(8))[0]
		f.seek(dir_ofs)
	else:
		f.read(16 * 4)
	if flags & PACK_DIR_ENCRYPTED:
		sys.exit("encrypted directory")
	base = file_base if flags & PACK_REL_FILEBASE else 0
	count = struct.unpack("<I", f.read(4))[0]
	entries = []
	for _ in range(count):
		sl = struct.unpack("<I", f.read(4))[0]
		path = f.read(sl).rstrip(b"\0").decode()
		ofs, size = struct.unpack("<QQ", f.read(16))
		md5 = f.read(16)
		fflags = struct.unpack("<I", f.read(4))[0]
		if not path.startswith("res://") and not path.startswith("user://"):
			path = "res://" + path
		entries.append((path, base + ofs, size, md5, fflags))
	info = dict(fmt=fmt, version=(vmaj, vmin, vpat), flags=flags, file_base=file_base)
	return info, entries


def main():
	if len(sys.argv) < 3:
		sys.exit(__doc__ or "usage: pck.py list|extract|cat PCK ...")
	cmd, pck = sys.argv[1], sys.argv[2]
	with open(pck, "rb") as f:
		info, entries = read_dir(f)
		if cmd == "list":
			pat = sys.argv[3] if len(sys.argv) > 3 else "*"
			print(info, len(entries), "files", file=sys.stderr)
			for path, ofs, size, md5, fl in entries:
				if fnmatch.fnmatch(path, pat):
					print(f"{size:12d} {ofs:12d} {fl:x} {path}")
		elif cmd == "cat":
			for path, ofs, size, md5, fl in entries:
				if path == sys.argv[3]:
					f.seek(ofs)
					sys.stdout.buffer.write(f.read(size))
					return
			sys.exit("not found")
		elif cmd == "extract":
			out, pats = sys.argv[3], sys.argv[4:]
			for path, ofs, size, md5, fl in entries:
				if any(fnmatch.fnmatch(path, p) for p in pats):
					dest = os.path.join(out, path.split("://", 1)[1])
					os.makedirs(os.path.dirname(dest), exist_ok=True)
					f.seek(ofs)
					with open(dest, "wb") as o:
						o.write(f.read(size))
					print(dest)
		else:
			sys.exit("unknown command")


if __name__ == "__main__":
	main()
