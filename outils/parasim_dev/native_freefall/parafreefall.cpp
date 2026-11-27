// parafreefall — module Lua 5.1 natif de TEST : crée un objet « en chute libre » (woFreeFall, la classe des
// pilotes éjectés) avec un wsType donné, sans avion.
//   static woFreeFall* woFreeFall::Create(unsigned long, const wPosition3<float>&, const wsType&, Graphics::ModelInstance*)
// Le ModelInstance est passé NULL : on espère que le moteur prenne le modèle déclaré pour ce wsType.
//
// Lua :
//   local ff = require('parafreefall')
//   ff.create(l1, l2, l3, l4, x, y, z [, arg1])  -> true|false, message
//
// wsType (8 octets) : niveau 1, 2, 3 sur un octet (+0, +1, +2), niveau 4 sur 16 bits (+4).

#include <windows.h>
#include <cstdint>
#include <cstring>
#include <cstdio>

struct lua_State;
typedef int (*lua_CFunction)(lua_State*);
struct luaL_Reg { const char* name; lua_CFunction func; };
#define LUA_FN(ret, name, args) typedef ret(*name##_t) args; static name##_t p_##name = nullptr;
LUA_FN(void, lua_pushstring, (lua_State*, const char*))
LUA_FN(void, lua_pushboolean, (lua_State*, int))
LUA_FN(double, luaL_checknumber, (lua_State*, int))
LUA_FN(double, luaL_optnumber, (lua_State*, int, double))
LUA_FN(void, luaL_register, (lua_State*, const char*, const luaL_Reg*))

static bool load_lua_api() {
    HMODULE h = GetModuleHandleA("lua.dll");
    if (!h) return false;
#define GET(name) p_##name = (name##_t)GetProcAddress(h, #name); if (!p_##name) return false;
    GET(lua_pushstring) GET(lua_pushboolean) GET(luaL_checknumber) GET(luaL_optnumber) GET(luaL_register)
#undef GET
    return true;
}

#pragma pack(push, 1)
struct WsType { uint8_t l1, l2, l3, pad3; uint16_t l4; uint16_t pad6; };
struct WPos3f { float ax[4], ay[4], az[4], p[4]; };
#pragma pack(pop)
static_assert(sizeof(WsType) == 8, "WsType");
static_assert(sizeof(WPos3f) == 0x40, "WPos3f");

typedef void* (*ffCreate_t)(unsigned long, const WPos3f&, const WsType&, void* modelInstance);
static ffCreate_t p_create = nullptr;

static DWORD safe_create(unsigned long a1, const WPos3f* pos, const WsType* t, void** out) {
    __try { *out = p_create(a1, *pos, *t, nullptr); return 0; }
    __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}

static int l_create(lua_State* L) {
    WsType t; memset(&t, 0, sizeof t);
    t.l1 = (uint8_t)p_luaL_checknumber(L, 1); t.l2 = (uint8_t)p_luaL_checknumber(L, 2);
    t.l3 = (uint8_t)p_luaL_checknumber(L, 3); t.l4 = (uint16_t)p_luaL_checknumber(L, 4);
    WPos3f pos; memset(&pos, 0, sizeof pos);
    pos.ax[0] = 1.0f; pos.ay[1] = 1.0f; pos.az[2] = 1.0f;
    pos.p[0] = (float)p_luaL_checknumber(L, 5); pos.p[1] = (float)p_luaL_checknumber(L, 6); pos.p[2] = (float)p_luaL_checknumber(L, 7);
    unsigned long a1 = (unsigned long)p_luaL_optnumber(L, 8, 0);

    char msg[200];
    HMODULE wg = GetModuleHandleA("WorldGeneral.dll");
    if (!wg) { p_lua_pushboolean(L, 0); p_lua_pushstring(L, "WorldGeneral.dll non chargé"); return 2; }
    p_create = (ffCreate_t)GetProcAddress(wg, "?Create@woFreeFall@@SAPEAV1@KAEBV?$wPosition3@M@@AEBVwsType@@PEAVModelInstance@Graphics@@@Z");
    if (!p_create) { p_lua_pushboolean(L, 0); p_lua_pushstring(L, "symbole woFreeFall::Create introuvable"); return 2; }
    void* obj = nullptr;
    DWORD c = safe_create(a1, &pos, &t, &obj);
    if (c) snprintf(msg, sizeof msg, "woFreeFall::Create : exception 0x%08lX", c);
    else snprintf(msg, sizeof msg, "woFreeFall::Create(%lu, wsType %u.%u.%u.%u) -> objet @%p", a1, t.l1, t.l2, t.l3, t.l4, obj);
    p_lua_pushboolean(L, c == 0 && obj != nullptr); p_lua_pushstring(L, msg);
    return 2;
}

static int l_version(lua_State* L) { p_lua_pushstring(L, "parafreefall 0.1 (2026-11-27, test woFreeFall::Create)"); return 1; }
static const luaL_Reg funcs[] = { { "create", l_create }, { "version", l_version }, { nullptr, nullptr } };

extern "C" __declspec(dllexport) int luaopen_parafreefall(lua_State* L) {
    if (!load_lua_api()) return 0;
    p_luaL_register(L, "parafreefall", funcs);
    return 1;
}
