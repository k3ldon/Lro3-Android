#!/usr/bin/env bash
# Builds libxlua.so for Android (arm64-v8a or x86_64) on Linux CI using Android NDK + CMake.
# Mirrors xlua/build-xlua.ps1 with all RO3 patches (ro3_chunk.c, Lpb_clearCache, pb extras,
# cmsgpack bin/ext, ro3_stubs.c) and links libc++ statically (-DANDROID_STL=c++_static).
# Usage: bash xlua/build-xlua-linux.sh <abi> <output_dir>
set -euo pipefail

ABI="${1:-arm64-v8a}"
OUT_DIR="${2:-build/libs/$ABI}"
NDK="${ANDROID_NDK_LATEST_HOME:-${ANDROID_NDK_HOME:-}}"
if [ -z "$NDK" ] || [ ! -d "$NDK" ]; then
  echo "ANDROID_NDK_LATEST_HOME / ANDROID_NDK_HOME not set" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORK_DIR="/tmp/xlua-build-$ABI"
THIRD_DIR="/tmp/xlua-third-party"
mkdir -p "$THIRD_DIR" "$OUT_DIR"

if [ ! -d "$THIRD_DIR/build_xlua_with_libs" ]; then
  git clone --depth 1 https://github.com/chexiongsheng/build_xlua_with_libs.git "$THIRD_DIR/build_xlua_with_libs"
fi
if [ ! -d "$THIRD_DIR/lua-cmsgpack" ]; then
  git clone --depth 1 https://github.com/antirez/lua-cmsgpack.git "$THIRD_DIR/lua-cmsgpack"
fi

rm -rf "$WORK_DIR"
cp -r "$THIRD_DIR/build_xlua_with_libs/build" "$WORK_DIR"
mkdir -p "$WORK_DIR/cmsgpack"
cp "$THIRD_DIR/lua-cmsgpack/lua_cmsgpack.c" "$WORK_DIR/cmsgpack/"
cp "$SCRIPT_DIR/ro3_chunk.c" "$SCRIPT_DIR/ro3_stubs.c" "$WORK_DIR/"

python3 - "$WORK_DIR" << 'PYEOF'
import os, sys

src = sys.argv[1]

def patch(rel, old, new):
    p = os.path.join(src, rel)
    text = open(p, "r", encoding="utf-8", errors="replace").read().replace("\r\n", "\n")
    if old not in text:
        raise RuntimeError(f"patch target not found in {rel}")
    open(p, "w", encoding="utf-8", newline="\n").write(text.replace(old, new, 1))

patch("lua-5.4.1/src/lauxlib.c",
"""LUALIB_API int luaL_loadbufferx (lua_State *L, const char *buff, size_t size,
                                 const char *name, const char *mode) {
  LoadS ls;
  ls.s = buff;
  ls.size = size;
  return lua_load(L, getS, &ls, name, mode);
}""",
"""unsigned char *ro3_decode_chunk(const char *buff, size_t size);

LUALIB_API int luaL_loadbufferx (lua_State *L, const char *buff, size_t size,
                                 const char *name, const char *mode) {
  LoadS ls;
  int status;
  unsigned char *decoded = ro3_decode_chunk(buff, size);
  ls.s = decoded ? (const char *)decoded : buff;
  ls.size = size;
  status = lua_load(L, getS, &ls, name, mode);
  free(decoded);
  return status;
}""")

pb_path = os.path.join(src, "lua-protobuf/pb.c")
with open(pb_path, "a", encoding="utf-8", newline="\n") as f:
    f.write("""
LUALIB_API void Lpb_clearCache(lua_State *L) {
    lpb_State *LS = lpb_lstate(L);
    memset(&LS->cache, 0, sizeof(LS->cache));
}
""")

patch("lua-protobuf/pb.c",
"LUALIB_API int luaopen_pb(lua_State *L) {",
"""static int Ro3pb_nil(lua_State *L) { lua_pushnil(L); return 1; }
static int Ro3pb_none(lua_State *L) { (void)L; return 0; }
static int Ro3pb_decode_unsafe(lua_State *L) {
    const char *p = lua_islightuserdata(L, 2) ? (const char *)lua_touserdata(L, 2)
                                              : (const char *)(intptr_t)luaL_checkinteger(L, 2);
    lua_Integer n = luaL_checkinteger(L, 3);
    lua_settop(L, 1);
    if (p == NULL || n <= 0) lua_pushliteral(L, "");
    else lua_pushlstring(L, p, (size_t)n);
    return Lpb_decode(L);
}

static void ro3_pb_extras(lua_State *L) {
    luaL_Reg extras[] = {
        { "encode_unsafe", Ro3pb_nil },
        { "decode_unsafe", Ro3pb_decode_unsafe },
        { "decode_raw", Lpb_decode },
        { "resetbuffer_unsafe", Ro3pb_none },
        { "resetbuffer", Ro3pb_none },
        { "clearCache", Ro3pb_none },
        { "turn", Ro3pb_none },
        { "cache", Ro3pb_none },
        { "profiler", Ro3pb_none },
        { NULL, NULL }
    };
    luaL_setfuncs(L, extras, 0);
}

LUALIB_API int luaopen_pb(lua_State *L) {""")

patch("lua-protobuf/pb.c",
"""        lua_setfield(L, -2, "__index");
    }
    luaL_newlib(L, libs);
    return 1;""",
"""        lua_setfield(L, -2, "__index");
    }
    luaL_newlib(L, libs);
    ro3_pb_extras(L);
    return 1;""")

patch("cmsgpack/lua_cmsgpack.c",
"    case 0xd9:  /* raw 8 */",
"""    case 0xc4:  /* bin 8 */
        mp_cur_need(c,2);
        {
            size_t l = c->p[1];
            mp_cur_need(c,2+l);
            lua_pushlstring(L,(char*)c->p+2,l);
            mp_cur_consume(c,2+l);
        }
        break;
    case 0xc5:  /* bin 16 */
        mp_cur_need(c,3);
        {
            size_t l = (c->p[1] << 8) | c->p[2];
            mp_cur_need(c,3+l);
            lua_pushlstring(L,(char*)c->p+3,l);
            mp_cur_consume(c,3+l);
        }
        break;
    case 0xc6:  /* bin 32 */
        mp_cur_need(c,5);
        {
            size_t l = ((size_t)c->p[1] << 24) | ((size_t)c->p[2] << 16) | ((size_t)c->p[3] << 8) | (size_t)c->p[4];
            mp_cur_need(c,5+l);
            lua_pushlstring(L,(char*)c->p+5,l);
            mp_cur_consume(c,5+l);
        }
        break;
    case 0xd4: case 0xd5: case 0xd6: case 0xd7: case 0xd8:  /* fixext 1/2/4/8/16 */
        {
            size_t l = (size_t)1 << (c->p[0] - 0xd4);
            mp_cur_need(c,2+l);
            lua_pushlstring(L,(char*)c->p+2,l);
            mp_cur_consume(c,2+l);
        }
        break;
    case 0xc7:  /* ext 8 */
        mp_cur_need(c,3);
        {
            size_t l = c->p[1];
            mp_cur_need(c,3+l);
            lua_pushlstring(L,(char*)c->p+3,l);
            mp_cur_consume(c,3+l);
        }
        break;
    case 0xc8:  /* ext 16 */
        mp_cur_need(c,4);
        {
            size_t l = (c->p[1] << 8) | c->p[2];
            mp_cur_need(c,4+l);
            lua_pushlstring(L,(char*)c->p+4,l);
            mp_cur_consume(c,4+l);
        }
        break;
    case 0xc9:  /* ext 32 */
        mp_cur_need(c,6);
        {
            size_t l = ((size_t)c->p[1] << 24) | ((size_t)c->p[2] << 16) | ((size_t)c->p[3] << 8) | (size_t)c->p[4];
            mp_cur_need(c,6+l);
            lua_pushlstring(L,(char*)c->p+6,l);
            mp_cur_consume(c,6+l);
        }
        break;
    case 0xd9:  /* raw 8 */""")

patch("CMakeLists.txt",
"AND NOT ANDROID)",
"AND NOT ANDROID AND NOT DEFINED ANDROID_ABI)")

patch("CMakeLists.txt",
"set (THIRDPART_SRC ${THIRDPART_SRC} ${LPEG_SRC})",
"""set (THIRDPART_SRC ${THIRDPART_SRC} ${LPEG_SRC})
set (THIRDPART_SRC ${THIRDPART_SRC} cmsgpack/lua_cmsgpack.c ro3_chunk.c ro3_stubs.c)""")
PYEOF

BUILD_DIR="$WORK_DIR/build.android.$ABI"
cmake -Wno-dev -S "$WORK_DIR" -B "$BUILD_DIR" \
  -DLUA_VERSION=5.4.1 \
  -DANDROID_ABI="$ABI" \
  -DANDROID_PLATFORM=android-26 \
  -DANDROID_STL=c++_static \
  -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
  -DCMAKE_BUILD_TYPE=Release

cmake --build "$BUILD_DIR" --config Release -- -j"$(nproc)"
cp -f "$BUILD_DIR/libxlua.so" "$OUT_DIR/libxlua.so"
ls -lh "$OUT_DIR/libxlua.so"
