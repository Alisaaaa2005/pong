/*
 * run32.c — маленькая программа, которая запускает tests/run_tests.lua.
 * Компилируется в 32-битный WebAssembly (make test32) и запускается через Node.js,
 * чтобы проверить, что логика игры работает так же, как на 64-битном процессоре.
 */
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

int main(void)
{
    int ok;
    lua_State *L = luaL_newstate();
    luaL_openlibs(L);
    ok = (luaL_dofile(L, "tests/run_tests.lua") == LUA_OK);
    if (!ok) fprintf(stderr, "%s\n", lua_tostring(L, -1));
    lua_close(L);
    return ok ? 0 : 1;
}
