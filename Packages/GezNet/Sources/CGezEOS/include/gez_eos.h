// Phase 19: a small C layer over Epic Online Services (EOS) for Gez.
//
// It loads Epic's library at run time (dlopen / LoadLibrary), so Gez builds
// and runs without the SDK; then gez_eos_available() is 0 and online play
// says so. With the SDK (GEZ_EOS defined at build time, headers from the
// private eos-sdk repo) it signs in anonymously with a device ID (or the
// Developer Authentication Tool for testing), runs lobbies found by a join
// code, and sends packets peer to peer through Epic's NAT punching and
// relays. Everything is polled once a frame: call gez_eos_tick().
#ifndef GEZ_EOS_H
#define GEZ_EOS_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define GEZ_EOS_EVENT_NONE 0
#define GEZ_EOS_EVENT_LOGGED_IN 1     /* text: this player's Epic product user ID */
#define GEZ_EOS_EVENT_LOGIN_FAILED 2  /* text: reason */
#define GEZ_EOS_EVENT_LOBBY_READY 3   /* text: the host's product user ID (ours when hosting) */
#define GEZ_EOS_EVENT_LOBBY_FAILED 4  /* text: reason */
#define GEZ_EOS_EVENT_PEER_CLOSED 5   /* text: the peer that left */
#define GEZ_EOS_EVENT_LOG 6           /* text: a warning from the SDK */

typedef struct {
    int kind;
    char text[256];
} gez_eos_event;

/// 1 if this build was made with the EOS SDK.
int gez_eos_compiled(void);
/// Loads Epic's library from `library_path` and starts EOS. 1 on success;
/// otherwise see gez_eos_last_error().
int gez_eos_init(const char* library_path, const char* product_name, const char* product_version,
                 const char* product_id, const char* sandbox_id, const char* deployment_id,
                 const char* client_id, const char* client_secret, const char* cache_dir);
/// 1 once gez_eos_init has succeeded.
int gez_eos_available(void);
void gez_eos_tick(void);

/// Anonymous sign-in with this computer's device ID (no Epic account).
void gez_eos_login_device(const char* display_name, const char* device_model);
/// Testing: sign in through the Developer Authentication Tool
/// (host_port like "localhost:6547", credential = the name set in the tool).
void gez_eos_login_devauth(const char* host_port, const char* credential);

/// Host: open a lobby that others find by `code` (and `bucket`, the game version).
void gez_eos_create_lobby(const char* bucket, const char* code, uint32_t max_members);
/// Join: find the lobby with this code and join it.
void gez_eos_join_lobby(const char* bucket, const char* code);
void gez_eos_leave_lobby(void);

/// Sends one packet (at most gez_eos_max_packet() bytes), reliable and in order.
int gez_eos_send(const char* peer, const void* data, uint32_t length);
/// Receives one packet: returns its length, or -1 when none is waiting.
int gez_eos_receive(char* peer_out, uint32_t peer_capacity, void* buffer, uint32_t capacity);
uint32_t gez_eos_max_packet(void);

/// Next event, 1 if one was waiting.
int gez_eos_next_event(gez_eos_event* out);
const char* gez_eos_local_user(void);
const char* gez_eos_last_error(void);
/// 1: Epic's full log (for tests); 0: warnings only.
void gez_eos_set_verbose(int verbose);
/// Stops Epic before the program quits (it can't be started again after).
void gez_eos_shutdown(void);

#ifdef __cplusplus
}
#endif

#endif
