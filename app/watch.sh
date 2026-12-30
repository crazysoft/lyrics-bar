#!/bin/sh
# 桌面歌词条放在这里的：安静等着，放到没配过的专辑就打印一行 NEW、退出；一个多小时都没有就打印 IDLE、退出
# 只看这个文件夹里的 need.txt，不联网，也不动别的文件
d=$(cd "$(dirname "$0")" && pwd) || exit 1
i=0
while [ $i -lt 2000 ]; do
  n=$(cat "$d/need.txt" 2>/dev/null)
  if [ -n "$n" ] && [ "$n" != "$(cat "$d/seen.txt" 2>/dev/null)" ]; then printf %s "$n" > "$d/seen.txt"; echo "NEW $n"; exit 0; fi
  : > "$d/alive.txt"; i=$((i + 1)); sleep 3
done
echo IDLE
