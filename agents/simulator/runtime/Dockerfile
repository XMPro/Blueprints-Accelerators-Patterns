# A Stream Host with Python for the SI Agent Simulator: the XMPro Python agent needs libpython (pythonnet),
# the simulator's bridge needs pymssql. Build it FROM the Stream Host image and version you run.
ARG STREAM_HOST_IMAGE
FROM ${STREAM_HOST_IMAGE}
USER root
RUN apt-get update \
 && apt-get install -y --no-install-recommends python3 libpython3.11 python3-pip \
 && pip3 install --no-cache-dir --break-system-packages pymssql==2.3.2 \
 && rm -rf /var/lib/apt/lists/*
ENV PYTHONNET_PYDLL=/usr/lib/x86_64-linux-gnu/libpython3.11.so.1.0 \
    PYTHONHOME=/usr \
    PYTHONPATH=/opt/xmsim/runtime \
    PYTHONDONTWRITEBYTECODE=1
USER app
