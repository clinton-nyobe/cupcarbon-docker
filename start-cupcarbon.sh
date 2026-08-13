#!/bin/bash
# Locates the CupCarbon jar (its exact path depends on how the official zip
# is structured) and launches it against the virtual display.
set -e

# Wait for Xvfb to actually be accepting connections before launching a GUI app
for i in $(seq 1 30); do
    if xdpyinfo -display "$DISPLAY" >/dev/null 2>&1; then
        break
    fi
    echo "Waiting for X display $DISPLAY to be ready... ($i/30)"
    sleep 1
done

JAR_PATH=$(find /opt/cupcarbon -maxdepth 3 -iname "cupcarbon*.jar" | head -n 1)

if [ -z "$JAR_PATH" ]; then
    echo "ERROR: could not find cupcarbon*.jar under /opt/cupcarbon."
    echo "Check that cupcarbon-src/cupcarbon.zip was a valid CupCarbon distribution"
    echo "and that the unzip step in the Dockerfile produced the expected layout."
    echo "Contents of /opt/cupcarbon:"
    find /opt/cupcarbon -maxdepth 3
    # Keep the container alive so you can `docker exec` in and debug instead
    # of it crash-looping.
    sleep infinity
fi

JAR_DIR=$(dirname "$JAR_PATH")
cd "$JAR_DIR"

# CupCarbon Klines ships an OS-specific lib/ folder with JavaFX modules next
# to the jar (e.g. linuxx/lib). If one is present, launch with --module-path;
# otherwise assume the classic V5 build where JavaFX is already usable.
FX_LIB_DIR=$(find "$JAR_DIR" -maxdepth 2 -type d -iname "lib" | head -n 1)

# JavaFX's default (hardware-accelerated) rendering pipeline silently fails
# to paint anything under Xvfb, since there's no real GPU - this forces the
# software rendering pipeline instead, which is the standard fix for
# "JavaFX app runs but shows a black window" under a virtual framebuffer.
FX_SW_RENDER_OPTS="-Dprism.order=sw -Dprism.allowhidpi=false -Dsun.java2d.xrender=false -Dprism.verbose=true --enable-native-access=javafx.graphics"

echo "Launching CupCarbon from: $JAR_PATH"
if [ -n "$FX_LIB_DIR" ]; then
    echo "Detected JavaFX module dir: $FX_LIB_DIR"
    # Module list matches the official CupCarbon Klines installation guide
    # exactly (javafx.controls, javafx.fxml, javafx.swing) - adding modules
    # that aren't actually bundled in linuxx/lib would cause a module
    # resolution error at startup.
    exec java $FX_SW_RENDER_OPTS --module-path "$FX_LIB_DIR" \
        --add-modules javafx.controls,javafx.fxml,javafx.swing \
        -jar "$JAR_PATH"
else
    exec java $FX_SW_RENDER_OPTS -jar "$JAR_PATH"
fi
