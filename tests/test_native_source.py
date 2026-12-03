"""Local-only native extraction: integrity, paths, isolation and failure boundaries."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from patchlib import apply_operation, apply_exact_text_replacements, load_json
from test_dual_cdu import _lua, ROOT, TARGET
from tests.lua_runtime import require_lua51


class LocalNativeSourceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.lua = require_lua51()
        if not os.environ.get('ZIBO_40535_ROOT'):
            raise unittest.SkipTest('Set ZIBO_40535_ROOT')
        manifest = load_json(ROOT / 'package-manifest.json')
        cls.stock = (Path(os.environ['ZIBO_40535_ROOT']) / TARGET).read_bytes()
        cls.installed = cls.stock
        for target in manifest['targets']:
            cls.installed = apply_operation(cls.installed, target['operation'], load_json(ROOT / target['payload']))
        cls.native = '\n'.join(load_json(ROOT / 'patches/B738.a_fms.lua.dual-native.json')['contentLines'])
        cls.intentional = apply_exact_text_replacements(cls.installed,
            load_json(ROOT / 'tools/native_intentional_compatibility.json'))

    def run_lua(self, code, timeout=120):
        result = subprocess.run([self.lua, '-'], input=code, text=True, capture_output=True, timeout=timeout)
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        return result.stdout

    def test_recipe_strings_round_trip_without_ownership_evidence(self):
        import sys
        sys.path.insert(0, str(ROOT / 'tools'))
        from dual_cdu_codegen import _lua as recipe_lua
        values = ['', '-- BEGIN CPDLC PATCH', '-- END INTENTIONAL FIXES',
                  'CPDLC PATCH', 'INTENTIONAL_FIXES', 'quote " and slash \\',
                  '123\\0019', 'ü航空\r\n\x00end']
        for value in values:
            encoded = recipe_lua(value)
            self.assertRegex(encoded, r'^"(?:\\[0-9]{3})*"$')
            expected = 'string.char(' + ','.join(str(byte) for byte in value.encode('utf-8')) + ')'
            self.run_lua('assert(' + encoded + '==' + expected + ')\n')

    def test_hash_vectors_and_no_native_source_in_distribution(self):
        vectors = ['', 'abc', 'a' * 56, 'abc' * 1000, 'ü\r\nlocal source']
        code = 'local D={}\n' + (ROOT / 'src/cpdlc_dual_native.lua').read_text() + '\n'
        for text in vectors:
            code += 'assert(D.source_sha256(' + _lua(text) + ')==' + _lua(hashlib.sha256(text.encode()).hexdigest()) + ')\n'
        self.run_lua(code)
        # The previous artifact had complete 200-line renderers. Only selectors,
        # SHA-256 values, small leaf deltas and our own public module now ship.
        import sys
        sys.path.insert(0, str(ROOT / 'tools'))
        from dual_cdu_codegen import _function
        for name in ('dl_fltlog', 'fmc_atc_logon', 'dl_req_dep_clx'):
            body = _function(self.stock.decode().splitlines(), name).body
            self.assertGreater(len(body), 100)
            self.assertNotIn('\n'.join(body), self.native)
        self.assertNotIn('function F.dl_fltlog(', self.native)

    def test_paths_line_endings_single_read_and_seat_isolation(self):
        with tempfile.TemporaryDirectory(prefix='cpdlc source ü ') as directory:
            actual = Path(directory) / 'source.lua'
            actual.write_bytes(self.installed)
            script = 'local f=assert(io.open(' + _lua(str(actual)) + ',"rb"));local source=f:read("*a");f:close()\n'
            script += 'local module=' + _lua('local D=cpdlc_dual\n' + self.native) + '\n'
            script += r'''
for _, root in ipairs({'/aircraft space ü', 'C:\\Aircraft space ü', 'C:\\Aircraft\\'}) do
 for _, ending in ipairs({'\n','\r\n'}) do
  local opens,reads,closes=0,0,0
  local input=source:gsub('\r\n','\n'):gsub('\n',ending)
  local H=setmetatable({cpdlc_dual={},file_path2=root}, {__index=_G})
  H.io={open=function(path,mode)
   opens=opens+1
   local slash=(root:sub(-1)=='/' or root:sub(-1)=='\\') and '' or '/'
   assert(path==root..slash..'plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua')
   assert(mode=='rb')
   return {read=function(_,limit) reads=reads+1;assert(limit==16*1024*1024+1);return input end,
     close=function() closes=closes+1 end}
  end}
  local chunk=assert(loadstring(module));setfenv(chunk,H);chunk()
  assert(H.cpdlc_dual.prepare_native())
  local a,b={},{}
  local x,y=H.cpdlc_dual.native(a),H.cpdlc_dual.native(b)
  assert(x.key_1L~=y.key_1L and getfenv(x.key_1L)==a and getfenv(y.key_1L)==b)
  assert(opens==1 and reads==1 and closes==1)
 end
end
'''
            self.run_lua(script, timeout=300)

    def test_known_intentional_dependency_is_verified_and_cloned(self):
        code = 'local source=' + _lua(self.intentional.decode()) + '\n'
        code += 'local module=' + _lua('local D=cpdlc_dual\n' + self.native) + '\n'
        code += r'''
local H=setmetatable({cpdlc_dual={},file_path2='/aircraft'}, {__index=_G})
H.io={open=function() return {read=function() return source end,close=function() end} end}
local chunk=assert(loadstring(module));setfenv(chunk,H);chunk()
assert(H.cpdlc_dual.prepare_native())
local env={atc_msg_rsp={[1]=0},atc_msg_txt={[1]='CLD TEST'},string=string}
local fn=H.cpdlc_dual.native(env)
assert(type(fn.cpdlc_effective_rsp)=='function' and getfenv(fn.cpdlc_effective_rsp)==env)
assert(fn.cpdlc_effective_rsp(1)==2)
assert(H.cpdlc_effective_rsp==nil)
'''
        self.run_lua(code)

    def test_source_failures_leave_stock_callbacks_and_state_intact(self):
        shared = (ROOT / 'src/cpdlc_dual_shared.lua').read_text()
        protocol = (ROOT / 'src/cpdlc_dual_protocol.lua').read_text()
        ui = (ROOT / 'src/cpdlc_dual_ui.lua').read_text()
        with tempfile.TemporaryDirectory() as directory:
            target = Path(directory) / 'source.lua'
            target.write_bytes(self.installed)
            code = 'local f=assert(io.open(' + _lua(str(target)) + ',"rb"));local source=f:read("*a");f:close()\n'
            code += 'local modules=' + _lua([shared, 'local D=cpdlc_dual\n' + self.native, protocol, ui]) + '\n'
            code += 'local intentional=' + _lua(self.intentional.decode()) + '\n'
            code += r'''
local cases={
 {name='missing',source=nil},
 {name='oversize',source=string.rep('x',16*1024*1024+1)},
 {name='modified body',source=(source:gsub('function add_req_msg%((.-)%)', 'function add_req_msg(%1)\n\tUNKNOWN_SOURCE_EDIT = 1',1))},
 {name='duplicate function',source=source..'\nfunction add_req_msg()\nend\n'},
 {name='changed gate',source=(source:gsub('\t\telseif page_atc_verify_rsp == 1 then','\t\telseif page_atc_verify_rsp == 2 then',1))},
 {name='extra branch',source=(source:gsub('\t\telseif page_atc_verify_rsp == 1 then','\t\telseif page_atc_verify_rsp == 1 then\n\t\t\tunknown = 1\n\t\telseif page_atc_verify_rsp == 1 then',1))},
 {name='changed argument',source=(source:gsub('function add_req_msg%((.-)%)','function add_req_msg(unknown_argument)',1))},
 {name='missing I06 dependency',source=(intentional:gsub('function cpdlc_effective_rsp%(in_msg%)\r?\n.-\r?\nend\r?\n','',1))},
 {name='changed I06 dependency',source=(intentional:gsub('function cpdlc_effective_rsp%(in_msg%)','function cpdlc_effective_rsp(in_msg)\n\tUNKNOWN_SOURCE_EDIT = 1',1))},
}
for _,case in ipairs(cases) do
 local opens,logs,mutations=0,0,0
 local send=function() end
 local H=setmetatable({file_path2='C:\\Aircraft',send_cpdlc=send,display_update=7},{__index=_G})
 H.raw_table=function(key) assert(key=='cpdlc_dual') end
 H.print=function() logs=logs+1 end
 H.io={open=function()
  opens=opens+1
  if not case.source then return nil,'fixture missing' end
  return {read=function() return case.source end,close=function() end}
 end}
 for _,module in ipairs(modules) do local chunk=assert(loadstring(module));setfenv(chunk,H);chunk() end
 local D=H.cpdlc_dual
 D.install_shared=function() mutations=mutations+1 end
 D.install_protocol=function() mutations=mutations+1 end
 assert(D.boot()==false,case.name)
 assert(D.boot_error and logs==1,case.name)
 assert(D.render(0)==false and D.lsk(1,'1L')==false and D.navigation(0,1)==false and D.physical_atc(1)==false)
 assert(D.selection_tick()==false)
 D.observe();D.reset_all('fixture')
 assert(opens==1 and logs==1 and mutations==0,case.name)
 assert(H.send_cpdlc==send and H.display_update==7,case.name)
 assert(next(D.contexts)==nil,case.name)
end
'''
            self.run_lua(code, timeout=300)


if __name__ == '__main__':
    unittest.main()
