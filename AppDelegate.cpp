#include "AppDelegate.h"
#include "scripting/lua-bindings/manual/CCLuaEngine.h"
#include "cocos2d.h"
#include "scripting/lua-bindings/manual/lua_module_register.h"
#include "base/base64.h"
#include "xxtea/xxtea.h"
#include <CommonCrypto/CommonDigest.h>
#include <CommonCrypto/CommonCryptor.h>
#include <vector>
#include <string>
#include <cstring>

extern "C" {
#include "lua_zlib.c"
}

USING_NS_CC;

static void skip_self(lua_State* L) { if (lua_istable(L, 1)) lua_remove(L, 1); }
static int l_alert(lua_State* L) { const char* m = lua_tostring(L, 1); MessageBox(m ? m : "Erro", "Erro no Jogo"); return 0; }
static std::string to_hex(const unsigned char* d) { std::string h(32, 0); for (int i = 0; i < 16; i++) snprintf(&h.at(i * 2), 3, "%02x", d[i]); return h; }

static int l_md5(lua_State* L) {
    skip_self(L); size_t l = 0; const char* s = luaL_checklstring(L, 1, &l);
    std::vector<unsigned char> d(16); CC_MD5(s, (CC_LONG)l, d.data());
    if (lua_toboolean(L, 2)) lua_pushlstring(L, (char*)d.data(), 16);
    else { auto h = to_hex(d.data()); lua_pushlstring(L, h.c_str(), 32); }
    return 1;
}

static int l_md5F(lua_State* L) {
    skip_self(L); Data dt = FileUtils::getInstance()->getDataFromFile(luaL_checkstring(L, 1));
    if (dt.isNull()) { lua_pushnil(L); return 1; }
    std::vector<unsigned char> d(16); CC_MD5(dt.getBytes(), (CC_LONG)dt.getSize(), d.data());
    auto h = to_hex(d.data()); lua_pushlstring(L, h.c_str(), 32);
    return 1;
}

static int l_eB64(lua_State* L) { skip_self(L); size_t l = 0; const char* s = luaL_checklstring(L, 1, &l); char* o = 0; int ol = base64Encode((unsigned char*)s, (unsigned)l, &o); lua_pushlstring(L, o ? o : "", o ? ol : 0); free(o); return 1; }
static int l_dB64(lua_State* L) { skip_self(L); size_t l = 0; const char* s = luaL_checklstring(L, 1, &l); unsigned char* o = 0; int ol = base64Decode((unsigned char*)s, (unsigned)l, &o); lua_pushlstring(L, o ? (char*)o : "", o ? ol : 0); free(o); return 1; }
static int l_eXX(lua_State* L) { skip_self(L); size_t l = 0, kl = 0; const char* s = luaL_checklstring(L, 1, &l); const char* k = luaL_checklstring(L, 2, &kl); xxtea_long rl = 0; unsigned char* o = xxtea_encrypt((unsigned char*)s, (xxtea_long)l, (unsigned char*)k, (xxtea_long)kl, &rl); o ? lua_pushlstring(L, (char*)o, rl) : lua_pushnil(L); free(o); return 1; }
static int l_dXX(lua_State* L) { skip_self(L); size_t l = 0, kl = 0; const char* s = luaL_checklstring(L, 1, &l); const char* k = luaL_checklstring(L, 2, &kl); xxtea_long rl = 0; unsigned char* o = xxtea_decrypt((unsigned char*)s, (xxtea_long)l, (unsigned char*)k, (xxtea_long)kl, &rl); o ? lua_pushlstring(L, (char*)o, rl) : lua_pushnil(L); free(o); return 1; }

static int l_aes(lua_State* L, CCOperation op) {
    skip_self(L); size_t l = 0, kl = 0; const char* s = luaL_checklstring(L, 1, &l); const char* k = luaL_checklstring(L, 2, &kl);
    std::vector<char> kp(33, 0); memcpy(kp.data(), k, kl > 32 ? 32 : kl);
    std::vector<unsigned char> b(l + 16); size_t nb = 0;
    CCCrypt(op, kCCAlgorithmAES, 3, kp.data(), 32, 0, s, l, b.data(), b.size(), &nb) == kCCSuccess ? lua_pushlstring(L, (char*)b.data(), nb) : lua_pushnil(L);
    return 1;
}
static int l_eAES(lua_State* L) { return l_aes(L, kCCEncrypt); }
static int l_dAES(lua_State* L) { return l_aes(L, kCCDecrypt); }

static void reg_c(lua_State* L) {
    lua_getglobal(L, "cc");
    if (lua_isnil(L, -1)) { lua_pop(L, 1); lua_newtable(L); lua_setglobal(L, "cc"); lua_getglobal(L, "cc"); }
    lua_newtable(L);
    lua_pushcfunction(L, l_md5); lua_setfield(L, -2, "md5");
    lua_pushcfunction(L, l_md5F); lua_setfield(L, -2, "md5File");
    lua_pushcfunction(L, l_eB64); lua_setfield(L, -2, "encodeBase64");
    lua_pushcfunction(L, l_dB64); lua_setfield(L, -2, "decodeBase64");
    lua_pushcfunction(L, l_eXX); lua_setfield(L, -2, "encryptXXTEA");
    lua_pushcfunction(L, l_dXX); lua_setfield(L, -2, "decryptXXTEA");
    lua_pushcfunction(L, l_eAES); lua_setfield(L, -2, "encryptAES256");
    lua_pushcfunction(L, l_dAES); lua_setfield(L, -2, "decryptAES256");
    lua_pushvalue(L, -1); lua_setglobal(L, "Crypto"); lua_setfield(L, -2, "Crypto"); lua_pop(L, 1);
}

AppDelegate::AppDelegate() {}
AppDelegate::~AppDelegate() {}
void AppDelegate::initGLContextAttrs() { GLContextAttrs a = {8, 8, 8, 8, 24, 8, 0}; GLView::setGLContextAttrs(a); }

bool AppDelegate::applicationDidFinishLaunching() {
    auto e = LuaEngine::getInstance(); ScriptEngineManager::getInstance()->setScriptEngine(e);
    lua_State* L = e->getLuaStack()->getLuaState(); lua_module_register(L); reg_c(L);
    lua_register(L, "showNativeAlert", l_alert);
    lua_getglobal(L, "package"); lua_getfield(L, -1, "preload"); lua_pushcfunction(L, luaopen_zlib); lua_setfield(L, -2, "zlib"); lua_pop(L, 2);
    auto f = FileUtils::getInstance();
    f->addSearchPath("src"); f->addSearchPath("res"); f->addSearchPath("res/enstruct"); f->addSearchPath("res/offline");
    e->executeScriptFile("http_shim.lua");
    e->executeScriptFile("main.lua");
    return true;
}
void AppDelegate::applicationDidEnterBackground() { Director::getInstance()->stopAnimation(); }
void AppDelegate::applicationWillEnterForeground() { Director::getInstance()->startAnimation(); }
