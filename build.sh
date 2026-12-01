#!/bin/bash
set -e

mkdir -p src/struct src/languages/config
cp -rn res/*struct src/ 2>/dev/null || true
cp -rn res/enstruct/* src/struct/ 2>/dev/null || true
cp -rn res/*struct/* src/struct/ 2>/dev/null || true
find res -iname "*static_config_num*" -exec cp -n {} src/languages/config/ \; 2>/dev/null || true
find res -type d -iname "*languages*" -exec sh -c 'cp -rn "$1"/* src/languages/ 2>/dev/null || true' _ {} \;

cat << 'EOF' > src/module/updater/UpdaterScene.lua
local UpdaterScene = {}
function UpdaterScene:create()
    local scene = cc.Scene:create()
    local started = false
    local function go()
        if started then return end
        started = true
        xpcall(function() require("StartGame") end, function(err)
            local msg = tostring(err) .. "\n" .. debug.traceback("", 2)
            print("LUA ERROR: " .. msg)
            if showNativeAlert then showNativeAlert(msg) end
        end)
    end
    scene:registerScriptHandler(function(event)
        if event == "enter" or event == "enterTransitionFinish" then
            local sc = cc.Director:getInstance():getScheduler()
            local id
            id = sc:scheduleScriptFunc(function()
                sc:unscheduleScriptEntry(id)
                go()
            end, 0.05, false)
        end
    end)
    return scene
end
UpdaterScene.new = UpdaterScene.create
return UpdaterScene
EOF

cat << 'EOF' > src/module/updater/UpdaterLite.lua
local UpdaterLite = {}
function UpdaterLite:create()
    local scene = cc.Scene:create()
    local started = false
    local function go()
        if started then return end
        started = true
        xpcall(function() require("StartGame2") end, function(err)
            local msg = tostring(err) .. "\n" .. debug.traceback("", 2)
            print("LUA ERROR: " .. msg)
            if showNativeAlert then showNativeAlert(msg) end
        end)
    end
    scene:registerScriptHandler(function(event)
        if event == "enter" or event == "enterTransitionFinish" then
            local sc = cc.Director:getInstance():getScheduler()
            local id
            id = sc:scheduleScriptFunc(function()
                sc:unscheduleScriptEntry(id)
                go()
            end, 0.05, false)
        end
    end)
    return scene
end
UpdaterLite.new = UpdaterLite.create
return UpdaterLite
EOF

gh repo clone cocos2d/cocos2d-x -- --depth 1 --branch cocos2d-x-3.17.2
gh repo clone cocos2d/cocos2d-x-3rd-party-libs-bin -- --depth 1 --branch v3-deps-158
gh repo clone brimworks/lua-zlib -- --depth 1
gh repo clone LuaJIT/LuaJIT -- --depth 1 --branch v2.1
cp -r cocos2d-x-3rd-party-libs-bin/* cocos2d-x/external/
sed -e 's/<lua.h>/"lua.h"/g' -e 's/<lauxlib.h>/"lauxlib.h"/g' -e 's/<lualib.h>/"lualib.h"/g' lua-zlib/lua_zlib.c > cocos2d-x/tests/lua-empty-test/project/Classes/lua_zlib.c
cd LuaJIT/src
MACOSX_DEPLOYMENT_TARGET=11.0 make XCFLAGS="-DLUAJIT_ENABLE_GC64" luajit
cp luajit ../../luajit_host
MACOSX_DEPLOYMENT_TARGET=11.0 make clean

ISDKP=$(xcrun --sdk iphoneos --show-sdk-path)
ICC=$(xcrun --sdk iphoneos --find clang)
make HOST_CC="clang" CC="clang" CROSS="$(dirname $ICC)/" TARGET_FLAGS="-arch arm64 -isysroot $ISDKP -miphoneos-version-min=12.0" TARGET_SYS=iOS XCFLAGS="-DLUAJIT_ENABLE_GC64" libluajit.a
cp libluajit.a ../../cocos2d-x/external/lua/luajit/prebuilt/ios/libluajit.a
cp *.h ../../cocos2d-x/external/lua/luajit/include/
cd ../..

clang -O2 -bundle -undefined dynamic_lookup -I LuaJIT/src lua-zlib/lua_zlib.c -lz -o zlib.so

{
  echo "=== ANALISE LOADERSTRUCT E ZLIB ==="
  strings -n 4 src/utils/LoaderStruct.lua | head -n 60 || true
  python3 -c '
import base64, zlib
raw = open("res/enstruct/static_client_log.lua", "rb").read().strip()
dec = base64.b64decode(raw)
print("len dec:", len(dec), "head:", dec[:16].hex())
for off in range(0, 32):
    for w in [15, -15, 31]:
        try:
            out = zlib.decompress(dec[off:], w)
            print("MATCH off=", off, "w=", w, "out[:80]=", out[:80])
        except Exception:
            pass
for k in range(1, 256):
    x = bytes(b ^ k for b in dec[:32])
    if x[0] == 0x78 and x[1] in (0x01, 0x5e, 0x9c, 0xda):
        print("XOR_KEY=", hex(k))
' || true
} > teste_actions.log 2>&1

./luajit_host -e '
  package.path = "src/?.lua;src/?/init.lua;" .. package.path
  local scheduled = {}
  local dummy_mt
  dummy_mt = {
    __index = function() return setmetatable({}, dummy_mt) end,
    __call = function() return setmetatable({}, dummy_mt) end
  }
  local function dummy() return setmetatable({}, dummy_mt) end

  cc = setmetatable({
    Director = { getInstance = function() return {
      getScheduler = function() return {
        scheduleScriptFunc = function(_, f) scheduled[#scheduled+1] = f; return #scheduled end,
        unscheduleScriptEntry = function() end
      } end,
      getRunningScene = function() return dummy() end,
      runWithScene = function(_, s) if s and s._onEnter then s._onEnter("enter") end end,
      replaceScene = function(_, s) if s and s._onEnter then s._onEnter("enter") end end,
      getOpenGLView = function() return setmetatable({getFrameSize=function() return {width=1280,height=720} end}, dummy_mt) end,
      getActionManager = function() return dummy() end,
      getTextureCache = function() return dummy() end,
      setDisplayStats = function() end,
      getWinSize = function() return {width=1280, height=720} end,
      getVisibleSize = function() return {width=1280, height=720} end,
      getVisibleOrigin = function() return {x=0, y=0} end
    } end },
    FileUtils = { getInstance = function() return {
      getWritablePath = function() return "/tmp/" end,
      isFileExist = function(_, p) local f=io.open("src/"..tostring(p),"r") or io.open("res/en/"..tostring(p),"r") or io.open("res/"..tostring(p),"r") if f then f:close() return true end return false end,
      isDirectoryExist = function() return true end,
      createDirectory = function() return true end,
      fullPathForFilename = function(_, p) return "src/"..tostring(p) end,
      getStringFromFile = function(_, p) local f=io.open(p,"rb") or io.open("src/"..p,"rb") or io.open("res/en/"..p,"rb") or io.open("res/"..p,"rb") if f then local c=f:read("*a") f:close() return c end return "" end,
      addSearchPath = function() end,
      getSearchPaths = function() return {"res/en", "res", "src"} end,
      setSearchPaths = function() end
    } end },
    UserDefault = { getInstance = function() return {
      getStringForKey = function(_, _, d) return d or "" end,
      getIntegerForKey = function(_, _, d) return d or 0 end,
      getBoolForKey = function(_, _, d) return d or false end,
      setStringForKey = function() end,
      setIntegerForKey = function() end,
      setBoolForKey = function() end,
      flush = function() end
    } end },
    Application = { getInstance = function() return { getTargetPlatform = function() return 4 end, getCurrentLanguage = function() return 0 end } end },
    XMLHttpRequest = { new = function() return { open=function() end, send=function() end, registerScriptHandler=function() end } end },
    Node = dummy(),
    Sprite = dummy(),
    Layer = dummy(),
    Menu = dummy(),
    MenuItem = dummy(),
    Label = dummy(),
    Texture2D = dummy(),
    Scene = { create = function()
      local s = { addChild=function() end }
      s.registerScriptHandler = function(_, fn) s._onEnter = fn end
      return s
    end }
  }, dummy_mt)

  showNativeAlert = function(msg) print(">>> ALERTA NA TELA DO JOGO:\n" .. tostring(msg)) end

  print("--- 1. Carregando shim.lua ---")
  dofile("shim.lua")

  print("--- 2. Carregando src/main.lua ---")
  local ok1, err1 = pcall(dofile, "src/main.lua")
  if not ok1 then print(">>> ERRO NO MAIN.LUA: " .. tostring(err1)) end

  print("--- 3. Rodando timers agendados ---")
  local idx = 1
  while idx <= #scheduled do
    local ok2, err2 = pcall(scheduled[idx])
    if not ok2 then print(">>> ERRO NO TIMER " .. idx .. ": " .. tostring(err2)) end
    idx = idx + 1
  end

  print("--- 4. Testando StartGame direto ---")
  local ok3, err3 = pcall(require, "StartGame")
  if not ok3 then print(">>> ERRO NO STARTGAME: " .. tostring(err3)) end

  print("--- 5. Testando StartGame2 direto ---")
  local ok5, err5 = pcall(require, "StartGame2")
  if not ok5 then print(">>> ERRO NO STARTGAME2: " .. tostring(err5)) end

  print("--- 6. Testando StartGame3 direto ---")
  local ok6, err6 = pcall(require, "StartGame3")
  if not ok6 then print(">>> ERRO NO STARTGAME3: " .. tostring(err6)) end

  while idx <= #scheduled do
    local ok7, err7 = pcall(scheduled[idx])
    if not ok7 then print(">>> ERRO NO TIMER POS-STARTGAME3 " .. idx .. ": " .. tostring(err7)) end
    idx = idx + 1
  end

  print("=== FIM DO TESTE NO ACTIONS ===")
' >> teste_actions.log 2>&1 || true

rm -rf cocos2d-x/tests/lua-empty-test/res cocos2d-x/tests/lua-empty-test/src
cp -r ./res ./src cocos2d-x/tests/lua-empty-test/
printf 'return setmetatable({},{__index=function(t,k) return function() return "" end end})\n' > cocos2d-x/tests/lua-empty-test/src/utils/LogDataUtils.lua
cp ./shim.lua cocos2d-x/tests/lua-empty-test/src/http_shim.lua
cp ./AppDelegate.cpp cocos2d-x/tests/lua-empty-test/project/Classes/AppDelegate.cpp
sed -i '' -e 's/#include "iconv.h"/#include <iconv.h>/g' -e 's/iconv_close(_iconv)/iconv_close((iconv_t)_iconv)/g' -e 's/iconv(_iconv,/iconv((iconv_t)_iconv,/g' cocos2d-x/cocos/2d/CCFontAtlas.cpp

/usr/libexec/PlistBuddy -c "Add :NSAppTransportSecurity dict" -c "Add :NSAppTransportSecurity:NSAllowsArbitraryLoads bool true" cocos2d-x/tests/lua-empty-test/project/ios/Info.plist || true

xcodebuild -project cocos2d-x/build/cocos2d_tests.xcodeproj -scheme "lua-empty-test iOS" -configuration Release -sdk iphoneos ARCHS=arm64 IPHONEOS_DEPLOYMENT_TARGET=12.0 CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO CONFIGURATION_BUILD_DIR="$PWD/output"
mkdir -p Payload && cp -r "output/lua-empty-test iOS.app" Payload/MeuJogo.app && zip -rq MeuJogo.ipa Payload
cat teste_actions.log
