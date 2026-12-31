/* Full Speed: below 15 real frames a second the title runs in slow motion, because its clock moves at most 1/15 s per
   frame. This lets that one clock move up to 1/8 s, so the game keeps real time down to 8 real frames a second.
   "Game speed" in the pause menu (PengVIn, Mods) holds the clock back on purpose, for anyone who wants it slower.
   It changes 4 bytes in the running title's memory only, after checking the code there against a hash; no file is
   changed. PengVIn unloads mods only when the title closes, so the change ends with the title. */
#include "pengvin_mod.h"
#include <stddef.h>
#include <string.h>
#define CODE      0x2226040u            /* the clock's update, up to and just past the load below */
#define CODE_LEN  17u
#define CODE_HASH 0x31765059176194b4ull   /* FNV-1a, 64 bit */
#define LOAD      0x2226045u            /* loads the longest step: 8 bytes, its address in the last 4 */
#define FIFTEENTH 0x6159ec0u            /* the 1/15 it loads, which much other code shares */
#define LONGEST   (1.f / 8)
#define SLOWEST   70
#define START     95                    /* where the slider starts */
#define GAME_TIMER 0x582C0998B0981713ull
static const pengvin_host_api_t *H;
static bool tried;
static pengvin_config_id_t speed;
static volatile float *longest;         /* near the title; its clock reads the longest step from here */
static double usual, owed;              /* a frame's usual length, and game time held back too much so far, in seconds */
#define NEEDED (offsetof(pengvin_host_api_t, code) + sizeof(pengvin_code_api_t))
#define SAY(level, text) H->log(H->ctx, level, PENGVIN_UTF8_LIT(text))

static bool read_at(uint32_t rva, void *out, size_t len) {
    return rva + len <= H->title_image_size && H->memory.read(H->title_base + rva, out, len);
}
static uint64_t fnv1a(const uint8_t *p, size_t n) {
    uint64_t h = 0xcbf29ce484222325ull;
    while (n--) h = (h ^ *p++) * 0x100000001b3ull;
    return h;
}
/* Fills was with the 4 address bytes in place now; false when anything is not as expected. */
static bool known(uint8_t was[4]) {
    uint8_t code[CODE_LEN]; float fifteenth;
    if (!read_at(CODE, code, sizeof code) || fnv1a(code, sizeof code) != CODE_HASH) return false;
    if (!read_at(FIFTEENTH, &fifteenth, 4) || fifteenth != 1.f / 15) return false;
    memcpy(was, code + (LOAD + 4 - CODE), 4);
    return true;
}
static void start(void) {
    uint8_t was[4], now[4];
    if (!known(was)) { SAY(PENGVIN_LOG_WARN, "Full Speed: this version of the title is not the one it knows, nothing changed"); return; }
    uintptr_t block = H->code.near_alloc(H->code.ctx, 4096, 4);
    int64_t to = (int64_t)block - (int64_t)(H->title_base + LOAD + 8);
    if (!block || to != (int32_t)to) { SAY(PENGVIN_LOG_WARN, "Full Speed: no memory near the title, nothing changed"); return; }
    *(volatile float *)block = LONGEST;
    const int32_t to32 = (int32_t)to; memcpy(now, &to32, 4);
    if (!H->memory_ext.patch_live(H->memory_ext.ctx, H->title_base + LOAD + 4, was, now, 4)) { SAY(PENGVIN_LOG_WARN, "Full Speed: the change was refused, nothing changed"); return; }
    longest = (volatile float *)block;
    SAY(PENGVIN_LOG_INFO, "Full Speed: on");
}
/* The title's own clock in ms (GET_GAME_TIMER); 0 if it can't be read. */
static uint32_t game_ms(void) {
    uint64_t out[1] = {0};
    return H->natives.exists(GAME_TIMER) && H->natives.invoke(GAME_TIMER, NULL, 0, out, 1) ? (uint32_t)out[0] : 0;
}
/* About once per frame of the title, but some frames are missed; took is the time since the last call. */
static void on_tick(uintptr_t user, uint32_t frame, double took, bool ready) {
    (void)user; (void)frame;
    static uint32_t before;
    if (!tried && ready) { tried = true; start(); }
    if (!longest) return;
    const double percent = H->config.get_float(H->config.ctx, speed);  /* 0 if it could not be registered */
    const bool held = percent >= SLOWEST && percent < 100;
    const uint32_t ms = held ? game_ms() : 0, moved = before && ms > before ? ms - before : 0;
    before = ms;
    if (!held) { owed = 0; *longest = LONGEST; }
    if (took <= 0 || took >= 0.25) return;                             /* the first frame, or a stall */
    usual = usual > 0 ? usual + (took - usual) * 0.1 : took;
    if (!held) return;
    /* A limit alone misses the asked speed, as frames differ in length: what the clock really did is made up for. */
    const double share = percent / 100;
    if (moved) owed += took * share - moved / 1000.0;                  /* a clock that stands still is a pause */
    owed = owed > 0.1 ? 0.1 : owed < -0.1 ? -0.1 : owed;
    double step = usual * share + owed * 0.3;
    if (step < usual * 0.5) step = usual * 0.5;
    *longest = step < LONGEST ? (float)step : LONGEST;
}
bool pengvin_mod_entry(const pengvin_host_api_t *host, pengvin_mod_callbacks_t *cb) {
    if (!host || !cb || host->abi_version != PENGVIN_MOD_ABI_VERSION || host->size < NEEDED || cb->size < sizeof *cb) return false;
    H = host;
    /* Not register_int: the menu shows a whole number as its place in the range, "31 / 31", and no bar. */
    speed = H->config.register_float(H->config.ctx, PENGVIN_UTF8_LIT("speed"), PENGVIN_UTF8_LIT("Game speed (%)"),
        PENGVIN_UTF8_LIT("100 is normal speed. Go lower if the game feels too fast. It changes straight away."), START, SLOWEST, 100, 1, NULL, 0);
    cb->tick = on_tick; return true;
}
