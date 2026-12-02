-- Local-source factory. No aircraft function bodies are distributed here.
local source_factory, recipe, public_source
local floor, MOD = math.floor, 4294967296
local and4 = {}
for a = 0, 15 do
 and4[a] = {}
 for b = 0, 15 do
  local x, y, value, weight = a, b, 0, 1
  for _ = 1, 4 do
   if x % 2 == 1 and y % 2 == 1 then value = value + weight end
   x, y, weight = floor(x / 2), floor(y / 2), weight * 2
  end
  and4[a][b] = value
 end
end
local function band(a, b)
 local value, weight = 0, 1
 for _ = 1, 8 do
  value = value + and4[a % 16][b % 16] * weight
  a, b, weight = floor(a / 16), floor(b / 16), weight * 16
 end
 return value
end
local function bxor(a, b) return a + b - 2 * band(a, b) end
local function ror(a, n) return floor(a / 2^n) + (a % 2^n) * 2^(32-n) end
-- LuaJIT exposes bit operations; ordinary Lua 5.1 uses the tested fallback.
local available, bits = pcall(function() return require('bit') end)
if available and type(bits)=='table' and bits.band and bits.bxor and bits.ror then
 band = function(a,b) return bits.band(a,b)%MOD end
 bxor = function(a,b) return bits.bxor(a,b)%MOD end
 ror = function(a,n) return bits.ror(a,n)%MOD end
end
local K = {
 0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
 0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
 0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
 0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
 0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
 0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
 0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
 0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
local function be32(x)
 return string.char(floor(x/16777216)%256, floor(x/65536)%256, floor(x/256)%256, x%256)
end
function D.source_sha256(text)
 local length = #text
 text = text .. string.char(128) .. string.rep(string.char(0), (55-length)%64)
  .. be32(floor(length/536870912)) .. be32((length*8)%MOD)
 local h = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}
 for offset = 1, #text, 64 do
  local w = {}
  for i = 0, 15 do
   local a,b,c,d = string.byte(text, offset+i*4, offset+i*4+3)
   w[i] = ((a*256+b)*256+c)*256+d
  end
  for i = 16, 63 do
   local x,y = w[i-15],w[i-2]
   local s0 = bxor(bxor(ror(x,7),ror(x,18)),floor(x/8))
   local s1 = bxor(bxor(ror(y,17),ror(y,19)),floor(y/1024))
   w[i] = (w[i-16]+s0+w[i-7]+s1)%MOD
  end
  local a,b,c,d,e,f,g,hh = unpack(h)
  for i = 0, 63 do
   local s1 = bxor(bxor(ror(e,6),ror(e,11)),ror(e,25))
   local ch = band(e,f) + band(MOD-1-e,g)
   local t1 = (hh+s1+ch+K[i+1]+w[i])%MOD
   local s0 = bxor(bxor(ror(a,2),ror(a,13)),ror(a,22))
   local maj = bxor(band(a,b),band(c,bxor(a,b)))
   local t2 = (s0+maj)%MOD
   hh,g,f,e,d,c,b,a = g,f,e,(d+t1)%MOD,c,b,a,(t1+t2)%MOD
  end
  local v = {a,b,c,d,e,f,g,hh}
  for i = 1, 8 do h[i] = (h[i]+v[i])%MOD end
 end
 local result = {}
 for i = 1, 8 do result[i] = string.format('%08x',h[i]) end
 return table.concat(result)
end
local function fail(message) error('CPDLC local source: '..message, 0) end
local function functions(text)
 local wanted={}
 for _,spec in ipairs(recipe.functions) do wanted[spec.source.functionName]=true end
 for _,key in ipairs(recipe.keys) do for _,branch in ipairs(key.branches) do wanted[branch.source.functionName]=true end end
 for name in pairs(recipe.dependencies or {}) do wanted[name]=true end
 wanted[recipe.selection.functionName]=true
 wanted.B738_fmc_disp_capt=true
 local lines, ending = {}, nil
 text = text:gsub('\r\n','\n'):gsub('\r','\n')
 for line in (text..'\n'):gmatch('(.-)\n') do
  local trimmed = line:match('^%s*(.-)%s*$')
  if ending then
   if trimmed == ending then ending = nil
   elseif recipe.markers[trimmed] then fail('nested patch block') end
  elseif recipe.markers[trimmed] then ending = recipe.markers[trimmed]
  elseif trimmed:match('^%-%- BEGIN CPDLC PATCH') or trimmed:match('^%-%- END CPDLC PATCH') then
   fail('unknown or unmatched patch block')
  else lines[#lines+1] = line end
 end
 if ending then fail('unterminated patch block') end
 local result, current
 result = {}
 for _, line in ipairs(lines) do
  local name,arguments = line:match('^function ([%w_]+)%(([^\r\n]*)%)%s*$')
  if name then
   if current then fail('unterminated function '..current.name) end
   if wanted[name] then
    if result[name] then fail('duplicate function '..name) end
    current = {name=name, arguments=arguments, body={}}
   end
  elseif current and line == 'end' then
   result[current.name], current = current, nil
  elseif current then current.body[#current.body+1] = line end
 end
 return result
end
local function branches(body, depth)
 local indent=string.rep('\t',depth or 2)
 local result = {}
 for i, line in ipairs(body) do
  local condition = line:match('^'..indent..'if (.-) then%s*$') or line:match('^'..indent..'elseif (.-) then%s*$')
   or line:match('^'..indent..'if (.-) then%s*%-%-.*$') or line:match('^'..indent..'elseif (.-) then%s*%-%-.*$')
  local page = condition and condition:match('^(page_[%w_]+)')
  if page and (page:match('^page_atc') or page:match('^page_dl_') or page=='page_fmc_comm') then
   local section, stopped = {}, false
   for j=i+1,#body do
    local item = body[j]
    if item:match('^'..indent..'elseif[%s]') or item:match('^'..indent..'else%s*$')
      or item:match('^'..indent..'end%s*$') or item:match('^'..indent..'end%s*%-%-') then stopped=true break end
    if item:match('%S') and item:sub(1,#indent)~=indent then fail('branch indentation '..page) end
    section[#section+1]=item
   end
   if not stopped or #section==0 then fail('missing branch boundary '..page) end
   result[page]=result[page] or {}
   result[page][#result[page]+1]={body=section,condition=condition}
  end
 end
 return result
end
local function extract(spec, found, branch_cache, dependencies)
 local fn = found[spec.functionName]
 if not fn then fail('missing function '..spec.functionName) end
 if fn.arguments~=(spec.arguments or '') then fail('changed arguments '..spec.functionName) end
 local body=fn.body
 if spec.kind=='branch' then
  branch_cache[spec.functionName]=branch_cache[spec.functionName] or branches(body)
  local choices=branch_cache[spec.functionName][spec.page]
  local selected=choices and choices[spec.occurrence]
  if not selected or #choices~=spec.occurrences or selected.condition~=spec.condition then
   fail('changed branch contract '..spec.functionName..'/'..spec.page)
  end
  body=selected.body
 elseif spec.kind=='selection' then
  local part, boundaries={},0
  for _,line in ipairs(body) do
   if line=='\tif dlnk_selected2 ~= 0 then' then boundaries=boundaries+1 break end
   part[#part+1]=line
  end
  if boundaries~=1 then fail('missing FO selection boundary') end
  while #part>0 and not part[#part]:match('%S') do part[#part]=nil end
  body=part
 end
 local hash=D.source_sha256(table.concat(body,'\n'))
 local selected=spec
 if #body~=spec.count or hash~=spec.sha256 then
  selected=nil
  for _,alternative in ipairs(spec.alternatives or {}) do
   if #body==alternative.count and hash==alternative.sha256 then selected=alternative break end
  end
  if not selected then fail('changed source '..spec.functionName..(spec.page and '/'..spec.page or '')) end
 end
 for _,name in ipairs(selected.requires or {}) do dependencies[name]=true end
 local result={}
 for _,piece in ipairs(selected.pieces) do
  if piece.literal then for _,line in ipairs(piece.literal) do result[#result+1]=line end
  else
   if piece.start<1 or piece.count<0 or piece.start+piece.count-1>#body then fail('invalid slice') end
   for i=piece.start,piece.start+piece.count-1 do result[#result+1]=body[i] end
  end
 end
 return result
end
function D.configure_native(value, own_source) recipe,public_source=value,own_source end
function D.prepare_native()
 if source_factory then return true end
 local path=file_path2
 if type(path)~='string' or path=='' or path:find('\0',1,true) then fail('aircraft path is unavailable') end
 if path:sub(-1)~='/' and path:sub(-1)~='\\' then path=path..'/' end
 local handle,problem=io.open(path..'plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua','rb')
 if not handle then fail('cannot read installed FMS: '..tostring(problem)) end
 local ok,text=pcall(function() return handle:read(16*1024*1024+1) end)
 handle:close()
 if not ok or not text or #text>16*1024*1024 then fail('cannot read bounded FMS source') end
 local found, branch_cache, dependencies=functions(text),{},{}
 local dispatch=branches(assert(found.B738_fmc_disp_capt,'missing display dispatcher').body,1)
 local expected={}
 for _,branch in ipairs(recipe.dispatch) do
  local page=branch.condition:match('^(page_[%w_]+)')
  expected[page]=true
  local actual=dispatch[page]
  local code={}
  if actual and #actual==1 then
   for _,line in ipairs(actual[1].body) do
    if line:match('%S') and not line:match('^%s*%-%-') then code[#code+1]=line:match('^%s*(.-)%s*$') end
   end
  end
  if not actual or #actual~=1 or actual[1].condition~=branch.condition or #code~=1 or code[1]~=branch.call then
   fail('changed display dispatcher '..tostring(page))
  end
 end
 for page in pairs(dispatch) do if not expected[page] then fail('extra display page '..page) end end
 local output={'return function(env)','local F={}',public_source}
 local function emit(name,arguments,body)
  output[#output+1]='function F.'..name..'('..arguments..')'
  for _,line in ipairs(body) do output[#output+1]=line~='' and ' '..line or '' end
  output[#output+1]='end'
 end
 for _,spec in ipairs(recipe.functions) do emit(spec.name,spec.arguments,extract(spec.source,found,branch_cache,dependencies)) end
 for _,key in ipairs(recipe.keys) do
  local body={}
  for _,branch in ipairs(key.branches) do
   local condition=branch.condition:gsub(' %-%-.*$','')
   body[#body+1]='\tif '..condition..' then'
   for _,line in ipairs(extract(branch.source,found,branch_cache,dependencies)) do
    body[#body+1]=line:sub(1,1)=='\t' and line:sub(2) or line
   end
   body[#body+1]='\t\treturn true'; body[#body+1]='\tend'
  end
  body[#body+1]='\treturn false'
  emit('key_'..key.name,'',body)
 end
 emit('selection','',extract(recipe.selection,found,branch_cache,dependencies))
 for name in pairs(dependencies) do
  local spec=assert(recipe.dependencies[name],'missing native dependency recipe')
  emit(name,spec.arguments,extract(spec.source,found,branch_cache,dependencies))
 end
 local body={}
 for i,branch in ipairs(recipe.dispatch) do
  body[#body+1]='\t'..(i==1 and 'if' or 'elseif')..' '..branch.condition..' then'
  body[#body+1]='\t\t'..branch.call
 end
 body[#body+1]='\telse';body[#body+1]='\t\treturn false';body[#body+1]='\tend';body[#body+1]='\treturn true'
 emit('render','',body)
 output[#output+1]='for _,fn in pairs(F) do setfenv(fn,env) end'
 output[#output+1]='return F end'
 local chunk,problem=loadstring(table.concat(output,'\n'),'@cpdlc-local-native')
 if not chunk then fail('cannot compile native factory: '..tostring(problem)) end
 source_factory=chunk()
 return true
end
function D.native(env)
 assert(type(env)=='table','dual CDU native UI requires a proxy environment')
 D.prepare_native()
 return source_factory(env)
end
