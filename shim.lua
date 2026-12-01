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

local bit=require("bit")
local band,bxor,lshift,rshift=bit.band,bit.bxor,bit.lshift,bit.rshift
local b64c='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local b64m={} for i=1,64 do b64m[b64c:byte(i)]=i-1 end

local function real_b64dec(data)
  if type(data)~="string" then return "" end
  local out,acc,bits={},0,0
  for i=1,#data do
    local v=b64m[data:byte(i)]
    if v then
      acc=acc*64+v; bits=bits+6
      if bits>=8 then bits=bits-8; out[#out+1]=string.char(band(rshift(acc,bits),255)) end
    end
  end
  return table.concat(out)
end

local function real_b64enc(data)
  if type(data)~="string" then return "" end
  local out={}
  for i=1,#data,3 do
    local a,b,c=data:byte(i),data:byte(i+1),data:byte(i+2)
    local n=(a or 0)*65536+(b or 0)*256+(c or 0)
    out[#out+1]=b64c:sub(band(rshift(n,18),63)+1,band(rshift(n,18),63)+1)
    out[#out+1]=b64c:sub(band(rshift(n,12),63)+1,band(rshift(n,12),63)+1)
    out[#out+1]=b and b64c:sub(band(rshift(n,6),63)+1,band(rshift(n,6),63)+1) or "="
    out[#out+1]=c and b64c:sub(band(n,63)+1,band(n,63)+1) or "="
  end
  return table.concat(out)
end

local function str2longs(s,w)
  local n=math.ceil(#s/4)
  local v={}
  for i=1,n do
    local o=(i-1)*4
    v[i]=(s:byte(o+1) or 0)+lshift(s:byte(o+2) or 0,8)+lshift(s:byte(o+3) or 0,16)+lshift(s:byte(o+4) or 0,24)
  end
  if w then v[n+1]=#s end
  return v
end

local function longs2str(v,w)
  local n=#v
  local m=(n-1)*4
  if w then
    local l=v[n]
    if l<m-3 or l>m then return "" end
    m=l; n=n-1
  end
  local out={}
  for i=1,n do
    local x=v[i]
    out[i]=string.char(band(x,255),band(rshift(x,8),255),band(rshift(x,16),255),band(rshift(x,24),255))
  end
  local s=table.concat(out)
  return w and s:sub(1,m) or s
end

local function real_xxtea_dec(data,key)
  if type(data)~="string" or #data==0 then return "" end
  key=tostring(key or "")
  if #key<16 then key=key..string.rep("\0",16-#key) end
  local v=str2longs(data,false)
  local k=str2longs(key:sub(1,16),false)
  local n=#v
  if n<2 then return data end
  local z,y,delta=v[n],v[1],0x9E3779B9
  local q=math.floor(6+52/n)
  local sum=band(q*delta,0xFFFFFFFF)
  while sum~=0 do
    local e=band(rshift(sum,2),3)
    for p=n,2,-1 do
      z=v[p-1]
      local mx=bxor(bxor(rshift(z,5),lshift(y,2))+bxor(rshift(y,3),lshift(z,4)),bxor(sum,y)+bxor(k[bxor(band(p-1,3),e)+1],z))
      y=band(v[p]-mx,0xFFFFFFFF); v[p]=y
    end
    z=v[n]
    local mx=bxor(bxor(rshift(z,5),lshift(y,2))+bxor(rshift(y,3),lshift(z,4)),bxor(sum,y)+bxor(k[bxor(0,e)+1],z))
    y=band(v[1]-mx,0xFFFFFFFF); v[1]=y
    sum=band(sum-delta,0xFFFFFFFF)
  end
  return longs2str(v,true)
end

local function real_xxtea_enc(data,key)
  if type(data)~="string" or #data==0 then return "" end
  key=tostring(key or "")
  if #key<16 then key=key..string.rep("\0",16-#key) end
  local v=str2longs(data,true)
  local k=str2longs(key:sub(1,16),false)
  local n=#v
  local z,y,delta,sum=v[n],v[1],0x9E3779B9,0
  local q=math.floor(6+52/n)
  while q>0 do
    q=q-1; sum=band(sum+delta,0xFFFFFFFF)
    local e=band(rshift(sum,2),3)
    for p=1,n-1 do
      y=v[p+1]
      local mx=bxor(bxor(rshift(z,5),lshift(y,2))+bxor(rshift(y,3),lshift(z,4)),bxor(sum,y)+bxor(k[bxor(band(p-1,3),e)+1],z))
      z=band(v[p]+mx,0xFFFFFFFF); v[p]=z
    end
    y=v[1]
    local mx=bxor(bxor(rshift(z,5),lshift(y,2))+bxor(rshift(y,3),lshift(z,4)),bxor(sum,y)+bxor(k[bxor(band(n-1,3),e)+1],z))
    z=band(v[n]+mx,0xFFFFFFFF); v[n]=z
  end
  return longs2str(v,false)
end

_G._REAL_CR={md5=function() return "00000000000000000000000000000000" end,encodeBase64=real_b64enc,decodeBase64=real_b64dec,encryptXXTEA=real_xxtea_enc,decryptXXTEA=real_xxtea_dec,encryptAES256=function(p) return tostring(p or "") end,decryptAES256=function(c) return tostring(c or "") end}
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

local cr=_G._REAL_CR
crypto=cr; cc.Crypto=cr; Crypto=cr; package.preload["Crypto"]=function() return cr end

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

