#!/bin/sh
set -eu

cd "$(dirname "$0")"

SRC=src/shaders/src
SPV=src/shaders/spv
MSL=src/shaders/msl
DXIL=src/shaders/dxil
JSON=src/shaders/json
SHADERCROSS=../../soft/SDL_shadercross/build/shadercross

usage() {
    cat <<'EOF'
Usage: ./build_shaders.sh [options] [PROGRAM ...]

Options:
  --all             Build every shader program (default)
  --clean           Delete generated shader files
  --list            List shader programs
  -h, --help        Show this help

Examples:
  ./build_shaders.sh
  ./build_shaders.sh cube
  ./build_shaders.sh plane cube_sphere
  ./build_shaders.sh --clean plane
EOF
}

list_programs() {
    echo "Shader programs:"
    for dir in "$SRC"/*; do
        [ -d "$dir" ] || continue
        echo "  ${dir##*/}"
    done
}

check_tools() {
    if ! command -v glslc >/dev/null 2>&1; then
        echo "error: glslc is not on PATH" >&2
        exit 1
    fi

    if [ ! -x "$SHADERCROSS" ]; then
        echo "error: shadercross not found at: $SHADERCROSS" >&2
        exit 1
    fi
}

stage_api_name() {
    case "$1" in
        vert) echo vertex ;;
        frag) echo fragment ;;
        comp) echo compute ;;
        *)
            echo "error: unknown shader stage: $1" >&2
            exit 1
            ;;
    esac
}

build_program() {
    name=$1
    program_dir="$SRC/$name"

    if [ ! -d "$program_dir" ]; then
        echo "error: unknown shader program: $name" >&2
        echo "Run './build_shaders.sh --list' to see available programs." >&2
        exit 1
    fi

    echo "Building: $name"

    mkdir -p "$SPV/$name" "$MSL/$name" "$DXIL/$name" "$JSON/$name"

    for stage in vert frag comp; do
        source="$program_dir/$stage.glsl"
        [ -f "$source" ] || continue

        api_stage=$(stage_api_name "$stage")
        stem="$name/$stage"

        echo "  $stem: glslc"
        glslc -fshader-stage="$api_stage" "$source" -o "$SPV/$stem.spv"

        echo "  $stem: shadercross"
        "$SHADERCROSS" "$SPV/$stem.spv" --source SPIRV --dest MSL --stage "$api_stage" --entrypoint main -o "$MSL/$stem.msl"
        "$SHADERCROSS" "$SPV/$stem.spv" --source SPIRV --dest DXIL --stage "$api_stage" --entrypoint main -o "$DXIL/$stem.dxil"

        # JSON is only used for graphics shaders by Shader.zig.
        if [ "$stage" != comp ]; then
            "$SHADERCROSS" "$SPV/$stem.spv" --source SPIRV --dest JSON --stage "$api_stage" --entrypoint main -o "$JSON/$stem.json"
        fi
    done
}

clean_program() {
    name=$1
    echo "Cleaning: $name"
    rm -rf "$SPV/$name" "$MSL/$name" "$DXIL/$name" "$JSON/$name"
}

mode=build
programs=""

for arg in "$@"; do
    case "$arg" in
        --all)
            mode=build
            programs=""
            ;;
        --clean)
            mode=clean
            ;;
        --list)
            list_programs
            exit 0
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        -*)
            echo "error: unknown option: $arg" >&2
            usage >&2
            exit 1
            ;;
        *)
            programs="$programs $arg"
            ;;
    esac
done

if [ "$mode" = clean ]; then
    if [ -z "$programs" ]; then
        echo "Cleaning all generated shaders"
        rm -rf "$SPV" "$MSL" "$DXIL" "$JSON"
    else
        for name in $programs; do
            clean_program "$name"
        done
    fi
    exit 0
fi

check_tools

if [ -z "$programs" ]; then
    echo "Building all shader programs"
    for dir in "$SRC"/*; do
        [ -d "$dir" ] || continue
        build_program "${dir##*/}"
    done
else
    for name in $programs; do
        build_program "$name"
    done
fi

echo "Done"
