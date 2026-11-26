# ROS 2 Jazzy + ros2neuro, installed from the ros2neuro PPA.
#
#   docker build -t ros2neuro docker/          # or: podman build -t ros2neuro docker/
#   docker run -it --rm ros2neuro ros2 launch ros2neuro_acquisition_dummy dummy_acquisition.launch.py
#
# See "Docker" in the README for how to open the feedback window (wheel / bars) from the container.
FROM docker.io/library/ros:jazzy-ros-base

# where the ros2neuro apt repository is served (override to test another location)
ARG PPA_URL=https://ros2neuro.github.io/ppa/ubuntu/

ENV DEBIAN_FRONTEND=noninteractive

# libgl1-mesa-dri / libglx-mesa0: OpenGL in software (LIBGL_ALWAYS_SOFTWARE=1) when no GPU is passed in;
# xvfb + xauth: run the feedback without a screen (tests, CI)
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl gnupg ca-certificates \
 && curl -fsSL "${PPA_URL}ros2neuro-key.asc" | gpg --dearmor -o /etc/apt/trusted.gpg.d/ros2neuro-key.gpg \
 && echo "deb [signed-by=/etc/apt/trusted.gpg.d/ros2neuro-key.gpg] ${PPA_URL} ./" > /etc/apt/sources.list.d/ros2neuro.list \
 && apt-get update \
 && apt-get install -y ros-jazzy-ros2neuro-full libgl1-mesa-dri libglx-mesa0 xvfb xauth \
 && rm -rf /var/lib/apt/lists/*

# Python ignores the packages of the user (~/.local): if the home of the host is mounted (Distrobox, -v $HOME:...) an older copy of a library there would hide the
# one of the image and break it (for example pytest and its plugins, or the libraries of the decoders). The libraries of the image are installed system-wide.
ENV PYTHONNOUSERSITE=1

# Packages to install on top of ros-jazzy-ros2neuro-full (build with --build-arg EXTRA_PACKAGES="pkg1 pkg2"): for example the plugin of an amplifier whose SDK
# you add yourself. The image has NO manufacturer SDK: those plugins load it at run time and say what is missing when the amplifier is opened.
ARG EXTRA_PACKAGES=""
RUN if [ -n "$EXTRA_PACKAGES" ]; then apt-get update && apt-get install -y $EXTRA_PACKAGES && rm -rf /var/lib/apt/lists/*; fi

# The Python libraries of the two Python-based decoder plugins (not Debian packages): scikit-learn + skops for
# ros2neuro_decoder_sklearn, torch + braindecode for ros2neuro_decoder_braindecode. Their requirements.txt are installed with the
# packages. torch is the CPU build: ONE pip command with the CPU index (the "+cpu" build wins over the CUDA one of PyPI), then any
# CUDA library left is removed. --break-system-packages: Ubuntu 24.04 forbids pip on the system Python otherwise (PEP 668), and
# the plugins run the system Python inside the decoder node, so the libraries must be there. Build with --build-arg
# PYTHON_DECODERS=0 to leave them out (an image about 1 GB smaller; the two plugins then stop at start, naming the missing module).
ARG PYTHON_DECODERS=1
RUN if [ "$PYTHON_DECODERS" = 1 ]; then       apt-get update && apt-get install -y --no-install-recommends python3-pip       && pip3 install --break-system-packages --no-cache-dir --ignore-installed            --extra-index-url https://download.pytorch.org/whl/cpu            -r /opt/ros/jazzy/share/ros2neuro_decoder_braindecode/requirements.txt            -r /opt/ros/jazzy/share/ros2neuro_decoder_sklearn/requirements.txt       && (pip3 freeze 2>/dev/null | grep -iE '^(nvidia-|cuda-|triton)' | cut -d= -f1 | xargs -r pip3 uninstall --break-system-packages -y || true)       && rm -rf /var/lib/apt/lists/* /root/.cache;     fi

# Distrobox: this image can also be used with `distrobox create --image ...`. Old Distrobox versions try to install
# libgl1-mesa-glx and libegl1-mesa, which do not exist on Ubuntu 24.04 (empty placeholder packages make that step succeed),
# and need passwordless sudo for the image's user (the same UID as the host user in most cases).
RUN apt-get update && apt-get install -y --no-install-recommends equivs sudo \
 && cd /tmp \
 && printf 'Section: misc\nPriority: optional\nStandards-Version: 3.9.2\nPackage: libgl1-mesa-glx\nDescription: placeholder\n' > fake-glx \
 && printf 'Section: misc\nPriority: optional\nStandards-Version: 3.9.2\nPackage: libegl1-mesa\nDescription: placeholder\n' > fake-egl \
 && equivs-build fake-glx && equivs-build fake-egl \
 && dpkg -i libgl1-mesa-glx_1.0_all.deb libegl1-mesa_1.0_all.deb \
 && rm -f /tmp/*.deb /tmp/fake-* \
 && echo "ubuntu ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/ubuntu && chmod 440 /etc/sudoers.d/ubuntu \
 && rm -rf /var/lib/apt/lists/*

# the ros image's entrypoint already sources /opt/ros/jazzy/setup.bash; an interactive bash needs it too
RUN echo "source /opt/ros/jazzy/setup.bash" >> /etc/bash.bashrc

# not root: files written in mounted folders (recordings) belong to the user, not to root
USER ubuntu
WORKDIR /home/ubuntu
CMD ["bash"]
