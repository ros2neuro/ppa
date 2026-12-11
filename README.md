# ros2neuro PPA

Apt repository (hosted on GitHub Pages) with the Debian packages of **ros2neuro**, the modular ROS 2 stack for
neurophysiological signal acquisition, processing, decoding and closed-loop BCI applications.

| | |
|---|---|
| **Ubuntu** | 24.04 (noble), amd64 |
| **ROS 2** | Jazzy |
| **Packages** | `ros-jazzy-ros2neuro-*` and the `ros-jazzy-ros2neuro-full` metapackage |
| **Repository** | `https://ros2neuro.github.io/ppa/ubuntu/` |

Other Ubuntu or ROS versions are not supported: the packages are built for noble and depend on `ros-jazzy-*`.

## Install

### 1. ROS 2 Jazzy

ROS 2 Jazzy must be available. If it is already installed (see the
[official guide](https://docs.ros.org/en/jazzy/Installation.html)) skip this step. On a plain Ubuntu 24.04 it is
enough to add the ROS 2 apt source; the ros2neuro packages pull in the ROS packages they need:

```bash
sudo apt update && sudo apt install -y curl gnupg ca-certificates
sudo curl -fsSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key -o /usr/share/keyrings/ros-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/ros-archive-keyring.gpg] http://packages.ros.org/ros2/ubuntu noble main" | sudo tee /etc/apt/sources.list.d/ros2.list
```

### 2. The ros2neuro repository

```bash
curl -fsSL https://ros2neuro.github.io/ppa/ubuntu/ros2neuro-key.asc | gpg --dearmor | sudo tee /etc/apt/trusted.gpg.d/ros2neuro-key.gpg > /dev/null
sudo curl -fsSL -o /etc/apt/sources.list.d/ros2neuro.list https://ros2neuro.github.io/ppa/ubuntu/ros2neuro.list
```

### 3. Install

```bash
sudo apt update
sudo apt install ros-jazzy-ros2neuro-full
```

`ros-jazzy-ros2neuro-full` installs everything, **including** the acquisition plugins of the amplifiers that need a proprietary SDK
(`ros2neuro_acquisition_antneuro`, `ros2neuro_acquisition_gusbamp`): they contain none of the SDK, which is loaded at run time (see
[Amplifiers with a proprietary SDK](#amplifiers-with-a-proprietary-sdk)).
Single packages can be installed on their own, e.g. `sudo apt install ros-jazzy-ros2neuro-filters`.

### 4. (Optional) rosdep keys

To let `rosdep` resolve the ros2neuro packages when you build your own workspace:

```bash
echo "yaml https://ros2neuro.github.io/ppa/ubuntu/rosdep-ros2neuro-packages.yaml" | sudo tee /etc/ros/rosdep/sources.list.d/20-ros2neuro.list
rosdep update
```

### Update and remove

```bash
sudo apt update && sudo apt upgrade        # new versions of the ros2neuro packages
sudo apt remove ros-jazzy-ros2neuro-full   # remove the metapackage (add 'autoremove' for its dependencies)
```

## Try it (no hardware)

```bash
source /opt/ros/jazzy/setup.bash

# dummy acquisition (sinusoidal EEG/EMG + trigger, no window)
ros2 launch ros2neuro_acquisition_dummy dummy_acquisition.launch.py

# whole chain on a recorded GDF, with the feedback window: the wheel or the bars
ros2 launch ros2neuro_devel_test feedback_wheel.launch.py      # the wheel (2 classes)
ros2 launch ros2neuro_devel_test feedback_bars4.launch.py      # the bars with 4 classes
```

The protocol (`calibration`, `evaluation` (default) or `control`) is the constant `PROTOCOL` at the top of the launcher file. These launchers do not record the session. If the window flickers or does not open, try
`LIBGL_ALWAYS_SOFTWARE=1` in front of the command. The session ends by itself when the protocol is over.

The tests of every stage (GDF replay checked against MATLAB) and the 4-bar pipeline are described in the README of
[ros2neuro_devel_test](https://github.com/ros2neuro/ros2neuro_devel_test).

### Not in apt

Everything is in apt except the Python libraries of the two decoders that run Python models: `ros2neuro_decoder_sklearn` needs
`scikit-learn` (the version the model was saved with; noble has 1.4, the example models need 1.9) and `skops`,
`ros2neuro_decoder_braindecode` needs `torch` and `braindecode`. They are optional (the rest of the stack runs without them):

```bash
pip install --user --break-system-packages -r /opt/ros/jazzy/share/ros2neuro_decoder_sklearn/requirements.txt
pip install --user --break-system-packages --extra-index-url https://download.pytorch.org/whl/cpu \
    -r /opt/ros/jazzy/share/ros2neuro_decoder_braindecode/requirements.txt      # CPU torch; drop --extra-index-url for CUDA
```

The plugins run the system Python inside the decoder node, so the libraries must be visible to it (a virtual environment needs
`PYTHONPATH`): details in the [installation page](https://ros2neuro.github.io/docs/installation/). The Docker image (below) has them
already (`--build-arg PYTHON_DECODERS=0` leaves them out).
`liblsl` (needed by `ros2neuro_acquisition_lsl`) is not in Ubuntu: this repository ships the upstream
[sccn/liblsl](https://github.com/sccn/liblsl) package (MIT) and apt installs it automatically.

## Amplifiers with a proprietary SDK

`ros-jazzy-ros2neuro-full` installs the plugins of the **g.tec g.USBamp** and of the **ANT Neuro eego**. The manufacturer's SDK is **not** included (it cannot be redistributed):
the plugins load it when the amplifier is opened, so they install and load on any computer and, **without the SDK, opening the amplifier fails with a clear message** and
nothing else is affected (the dummy acquisition, LSL streams and GDF/BDF files work as usual). To use an amplifier, install its SDK and plug it in.

| Amplifier | Package | SDK to install | Message without the SDK |
|---|---|---|---|
| g.tec g.USBamp | `ros-jazzy-ros2neuro-acquisition-gusbamp` | `libgusbampapi` (the runtime package of g.tec; tried with 1.24) | `Cannot open the gUSBamp amplifier: the g.USBamp SDK (libgusbampapi.so) was not found: install the g.tec driver (libgusbampapi) to use this amplifier` |
| ANT Neuro eego | `ros-jazzy-ros2neuro-acquisition-antneuro` | `libeego-SDK.so` (the eego SDK; tried with 1.3.19) | `Cannot load eego SDK: libeego-SDK.so: cannot open shared object file` |

```bash
sudo apt install ros-jazzy-ros2neuro-full
# install the SDK of your amplifier (the .deb of the manufacturer), plug the amplifier in, then
ros2 launch ros2neuro_acquisition_gusbamp gusbamp_acquisition.launch.xml visualizer:=true       # g.USBamp
ros2 launch ros2neuro_acquisition_antneuro eego_acquisition.launch.xml visualizer:=true         # eego
```

Both were tried in a clean Docker container, first without the SDK (the message above) and then with it (g.USBamp opened, configured and started; eego with its 64 channels in the
visualizer): the procedure is in [`test/test-amplifiers.md`](test/test-amplifiers.md). The channels of the eego are chosen with `acquisition.sensors.eeg.labels` in the
configuration file (`config:=...`); see the package.

Inside Docker the amplifier must be passed to the container (`--device /dev/bus/usb`, with the amplifier plugged in **before** the container starts) and the SDK installed inside it.

## Docker

If you are not on Ubuntu 24.04, or just want to try ros2neuro without touching your system, build an image with ROS 2
Jazzy and ros2neuro already installed from this repository ([`docker/Dockerfile`](docker/Dockerfile), based on the
official `ros:jazzy-ros-base`). It works with Docker and with Podman (replace `docker` with `podman`); amd64 only.

```bash
git clone https://github.com/ros2neuro/ppa.git
docker build -t ros2neuro ppa/docker/
```

Run the dummy acquisition (no hardware, no window) and look at its data from a second terminal:

```bash
docker run -it --rm --name ros2neuro ros2neuro ros2 launch ros2neuro_acquisition_dummy dummy_acquisition.launch.py

# second terminal
docker exec -it ros2neuro bash -c 'source /opt/ros/jazzy/setup.bash && ros2 topic hz /acquisition/neurodata'   # ~16 Hz
```

Run the whole chain on a recorded GDF and open the feedback window (the wheel; use `feedback_bars4` for the bars):

```bash
xhost +local:                                     # let the container open windows on your screen
docker run -it --rm \
    -e DISPLAY=$DISPLAY -e LIBGL_ALWAYS_SOFTWARE=1 -v /tmp/.X11-unix:/tmp/.X11-unix --network host \
    ros2neuro ros2 launch ros2neuro_devel_test feedback_wheel.launch.py
xhost -local:                                     # when you are done
```

Notes:

* `LIBGL_ALWAYS_SOFTWARE=1` draws with the CPU and works everywhere. With a GPU you can add `--device /dev/dri` and drop
  it; with NVIDIA and the NVIDIA Container Toolkit use `--gpus all -e NVIDIA_DRIVER_CAPABILITIES=graphics,utility`.
* A real amplifier needs its device inside the container (`--device /dev/ttyUSB0`, ...); an LSL stream from another
  machine needs `--network host`. If Fast DDS complains about shared memory when nodes run in different containers,
  add `--ipc=host` to all of them.
* The image can be built against another location of the repository with `--build-arg PPA_URL=...`.

### With Distrobox

If you use [Distrobox](https://distrobox.it/) (which shares your screen, home folder and devices with the container, so
no `xhost` or `-v` options are needed), create the container from the same image. Distrobox uses Podman when it is
installed (Docker otherwise): build the image with the same engine.

```bash
git clone https://github.com/ros2neuro/ppa.git
podman build -t ros2neuro_ppa ppa/docker/                                  # or: docker build ...
distrobox create --name ros2neuro_ppa --hostname ros2neuro --image localhost/ros2neuro_ppa      # first start takes a minute
distrobox enter ros2neuro_ppa

# inside the container
source /opt/ros/jazzy/setup.bash
ros2 launch ros2neuro_acquisition_dummy dummy_acquisition.launch.py
ros2 launch ros2neuro_devel_test feedback_wheel.launch.py
```

`--hostname ros2neuro` gives the container the host name `ros2neuro`: inside it the prompt reads `<user>@ros2neuro`, so you always
see whether you are in the container or on your computer. The `ppa` folder you downloaded is only needed to build the image: once it is built
you can delete it (`rm -rf ppa`).

**Tested with Distrobox 1.8.2.5**: on a PC with that version the folder is downloaded and the container starts. `--hostname` is a recent
option: Distrobox 1.4.1 does not have it (leave it out there). A "problem setting up the user ... trying manual addition" message on the
first start is normal with older Distrobox versions (seen with 1.4.1). Your home folder is shared with the host: do not `source` another
ROS 2 workspace inside the container. Remove the container with `distrobox rm -f ros2neuro_ppa`.

## Build from source

The sources are in the repositories of the [ros2neuro](https://github.com/ros2neuro) organization.
Put them in the `src/` of a colcon workspace (`neurodraw` too, it is plain CMake) and run `colcon build`.

## Maintainers

### Build the packages

```bash
scripts/build_debs.sh      # builds every .deb in a throw-away podman container (osrf/ros:jazzy-desktop)
scripts/update_repo.sh     # Packages, Release, InRelease, Release.gpg (signs with ~/.gnupg-ros2neuro)
```

* The `.deb` are built from the working trees found next to this folder (`../ros2neuro_*`), so commit, tag and update
  the sources first. `ONLY="ros2neuro_msgs ros2neuro_data" scripts/build_debs.sh` builds just some packages
  (dependencies first); a `.deb` already in `ubuntu/` is only installed, use `FORCE=1` to rebuild it.
* Nothing is installed on the host: the ros2neuro packages are installed only inside the build container.
* `neurodraw` is packaged from `neurodraw-debian/debian` on commit `c47aa42` (v2.0.0) of the `neurodraw` repository.
* `ros2neuro_full/` is the metapackage; `ros2neuro_acquisition_antneuro` and `ros2neuro_acquisition_gusbamp` are excluded.
* `ubuntu/rosdep-ros2neuro-packages.yaml` maps each `ros2neuro_*` rosdep key to its `ros-jazzy-*` package.

### Test

```bash
scripts/test_install.sh                                                   # the local ubuntu/ folder
REPO_URL=https://ros2neuro.github.io/ppa/ubuntu/ scripts/test_install.sh  # the published repository
```

The script installs `ros-jazzy-ros2neuro-full` in a clean Ubuntu 24.04 container and checks that the dummy acquisition
and the wheel feedback (under xvfb) start.

```bash
ENGINE=podman scripts/test_docker.sh          # or ENGINE=docker: builds docker/Dockerfile and checks the image
LOCAL=1 ENGINE=docker scripts/test_docker.sh  # same, using the local ubuntu/ folder (before pushing, or while the repo is private)
```

`test_docker.sh` checks that the packages are installed, that the dummy acquisition starts and that `ros2neuro_devel_test`
starts the wheel and the bars feedback (under xvfb).

### Publish

Commit and push `ubuntu/` to `main`; GitHub Pages (Settings → Pages → branch `main`, folder `/`) serves it. The
repository must stay **public** for the site to be reachable: if it is made private, Pages stops serving and `apt update`
fails with 404.

### Signing key

* The repository is signed with a dedicated GPG key (`ros2neuro PPA <forin.paolo98@gmail.com>`); the public part is
  `ubuntu/ros2neuro-key.asc` (armored) and `ubuntu/ros2neuro-key.gpg`.
* The **private** key lives in `~/.gnupg-ros2neuro` and, as a backup, in `private/` (ignored by `.gitignore`). It must
  never be committed or pushed: whoever has it can sign packages as ros2neuro.
