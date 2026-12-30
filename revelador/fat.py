# Une los dos ejecutables de Mac (Intel y Apple Silicon) en uno, como hace lipo.
import struct,sys
out,*parts=sys.argv[1:]; d=[open(p,'rb').read() for p in parts]; A=1<<14; off=A; head=struct.pack('>II',0xCAFEBABE,len(d)); body=[]
for b in d:
    magic,cpu,sub=struct.unpack('<Iii',b[:12]); assert magic==0xFEEDFACF
    head+=struct.pack('>iiIII',cpu,sub,off,len(b),14); body.append((off,b)); off=(off+len(b)+A-1)//A*A
with open(out,'wb') as f:
    f.write(head)
    for o,b in body: f.seek(o); f.write(b)
