"""Read and update Godot 4's unencrypted Android sparse pack file index."""
import hashlib
import struct

def read_index(data):
    if data[:4] != b"GDPC" or struct.unpack_from("<I", data, 4)[0] != 4:
        raise ValueError("Expected Godot sparse pack v4")
    flags, base, offset = struct.unpack_from("<IQQ", data, 20)
    if flags != 6 or base != 0:
        raise ValueError("Unsupported sparse pack flags or offset")
    count, = struct.unpack_from("<I",data,offset)
    cursor = offset + 4
    rows = {}
    for _ in range(count):
        length, = struct.unpack_from("<I", data, cursor)
        cursor += 4
        name = data[cursor:cursor+length].rstrip(b"\0").decode("utf-8")
        cursor += length
        off, size, md5, flags = struct.unpack_from("<QQ16sI", data, cursor)
        if off or flags or name in rows:
            raise ValueError(f"Unexpected entry {name}")
        rows[name] = (size, md5)
        cursor += 36
    if cursor != len(data):
        raise ValueError("Unexpected trailing index data")
    return data[:offset], rows

def entry(archive, name):
    with archive.open("assets/"+name) as member:
        digest = hashlib.file_digest(member, "md5").digest()
    return archive.getinfo("assets/"+name).file_size, digest

def write_index(header, rows):
    packets = [header, struct.pack("<I",len(rows))]
    for name, (size, md5) in rows.items():
        encoded = name.encode("utf-8")
        encoded += bytes(-len(encoded)%4)
        packets.extend([struct.pack("<I",len(encoded)),encoded,struct.pack("<QQ16sI",0,size,md5,0)])
    return b"".join(packets)

if __name__=="__main__":
    import sys, zipfile
    with zipfile.ZipFile(sys.argv[1]) as apk:
        data=apk.read("assets/assets.sparsepck")
        header,rows=read_index(data)
        assert write_index(header,rows)==data
        changed=[(k,v[0],entry(apk,k)[0]) for k,v in rows.items() if entry(apk,k)!=v]
        extra={n[7:] for n in apk.namelist() if n.startswith('assets/')} - rows.keys()
        print(len(rows),'indexed, discrepancies',changed,'unindexed',sorted(extra))

def apply_overrides(archive, replacements):
    """Generate the index for a producer that is about to replace loose APK assets."""
    header, rows = read_index(archive.read("assets/assets.sparsepck"))
    for name, payload in replacements.items():
        if not name.startswith("assets/") or name in ("assets/_cl_", "assets/assets.sparsepck"):
            raise ValueError(f"Unexpected resource override: {name}")
        rows[name[7:]] = (len(payload), hashlib.md5(payload).digest())
    return write_index(header, rows)
