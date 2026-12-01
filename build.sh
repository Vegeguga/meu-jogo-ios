python3 -c '
p = "src/module/updater/UpdaterScene.lua"
d = open(p, "rb").read()
d = d.replace(b"BACKPACK_ID", b"APP_VERSION")
open(p, "wb").write(d)
'
strings src/module/updater/UpdaterScene.lua | grep -E "^[a-zA-Z0-9_]{3,35}$" | head -n 80 || true
gh repo clone cocos2d/cocos2d-x -- --depth 1 --branch cocos2d-x-3.17.2
gh repo clone cocos2d/cocos2d-x-3rd-party-libs-bin -- --depth 1 --branch v3-deps-158
gh repo clone brimworks/lua-zlib -- --depth 1
gh repo clone LuaJIT/LuaJIT -- --depth 1 --branch v2.1
cp -r cocos2d-x-3rd-party-libs-bin/* cocos2d-x/external/
sed -e 's/<lua.h>/"lua.h"/g' -e 's/<lauxlib.h>/"lauxlib.h"/g' -e 's/<lualib.h>/"lualib.h"/g' lua-zlib/lua_zlib.c > cocos2d-x/tests/lua-empty-test/project/Classes/lua_zlib.c

cd LuaJIT/src
ISDKP=$(xcrun --sdk iphoneos --show-sdk-path)
ICC=$(xcrun --sdk iphoneos --find clang)
make HOST_CC="clang" CC="clang" CROSS="$(dirname $ICC)/" TARGET_FLAGS="-arch arm64 -isysroot $ISDKP -miphoneos-version-min=12.0" TARGET_SYS=iOS XCFLAGS="-DLUAJIT_ENABLE_GC64" libluajit.a
cp libluajit.a ../../cocos2d-x/external/lua/luajit/prebuilt/ios/libluajit.a
cp *.h ../../cocos2d-x/external/lua/luajit/include/
cd ../..

rm -rf cocos2d-x/tests/lua-empty-test/res cocos2d-x/tests/lua-empty-test/src
cp -r ./res ./src cocos2d-x/tests/lua-empty-test/
printf 'return setmetatable({},{__index=function(t,k) return function() return "" end end})\n' > cocos2d-x/tests/lua-empty-test/src/utils/LogDataUtils.lua
cp ./shim.lua cocos2d-x/tests/lua-empty-test/src/http_shim.lua
cp ./AppDelegate.cpp cocos2d-x/tests/lua-empty-test/project/Classes/AppDelegate.cpp
sed -i '' -e 's/#include "iconv.h"/#include <iconv.h>/g' -e 's/iconv_close(_iconv)/iconv_close((iconv_t)_iconv)/g' -e 's/iconv(_iconv,/iconv((iconv_t)_iconv,/g' cocos2d-x/cocos/2d/CCFontAtlas.cpp

/usr/libexec/PlistBuddy -c "Add :NSAppTransportSecurity dict" -c "Add :NSAppTransportSecurity:NSAllowsArbitraryLoads bool true" cocos2d-x/tests/lua-empty-test/project/ios/Info.plist || true

xcodebuild -project cocos2d-x/build/cocos2d_tests.xcodeproj -scheme "lua-empty-test iOS" -configuration Release -sdk iphoneos ARCHS=arm64 IPHONEOS_DEPLOYMENT_TARGET=12.0 CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO CONFIGURATION_BUILD_DIR="$PWD/output"
mkdir -p Payload && cp -r "output/lua-empty-test iOS.app" Payload/MeuJogo.app && zip -r MeuJogo.ipa Payload
