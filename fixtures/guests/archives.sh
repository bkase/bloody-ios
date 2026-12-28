#!/bin/sh
# Makes the archives in archives.app from files of our own. Needs tar, bzip2, xz, zstd, ar, Python.
#   sh archives.sh FOLDER   (a new folder to work in)
set -eu
A=$(cd "$(dirname "$0")" && pwd)/archives.app; T=$1; mkdir -p "$A" "$T/files/sub/deep"
python3 - "$T/files" <<'E'
import sys,random
d=sys.argv[1]; random.seed(5)
words=[''.join(random.choice('abcdefghijklmnop') for _ in range(random.randint(2,9))) for _ in range(400)]
open(d+'/words.txt','w').write(' '.join(random.choice(words) for _ in range(30000)))
open(d+'/noise.bin','wb').write(bytes(random.randrange(256) for _ in range(9000)))
open(d+'/zeros.bin','wb').write(b'\0'*150000+b'abc'*3000)
open(d+'/empty','w'); open(d+'/sub/deep/short.txt','w').write('hello\n')
open(d+'/sub/skew.bin','wb').write(bytes(min(255,int(random.expovariate(0.08))) for _ in range(40000)))
open(d+'/sub/'+'long-name-'*13+'.txt','w').write('long\n')
E
cd "$T"; chmod 755 files/sub/skew.bin; ln -s words.txt files/link; ln files/sub/deep/short.txt files/sub/second
O="--owner=0 --group=0 --sort=name --mtime=2024-03-05T06:07:08Z"
tar $O --format=gnu -czf "$A/gnu.tar.gz" files
tar $O --format=pax --pax-option=delete=atime,delete=ctime -cjf "$A/pax.tar.bz2" files
tar $O --format=ustar --exclude='*long*' -cJf "$A/ustar.tar.xz" files
tar $O -cf plain.tar files
zstd -q -19 plain.tar -o "$A/a.tar.zst"; zstd -q -1 plain.tar -o "$A/b.tar.zst"; xz -q --format=lzma -k -c plain.tar > "$A/c.tar.lzma"
python3 - "$A" <<'E'
import zipfile,sys
z=zipfile.ZipFile(sys.argv[1]+'/a.zip','w')
for n,m in (('files/words.txt',8),('files/noise.bin',0),('files/empty',0),('files/sub/skew.bin',8)):
    i=zipfile.ZipInfo(n,(2024,3,5,6,7,8)); i.compress_type=m; i.external_attr=0o100644<<16; z.writestr(i,open(n,'rb').read())
i=zipfile.ZipInfo('files/folder/',(2024,3,5,6,7,8)); i.external_attr=0o40755<<16; z.writestr(i,b'')
z.close()
E
printf '2.0\n' > debian-binary; tar $O -cJf data.tar.xz files/words.txt; ar rcD "$A/a.deb" debian-binary data.tar.xz
