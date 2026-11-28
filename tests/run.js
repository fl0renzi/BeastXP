// BeastXP - tests/run.js
// Loads the mocked WoW API into a fengari (Lua 5.3) VM, hands it every file
// the .toc lists (in load order), then
// runs tests/spec.lua, which boots the addon once per scenario. Nothing here
// ships with the addon.

"use strict";

const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require("fengari");

const root = path.resolve(__dirname, "..");

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

function fail(where, message) {
  console.error("[" + where + "] " + message);
  process.exit(1);
}

function run(file) {
  const source = fs.readFileSync(path.join(root, file), "utf8");
  if (lauxlib.luaL_loadstring(L, to_luastring(source)) !== lua.LUA_OK) {
    fail(file, to_jsstring(lua.lua_tostring(L, -1)));
  }
  if (lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
    fail(file, to_jsstring(lua.lua_tostring(L, -1)));
  }
}

// The addon's files must be plain ASCII.
for (const file of ["BeastXP.lua", "BeastXP_Options.lua", "BeastXP.toc"]) {
  const text = fs.readFileSync(path.join(root, file), "utf8");
  const line = text.split(/\r?\n/).findIndex((entry) => /[^\x00-\x7F]/.test(entry));
  if (line !== -1) fail(file, "non-ASCII character on line " + (line + 1));
}

// The load order is the .toc's, so a file missing from it fails here too.
const tocFiles = fs.readFileSync(path.join(root, "BeastXP.toc"), "utf8")
  .split(/\r?\n/)
  .map((line) => line.trim())
  .filter((line) => line.length > 0 && !line.startsWith("#"));

// WoW runs Lua 5.1, where every closure is capped at 60 upvalues (fengari is
// Lua 5.3, whose cap is 255). Inspect every compiled prototype in each addon
// file so exceeding Lua 5.1's limit fails here rather than failing to load in
// the game.
function checkUpvalues(file, proto) {
  if (proto.upvalues && proto.upvalues.length > 60) {
    fail(file, `function at line ${proto.linedefined} has ${proto.upvalues.length} upvalues (Lua 5.1 limit is 60)`);
  }
  for (const child of proto.p || []) {
    checkUpvalues(file, child);
  }
}

for (const file of tocFiles) {
  const source = fs.readFileSync(path.join(root, ...file.split("\\")), "utf8");
  if (lauxlib.luaL_loadbuffer(L, to_luastring(source), source.length, to_luastring("=" + file)) !== lua.LUA_OK) {
    fail(file, to_jsstring(lua.lua_tostring(L, -1)));
  }
  const cl = L.stack[L.top - 1].value;
  checkUpvalues(file, cl.p);
  lua.lua_pop(L, 1);
}

run("tests/wow_stub.lua");

lua.lua_newtable(L);
tocFiles.forEach((file, index) => {
  const source = fs.readFileSync(path.join(root, ...file.split("\\")), "utf8");
  lua.lua_newtable(L);
  lua.lua_pushstring(L, to_luastring(file));
  lua.lua_setfield(L, -2, to_luastring("file"));
  lua.lua_pushstring(L, to_luastring(source));
  lua.lua_setfield(L, -2, to_luastring("source"));
  lua.lua_rawseti(L, -2, index + 1);
});
lua.lua_setglobal(L, to_luastring("__toc_files"));

run("tests/spec.lua");

lua.lua_getglobal(L, to_luastring("__exit_code"));
const code = lua.lua_tointeger(L, -1);
process.exit(code === 0 ? 0 : 1);
