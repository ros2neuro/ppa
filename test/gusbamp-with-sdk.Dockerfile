# The image of the PPA (docker/Dockerfile) + the SDK of the amplifiers (g.tec g.USBamp and ANT Neuro eego), to try them with ros2neuro_acquisition_gusbamp and
# ros2neuro_acquisition_antneuro. The SDKs are proprietary: their .deb files are NOT in this repository. Build with the folder that holds them as context:
#
#   docker build -f ~/ros2neuro_ws/src/ppa/test/gusbamp-with-sdk.Dockerfile --build-arg BASE=ros2neuro-sdktest -t ros2neuro-sdktest-gtec ~/ros2neuro_ws/docker
#
# BASE is the image of the PPA that already has the two plugins (EXTRA_PACKAGES) and NO SDK.
ARG BASE=ros2neuro-sdktest
FROM ${BASE}
USER root
COPY noble-libgusbampapi1_1.24-0ubuntu1_amd64.deb libeego-sdk_1.3.19-1_amd64.deb /tmp/
# apt resolves the dependencies of the SDKs (Boost, libusb, ...) from Ubuntu; the update may complain about a local PPA that is not being served now
RUN (apt-get update || true) && apt-get install -y /tmp/noble-libgusbampapi1_1.24-0ubuntu1_amd64.deb /tmp/libeego-sdk_1.3.19-1_amd64.deb \
 && rm -rf /tmp/*.deb /var/lib/apt/lists/*
USER ubuntu
