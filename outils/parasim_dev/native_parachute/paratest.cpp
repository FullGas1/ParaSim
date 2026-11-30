// paratest — OUTIL DE TEST (piste C'') : lire / modifier en mémoire la valeur « parachute » du descripteur
// d'une unité au sol (woCar), c'est-à-dire l'index de l'objet-type (catégorie 10) affiché pendant la descente.
//
// Constat (Transport.dll, initialisation de l'objet de largage, appelée par woCar::initAirDropCar) : la valeur « parachute » est
// lue dans le descripteur du type d'unité (pointeur à +0x2c8, champ à +0x68 ; 19 si elle est nulle), puis le
// moteur applique à l'unité le modèle de l'objet-type de catégorie 10 qui porte cet index.
// Le descripteur est partagé par toutes les unités du même type : la modification vaut pour tout le type,
// sur cette machine seulement, jusqu'au redémarrage de DCS.
//
// Lua (état « gui ») :
//   local t = require('paratest')
//   t.parachute(unitId)          -> true|false, valeur actuelle | message
//   t.parachute(unitId, valeur)  -> true|false, ancienne valeur | message   (écrit la nouvelle valeur)

#include <windows.h>
#include <cstdio>

struct lua_State;
typedef int (*lua_CFunction)(lua_State*);
struct luaL_Reg { const char* name; lua_CFunction func; };
#define LUA_FN(ret, name, args) typedef ret(*name##_t) args; static name##_t p_##name = nullptr;
LUA_FN(void, lua_pushstring, (lua_State*, const char*))
LUA_FN(void, lua_pushboolean, (lua_State*, int))
LUA_FN(void, lua_pushnumber, (lua_State*, double))
LUA_FN(double, luaL_checknumber, (lua_State*, int))
LUA_FN(int, lua_gettop, (lua_State*))
LUA_FN(const char*, luaL_checklstring, (lua_State*, int, size_t*))
LUA_FN(void, luaL_register, (lua_State*, const char*, const luaL_Reg*))

static bool load_lua_api() {
    HMODULE h = GetModuleHandleA("lua.dll");
    if (!h) return false;
#define GET(name) p_##name = (name##_t)GetProcAddress(h, #name); if (!p_##name) return false;
    GET(lua_pushstring) GET(lua_pushboolean) GET(lua_pushnumber) GET(luaL_checknumber) GET(lua_gettop) GET(luaL_checklstring) GET(luaL_register)
#undef GET
    return true;
}

static const size_t OFF_DESC = 0x2c8;   // woCar -> Vehicle_Descriptor*
static const size_t OFF_PARA = 0x68;    // Vehicle_Descriptor -> int parachute (visual.parachute)

typedef void* (*vfunc_lookup_t)(void* self, unsigned int id);   // RegisterManager vfunc +0x10
typedef void* (*vfunc_getmo_t)(void* self);                     // Registered vfunc +0x38

static void** p_regmgr = nullptr;
static void*  p_vt_woCar = nullptr;

static const char* resolve() {
    HMODULE eo = GetModuleHandleA("edObjects.dll"), tr = GetModuleHandleA("Transport.dll");
    if (!eo || !tr) return "edObjects.dll ou Transport.dll non chargé";
    p_regmgr = (void**)GetProcAddress(eo, "?instance@RegisterManager@@2PEAV1@EA");
    p_vt_woCar = (void*)GetProcAddress(tr, "??_7woCar@@6BviObject@@@");
    if (!p_regmgr || !p_vt_woCar) return "symbole RegisterManager::instance ou vtable woCar introuvable";
    return nullptr;
}

// id -> woCar*, puis lecture (et écriture facultative) de desc->parachute, le tout protégé
static DWORD safe_para(unsigned int id, bool write, int newval, void** outCar, void** outDesc, int* outOld) {
    __try {
        *outCar = nullptr; *outDesc = nullptr;
        void* rm = *p_regmgr;
        if (!rm) return 0;
        void* reg = ((vfunc_lookup_t)(*(void***)rm)[0x10 / 8])(rm, id);
        if (!reg) return 0;
        void* mo = ((vfunc_getmo_t)(*(void***)reg)[0x38 / 8])(reg);
        if (!mo || *(void**)mo != p_vt_woCar) return 0;
        *outCar = mo;
        char* desc = *(char**)((char*)mo + OFF_DESC);
        *outDesc = desc;
        if (!desc) return 0;
        int* para = (int*)(desc + OFF_PARA);
        *outOld = *para;
        if (write) *para = newval;
        return 0;
    } __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}

static int fail(lua_State* L, const char* msg) { p_lua_pushboolean(L, 0); p_lua_pushstring(L, msg); return 2; }

static int l_parachute(lua_State* L) {
    unsigned int id = (unsigned int)p_luaL_checknumber(L, 1);
    bool write = p_lua_gettop(L) >= 2;
    int newval = write ? (int)p_luaL_checknumber(L, 2) : 0;
    if (const char* e = resolve()) return fail(L, e);
    void* car = nullptr; void* desc = nullptr; int old = 0;
    char msg[256];
    // 1re passe en lecture seule : on n'écrit que si la valeur lue est plausible (index d'objet-type 1..65535)
    if (DWORD c = safe_para(id, false, 0, &car, &desc, &old)) { snprintf(msg, sizeof msg, "lecture : exception 0x%08lX", c); return fail(L, msg); }
    if (!car) { snprintf(msg, sizeof msg, "id=%u : pas une unité au sol woCar", id); return fail(L, msg); }
    if (!desc) return fail(L, "descripteur nul");
    if (old < 0 || old > 65535) { snprintf(msg, sizeof msg, "valeur lue invalide (%d) : décalages à revoir, rien écrit", old); return fail(L, msg); }
    if (write) {
        if (DWORD c = safe_para(id, true, newval, &car, &desc, &old)) { snprintf(msg, sizeof msg, "écriture : exception 0x%08lX", c); return fail(L, msg); }
    }
    p_lua_pushboolean(L, 1); p_lua_pushnumber(L, old);
    return 2;
}

// typeobj(cat, idx) : l'objet-type existe-t-il ? lTypeObjectManager::instance (edObjects.dll) -> vfunc +0x30(cat, idx)
// (appel relevé dans l'initialisation de l'objet de largage : get(10, valeur parachute)).
typedef void* (*vfunc_gettype_t)(void* self, int cat, int idx);
static DWORD safe_typeobj(int cat, int idx, void** out) {
    __try {
        *out = nullptr;
        HMODULE eo = GetModuleHandleA("edObjects.dll");
        if (!eo) return 0;
        void** pinst = (void**)GetProcAddress(eo, "?instance@lTypeObjectManager@@2PEAV1@EA");
        if (!pinst || !*pinst) return 0;
        void* tm = *pinst;
        *out = ((vfunc_gettype_t)(*(void***)tm)[0x30 / 8])(tm, cat, idx);
        return 0;
    } __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}
static int l_typeobj(lua_State* L) {
    int cat = (int)p_luaL_checknumber(L, 1), idx = (int)p_luaL_checknumber(L, 2);
    void* obj = nullptr; char msg[128];
    if (DWORD c = safe_typeobj(cat, idx, &obj)) { snprintf(msg, sizeof msg, "exception 0x%08lX", c); return fail(L, msg); }
    snprintf(msg, sizeof msg, "(%d, %d) -> %p", cat, idx, obj);
    p_lua_pushboolean(L, obj != nullptr); p_lua_pushstring(L, msg);
    return 2;
}

// setmodel(unitId, nom) : viObjectShape::SetModelByName(nom) sur le woCar (edObjects.dll, exporté).
// Le moteur fait de même à l'atterrissage pour remettre le modèle normal de l'unité.
typedef void (*setModelByName_t)(void* shape, const char* name);
static DWORD safe_setmodel(void* car, const char* name) {
    __try {
        HMODULE eo = GetModuleHandleA("edObjects.dll");
        setModelByName_t f = eo ? (setModelByName_t)GetProcAddress(eo, "?SetModelByName@viObjectShape@@QEAAXPEBD@Z") : nullptr;
        if (!f) return 1;
        f(car, name);
        return 0;
    } __except (EXCEPTION_EXECUTE_HANDLER) { return GetExceptionCode(); }
}
static int l_setmodel(lua_State* L) {
    unsigned int id = (unsigned int)p_luaL_checknumber(L, 1);
    const char* name = p_luaL_checklstring(L, 2, nullptr);
    if (const char* e = resolve()) return fail(L, e);
    void* car = nullptr; void* desc = nullptr; int old = 0; char msg[160];
    if (DWORD c = safe_para(id, false, 0, &car, &desc, &old)) { snprintf(msg, sizeof msg, "recherche : exception 0x%08lX", c); return fail(L, msg); }
    if (!car) return fail(L, "pas une unité au sol woCar");
    DWORD c = safe_setmodel(car, name);
    if (c == 1) return fail(L, "SetModelByName introuvable");
    if (c) { snprintf(msg, sizeof msg, "SetModelByName : exception 0x%08lX", c); return fail(L, msg); }
    p_lua_pushboolean(L, 1); p_lua_pushstring(L, "SetModelByName OK");
    return 2;
}

static int l_version(lua_State* L) { p_lua_pushstring(L, "paratest 0.3 (2026-11-29, desc+0x68, typeobj, setmodel)"); return 1; }

static const luaL_Reg funcs[] = { { "parachute", l_parachute }, { "typeobj", l_typeobj }, { "setmodel", l_setmodel }, { "version", l_version }, { nullptr, nullptr } };

static int open_common(lua_State* L, const char* name) {
    if (!load_lua_api()) return 0;
    p_luaL_register(L, name, funcs);
    return 1;
}
extern "C" __declspec(dllexport) int luaopen_paratest(lua_State* L)  { return open_common(L, "paratest"); }
extern "C" __declspec(dllexport) int luaopen_paratest2(lua_State* L) { return open_common(L, "paratest2"); }
extern "C" __declspec(dllexport) int luaopen_paratest3(lua_State* L) { return open_common(L, "paratest3"); }
