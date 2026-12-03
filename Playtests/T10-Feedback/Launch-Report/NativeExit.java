package com.kaleb.havenline.diagnostics;

import java.io.*;
import java.nio.charset.StandardCharsets;

final class NativeExit {
    // AOSP debuggerd/proto/tombstone.proto. Read only the signal, abort message and crashing thread's frames.
    private static final class Fields {
        final byte[] bytes;
        final int end;
        int cursor, field, start, length;
        long number;
        Fields(byte[] bytes, int start, int end) { this.bytes=bytes; this.cursor=start; this.end=end; }
        long varint() throws IOException {
            long value=0;
            for (int shift=0; shift<64 && cursor<end; shift+=7) {
                int b=bytes[cursor++] & 255;
                value |= (long)(b & 127) << shift;
                if ((b & 128)==0) return value;
            }
            throw new IOException("Invalid integer");
        }
        boolean next() throws IOException {
            if (cursor==end) return false;
            long tag=varint();
            field=(int)(tag>>>3); number=0; length=0;
            switch ((int)(tag & 7)) {
                case 0: number=varint(); break;
                case 1: length=8; break;
                case 2:
                    long n=varint();
                    if (n<0 || n>end-cursor) throw new IOException("Invalid length");
                    length=(int)n; break;
                case 5: length=4; break;
                default: throw new IOException("Invalid field");
            }
            start=cursor;
            if (length>end-cursor) throw new IOException("Truncated field");
            cursor+=length;
            return true;
        }
        Fields child() { return new Fields(bytes,start,start+length); }
        String text() { return new String(bytes,start,Math.min(length,600),StandardCharsets.UTF_8); }
    }
    static String read(InputStream input) throws IOException {
        ByteArrayOutputStream out=new ByteArrayOutputStream();
        byte[] buf=new byte[8192];
        int n;
        while ((n=input.read(buf))!=-1) {
            if (out.size()+n>8*1024*1024) return "Trace exceeds diagnostic size limit.";
            out.write(buf,0,n);
        }
        byte[] data=out.toByteArray();
        Fields top=new Fields(data,0,data.length);
        long tid=-1;
        StringBuilder summary=new StringBuilder();
        while (top.next()) {
            if (top.field==6) tid=top.number;
            if (top.field==14) summary.append("\nAbort: ").append(top.text());
            if (top.field==10) {
                Fields sig=top.child();
                while (sig.next()) if (sig.field==2 || sig.field==4) summary.append(" ").append(sig.text());
            }
        }
        top=new Fields(data,0,data.length);
        while (top.next()) if (top.field==16) {
            Fields entry=top.child(), thread=null;
            long key=-2;
            while (entry.next()) {
                if (entry.field==1) key=entry.number;
                if (entry.field==2) thread=entry.child();
            }
            if (key!=tid || thread==null) continue;
            int count=0;
            while (thread.next()) if (thread.field==4 && count++<10) {
                Fields frame=thread.child(); String lib="",symbol=""; long pc=0;
                while (frame.next()) {
                    if (frame.field==1) pc=frame.number;
                    if (frame.field==4) symbol=frame.text();
                    if (frame.field==6) lib=new File(frame.text()).getName();
                }
                summary.append("\n").append(lib).append(" +0x").append(Long.toHexString(pc)).append(" ").append(symbol);
            }
        }
        return summary.toString();
    }
}
