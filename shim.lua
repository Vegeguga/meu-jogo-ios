BACKPACK_ID="0"
CHANNEL_ID="0"
GAME_PACKAGE_NAME="com.playwhale.game"
PACK_VER="1"
APP_VERSION="1.0.0"
APP_BUILD_VERSION="1"
function requestGuideLog() end
function requestLog() end

function string.split(input, delimiter)
  input = tostring(input)
  delimiter = tostring(delimiter)
  if (delimiter == "") then return false end
  local pos, arr = 0, {}
  for st, sp in function() return string.find(input, delimiter, pos, true) end do
    table.insert(arr, string.sub(input, pos, st - 1))
    pos = sp + 1
  end
  table.insert(arr, string.sub(input, pos))
  return arr
end
function string.ltrim(input) return string.gsub(input, "^[ \t\n\r]+", "") end
function string.rtrim(input) return string.gsub(input, "[ \t\n\r]+$", "") end
function string.trim(input) return string.rtrim(string.ltrim(input)) end

cc=cc or {}
Application=cc.Application
UserDefault=cc.UserDefault
SimpleAudioEngine=cc.SimpleAudioEngine
NotificationCenter=cc.NotificationCenter
FileUtils=cc.FileUtils
Director=cc.Director
LUACLEAR=setmetatable({},{__index=function() return function() return "" end end})
package.preload["LUACLEAR"]=function() return LUACLEAR end
setmetatable(_G,{__index=function(_,k) if k=="BACKPACK_ID" or k=="CHANNEL_ID" then return "0" end end})

function __G__TRACKBACK__(m)
  local t=tostring(m).."\n"..debug.traceback("",2)
  if showNativeAlert then showNativeAlert(t) end
  return m
end

local shown_err=false
local old_print=print
print=function(...)
  local t={}
  for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
  local msg=table.concat(t," ")
  if not shown_err and msg:find("LUA ERROR") and showNativeAlert then
    shown_err=true
    showNativeAlert(msg)
  end
  old_print(...)
end

local function jcall(cls,mth,args,sig)
  local m=tostring(mth)
  if type(args)=="table" then
    for _,v in ipairs(args) do
      if type(v)=="function" then v('{"code":0,"channel":"0","version":"1.0.0"}') end
    end
  end
  if m:find("AndroidInfo") or m:find("DeviceInfo") then
    return true,"000000000000000,0000000000000000,02:00:00:00:00:00,iPhone,15.0,1.0.0,1,0,0,0"
  end
  if m:find("Version") or m:find("version") then return true,"1.0.0" end
  if m:find("Json") or m:find("Info") or m:find("Config") then return true,'{"code":0,"channel":"0","version":"1.0.0"}' end
  if m:find("Url") or m:find("URL") then return true,"" end
  if sig and sig:sub(-1)=="Z" then return true,true end
  if sig and sig:sub(-1)=="I" then return true,1 end
  return true,"0"
end
package.preload["luaj"]=function() return {callStaticMethod=jcall} end
package.preload["luaoc"]=package.preload["luaj"]
luaj={callStaticMethod=jcall}
luaoc=luaj

package.preload["lfs"]=function()
  return {
    mkdir=function(p) cc.FileUtils:getInstance():createDirectory(p) return true end,
    attributes=function(p)
      local f=cc.FileUtils:getInstance()
      return f:isDirectoryExist(p) and {mode="directory"} or (f:isFileExist(p) and {mode="file",size=1} or nil)
    end,
    dir=function() return function() return nil end end,
    currentdir=function() return cc.FileUtils:getInstance():getWritablePath() end
  }
end

local function enc(v)
  local t=type(v)
  if v==nil then return "null"
  elseif t=="boolean" or t=="number" then return tostring(v)
  elseif t=="string" then return string.format("%q",v)
  elseif t=="table" then
    local a,n=true,0
    for k in pairs(v) do n=n+1 if type(k)~="number" then a=false break end end
    local o={}
    if a then for i=1,n do o[i]=enc(v[i]) end return "["..table.concat(o,",").."]"
    else for k,val in pairs(v) do table.insert(o,string.format("%q",tostring(k))..":"..enc(val)) end return "{"..table.concat(o,",").."}" end
  end
  return "null"
end

local function dec(s)
  if type(s)~="string" or s=="" then return {} end
  local fn=loadstring("return "..s:gsub('"(.-)"%s*:','["%1"]='):gsub("%[","{"):gsub("%]","}"):gsub(":null",":nil"))
  if fn then local ok,r=pcall(fn) if ok then return r end end
  return {}
end

cjson={encode=enc,decode=dec}
json=cjson
package.preload["cjson"]=function() return cjson end

device={platform="ios",model="iPhone",language="pt",writablePath=cc.FileUtils:getInstance():getWritablePath(),cachePath=cc.FileUtils:getInstance():getWritablePath(),directorySeparator="/",pathSeparator=":",getOpenUDID=function() return "0000000000000000" end}
network={isLocalWiFiAvailable=function() return true end,isInternetConnectionAvailable=function() return true end,getInternetConnectionStatus=function() return 1 end}

local active_reqs={}
local H={} H.__index=H
function H:createWithUrl(c,u,m)
  local r=setmetatable({_cb=c,_url=u,_m=m or "GET",_h={},_pv={},_st=0,_sc=0,_res=""},H)
  r._xhr=cc.XMLHttpRequest:new()
  r._xhr.responseType=cc.XMLHTTPREQUEST_RESPONSE_STRING
  active_reqs[r]=true
  return r
end
function H:addRequestHeader(h) table.insert(self._h,h) end
function H:addPOSTValue(k,v) table.insert(self._pv,tostring(k).."="..tostring(v)) end
function H:setPOSTData(d) self._pd=d end
function H:setTimeout(t) if self._xhr then self._xhr.timeout=t end end
function H:start()
  local x=self._xhr
  x:open(self._m,self._url)
  for _,h in ipairs(self._h) do
    local k,v=string.match(h,"^([^:]+):%s*(.+)$")
    if k and v then x:setRequestHeader(k,v) end
  end
  x:registerScriptHandler(function()
    active_reqs[self]=nil
    self._sc=x.status or 0
    self._res=x.response or ""
    self._st=(self._sc>=200 and self._sc<400) and 3 or 5
    if self._cb then self._cb({name=(self._st==3)and"completed"or"failed",request=self}) end
  end)
  local b=self._pd or (#self._pv>0 and table.concat(self._pv,"&") or nil)
  if b then x:send(b) else x:send() end
end
function H:getState() return self._st end
function H:getResponseStatusCode() return self._sc end
function H:getResponseString() return self._res end
function H:getResponseData() return self._res end
function H:getErrorCode() return self._sc==0 and -1 or 0 end
function H:getErrorMessage() return "" end
cc.HTTPRequest=H
network.createHTTPRequest=function(c,u,m) return H:createWithUrl(c,u,m) end
cc.network=network
