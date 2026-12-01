# 1. Substitui o UpdaterScene.lua por um redirecionador limpo que inicia o jogo direto
cat << 'EOF' > src/module/updater/UpdaterScene.lua
local UpdaterScene = class("UpdaterScene", function()
    return cc.Scene:create()
end)
function UpdaterScene:ctor()
    self:registerScriptHandler(function(event)
        if event == "enter" then
            local sc = cc.Director:getInstance():getScheduler()
            local id
            id = sc:scheduleScriptFunc(function()
                sc:unscheduleScriptEntry(id)
                require("StartGame")
            end, 0.1, false)
        end
    end)
end
return UpdaterScene
EOF

# 2. Teste rápido direto no GitHub Actions (sem precisar instalar IPA se houver erro)
brew install luajit >/dev/null 2>&1 || true
luajit -e '
  package.path = "src/?.lua;src/?/init.lua;" .. package.path
  cc = setmetatable({
    Director = { getInstance = function() return {
      getScheduler = function() return { scheduleScriptFunc = function(_, f) return 1 end, unscheduleScriptEntry = function() end } end,
      getRunningScene = function() return nil end,
      getWinSize = function() return {width=1280, height=720} end
    } end },
    FileUtils = { getInstance = function() return {
      getWritablePath = function() return "/tmp/" end,
      isFileExist = function() return true end,
      isDirectoryExist = function() return true end,
      createDirectory = function() return true end,
      fullPathForFilename = function(_, p) return "src/"..p end,
      addSearchPath = function() end
    } end },
    UserDefault = { getInstance = function() return {
      getStringForKey = function(_, _, d) return d or "" end,
      setStringForKey = function() end,
      flush = function() end
    } end },
    Application = { getInstance = function() return { getTargetPlatform = function() return 4 end, getCurrentLanguage = function() return 0 end } end },
    XMLHttpRequest = { new = function() return { open=function() end, send=function() end, registerScriptHandler=function() end } end },
    Scene = { create = function() return { registerScriptHandler=function() end, addChild=function() end } end }
  }, {__index = function() return setmetatable({}, {__index = function() return function() end end}) end})
  dofile("shim.lua")
  print("=== TESTE SHIM OK ===")
' || true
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
