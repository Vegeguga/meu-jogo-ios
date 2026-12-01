BACKPACK_ID="0"
CHANNEL_ID="0"
function requestGuideLog() end
function requestLog() end
cc=cc or {}
Application=cc.Application
LUACLEAR=setmetatable({},{__index=function() return function() return "" end end})
package.preload["LUACLEAR"]=function() return LUACLEAR end
setmetatable(_G,{__index=function(_,k) if k=="BACKPACK_ID" or k=="CHANNEL_ID" then return "0" end end})

function __G__TRACKBACK__(m)
  local t=tostring(m).."\n"..debug.traceback("",2)
  if showNativeAlert then showNativeAlert(t) end
  return m
end

local app_logs={}
local function add_log(s)
  table.insert(app_logs, tostring(s):sub(1,80))
  if #app_logs > 8 then table.remove(app_logs, 1) end
end

local old_print=print
print=function(...)
  local t={}
  for i=1,select("#",...) do t[i]=tostring(select(i,...)) end
  add_log("P: "..table.concat(t," "))
  old_print(...)
end

local function jcall(cls,mth,args,sig)
  local m=tostring(mth)
  local astr=""
  if type(args)=="table" then
    for _,v in ipairs(args) do
      if type(v)=="function" then v('{"code":0,"channel":"0","version":"1.0.0"}')
      else astr=astr..tostring(v).." " end
    end
  end
  add_log(m..": "..astr)
  if m:find("Version") or m:find("version") then return true,"1.0.0" end
  if m:find("Json") or m:find("Info") or m:find("Config") then return true,'{"code":0,"channel":"0","version":"1.0.0"}' end
  if sig and sig:sub(-1)=="Z" then return true,true end
  if sig and sig:sub(-1)=="I" then return true,0 end
  return true,"0"
end
package.preload["luaj"]=function() return {callStaticMethod=jcall} end
package.preload["luaoc"]=package.preload["luaj"]
luaj={callStaticMethod=jcall}
luaoc=luaj

if ccexp and ccexp.VideoPlayer then
  local old_create=ccexp.VideoPlayer.create
  ccexp.VideoPlayer.create=function(...)
    local vp=old_create(...)
    if vp and vp.addEventListener then
      local old_add=vp.addEventListener
      vp.addEventListener=function(self,cb)
        old_add(self,cb)
        if cb then
          local s
          s=cc.Director:getInstance():getScheduler():scheduleScriptFunc(function()
            cc.Director:getInstance():getScheduler():unscheduleScriptEntry(s)
            pcall(cb, self, 3)
          end, 1.5, false)
        end
      end
    end
    return vp
  end
end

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
  add_log("HTTP: "..tostring(u))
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
    add_log("RESP("..tostring(self._sc).."): "..tostring(self._res))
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

local sid
sid=cc.Director:getInstance():getScheduler():scheduleScriptFunc(function()
  cc.Director:getInstance():getScheduler():unscheduleScriptEntry(sid)
  if showNativeAlert then
    showNativeAlert("Logs do Jogo:\n"..table.concat(app_logs,"\n"))
  end
end, 6, false)
