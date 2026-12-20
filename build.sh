#!/bin/bash

# Usage: 
# `./build.sh` - run the client
#
# `./build.sh client run release tracy` (or `./build.sh c r rel t`)
#
# Heads up: "release" takes time to build due to `-o:speed`. In my device it it 5x slower.

## Defaults
EXE="bs_odin"
MODE="run"
FLAGS="-show-timings"
ENABLE_TRACY=false
BUILD_TYPE="" # no need for super fast release
SRC_DIR="src/"

EMSCRIPTEN_SDK_DIR="$HOME/repos/emsdk"

for arg in "$@"; do
    case $arg in
        client|c)    EXE="bs_odin"        ;;
        wasm|w)      EXE="wasm"           ;;
        android|a)   EXE="android"        ;;
        run|r)       MODE="run"           ;;
        build|b)     MODE="build"         ;;
        release|rel) BUILD_TYPE="release" ;;
        debug|d)     BUILD_TYPE="debug"   ;;
        tracy|t)     ENABLE_TRACY=true    ;;
    esac
done

if [[ "$EXE" == "bs_odin" ]]; then
    SRC_DIR="src/main/desktop"
elif [[ "$EXE" == "wasm" ]]; then
    SRC_DIR="src/main/web"
    FLAGS+=" -define:IMGUI=false"
    FLAGS+=" -target:js_wasm32 -build-mode:obj -no-entry-point -define:RAYLIB_WASM_LIB=env.o -define:RAYGUI_WASM_LIB=env.o"
elif [[ "$EXE" == "android" ]]; then
    SRC_DIR="src/main/android"
    FLAGS+=" -define:IMGUI=false"
fi

OUT_DIR="bin/$BUILD_TYPE/$EXE"
if [[ "$BUILD_TYPE" == "" ]]; then
    OUT_DIR="bin/$EXE"
    if [[ "$EXE" != "wasm" && "$EXE" != "android" ]]; then
        FLAGS+=" -define:IMGUI=true"
    fi
fi

mkdir -p $OUT_DIR

if [[ "$BUILD_TYPE" == "release" ]]; then
    if [[ "$EXE" != "wasm" ]]; then
        FLAGS+=" -microarch:native"
    fi
    FLAGS+=" -o:speed"
elif [[ "$BUILD_TYPE" == "debug" ]]; then
    FLAGS+=" -debug"
fi

# Build Tracy
if [[ "$ENABLE_TRACY" == true && "$EXE" != "wasm" && "$EXE" != "android" ]]; then
    if [[ ! -f "thirdparty/tracy/tracy.so" ]]; then
        echo "Building Tracy library"
        (cd "thirdparty/tracy/" && c++ -DTRACY_ENABLE -O2 tracy/public/TracyClient.cpp -shared -fPIC -o tracy.so)
    fi
    FLAGS+=" -define:TRACY_ENABLE=true"
else
    FLAGS+=" -define:TRACY_ENABLE=false"
fi

# collections!
COLLECTION+=" -collection:thirdparty=./thirdparty/"

# RUN ODIN!!
if [[ "$EXE" == "wasm" ]]; then
    export EMSDK_QUIET=1
    [[ -f "$EMSCRIPTEN_SDK_DIR/emsdk_env.sh" ]] && . "$EMSCRIPTEN_SDK_DIR/emsdk_env.sh"

    ODIN_PATH=$(odin root)
    cp $ODIN_PATH/core/sys/wasm/js/odin.js $OUT_DIR
    cp res/images/misc/icon.ico $OUT_DIR/favicon.ico


    echo "odin build $SRC_DIR $COLLECTION $FLAGS -out:\"$OUT_DIR/game.wasm.obj\""
    odin build $SRC_DIR $COLLECTION $FLAGS -out:"$OUT_DIR/game.wasm.obj"

    if [[ $? == 0 ]]; then
        FILES="$OUT_DIR/game.wasm.obj ${ODIN_PATH}/vendor/raylib/wasm/libraylib.web.a ${ODIN_PATH}/vendor/raylib/wasm/libraygui.a ${ODIN_PATH}vendor/box2d/lib/box2d_wasm.o"

        EMCC_FLAGS="-s EXPORTED_RUNTIME_METHODS=['HEAPF32'] -s USE_GLFW=3 -s WASM_BIGINT -s ASSERTIONS=1 -s ERROR_ON_UNDEFINED_SYMBOLS=0 -s ALLOW_MEMORY_GROWTH=1 -s STACK_SIZE=33554432 --shell-file $SRC_DIR/index_template.html --preload-file res"

        # For debugging: Add `-g` to `emcc` (gives better error callstack in chrome)
        emcc -o $OUT_DIR/index.html $FILES $EMCC_FLAGS
        rm $OUT_DIR/game.wasm.obj
    fi
elif [[ "$EXE" == "android" ]]; then
    export ODIN_ANDROID_SDK=/opt/android-sdk
    export ODIN_ANDROID_NDK=/opt/android-ndk/

    # odin build . -target:linux_arm64 -subtarget:android -minimum-os-version:29 -build-mode:shared -out:app/lib/arm64-v8a/libtriangle.so

    echo odin build $SRC_DIR $COLLECTION $FLAGS -no-entry-point -extra-linker-flags:-Wl,--wrap=fopen,-u,ANativeActivity_onCreate,--defsym=main=odin_main -target:linux_arm64 -subtarget:android -minimum-os-version:29 -build-mode:shared -out:android/app/lib/arm64-v8a/libbsodin.so
    odin build $SRC_DIR $COLLECTION $FLAGS -no-entry-point -extra-linker-flags:-Wl,--wrap=fopen,-u,ANativeActivity_onCreate,--defsym=main=odin_main -target:linux_arm64 -subtarget:android -minimum-os-version:29 -build-mode:shared -out:android/app/lib/arm64-v8a/libbsodin.so

    if [[ $? == 0 ]]; then
        mkdir -p android/app/assets
        rm -rf android/app/assets/res
        cp -r res android/app/assets/res

        echo odin bundle android android/app -minimum-os-version:29 -out:bs_odin.apk -android-keystore:$ODIN_ANDROID_SDK/debug.keystore -android-keystore-password:android
        odin bundle android android/app -minimum-os-version:29 -out:bs_odin.apk -android-keystore:$ODIN_ANDROID_SDK/debug.keystore -android-keystore-password:android
    fi
else
    if [[ "$MODE" == "run" ]]; then
        # we don't run the executable by `odin run` command because odin doesn't
        # spawn an orphan process and goes away, instead it hogs 400-500mb ram and
        # stays until the executable is done running
        echo "odin build $SRC_DIR $COLLECTION $FLAGS -out:$OUT_DIR/$EXE"
        odin build $SRC_DIR $COLLECTION $FLAGS -out:$OUT_DIR/$EXE

        if [[ $? == 0 ]]; then
            echo ./$OUT_DIR/$EXE
            ./$OUT_DIR/$EXE
        fi
    else
        echo "odin $MODE $SRC_DIR $COLLECTION $FLAGS -out:$OUT_DIR/$EXE"
        odin $MODE $SRC_DIR $COLLECTION $FLAGS -out:$OUT_DIR/$EXE
    fi
fi
