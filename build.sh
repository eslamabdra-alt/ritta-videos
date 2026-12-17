#!/bin/bash
# Downloads each course video from the live Cloudflare site and makes two light HLS versions.
# The 1080p version stays on Cloudflare; master.m3u8 points to all three.
set -euo pipefail
LIVE=https://ritta-21days.pages.dev/videos
TONE="zscale=tin=arib-std-b67:pin=bt2020:min=bt2020nc:rin=tv:t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=tonemap=hable:desat=0,zscale=t=bt709:m=bt709:r=tv"
mkdir -p site work && touch site/.nojekyll
for n in intro lesson-1 lesson-2 lesson-3 lesson-4 lesson-5 lesson-6 lesson-7 lesson-8 lesson-9 lesson-10; do
  echo "::group::$n"
  curl -fsS --retry 5 "$LIVE/$n/index.m3u8" -o work/pl.m3u8
  { curl -fsS --retry 5 "$LIVE/$n/init.mp4"; for s in $(grep -v '^#' work/pl.m3u8); do curl -fsS --retry 5 "$LIVE/$n/$s"; done; } > work/src.mp4
  ls -l work/src.mp4
  for q in "270 220k 320k" "480 650k 900k"; do
    set -- $q; o="site/videos/$n/$1"; mkdir -p "$o"
    ffmpeg -hide_banner -loglevel warning -y -i work/src.mp4 \
      -vf "$TONE,scale=-2:$1:flags=lanczos,format=yuv420p" \
      -c:v libx264 -preset slow -profile:v main -level 3.0 -b:v $2 -maxrate $3 -bufsize $3 \
      -force_key_frames "expr:gte(t,n_forced*4)" -sc_threshold 0 \
      -color_primaries bt709 -color_trc bt709 -colorspace bt709 \
      -c:a aac -b:a 64k -ac 2 -ar 48000 \
      -f hls -hls_time 4 -hls_playlist_type vod -hls_segment_type fmp4 -hls_flags independent_segments \
      -hls_fmp4_init_filename init.mp4 -hls_segment_filename "$o/s%03d.m4s" "$o/index.m3u8"
  done
  cat > "site/videos/$n/master.m3u8" <<M
#EXTM3U
#EXT-X-VERSION:7
#EXT-X-INDEPENDENT-SEGMENTS
#EXT-X-STREAM-INF:BANDWIDTH=450000,AVERAGE-BANDWIDTH=290000,RESOLUTION=480x270,CODECS="avc1.4d401e,mp4a.40.2"
270/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=1050000,AVERAGE-BANDWIDTH=720000,RESOLUTION=854x480,CODECS="avc1.4d401e,mp4a.40.2"
480/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=3400000,AVERAGE-BANDWIDTH=3160000,RESOLUTION=1920x1080,CODECS="avc1.640028,mp4a.40.2"
$LIVE/$n/index.m3u8
M
  du -sh "site/videos/$n"
  echo "::endgroup::"
done
du -sh site; find site -type f | wc -l
