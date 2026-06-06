# Voctomix Docker Demo

This project builds a self-contained Docker image that launches a small `voctomix` demo environment with:

- `voctocore` for video/audio mixing
- `voctogui` for the control interface
- `Xvfb` + `fluxbox` for a lightweight virtual desktop
- `x11vnc` for VNC access
- `noVNC` for browser access on port `6080`

It is useful for testing `voctomix` quickly without setting up the full toolchain on the host machine.

## Quick start

Build the image:

```bash
docker build -f Dockerfile -t voctogui-demo .
```

Run the demo:

```bash
docker run --rm -p 5900:5900 -p 6080:6080 voctogui-demo
```

Then connect using either of these options:

- Browser: `http://localhost:6080`
- VNC client: `localhost:5900`

Open an interactive shell inside the image:

```bash
docker run --rm -it --entrypoint /bin/bash voctogui-demo
```

---

## What the Dockerfile does

The [Dockerfile](Dockerfile) builds a Debian-based container that starts a complete headless `voctomix` demo.

### 1. Starts from Debian Trixie

```dockerfile
FROM debian:trixie
```

This provides a clean base image with Debian userspace tools.

### 2. Defines environment defaults

The image sets environment variables such as:

- `DISPLAY=:99` for the virtual X server
- `DISPLAY_WIDTH=1280` and `DISPLAY_HEIGHT=720`
- `LIBGL_ALWAYS_SOFTWARE=1` to avoid GPU requirements
- `PYTHONUNBUFFERED=1` for immediate Python log output

### 3. Installs required packages

It installs:

- desktop and display tools like `fluxbox`, `xvfb`, and `x11vnc`
- browser VNC support with `novnc` and `websockify`
- Python and GTK bindings for `voctogui`
- GStreamer packages needed by `voctomix`
- support tools such as `git` and `netcat-openbsd`

### 4. Clones `voctomix`

The build pulls the `voctomix` source into `/opt/voctomix`:

```dockerfile
ARG VOCTOMIX_REF=main
RUN git clone --depth=1 --branch "${VOCTOMIX_REF}" https://github.com/voc/voctomix.git /opt/voctomix
```

You can override the branch or tag at build time if needed.

### 5. Writes demo configuration files

The image creates:

- `/etc/voctomix/voctocore.ini`
- `/etc/voctomix/voctogui.ini`

These configure a demo mixer setup with two fake video sources:

- `cam` using a moving test pattern
- `slides` using an SMPTE test pattern with overlay text

It also enables preview streams and defines a few layout buttons such as fullscreen, side-by-side, and picture-in-picture.

### 6. Creates the startup script

The script `/usr/local/bin/start-voctomix-demo` launches everything in order:

1. Starts `Xvfb`
2. Starts `fluxbox`
3. Starts `x11vnc`
4. Starts `websockify` for noVNC on port `6080`
5. Starts `voctocore`
6. Waits for `voctocore` to accept connections on port `9999`
7. Starts `voctogui`

Logs are written under `/var/log/voctomix`.

### 7. Exposes access ports

The container exposes:

- `5900` for VNC
- `6080` for noVNC in the browser

### 8. Runs the demo by default

When the container starts, it automatically runs:

```dockerfile
CMD ["/usr/local/bin/start-voctomix-demo"]
```

---

## Installing Docker

If Docker is not installed yet, the easiest reliable path on Linux is Docker Engine from Docker's official repository.

### Debian / Ubuntu

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl gnupg
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/$(. /etc/os-release && echo "$ID")/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg
echo \
	"deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/$(. /etc/os-release && echo \"$ID\") \
	$(. /etc/os-release && echo \"$VERSION_CODENAME\") stable" | \
	sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

Verify the install:

```bash
docker --version
sudo docker run hello-world
```

Optional: run Docker without `sudo`:

```bash
sudo usermod -aG docker $USER
newgrp docker
```

For other operating systems, use Docker's official install guide.

---

## Building the image

From this folder, run:

```bash
docker build -f Dockerfile -t voctogui-demo .
```

This creates a local image named `voctogui-demo`.

If you want a specific `voctomix` branch or tag:

```bash
docker build --build-arg VOCTOMIX_REF=main -t voctogui-demo .
```

---

## Running the container

Start the demo and publish the VNC and browser ports:

```bash
docker run --rm -p 5900:5900 -p 6080:6080 voctogui-demo
```

### What the flags mean

- `--rm` removes the container automatically when it exits
- `-p 5900:5900` exposes the VNC server
- `-p 6080:6080` exposes noVNC for browser access

---

## Cleaning up when you are done

### Easiest option: use `--rm`

If you start the container with `--rm`, Docker deletes the stopped container automatically.

To stop it, press `Ctrl+C` in the terminal where it is running.

### If you started it without `--rm`

List running containers:

```bash
docker ps
```

Stop the container:

```bash
docker stop <container_id_or_name>
```

Remove the container:

```bash
docker rm <container_id_or_name>
```

### Remove the image too

If you no longer need the built image:

```bash
docker rmi voctogui-demo
```

### Remove unused Docker resources

To clean up stopped containers, unused networks, and dangling images:

```bash
docker system prune
```

---

## Troubleshooting

- If the browser page does not load, confirm port `6080` is published.
- If VNC does not connect, confirm port `5900` is published.
- If the container exits immediately, inspect logs with a shell session:

```bash
docker run --rm -it --entrypoint /bin/bash voctogui-demo
```

Then check:

- `/var/log/voctomix/xvfb.log`
- `/var/log/voctomix/fluxbox.log`
- `/var/log/voctomix/x11vnc.log`
- `/var/log/voctomix/websockify.log`
- `/var/log/voctomix/voctocore.log`
- `/var/log/voctomix/voctogui.log`