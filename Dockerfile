FROM debian:trixie

ARG VOCTOMIX_REF=main

ENV DEBIAN_FRONTEND=noninteractive \
	DISPLAY=:99 \
	DISPLAY_WIDTH=1280 \
	DISPLAY_HEIGHT=720 \
	LIBGL_ALWAYS_SOFTWARE=1 \
	PYTHONUNBUFFERED=1

RUN apt-get update && \
	apt-get install -y --no-install-recommends \
		bash \
		ca-certificates \
		fluxbox \
		fonts-roboto \
		git \
		gir1.2-gstreamer-1.0 \
		gir1.2-gst-plugins-base-1.0 \
		gir1.2-gtk-3.0 \
		gstreamer1.0-gl \
		gstreamer1.0-libav \
		gstreamer1.0-plugins-bad \
		gstreamer1.0-plugins-base \
		gstreamer1.0-plugins-good \
		gstreamer1.0-plugins-ugly \
		gstreamer1.0-tools \
		gstreamer1.0-x \
		libgstreamer1.0-0 \
		netcat-openbsd \
		novnc \
		python3 \
		python3-cairo \
		python3-gi \
		python3-gi-cairo \
		python3-scipy \
		websockify \
		x11vnc \
		xvfb && \
	rm -rf /var/lib/apt/lists/*

RUN git clone --depth=1 --branch "${VOCTOMIX_REF}" https://github.com/voc/voctomix.git /opt/voctomix

RUN mkdir -p /etc/voctomix /var/log/voctomix

RUN cat <<'EOF' >/etc/voctomix/voctocore.ini
[mix]
videocaps=video/x-raw,format=I420,width=1280,height=720,framerate=25/1,pixel-aspect-ratio=1/1
audiocaps=audio/x-raw,format=S16LE,channels=2,layout=interleaved,rate=48000
sources=cam,slides
livesources=cam,slides

[source.cam]
kind=gst
video_source=videotestsrc pattern=ball motion=hsweep animation-mode=wall-time is-live=true
audio_source=audiotestsrc wave=ticks freq=440 is-live=true
audio.cam=0+1

[source.slides]
kind=gst
video_source=videotestsrc pattern=smpte is-live=true ! clockoverlay halignment=left valignment=top shaded-background=true text="Slides"
audio_source=audiotestsrc wave=white-noise volume=0.03 is-live=true
audio.slides=0+1

[previews]
enabled=true
live=true
videodecoder=cpu
videoencoder=cpu
videocodec=jpeg,quality=90
videocaps=image/jpeg,width=640,height=360,framerate=25/1

[programoutput]
enabled=false

[mirrors]
enabled=false

[blinder]
enabled=true

[source.blinder]
kind=gst
video_source=videotestsrc pattern=blue is-live=true ! clockoverlay halignment=left valignment=top shaded-background=true text="Blinder"
audio.blinder=0+1

[composites]
fs.a=*
fs.b=*
fs.alpha-b=0
fs.noswap=true

pip.a=*
pip.b=0.73/0.72 0.26
pip.noswap=true

sbs.a=0.008/0.25 0.49
sbs.b=0.503/0.25 0.49

[transitions]
def=400, * / *

[toolbar.sources.a]
buttons=cam,slides
cam.name=CAM
cam.key=1
cam.tip=Select CAM on channel A
slides.name=SLIDES
slides.key=2
slides.tip=Select SLIDES on channel A

[toolbar.sources.b]
buttons=cam,slides
cam.name=CAM
cam.key=1
cam.tip=Select CAM on channel B
slides.name=SLIDES
slides.key=2
slides.tip=Select SLIDES on channel B

[toolbar.composites]
buttons=fs,sbs,pip
fs.name=FULL SCREEN
fs.key=F5
fs.tip=Show channel A fullscreen
sbs.name=SIDE BY SIDE
sbs.key=F6
sbs.tip=Show both sources side by side
pip.name=PICTURE IN PICTURE
pip.key=F7
pip.tip=Show source B inset over source A

[toolbar.mix]
buttons=cut,trans
cut.name=HARD CUT
cut.key=space
cut.tip=Hard cut preview to program
cut.expand=true
trans.name=TRANSITION
trans.key=Return
trans.tip=Run configured transition
trans.expand=true
EOF

RUN cat <<'EOF' >/etc/voctomix/voctogui.ini
[server]
host=127.0.0.1

[previews]
width=320
height=180
use=true

[mainvideo]
playaudio=false

[videodisplay]
system=x

[misc]
close=false
cut=true

[audio]
volumecontrol=false
EOF

RUN cat <<'EOF' >/usr/local/bin/start-voctomix-demo
#!/usr/bin/env bash
set -euo pipefail

export DISPLAY="${DISPLAY:-:99}"
export HOME=/root

cleanup() {
	jobs -pr | xargs -r kill || true
	wait || true
}

trap cleanup EXIT INT TERM

Xvfb "$DISPLAY" -screen 0 "${DISPLAY_WIDTH:-1280}x${DISPLAY_HEIGHT:-720}x24" -ac -nolisten tcp >/var/log/voctomix/xvfb.log 2>&1 &
fluxbox >/var/log/voctomix/fluxbox.log 2>&1 &
x11vnc -display "$DISPLAY" -forever -shared -nopw -listen 0.0.0.0 >/var/log/voctomix/x11vnc.log 2>&1 &
websockify --web=/usr/share/novnc/ 6080 127.0.0.1:5900 >/var/log/voctomix/websockify.log 2>&1 &

cd /opt/voctomix
python3 -m voctocore -vv -i /etc/voctomix/voctocore.ini >/var/log/voctomix/voctocore.log 2>&1 &

for _ in $(seq 1 60); do
	if nc -z 127.0.0.1 9999; then
		break
	fi
	sleep 1
done

python3 -m voctogui -vv -i /etc/voctomix/voctogui.ini >/var/log/voctomix/voctogui.log 2>&1 &

wait -n
EOF

RUN chmod +x /usr/local/bin/start-voctomix-demo

WORKDIR /opt/voctomix

EXPOSE 5900 6080

CMD ["/usr/local/bin/start-voctomix-demo"]
