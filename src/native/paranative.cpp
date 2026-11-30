// paranative — module Lua 5.1 natif pour DCS World : largage natif d'une UNITÉ AU SOL (woCar)
// sous parachute, sans porteur, via le mécanisme interne du moteur :
//   void woCar::initAirDropCar(unsigned int idPorteur, const wPosition3<float>& pos, const osg::Vec3f& vit)
// (Transport.dll, public ; woCar::procStartParachuting l'appelle avec idPorteur = 0).
// À l'atterrissage, le moteur appelle woCar::procCompliteParachuting : l'unité redevient une unité au sol.
//
// Recherche de l'objet moteur à partir de l'ID Lua (unit.id_) :
//   RegisterManager::instance (edObjects.dll) -> vfunc[+0x10](id) -> Registered* -> vfunc[+0x38]() -> MovingObject*
// Sécurité : on n'appelle initAirDropCar que si la 1re vtable de l'objet est ??_7woCar@@6BviObject@@@.
//
// Lua :
//   local pn = require('paranative')
//   pn.probe(unitId)                          -> true|false, message (aucun effet)
//   pn.airdrop(unitId, x,y,z, vx,vy,vz)       -> true|false, message
// wPosition3<float> : 4 lignes de 16 octets (axe x, axe y, axe z, position en +0x30).

#include <windows.h>
#include <cstdint>
#include <cstring>
#include <cstdio>
#include <cmath>

struct lua_State;
typedef int (*lua_CFunction)(lua_State*);
struct luaL_Reg { const char* name; lua_CFunction func; };
#define LUA_FN(ret, name, args) typedef ret(*name##_t) args; static name##_t p_##name = nullptr;
LUA_FN(void, lua_pushstring, (lua_State*, const char*))
LUA_FN(void, lua_pushboolean, (lua_State*, int))
LUA_FN(double, luaL_checknumber, (lua_State*, int))
LUA_FN(void, luaL_register, (lua_State*, const char*, const luaL_Reg*))

static bool load_lua_api() {
    HMODULE h = GetModuleHandleA("lua.dll");
    if (!h) return false;
#define GET(name) p_##name = (name##_t)GetProcAddress(h, #name); if (!p_##name) return false;
    GET(lua_pushstring) GET(lua_pushboolean) GET(luaL_checknumber) GET(luaL_register)
#undef GET
    return true;
}

#pragma pack(push, 1)
struct Vec3f { float x, y, z; };
struct WPos3f {             // wPosition3<float>
    float ax[4];            // 0x00 axe x
    float ay[4];            // 0x10 axe y
    float az[4];            // 0x20 axe z
    float p[4];             // 0x30 position
};
#pragma pack(pop)
static_assert(sizeof(WPos3f) == 0x40, "WPos3f");

typedef void* (*vfunc_lookup_t)(void* self, unsigned int id);   // RegisterManager vfunc +0x10
typedef void* (*vfunc_getmo_t)(void* self);                     // Registered vfunc +0x38
typedef void  (*initAirDropCar_t)(void* car, unsigned int carrierId, const WPos3f& pos, const Vec3f& vel);

static void** p_regmgr = nullptr;            // adresse de la variable statique RegisterManager::instance
static void*  p_vt_woCar = nullptr;          // ??_7woCar@@6BviObject@@@
static initAirDropCar_t p_airdrop = nullptr;

static const char* resolve() {
    HMODULE eo = GetModuleHandleA("edObjects.dll"), tr = GetModuleHandleA("Transport.dll");
    if (!eo) return "edObjects.dll non chargé";
    if (!tr) return "Transport.dll non chargé";
    p_regmgr = (void**)GetProcAddress(eo, "?instance@RegisterManager@@2PEAV1@EA");
    p_vt_woCar = (void*)GetProcAddress(tr, "??_7woCar@@6BviObject@@@");
    p_airdrop = (initAirDropCar_t)GetProcAddress(tr, "?initAirDropCar@woCar@@QEAAXIAEBV?$wPosition3@M@@AEBVVec3f@osg@@@Z");
    if (!p_regmgr) return "symbole RegisterManager::instance introuvable";
    if (!p_vt_woCar) return "vtable woCar introuvable";
    if (!p_airdrop) return "symbole woCar::initAirDropCar introuvable";
    return nullptr;
}

// recherche protégée : id -> MovingObject*, et lecture de sa 1re vtable
static DWORD safe_find(unsigned int id, void** outMo, void** outVt) {
    __try {
        void* rm = *p_regmgr;
        *outMo = nullptr; *outVt = nullptr;
        if (!rm) return 0;
        void** vt = *(void***)rm;
        void* reg = ((vfunc_lookup_t)vt[0x10 / 8])(rm, id);
        if (!reg) return 0;
        void** vt2 = *(void***)reg;
        void* mo = ((vfunc_getmo_t)vt2[0x38 / 8])(reg);
        *outMo = mo;
        if (mo) *outVt = *(void**)mo;
        return 0;
    } __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}
static DWORD safe_airdrop(void* car, const WPos3f* pos, const Vec3f* vel) {
    __try { p_airdrop(car, 0, *pos, *vel); return 0; }
    __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}

static int fail(lua_State* L, const char* msg) { p_lua_pushboolean(L, 0); p_lua_pushstring(L, msg); return 2; }

static int l_probe(lua_State* L) {
    unsigned int id = (unsigned int)p_luaL_checknumber(L, 1);
    if (const char* e = resolve()) return fail(L, e);
    void* mo = nullptr; void* vt = nullptr;
    char msg[256];
    if (DWORD c = safe_find(id, &mo, &vt)) { snprintf(msg, sizeof msg, "recherche id=%u : exception 0x%08lX", id, c); return fail(L, msg); }
    if (!mo) { snprintf(msg, sizeof msg, "id=%u : objet introuvable", id); return fail(L, msg); }
    bool isCar = (vt == p_vt_woCar);
    snprintf(msg, sizeof msg, "id=%u objet @%p vtable @%p (woCar attendu @%p) -> %s", id, mo, vt, p_vt_woCar, isCar ? "woCar" : "PAS un woCar");
    p_lua_pushboolean(L, isCar); p_lua_pushstring(L, msg);
    return 2;
}

static int l_airdrop(lua_State* L) {
    unsigned int id = (unsigned int)p_luaL_checknumber(L, 1);
    double x = p_luaL_checknumber(L, 2), y = p_luaL_checknumber(L, 3), z = p_luaL_checknumber(L, 4);
    double vx = p_luaL_checknumber(L, 5), vy = p_luaL_checknumber(L, 6), vz = p_luaL_checknumber(L, 7);
    if (const char* e = resolve()) return fail(L, e);
    void* mo = nullptr; void* vt = nullptr;
    char msg[256];
    if (DWORD c = safe_find(id, &mo, &vt)) { snprintf(msg, sizeof msg, "recherche id=%u : exception 0x%08lX", id, c); return fail(L, msg); }
    if (!mo) { snprintf(msg, sizeof msg, "id=%u : objet introuvable", id); return fail(L, msg); }
    if (vt != p_vt_woCar) { snprintf(msg, sizeof msg, "id=%u n'est pas une unité au sol woCar (vtable @%p)", id, vt); return fail(L, msg); }

    WPos3f pos; memset(&pos, 0, sizeof pos);
    double h = sqrt(vx * vx + vz * vz);
    float fx = (float)(h > 0.01 ? vx / h : 1.0), fz = (float)(h > 0.01 ? vz / h : 0.0);
    pos.ax[0] = fx;  pos.ax[2] = fz;            // axe x = cap de la vitesse horizontale
    pos.ay[1] = 1.0f;                           // axe y = vertical
    pos.az[0] = -fz; pos.az[2] = fx;            // axe z = x ^ y
    pos.p[0] = (float)x; pos.p[1] = (float)y; pos.p[2] = (float)z;
    Vec3f vel = { (float)vx, (float)vy, (float)vz };

    if (DWORD c = safe_airdrop(mo, &pos, &vel)) { snprintf(msg, sizeof msg, "initAirDropCar : exception 0x%08lX", c); return fail(L, msg); }
    snprintf(msg, sizeof msg, "initAirDropCar OK id=%u", id);
    p_lua_pushboolean(L, 1); p_lua_pushstring(L, msg);
    return 2;
}

static int l_version(lua_State* L) { p_lua_pushstring(L, "paranative 0.1 (2026-11-27, woCar::initAirDropCar)"); return 1; }

static const luaL_Reg funcs[] = { { "probe", l_probe }, { "airdrop", l_airdrop }, { "version", l_version }, { nullptr, nullptr } };

extern "C" __declspec(dllexport) int luaopen_paranative(lua_State* L) {
    if (!load_lua_api()) return 0;
    p_luaL_register(L, "paranative", funcs);
    return 1;
}
