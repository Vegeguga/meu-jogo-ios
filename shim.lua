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

local old_setmetatable = setmetatable
setmetatable = function(t, mt)
  if t == _G and type(mt) == "table" and type(mt.__index) == "function" then
    local orig_idx = mt.__index
    mt.__index = function(tbl, k)
      if k == "BACKPACK_ID" or k == "CHANNEL_ID" or k == "PACK_VER" then return "0" end
      local ok, res = pcall(orig_idx, tbl, k)
      if ok and res ~= nil then return res end
      return nil
    end
  end
  return old_setmetatable(t, mt)
end

cc=cc or {}
Application=cc.Application
UserDefault=cc.UserDefault
SimpleAudioEngine=cc.SimpleAudioEngine
NotificationCenter=cc.NotificationCenter
FileUtils=cc.FileUtils
Director=cc.Director
LUACLEAR=old_setmetatable({},{__index=function() return function() return "" end end})
package.preload["LUACLEAR"]=function() return LUACLEAR end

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
  if m:find("MetaData") or m:find("SouceKey") then return true,"0" end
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

local json_mod = {}
local function escape_str(s)
  local in_char  = {'\\', '"', '/', '\b', '\f', '\n', '\r', '\t'}
  local out_char = {'\\', '"', '/',  'b',  'f',  'n',  'r',  't'}
  for i, c in ipairs(in_char) do s = s:gsub(c, '\\' .. out_char[i]) end
  return s
end
local function skip_delim(str, pos, delim)
  pos = pos + #str:match('^%s*', pos)
  if str:sub(pos, pos) ~= delim then return pos, false end
  return pos + 1, true
end
local function parse_str_val(str, pos, val)
  val = val or ''
  if pos > #str then return val, pos end
  local c = str:sub(pos, pos)
  if c == '"'  then return val, pos + 1 end
  if c ~= '\\' then return parse_str_val(str, pos + 1, val .. c) end
  local esc_map = {b = '\b', f = '\f', n = '\n', r = '\r', t = '\t'}
  local nextc = str:sub(pos + 1, pos + 1)
  return parse_str_val(str, pos + 2, val .. (esc_map[nextc] or nextc))
end
local function parse_num_val(str, pos)
  local num_str = str:match('^-?%d+%.?%d*[eE]?[+-]?%d*', pos)
  local val = tonumber(num_str)
  return val, pos + #num_str
end
function json_mod.encode(obj)
  local kind = type(obj)
  if kind == 'table' then
    local is_arr = true
    local max = 0
    for k, _ in pairs(obj) do
      if type(k) ~= 'number' or k < 1 or math.floor(k) ~= k then is_arr = false break end
      if k > max then max = k end
    end
    local s = {}
    if is_arr and max > 0 then
      for i = 1, max do s[#s + 1] = json_mod.encode(obj[i]) end
      return '[' .. table.concat(s, ',') .. ']'
    elseif is_arr and next(obj) == nil then
      return '[]'
    else
      for k, v in pairs(obj) do
        s[#s + 1] = '"' .. escape_str(tostring(k)) .. '":' .. json_mod.encode(v)
      end
      return '{' .. table.concat(s, ',') .. '}'
    end
  elseif kind == 'string' then return '"' .. escape_str(obj) .. '"'
  elseif kind == 'number' then return tostring(obj)
  elseif kind == 'boolean' then return tostring(obj)
  elseif kind == 'nil' then return 'null'
  else return 'null' end
end
function json_mod.decode(str, pos, end_delim)
  if type(str) ~= 'string' or str == '' then return nil end
  pos = pos or 1
  pos = pos + #str:match('^%s*', pos)
  local first = str:sub(pos, pos)
  if first == '{' then
    local obj, key = {}, true
    pos = pos + 1
    while true do
      key, pos = json_mod.decode(str, pos, '}')
      if key == nil then return obj, pos end
      pos = skip_delim(str, pos, ':')
      obj[key], pos = json_mod.decode(str, pos)
      pos = skip_delim(str, pos, ',')
    end
  elseif first == '[' then
    local arr, val = {}, true
    pos = pos + 1
    while true do
      val, pos = json_mod.decode(str, pos, ']')
      if val == nil then return arr, pos end
      arr[#arr + 1] = val
      pos = skip_delim(str, pos, ',')
    end
  elseif first == '"' then return parse_str_val(str, pos + 1)
  elseif first == '-' or first:match('%d') then return parse_num_val(str, pos)
  elseif first == end_delim then return nil, pos + 1
  else
    local literals = {['true'] = true, ['false'] = false, ['null'] = json_mod.null}
    for lit_str, lit_val in pairs(literals) do
      local lit_end = pos + #lit_str - 1
      if str:sub(pos, lit_end) == lit_str then return lit_val, lit_end + 1 end
    end
    return nil, pos
  end
end
cjson=json_mod
json=json_mod
package.preload["cjson"]=function() return json_mod end

device={platform="ios",model="iPhone",language="pt",writablePath=cc.FileUtils:getInstance():getWritablePath(),cachePath=cc.FileUtils:getInstance():getWritablePath(),directorySeparator="/",pathSeparator=":",getOpenUDID=function() return "0000000000000000" end}
network={isLocalWiFiAvailable=function() return true end,isInternetConnectionAvailable=function() return true end,getInternetConnectionStatus=function() return 1 end}

local active_reqs={}
local H={} H.__index=H
function H:createWithUrl(c,u,m)
  local r=old_setmetatable({_cb=c,_url=u,_m=m or "GET",_h={},_pv={},_st=0,_sc=0,_res=""},H)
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
