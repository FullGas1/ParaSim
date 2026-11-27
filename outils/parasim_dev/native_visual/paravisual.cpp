// paravisual — module Lua 5.1 natif, COMPLÉMENT VISUEL FACULTATIF côté client (piste C).
//
// Pendant le parachutage natif d'infanterie (woCar::initAirDropCar), Transport.dll choisit le modèle
// affiché à partir de deux noms codés en dur :
//     "pilot_su27_parachute"   (valeur visual.parachute != 19)
//     "pilot_f15_parachute"    (valeur visual.parachute == 19)
// Ces chaînes ne sont référencées que par cette fonction (vérifié) : les pilotes éjectés
// des avions ne sont pas concernés. Ce module remplace ces noms, en mémoire, par un autre modèle.
//
// Lua :
//   local pv = require('paravisual')
//   pv.setDescentModel('PARA_T10')   -> true|false, message   (nom de 19 caractères au plus)
//   pv.resetDescentModel()           -> true|false, message
//   pv.status()                      -> message

#include <windows.h>
#include <cstring>
#include <cstdio>

struct lua_State;
typedef int (*lua_CFunction)(lua_State*);
struct luaL_Reg { const char* name; lua_CFunction func; };
#define LUA_FN(ret, name, args) typedef ret(*name##_t) args; static name##_t p_##name = nullptr;
LUA_FN(void, lua_pushstring, (lua_State*, const char*))
LUA_FN(void, lua_pushboolean, (lua_State*, int))
LUA_FN(const char*, luaL_checklstring, (lua_State*, int, size_t*))
LUA_FN(void, luaL_register, (lua_State*, const char*, const luaL_Reg*))

static bool load_lua_api() {
    HMODULE h = GetModuleHandleA("lua.dll");
    if (!h) return false;
#define GET(name) p_##name = (name##_t)GetProcAddress(h, #name); if (!p_##name) return false;
    GET(lua_pushstring) GET(lua_pushboolean) GET(luaL_checklstring) GET(luaL_register)
#undef GET
    return true;
}

static const char* ORIG_SU27 = "pilot_su27_parachute";   // 20 caractères + NUL = 21 octets disponibles
static const char* ORIG_F15  = "pilot_f15_parachute";    // 19 caractères + NUL = 20 octets disponibles
static char* g_su27 = nullptr;                          // adresses des chaînes dans Transport.dll
static char* g_f15  = nullptr;

// cherche une chaîne exacte (terminée par NUL) dans les sections non exécutables de Transport.dll
static char* find_string(HMODULE mod, const char* s) {
    BYTE* base = (BYTE*)mod;
    IMAGE_NT_HEADERS* nt = (IMAGE_NT_HEADERS*)(base + ((IMAGE_DOS_HEADER*)base)->e_lfanew);
    IMAGE_SECTION_HEADER* sec = IMAGE_FIRST_SECTION(nt);
    size_t n = strlen(s) + 1;
    for (int i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++sec) {
        if (sec->Characteristics & IMAGE_SCN_MEM_EXECUTE) continue;
        BYTE* p = base + sec->VirtualAddress;
        DWORD size = sec->Misc.VirtualSize;
        for (DWORD k = 0; k + n <= size; ++k) {
            if (p[k] == (BYTE)s[0] && memcmp(p + k, s, n) == 0 && (k == 0 || p[k - 1] == 0)) return (char*)(p + k);
        }
    }
    return nullptr;
}

static const char* locate() {
    if (g_su27 && g_f15) return nullptr;
    HMODULE tr = GetModuleHandleA("Transport.dll");
    if (!tr) return "Transport.dll non chargé";
    if (!g_su27) g_su27 = find_string(tr, ORIG_SU27);
    if (!g_f15)  g_f15  = find_string(tr, ORIG_F15);
    if (!g_su27 || !g_f15) return "chaînes d'origine introuvables (déjà modifiées ou version de DCS différente)";
    return nullptr;
}

// écrit un nom dans une zone de capacité 'cap' octets (NUL compris), en complétant par des NUL
static bool write_name(char* dst, size_t cap, const char* name) {
    DWORD old;
    if (!VirtualProtect(dst, cap, PAGE_READWRITE, &old)) return false;
    memset(dst, 0, cap);
    memcpy(dst, name, strlen(name));
    VirtualProtect(dst, cap, old, &old);
    return true;
}

static int l_set(lua_State* L) {
    const char* name = p_luaL_checklstring(L, 1, nullptr);
    size_t len = strlen(name);
    if (len == 0 || len > strlen(ORIG_F15)) {
        p_lua_pushboolean(L, 0); p_lua_pushstring(L, "nom de modèle vide ou trop long (19 caractères au plus)"); return 2;
    }
    if (const char* e = locate()) { p_lua_pushboolean(L, 0); p_lua_pushstring(L, e); return 2; }
    bool ok = write_name(g_su27, strlen(ORIG_SU27) + 1, name) && write_name(g_f15, strlen(ORIG_F15) + 1, name);
    char msg[160];
    snprintf(msg, sizeof msg, ok ? "modèle de descente remplacé par '%s'" : "VirtualProtect a échoué pour '%s'", name);
    p_lua_pushboolean(L, ok); p_lua_pushstring(L, msg);
    return 2;
}

static int l_reset(lua_State* L) {
    if (const char* e = locate()) { p_lua_pushboolean(L, 0); p_lua_pushstring(L, e); return 2; }
    bool ok = write_name(g_su27, strlen(ORIG_SU27) + 1, ORIG_SU27) && write_name(g_f15, strlen(ORIG_F15) + 1, ORIG_F15);
    p_lua_pushboolean(L, ok); p_lua_pushstring(L, ok ? "modèles d'origine restaurés" : "VirtualProtect a échoué");
    return 2;
}

static int l_status(lua_State* L) {
    char msg[200];
    if (const char* e = locate()) { p_lua_pushstring(L, e); return 1; }
    snprintf(msg, sizeof msg, "valeur 19 -> '%s' | autres -> '%s'", g_f15, g_su27);
    p_lua_pushstring(L, msg);
    return 1;
}

static int l_version(lua_State* L) { p_lua_pushstring(L, "paravisual 0.1 (2026-11-27, piste C)"); return 1; }

static const luaL_Reg funcs[] = {
    { "setDescentModel", l_set }, { "resetDescentModel", l_reset }, { "status", l_status }, { "version", l_version },
    { nullptr, nullptr }
};

extern "C" __declspec(dllexport) int luaopen_paravisual(lua_State* L) {
    if (!load_lua_api()) return 0;
    p_luaL_register(L, "paravisual", funcs);
    return 1;
}
