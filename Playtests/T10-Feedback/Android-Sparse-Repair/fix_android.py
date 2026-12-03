import argparse
import copy
import shutil
import struct
from pathlib import Path
from zipfile import ZipFile
from sparse_index import entry, read_index, write_index

parser = argparse.ArgumentParser(description="Refresh Godot's Android sparse asset directory and package the repaired T10 beta.")
parser.add_argument("source", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("report_dex", type=Path)
args=parser.parse_args()
if args.output.resolve() == args.source.resolve():
    parser.error("Source and output must be distinct")
index="assets/assets.sparsepck"
with ZipFile(args.source) as src, ZipFile(args.output, "w") as dst:
    header,rows=read_index(src.read(index))
    asset_names={n[7:] for n in src.namelist() if n.startswith("assets/") and n not in {index,"assets/_cl_"}}
    if rows.keys()-asset_names:
        raise ValueError("Indexed asset missing from APK")
    for name in list(rows)+sorted(asset_names-rows.keys()):
        rows[name]=entry(src,name)
    for info in src.infolist():
        name=info.filename
        if name.startswith("META-INF/") and (name.endswith((".RSA",".SF",".DSA",".EC")) or name=="META-INF/MANIFEST.MF"):
            continue
        item=copy.copy(info)
        item.extra=b""
        with dst.open(item,"w") as out:
            if name==index:
                out.write(write_index(header,rows))
            elif name=="AndroidManifest.xml":
                data=bytearray(src.read(name))
                old="0.10.4-diagnostic".encode("utf-16le")
                new="0.10.5-playground".encode("utf-16le")
                assert len(old)==len(new) and data.count(old)==1
                data=data.replace(old,new)
                cursor=8
                ids=[]
                changes=0
                while cursor<len(data):
                    kind,header_size,size=struct.unpack_from("<HHI",data,cursor)
                    if kind==0x180:
                        ids=struct.unpack_from("<%dI"%((size-header_size)//4),data,cursor+header_size)
                    if kind==0x102:
                        ext=cursor+header_size
                        start,stride,count=struct.unpack_from("<HHH",data,ext+8)
                        for i in range(count):
                            j=ext+start+i*stride
                            key=struct.unpack_from("<I",data,j+4)[0]
                            if key<len(ids) and ids[key]==0x0101021b:
                                assert struct.unpack_from("<I",data,j+16)[0]==14
                                struct.pack_into("<I",data,j+16,15)
                                changes+=1
                    cursor+=size
                assert changes==1
                out.write(data)
            elif name=="classes14.dex":
                out.write(args.report_dex.read_bytes())
            else:
                with src.open(info) as inp:shutil.copyfileobj(inp,out,1048576)
