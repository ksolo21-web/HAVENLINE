package com.kaleb.havenline.diagnostics;
import java.io.*;
public class TestNativeExit {
    public static void main(String[] args) throws Exception {
        byte[] trace=new byte[]{48,42,82,6,18,4,83,69,71,86,114,4,111,111,112,115};
        String s=NativeExit.read(new ByteArrayInputStream(trace));
        if (!s.contains("SEGV") || !s.contains("oops")) throw new AssertionError(s);
        try {NativeExit.read(new ByteArrayInputStream(new byte[]{82,120,1}));throw new AssertionError();}
        catch(IOException expected){}
        System.out.println("Decoded synthetic signal and abort message; rejected truncated trace.");
    }
}
