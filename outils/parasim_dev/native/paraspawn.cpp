// paraspawn — module Lua 5.1 natif pour DCS World : création d'une arme sans porteur.
//
// Appelle la fonction exportée par Weapons.dll :
//   IwWeapon* spawnWeaponByUniqueResourceName(const ed::string& nom, const WeaponSpawnData& d)
// Structure WeaponSpawnData relevée par analyse (DCS 2026-11, bin\Weapons.dll) :
//   +0x00 int    flags (>0 : applique omega)      +0x08 MovingObject* lanceur (NULL autorisé)
//   +0x10 uint   ID imposé (0 = nouveau)          +0x14 uint8 1 = création serveur
//   +0x18 uint   ID cible                          +0x1C float[3] point cible
//   +0x28 wPosition3<double> : lignes de 4 double (axe x, axe y, axe z, position en +0x88)
//   +0xA8 float[3] vitesse                         +0xB8 float[3] vitesse angulaire
//
// Lua :
//   local ps = require('paraspawn')
//   ps.probe('CH47_Marines')                    -> true|false, message
//   ps.spawn(nom, x,y,z, vx,vy,vz [, coalition]) -> true|false, message, id_objet
//
// Toute erreur (exception C++ d'ED, violation d'accès) est interceptée par SEH et renvoyée à Lua.

#include <windows.h>
#include <cstdint>
#include <cstring>
#include <cstdlib>
#include <cstdio>
#include <cmath>

// ---------------------------------------------------------------- API Lua 5.1 (lua.dll de DCS)
struct lua_State;
typedef int (*lua_CFunction)(lua_State*);
struct luaL_Reg { const char* name; lua_CFunction func; };

#define LUA_FN(ret, name, args) typedef ret(*name##_t) args; static name##_t p_##name = nullptr;
LUA_FN(void, lua_pushnumber, (lua_State*, double))
LUA_FN(void, lua_pushstring, (lua_State*, const char*))
LUA_FN(void, lua_pushboolean, (lua_State*, int))
LUA_FN(const char*, luaL_checklstring, (lua_State*, int, size_t*))
LUA_FN(double, luaL_checknumber, (lua_State*, int))
LUA_FN(void, luaL_register, (lua_State*, const char*, const luaL_Reg*))
LUA_FN(double, luaL_optnumber, (lua_State*, int, double))

static bool load_lua_api() {
    HMODULE h = GetModuleHandleA("lua.dll");
    if (!h) return false;
#define GET(name) p_##name = (name##_t)GetProcAddress(h, #name); if (!p_##name) return false;
    GET(lua_pushnumber) GET(lua_pushstring) GET(lua_pushboolean)
    GET(luaL_checklstring) GET(luaL_checknumber) GET(luaL_register) GET(luaL_optnumber)
#undef GET
    return true;
}

// ---------------------------------------------------------------- types ED
// ed::basic_string<char> : même disposition que std::string MSVC (SSO 16 octets), libéré par free().
struct EdString {
    union { char buf[16]; char* ptr; };
    size_t size;
    size_t cap;
};
static void ed_string_init(EdString& s, const char* src) {
    size_t n = strlen(src);
    memset(&s, 0, sizeof(s));
    if (n < 16) { memcpy(s.buf, src, n); s.buf[n] = 0; s.cap = 15; }
    else { s.ptr = (char*)malloc(n + 1); memcpy(s.ptr, src, n + 1); s.cap = n; }
    s.size = n;
}
static void ed_string_free(EdString& s) { if (s.cap > 15) free(s.ptr); }

#pragma pack(push, 1)
struct WeaponSpawnData {
    int32_t  flags;          // 0x00
    uint8_t  pad04[4];       // 0x04
    void*    launcher;       // 0x08
    uint32_t forcedId;       // 0x10
    uint8_t  server;         // 0x14
    uint8_t  pad15[3];       // 0x15
    uint32_t targetId;       // 0x18
    float    targetPt[3];    // 0x1C
    double   axisX[4];       // 0x28
    double   axisY[4];       // 0x48
    double   axisZ[4];       // 0x68
    double   pos[4];         // 0x88
    float    vel[3];         // 0xA8
    uint8_t  padB4[4];       // 0xB4
    float    omega[3];       // 0xB8
    uint8_t  padC4[0x3C];    // marge
};
#pragma pack(pop)
static_assert(offsetof(WeaponSpawnData, launcher) == 0x08, "launcher");
static_assert(offsetof(WeaponSpawnData, server) == 0x14, "server");
static_assert(offsetof(WeaponSpawnData, targetPt) == 0x1C, "targetPt");
static_assert(offsetof(WeaponSpawnData, axisX) == 0x28, "axisX");
static_assert(offsetof(WeaponSpawnData, pos) == 0x88, "pos");
static_assert(offsetof(WeaponSpawnData, vel) == 0xA8, "vel");
static_assert(offsetof(WeaponSpawnData, omega) == 0xB8, "omega");

typedef void* (*spawnWeapon_t)(const EdString&, const WeaponSpawnData&);
typedef void* (*getAmmoDesc_t)(const EdString&);
typedef void  (*setCoalition_t)(void* ammo, int coalition);   // wAmmunition::setCoalition(wcCoalitionName), méthode d'instance x64

static const char* SYM_SPAWN = "?spawnWeaponByUniqueResourceName@@YAPEAVIwWeapon@@AEBV?$basic_string@D@ed@@AEBUWeaponSpawnData@@@Z";
static const char* SYM_DESC  = "?wGetAmmunitionDescriptorByName@@YAPEAVwAmmunitionDescriptor@@AEBV?$basic_string@D@ed@@@Z";
static const char* SYM_COAL  = "?setCoalition@wAmmunition@@UEAAXW4wcCoalitionName@@@Z";

static spawnWeapon_t p_spawn = nullptr;
static getAmmoDesc_t p_desc = nullptr;
static setCoalition_t p_setCoal = nullptr;

static const char* resolve_engine() {
    HMODULE w = GetModuleHandleA("Weapons.dll");
    HMODULE wb = GetModuleHandleA("WeaponsBase.dll");
    if (!w) return "Weapons.dll non chargé";
    if (!wb) return "WeaponsBase.dll non chargé";
    p_spawn = (spawnWeapon_t)GetProcAddress(w, SYM_SPAWN);
    p_desc = (getAmmoDesc_t)GetProcAddress(wb, SYM_DESC);
    p_setCoal = (setCoalition_t)GetProcAddress(wb, SYM_COAL);
    if (!p_spawn) return "symbole spawnWeaponByUniqueResourceName introuvable";
    if (!p_desc) return "symbole wGetAmmunitionDescriptorByName introuvable";
    if (!p_setCoal) return "symbole wAmmunition::setCoalition introuvable";
    return nullptr;
}

// --- appels protégés (pas d'objet C++ à détruire dans ces fonctions : compatible __try)
static DWORD safe_get_desc(const EdString* name, void** out) {
    __try { *out = p_desc(*name); return 0; }
    __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}
static DWORD safe_spawn(const EdString* name, const WeaponSpawnData* d, void** out) {
    __try { *out = p_spawn(*name, *d); return 0; }
    __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}
static DWORD safe_set_coalition(void* ammo, int coalition) {
    __try { p_setCoal(ammo, coalition); return 0; }
    __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}
static DWORD safe_read_u32(const void* p, uint32_t* out) {
    __try { *out = *(const uint32_t*)p; return 0; }
    __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}

static const char* exc_text(DWORD code) {
    switch (code) {
    case 0xE06D7363: return "exception C++ levée par le moteur (nom inconnu ou type invalide ?)";
    case EXCEPTION_ACCESS_VIOLATION: return "violation d'accès";
    default: return "exception SEH";
    }
}

// ---------------------------------------------------------------- fonctions Lua
static int l_probe(lua_State* L) {
    const char* name = p_luaL_checklstring(L, 1, nullptr);
    if (const char* e = resolve_engine()) { p_lua_pushboolean(L, 0); p_lua_pushstring(L, e); return 2; }
    EdString s; ed_string_init(s, name);
    void* desc = nullptr;
    DWORD code = safe_get_desc(&s, &desc);
    ed_string_free(s);
    char msg[256];
    if (code) { snprintf(msg, sizeof msg, "descripteur '%s' : %s (0x%08lX)", name, exc_text(code), code); p_lua_pushboolean(L, 0); }
    else if (!desc) { snprintf(msg, sizeof msg, "descripteur '%s' : NULL", name); p_lua_pushboolean(L, 0); }
    else { snprintf(msg, sizeof msg, "descripteur '%s' trouvé @%p", name, desc); p_lua_pushboolean(L, 1); }
    p_lua_pushstring(L, msg);
    return 2;
}

static int l_spawn(lua_State* L) {
    const char* name = p_luaL_checklstring(L, 1, nullptr);
    double x = p_luaL_checknumber(L, 2), y = p_luaL_checknumber(L, 3), z = p_luaL_checknumber(L, 4);
    double vx = p_luaL_checknumber(L, 5), vy = p_luaL_checknumber(L, 6), vz = p_luaL_checknumber(L, 7);
    if (const char* e = resolve_engine()) { p_lua_pushboolean(L, 0); p_lua_pushstring(L, e); return 2; }

    WeaponSpawnData d;
    memset(&d, 0, sizeof d);
    d.server = 1;
    // orientation : axe x = direction horizontale de la vitesse, y = vertical, z = x ^ y
    double h = sqrt(vx * vx + vz * vz);
    double fx = h > 0.01 ? vx / h : 1.0, fz = h > 0.01 ? vz / h : 0.0;
    d.axisX[0] = fx; d.axisX[1] = 0; d.axisX[2] = fz;
    d.axisY[0] = 0;  d.axisY[1] = 1; d.axisY[2] = 0;
    d.axisZ[0] = -fz; d.axisZ[1] = 0; d.axisZ[2] = fx;   // (fx,0,fz) x (0,1,0)
    d.pos[0] = x; d.pos[1] = y; d.pos[2] = z;
    d.vel[0] = (float)vx; d.vel[1] = (float)vy; d.vel[2] = (float)vz;

    EdString s; ed_string_init(s, name);
    void* w = nullptr;
    DWORD code = safe_spawn(&s, &d, &w);
    ed_string_free(s);

    char msg[256];
    if (code) {
        snprintf(msg, sizeof msg, "spawn '%s' : %s (0x%08lX)", name, exc_text(code), code);
        p_lua_pushboolean(L, 0); p_lua_pushstring(L, msg); return 2;
    }
    if (!w) { snprintf(msg, sizeof msg, "spawn '%s' : NULL", name); p_lua_pushboolean(L, 0); p_lua_pushstring(L, msg); return 2; }
    // pour une munition (wAmmunition), IwWeapon* = this + 0x3A8 et l'ID objet est en this + 0x1C
    void* ammo = (char*)w - 0x3A8;
    uint32_t id = 0;
    safe_read_u32((const char*)ammo + 0x1C, &id);
    // coalition facultative (8e argument) : -1 = laisser la valeur par défaut du moteur
    int coal = (int)p_luaL_optnumber(L, 8, -1);
    char coalMsg[64] = "";
    if (coal >= 0) {
        DWORD c2 = safe_set_coalition(ammo, coal);
        snprintf(coalMsg, sizeof coalMsg, c2 ? ", setCoalition(%d) ERREUR 0x%08lX" : ", coalition=%d", coal, c2);
    }
    snprintf(msg, sizeof msg, "spawn '%s' OK, IwWeapon @%p%s", name, w, coalMsg);
    p_lua_pushboolean(L, 1); p_lua_pushstring(L, msg); p_lua_pushnumber(L, (double)id);
    return 3;
}

static int l_version(lua_State* L) { p_lua_pushstring(L, "paraspawn 0.2 (2026-11-27, coalition)"); return 1; }

static const luaL_Reg funcs[] = {
    { "probe", l_probe }, { "spawn", l_spawn }, { "version", l_version }, { nullptr, nullptr }
};

extern "C" __declspec(dllexport) int luaopen_paraspawn(lua_State* L) {
    if (!load_lua_api()) return 0;
    p_luaL_register(L, "paraspawn", funcs);
    return 1;
}
