# Testing a ros2neuro PPA release in a container, with the amplifiers

Goal: check what a person who installs ros2neuro from the PPA will find, **in a container that does not see any library of your computer**, and what happens with an
amplifier plugged in:

1. **without the manufacturer's SDK**: the replay of a GDF file works; the plugins of the amplifiers (`ros2neuro_acquisition_gusbamp`, `ros2neuro_acquisition_antneuro`, both in
   `ros-jazzy-ros2neuro-full`) load and say clearly what is missing;
2. **with the SDK installed**: the amplifiers (g.tec g.USBamp and ANT Neuro eego) open and publish the signal.

Use plain **Docker** (or Podman) for this, not Distrobox: Distrobox mounts your home and parts of the host, a Docker container only gets what is in the image and the
two things you pass with `docker run` (the X11 socket and `/dev/bus/usb`). The `.deb` of the SDK are in `~/ros2neuro_ws/docker` (they are proprietary: never commit them).

## 0. Build the packages (before the release is published)

From `~/ros2neuro_ws/src/ppa`, after every change of the packages (delete only the `.deb` of the packages that changed: the others are only installed, not rebuilt):

```bash
scripts/build_debs.sh                        # podman; builds what is missing
scripts/update_repo.sh                       # signs the index with your key (~/.gnupg-ros2neuro)
```

## 1. Image WITHOUT the SDK, from the local repository

```bash
python3 -m http.server 8765 --bind 127.0.0.1 --directory ~/ros2neuro_ws/src/ppa > /dev/null 2>&1 &    # the local PPA, only while the image is built
docker build --network host \
  --build-arg PPA_URL=http://127.0.0.1:8765/ubuntu/ \
  -t ros2neuro-sdktest ~/ros2neuro_ws/src/ppa/docker/
kill %1                                                                                              # stop the server
```

To test the **published** PPA (after the push) instead of the local one, leave out `--network host` and `PPA_URL` (the default is `https://ros2neuro.github.io/ppa/ubuntu/`).
Add `--build-arg PYTHON_DECODERS=0` to skip the Python libraries of the deep-learning decoders (saves about 1 GB; the amplifier tests do not use them).

## 2. Tests without the SDK

```bash
xhost +local:
docker run -it --rm --name amp --user root --network host --device /dev/bus/usb \
  -e DISPLAY=$DISPLAY -e LIBGL_ALWAYS_SOFTWARE=1 -e QT_X11_NO_MITSHM=1 -v /tmp/.X11-unix:/tmp/.X11-unix \
  ros2neuro-sdktest bash
```

Inside the container, one at a time (stop each with `Ctrl+C`):

```bash
# the packages of the release are the ones installed (full, processing, eegdev, gusbamp, antneuro 0.3.0)
dpkg -l 'ros-jazzy-ros2neuro-*' | awk '/^ii/{print $2, $3}' | grep -E "full|processing|eegdev|gusbamp|antneuro"

# the container has NO SDK (nothing is printed)
ldconfig -p | grep -iE "gusbamp|eego"

# 1. the replay of a GDF file with the whole pipeline: the wheel opens and the trials go on
ros2 launch ros2neuro_devel_test feedback_wheel.launch.py

# 2. g.tec g.USBamp WITHOUT the SDK: it must say what is missing (it tries again because acquisition.reopen is true: read the message and stop it)
ros2 launch ros2neuro_acquisition_gusbamp gusbamp_acquisition.launch.xml
#    expected: Cannot open the gUSBamp amplifier: the g.USBamp SDK (libgusbampapi.so) was not found: install the g.tec driver (libgusbampapi) to use this amplifier

# 3. ANT Neuro eego WITHOUT the SDK
ros2 launch ros2neuro_acquisition_antneuro eego_acquisition.launch.xml
#    expected: Cannot load eego SDK: libeego-SDK.so: cannot open shared object file ...
exit
```

## 3. Image WITH the SDK

```bash
docker build -f ~/ros2neuro_ws/src/ppa/test/gusbamp-with-sdk.Dockerfile \
  --build-arg BASE=ros2neuro-sdktest -t ros2neuro-sdktest-gtec ~/ros2neuro_ws/docker
```

It installs `noble-libgusbampapi1_1.24-0ubuntu1_amd64.deb` (g.tec) and `libeego-sdk_1.3.19-1_amd64.deb` (ANT Neuro) from `~/ros2neuro_ws/docker`.

## 4. Tests with the SDK (one amplifier plugged in at a time, **before** the container starts)

```bash
docker run -it --rm --name amp --user root --network host --device /dev/bus/usb \
  -e DISPLAY=$DISPLAY -e LIBGL_ALWAYS_SOFTWARE=1 -e QT_X11_NO_MITSHM=1 -v /tmp/.X11-unix:/tmp/.X11-unix \
  ros2neuro-sdktest-gtec bash
```

```bash
ldconfig -p | grep -iE "gusbamp|eego"          # now the two libraries are there

# g.tec g.USBamp plugged in
ros2 launch ros2neuro_acquisition_gusbamp gusbamp_acquisition.launch.xml visualizer:=true
#    expected: Opened device 'gusbamp' ... Configured gUSBamp device id='...' samplerate=512 Hz frame_rate=16.000000 Hz samples_per_frame=32 channels=16 trigger=true ... Started device 'gusbamp'
#    in another terminal of the host:  docker exec -it amp bash -ic "ros2 topic hz /acquisition/neurodata"      (about 16 Hz)
#    (bash -ic: a plain `bash -c` does not read /etc/bash.bashrc, so `ros2` would not be in the PATH)

# ANT Neuro eego plugged in (unplug the g.tec one); to choose the channels, mount a configuration file (-v ~/eego_configs:/configs:ro) and use config:=/configs/eego_64.yaml
ros2 launch ros2neuro_acquisition_antneuro eego_acquisition.launch.xml visualizer:=true
```

If the amplifier is not found (`No gUSBamp device found` / `No eego amplifier found`): `lsusb` on the host must list it, and it must be plugged in **before** the container starts.
In the yaml of the eego an empty `labels: []` does not work (an empty list has no type in a ROS 2 parameter file): leave the key out, or write the names.

## 5. Clean up

```bash
docker rmi ros2neuro-sdktest-gtec ros2neuro-sdktest        # the test images
podman rmi ros2neuro-ppa-test                              # the one of scripts/test_docker.sh
xhost -local:
```

Do not remove `localhost/ros2neuro_image` or the distrobox `ros2neuro`: that is the development environment, linked to `~/ros2neuro_ws`.

## When all is green

Push the packages that changed (their repositories), `docs` and `ros2neuro_dotgithub`, and **last** the `ppa` repository (the `.deb` of `ubuntu/` and the index).
