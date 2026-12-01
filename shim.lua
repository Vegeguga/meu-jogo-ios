local dbg,lbl={"[BOOT] shim ok"},nil
local function log(s)
  dbg[#dbg+1]=tostring(s) if #dbg>16 then table.remove(dbg,1) end
  if lbl then pcall(function() lbl:setString(table.concat(dbg,"\n")) end) end
end
pcall(function()
  cc.Director:getInstance():getScheduler():scheduleScriptFunc(function()
    BACKPACK_ID,CHANNEL_ID,PACK_VER=BACKPACK_ID or"0",CHANNEL_ID or"0",PACK_VER or"1"
    local sc=cc.Director:getInstance():getRunningScene()
    if sc and not lbl and cc.Label then
      lbl=cc.Label:createWithSystemFont(table.concat(dbg,"\n"),"Helvetica",14)
      lbl:setAnchorPoint(0,1);lbl:setPosition(20,cc.Director:getInstance():getWinSize().height-40)
      lbl:setColor({r=0,g=255,b=0});sc:addChild(lbl,999999)
    end
  end,0.05,false)
end)

BACKPACK_ID,CHANNEL_ID,PACK_VER="0","0","1"
GAME_PACKAGE_NAME,APP_VERSION,APP_BUILD_VERSION="com.playwhale.game","1.0.2","1"
CONFIG_SCREEN_WIDTH,CONFIG_SCREEN_HEIGHT=1280,720
CONFIG_SCREEN_AUTOSCALE="FIXED_HEIGHT"
i18n=i18n or {}
function requestGuideLog() end function requestLog() end
function showAlert(t,m,b,cb) if cb then pcall(cb,{buttonIndex=1}) end end

package.path="src/?.lua;src/?/init.lua;"..package.path
pcall(function()
  local fu=cc.FileUtils:getInstance()
  fu:addSearchPath("res/en",true)
  fu:addSearchPath("res",true)
  fu:addSearchPath("src",true)
end)

local _req=require
require=function(m)
  log("req: "..tostring(m))
  local r=_req(m)
  BACKPACK_ID,CHANNEL_ID,PACK_VER=BACKPACK_ID or"0",CHANNEL_ID or"0",PACK_VER or"1"
  return r
end

local b64='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local function b64dec(data)
  data=data:gsub('[^'..b64..'=]','')
  return (data:gsub('.',function(x)
    if x=='=' then return '' end
    local r,f='',(b64:find(x,1,true)-1)
    for i=6,1,-1 do r=r..(f%2^i-f%2^(i-1)>0 and '1' or '0') end
    return r
  end):gsub('%d%d%d?%d?%d?%d?%d?%d?',function(x)
    if #x~=8 then return '' end
    local c=0
    for i=1,8 do c=c+(x:sub(i,i)=='1' and 2^(8-i) or 0) end
    return string.char(c)
  end))
end

local function try_decode_file(path, raw)
  local ok_ls, LS = pcall(_req, "utils.LoaderStruct")
  if ok_ls and type(LS)=="table" then
    for _, fn in pairs(LS) do
      if type(fn)=="function" then
        local ok, res = pcall(fn, LS, path)
        if ok and type(res)=="table" then return function() return res end end
        local ok2, res2 = pcall(fn, path)
        if ok2 and type(res2)=="table" then return function() return res2 end end
      end
    end
  end
  local dec = b64dec(raw)
  local ok_z, zlib = pcall(_req, "zlib")
  if ok_z and zlib and zlib.inflate then
    for _, wb in ipairs({15+32, 15, -15}) do
      local ok, res = pcall(function() return zlib.inflate(wb)(dec) end)
      if ok and type(res)=="string" and #res>0 then
        local f = loadstring(res, "@"..path)
        if f then return f end
      end
    end
  end
  local f = loadstring(dec, "@"..path)
  if f then return f end
end

table.insert(package.loaders,2,function(mod)
  local rel=mod:gsub('%.','/')..'.lua'
  for _,prefix in ipairs({'src/','res/en/','res/'}) do
    local path=prefix..rel
    local f=io.open(path,'rb')
    if f then
      local raw=f:read('*a'); f:close()
      if raw and #raw>16 and raw:sub(1,3)~='\x1bLJ' and raw:match('^[A-Za-z0-9+/=\r\n]+$') then
        local loader = try_decode_file(path, raw)
        if loader then return loader end
      end
      break
    end
  end
end)

function string.split(s,d)
  s,d=tostring(s),tostring(d) if d=="" then return false end
  local p,a=0,{}
  for st,sp in function() return string.find(s,d,p,true) end do a[#a+1]=s:sub(p,st-1);p=sp+1 end
  a[#a+1]=s:sub(p);return a
end
function string.ltrim(s) return (s:gsub("^[ \t\n\r]+","")) end
function string.rtrim(s) return (s:gsub("[ \t\n\r]+$","")) end
function string.trim(s) return s:rtrim():ltrim() end
function splitString(s,d) return string.split(s,d) end

cc,ccui,ccs,sp=cc or {},ccui or {},ccs or {},sp or {}
Application,UserDefault,SimpleAudioEngine=cc.Application,cc.UserDefault,cc.SimpleAudioEngine
NotificationCenter,FileUtils,Director=cc.NotificationCenter,cc.FileUtils,cc.Director
LUACLEAR=setmetatable({},{__call=function(_,...) return ... end,__index=function() return function(_,...) return ... end end})
package.preload["LUACLEAR"]=function() return LUACLEAR end
SDKUtil=setmetatable({callOCInterface=function() return "0" end,getSouceKeyData=function() return "0" end,getMetaDataByKey=function() return "0" end,getUniquePsuedoID=function() return "offline-device" end,getGoogleAAID=function() return "offline-device" end},{__index=function() return function() return "0" end end})
package.preload["SDKUtil"]=function() return SDKUtil end
LuaObjcBridge=LuaObjcBridge or cc.LuaObjcBridge or {callStaticMethod=function(c,m,a)
  local s=tostring(m)
  if s:find("Version") or s:find("version") then return true,"1.0.2" end
  if s:find("Info") or s:find("Json") or s:find("Config") then return true,'{"code":0,"channel":"0","version":"1.0.2"}' end
  return true,"0"
end}
cc.LuaObjcBridge=LuaObjcBridge
LuaJavaBridge=LuaJavaBridge or cc.LuaJavaBridge or LuaObjcBridge
cc.LuaJavaBridge=LuaJavaBridge

cc.Native=cc.Native or {showAlert=showAlert,createAlert=function() end,addAlertButton=function() end,removeAlert=function() end,getOpenUDID=function() return "0000000000000000" end,getDeviceName=function() return "iPhone" end,vibrate=function() end}
cc.Network=cc.Network or {isLocalWiFiAvailable=function() return true end,isInternetConnectionAvailable=function() return true end,getInternetConnectionStatus=function() return 1 end}

local cr={md5=function() return "00000000000000000000000000000000" end,encodeBase64=function(s) return tostring(s or "") end,decodeBase64=function(s) return tostring(s or "") end,encryptXXTEA=function(p) return tostring(p or "") end,decryptXXTEA=function(c) return tostring(c or "") end,encryptAES256=function(p) return tostring(p or "") end,decryptAES256=function(c) return tostring(c or "") end}
crypto=cr; package.preload["Crypto"]=function() return cr end

if not cc.AssetsManagerEx then
  local AM={} AM.__index=AM
  function AM:create(m,s) return setmetatable({_m=m,_s=s},AM) end
  function AM:retain() end function AM:release() end function AM:update() end function AM:checkUpdate() end function AM:getState() return 0 end
  function AM:getLocalManifest() return {isLoaded=function() return true end,getVersion=function() return "1.0.2" end,getPackageUrl=function() return "http://127.0.0" end,getManifestFileUrl=function() return "http://127.0.0" end,getVersionFileUrl=function() return "http://127.0.0" end,getSearchPaths=function() return {} end} end
  function AM:getRemoteManifest() return self:getLocalManifest() end
  cc.AssetsManagerEx=AM
end
AssetsManagerEx=cc.AssetsManagerEx

if not cc.EventListenerAssetsManagerEx then
  local EL={} EL.__index=EL
  function EL:create(am,cb)
    local sc=cc.Director:getInstance():getScheduler()
    local id; id=sc:scheduleScriptFunc(function()
      sc:unscheduleScriptEntry(id)
      if cb then cb({getEventCode=function() return 4 end,getAssetId=function() return "" end,getMessage=function() return "" end,getPercent=function() return 100 end,getPercentByFile=function() return 100 end}) end
    end,0.05,false)
    return setmetatable({},EL)
  end
  cc.EventListenerAssetsManagerEx=EL
end
EventListenerAssetsManagerEx=cc.EventListenerAssetsManagerEx
cc.EventAssetsManagerEx=cc.EventAssetsManagerEx or {EventCode={ERROR_NO_LOCAL_MANIFEST=0,ERROR_DOWNLOAD_MANIFEST=1,ERROR_PARSE_MANIFEST=2,NEW_VERSION_FOUND=3,ALREADY_UP_TO_DATE=4,UPDATE_PROGRESSION=5,ASSET_UPDATED=6,ERROR_UPDATING=7,UPDATE_FINISHED=8,UPDATE_FAILED=9,ERROR_DECOMPRESS=10}}

function __G__TRACKBACK__(m)
  local t=tostring(m).."\n"..debug.traceback("",2)
  log("ERR: "..tostring(m)) if showNativeAlert then showNativeAlert(t) end return m
end
local shown,op=false,print
print=function(...)
  local t={} for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
  local m=table.concat(t," ")
  if m:find("LUA ERROR") or m:find("OFFLINE") then log(m:sub(1,80)) end
  if not shown and m:find("LUA ERROR") and showNativeAlert then shown=true;showNativeAlert(m) end
  op(...)
end

local function jcall(c,mth,args,sig)
  local m=tostring(mth)
  if type(args)=="table" then for _,v in ipairs(args) do if type(v)=="function" then v('{"code":0,"channel":"0","version":"1.0.2"}') end end end
  if m:find("AndroidInfo") or m:find("DeviceInfo") then return true,"000000000000000,0000000000000000,02:00:00:00:00:00,iPhone,15.0,1.0.2,1,0,0,0" end
  if m:find("Version") or m:find("version") then return true,"1.0.2" end
  if m:find("Json") or m:find("Info") or m:find("Config") then return true,'{"code":0,"channel":"0","version":"1.0.2"}' end
  if sig and sig:sub(-1)=="Z" then return true,true end
  if sig and sig:sub(-1)=="I" then return true,1 end
  return true,"0"
end
luaj={callStaticMethod=jcall} luaoc=luaj
package.preload["luaj"]=function() return luaj end
package.preload["luaoc"]=function() return luaj end

package.preload["lfs"]=function()
  return {mkdir=function(p) cc.FileUtils:getInstance():createDirectory(p) return true end,
    attributes=function(p) local f=cc.FileUtils:getInstance() return f:isDirectoryExist(p) and {mode="directory"} or (f:isFileExist(p) and {mode="file",size=1} or nil) end,
    dir=function() return function() return nil end end,currentdir=function() return cc.FileUtils:getInstance():getWritablePath() end}
end

local jm={}
local function esc(s) return (tostring(s):gsub('\\','\\\\'):gsub('"','\\"'):gsub('\n','\\n'):gsub('\r','\\r'):gsub('\t','\\t')) end
function jm.encode(o)
  local k=type(o)
  if k=="table" then
    local arr,n=true,0
    for x in pairs(o) do if type(x)~="number" or x<1 or math.floor(x)~=x then arr=false break end if x>n then n=x end end
    local s={}
    if arr and (n>0 or next(o)==nil) then for i=1,n do s[i]=jm.encode(o[i]) end return "["..table.concat(s,",").."]"
    else for x,v in pairs(o) do s[#s+1]='"'..esc(x)..'":'..jm.encode(v) end return "{"..table.concat(s,",").."}" end
  elseif k=="string" then return '"'..esc(o)..'"'
  elseif k=="number" or k=="boolean" then return tostring(o) else return "null" end
end
function jm.decode(s,p)
  if type(s)~="string" or s=="" then return nil end
  p=(p or 1)+#s:match("^%s*",p) local c=s:sub(p,p)
  if c=="{" then
    local o,k={} p=p+1
    while true do p=p+#s:match("^%s*",p) if s:sub(p,p)=="}" then return o,p+1 end k,p=jm.decode(s,p) p=p+#s:match("^%s*:%s*",p) o[k],p=jm.decode(s,p) p=p+#s:match("^%s*,?%s*",p) end
  elseif c=="[" then
    local a,v={} p=p+1
    while true do p=p+#s:match("^%s*",p) if s:sub(p,p)=="]" then return a,p+1 end v,p=jm.decode(s,p) a[#a+1]=v p=p+#s:match("^%s*,?%s*",p) end
  elseif c=='"' then
    local b,i={},p+1
    while i<=#s do local ch=s:sub(i,i) if ch=='"' then return table.concat(b),i+1 end if ch=='\\' then local nx=s:sub(i+1,i+1) b[#b+1]=({n="\n",r="\r",t="\t"})[nx] or nx i=i+2 else b[#b+1]=ch i=i+1 end end
  elseif c=="-" or c:match("%d") then local ns=s:match("^-?%d+%.?%d*[eE]?[+-]?%d*",p) return tonumber(ns),p+#ns
  elseif s:sub(p,p+3)=="true" then return true,p+4 elseif s:sub(p,p+4)=="false" then return false,p+5 elseif s:sub(p,p+3)=="null" then return nil,p+4 end
end
cjson,json=jm,jm; package.preload["cjson"]=function() return jm end

device={platform="ios",model="iPhone",language="pt",writablePath=cc.FileUtils:getInstance():getWritablePath(),cachePath=cc.FileUtils:getInstance():getWritablePath(),directorySeparator="/",pathSeparator=":",getOpenUDID=function() return "0000000000000000" end}
network={isLocalWiFiAvailable=function() return true end,isInternetConnectionAvailable=function() return true end,getInternetConnectionStatus=function() return 1 end}

local act,H={},{} H.__index=H
function H:createWithUrl(c,u,m) local r=setmetatable({_cb=c,_url=u,_m=m or"GET",_h={},_pv={},_st=0,_sc=0,_res=""},H);r._x=cc.XMLHttpRequest:new();r._x.responseType=cc.XMLHTTPREQUEST_RESPONSE_STRING;act[r]=true;return r end
function H:addRequestHeader(h) table.insert(self._h,h) end
function H:addPOSTValue(k,v) table.insert(self._pv,tostring(k).."="..tostring(v)) end
function H:setPOSTData(d) self._pd=d end
function H:setTimeout(t) if self._x then self._x.timeout=t end end
function H:start()
  local x=self._x;x:open(self._m,self._url)
  for _,h in ipairs(self._h) do local k,v=h:match("^([^:]+):%s*(.+)$") if k and v then x:setRequestHeader(k,v) end end
  x:registerScriptHandler(function() act[self]=nil;self._sc=x.status or 0;self._res=x.response or "";self._st=(self._sc>=200 and self._sc<400) and 3 or 5;if self._cb then self._cb({name=(self._st==3)and"completed"or"failed",request=self}) end end)
  local b=self._pd or (#self._pv>0 and table.concat(self._pv,"&") or nil) if b then x:send(b) else x:send() end
end
function H:getState() return self._st end function H:getResponseStatusCode() return self._sc end function H:getResponseString() return self._res end function H:getResponseData() return self._res end function H:getErrorCode() return self._sc==0 and -1 or 0 end function H:getErrorMessage() return "" end
cc.HTTPRequest=H; network.createHTTPRequest=function(c,u,m) return H:createWithUrl(c,u,m) end; cc.network=network
