// Phase 19: C layer over Epic Online Services. See include/gez_eos.h.
#include "gez_eos.h"

#include <stdio.h>
#include <string.h>
#include <stdatomic.h>

static char g_error[512] = "Online play (Epic) is not in this build.";
static char g_local_user[64] = "";

#define GEZ_MAX_EVENTS 512
static gez_eos_event g_events[GEZ_MAX_EVENTS];
static int g_event_head = 0, g_event_count = 0;

// Epic may log from its own threads: the event queue takes a small lock.
static atomic_flag g_lock = ATOMIC_FLAG_INIT;
static void lock(void) { while (atomic_flag_test_and_set_explicit(&g_lock, memory_order_acquire)) {} }
static void unlock(void) { atomic_flag_clear_explicit(&g_lock, memory_order_release); }

static int g_verbose = 0;
void gez_eos_set_verbose(int verbose) { g_verbose = verbose; }

static void push_event(int kind, const char* text) {
    lock();
    if (g_event_count == GEZ_MAX_EVENTS) {  // drop the oldest
        g_event_head = (g_event_head + 1) % GEZ_MAX_EVENTS;
        g_event_count--;
    }
    gez_eos_event* e = &g_events[(g_event_head + g_event_count) % GEZ_MAX_EVENTS];
    e->kind = kind;
    snprintf(e->text, sizeof e->text, "%s", text ? text : "");
    g_event_count++;
    unlock();
}

int gez_eos_next_event(gez_eos_event* out) {
    lock();
    if (g_event_count == 0) { unlock(); return 0; }
    *out = g_events[g_event_head];
    g_event_head = (g_event_head + 1) % GEZ_MAX_EVENTS;
    g_event_count--;
    unlock();
    return 1;
}

const char* gez_eos_local_user(void) { return g_local_user; }
const char* gez_eos_last_error(void) { return g_error; }

#ifndef GEZ_EOS

// Built without the SDK: everything politely refuses.
int gez_eos_compiled(void) { return 0; }
int gez_eos_init(const char* a, const char* b, const char* c, const char* d, const char* e,
                 const char* f, const char* g, const char* h, const char* i) {
    (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; (void)g; (void)h; (void)i;
    return 0;
}
int gez_eos_available(void) { return 0; }
void gez_eos_tick(void) {}
void gez_eos_login_device(const char* a, const char* b) {
    (void)a; (void)b;
    push_event(GEZ_EOS_EVENT_LOGIN_FAILED, g_error);
}
void gez_eos_login_devauth(const char* a, const char* b) {
    (void)a; (void)b;
    push_event(GEZ_EOS_EVENT_LOGIN_FAILED, g_error);
}
void gez_eos_create_lobby(const char* a, const char* b, uint32_t c) {
    (void)a; (void)b; (void)c;
    push_event(GEZ_EOS_EVENT_LOBBY_FAILED, g_error);
}
void gez_eos_join_lobby(const char* a, const char* b) {
    (void)a; (void)b;
    push_event(GEZ_EOS_EVENT_LOBBY_FAILED, g_error);
}
void gez_eos_leave_lobby(void) {}
int gez_eos_send(const char* a, const void* b, uint32_t c) { (void)a; (void)b; (void)c; return 0; }
int gez_eos_receive(char* a, uint32_t b, void* c, uint32_t d) { (void)a; (void)b; (void)c; (void)d; return -1; }
uint32_t gez_eos_max_packet(void) { return 1170; }
void gez_eos_shutdown(void) {}

#else

#include "eos_sdk.h"
#include "eos_logging.h"
#include "eos_auth.h"
#include "eos_connect.h"
#include "eos_lobby.h"
#include "eos_p2p.h"

#ifdef _WIN32
#include <windows.h>
#define GEZ_OPEN(path) ((void*)LoadLibraryA(path))
#define GEZ_SYM(lib, name) ((void*)GetProcAddress((HMODULE)(lib), name))
#else
#include <dlfcn.h>
#define GEZ_OPEN(path) dlopen(path, RTLD_NOW | RTLD_LOCAL)
#define GEZ_SYM(lib, name) dlsym(lib, name)
#endif

// Function pointers, loaded from Epic's library.
#define EOS_FUNCTIONS(X) \
    X(EOS_Initialize) X(EOS_Platform_Create) X(EOS_Platform_Tick) \
    X(EOS_Platform_GetAuthInterface) X(EOS_Platform_GetConnectInterface) \
    X(EOS_Platform_GetLobbyInterface) X(EOS_Platform_GetP2PInterface) \
    X(EOS_Logging_SetCallback) X(EOS_Logging_SetLogLevel) X(EOS_EResult_ToString) \
    X(EOS_ProductUserId_ToString) X(EOS_ProductUserId_FromString) \
    X(EOS_Connect_CreateDeviceId) X(EOS_Connect_Login) X(EOS_Connect_CreateUser) \
    X(EOS_Auth_Login) X(EOS_Auth_CopyIdToken) X(EOS_Auth_IdToken_Release) \
    X(EOS_P2P_SetRelayControl) X(EOS_P2P_SendPacket) X(EOS_P2P_GetNextReceivedPacketSize) \
    X(EOS_P2P_ReceivePacket) X(EOS_P2P_AddNotifyPeerConnectionRequest) X(EOS_P2P_AcceptConnection) \
    X(EOS_P2P_AddNotifyPeerConnectionClosed) X(EOS_P2P_CloseConnections) \
    X(EOS_Lobby_CreateLobby) X(EOS_Lobby_UpdateLobbyModification) X(EOS_LobbyModification_AddAttribute) \
    X(EOS_LobbyModification_Release) X(EOS_Lobby_UpdateLobby) X(EOS_Lobby_CreateLobbySearch) \
    X(EOS_LobbySearch_SetParameter) X(EOS_LobbySearch_Find) X(EOS_LobbySearch_GetSearchResultCount) \
    X(EOS_LobbySearch_CopySearchResultByIndex) X(EOS_LobbySearch_Release) X(EOS_Lobby_JoinLobby) \
    X(EOS_LobbyDetails_GetLobbyOwner) X(EOS_LobbyDetails_Release) X(EOS_Lobby_LeaveLobby) \
    X(EOS_Lobby_DestroyLobby) X(EOS_Platform_Release) X(EOS_Shutdown)

#define DECLARE_PTR(name) static __typeof__(&name) p_##name = NULL;
EOS_FUNCTIONS(DECLARE_PTR)

static EOS_HPlatform g_platform = NULL;
static EOS_HConnect g_connect = NULL;
static EOS_HAuth g_auth = NULL;
static EOS_HLobby g_lobby = NULL;
static EOS_HP2P g_p2p = NULL;
static EOS_ProductUserId g_user = NULL;
static char g_lobby_id[256] = "";
static int g_is_lobby_owner = 0;
static EOS_HLobbySearch g_search = NULL;
static char g_display_name[64] = "Player";
static char g_pending_code[64] = "";
static EOS_P2P_SocketId g_socket;

int gez_eos_compiled(void) { return 1; }
int gez_eos_available(void) { return g_platform != NULL; }
uint32_t gez_eos_max_packet(void) { return EOS_P2P_MAX_PACKET_SIZE; }

static const char* result_text(EOS_EResult r) {
    return p_EOS_EResult_ToString ? p_EOS_EResult_ToString(r) : "error";
}

static void fail(int kind, const char* what, EOS_EResult r) {
    snprintf(g_error, sizeof g_error, "%s (%s)", what, result_text(r));
    push_event(kind, g_error);
}

static void user_to_string(EOS_ProductUserId id, char* out, int32_t cap) {
    out[0] = 0;
    if (!id) return;
    int32_t len = cap;
    if (p_EOS_ProductUserId_ToString(id, out, &len) != EOS_Success) out[0] = 0;
}

static void EOS_CALL on_log(const EOS_LogMessage* m) {
    if (m && m->Level <= EOS_LOG_Warning) {
        char line[256];
        snprintf(line, sizeof line, "%s: %s", m->Category ? m->Category : "EOS", m->Message ? m->Message : "");
        push_event(GEZ_EOS_EVENT_LOG, line);
    }
}

int gez_eos_init(const char* library_path, const char* product_name, const char* product_version,
                 const char* product_id, const char* sandbox_id, const char* deployment_id,
                 const char* client_id, const char* client_secret, const char* cache_dir) {
    if (g_platform) return 1;
    if (!product_id || !*product_id || !client_id || !*client_id) {
        snprintf(g_error, sizeof g_error, "Online play (Epic) is not set up in this build.");
        return 0;
    }
    void* lib = GEZ_OPEN(library_path);
    if (!lib) {
        snprintf(g_error, sizeof g_error, "Could not load Epic's library at %s.", library_path);
        return 0;
    }
#define LOAD_PTR(name) \
    p_##name = (__typeof__(&name))GEZ_SYM(lib, #name); \
    if (!p_##name) { snprintf(g_error, sizeof g_error, "Epic's library lacks %s.", #name); return 0; }
    EOS_FUNCTIONS(LOAD_PTR)

    EOS_InitializeOptions init;
    memset(&init, 0, sizeof init);
    init.ApiVersion = EOS_INITIALIZE_API_LATEST;
    init.ProductName = product_name;
    init.ProductVersion = product_version;
    EOS_EResult r = p_EOS_Initialize(&init);
    if (r != EOS_Success && r != EOS_AlreadyConfigured) {
        snprintf(g_error, sizeof g_error, "Epic would not start (%s).", result_text(r));
        return 0;
    }
    p_EOS_Logging_SetCallback(on_log);
    p_EOS_Logging_SetLogLevel(EOS_LC_ALL_CATEGORIES, g_verbose ? EOS_LOG_Verbose : EOS_LOG_Warning);

    EOS_Platform_Options opt;
    memset(&opt, 0, sizeof opt);
    opt.ApiVersion = EOS_PLATFORM_OPTIONS_API_LATEST;
    opt.ProductId = product_id;
    opt.SandboxId = sandbox_id;
    opt.DeploymentId = deployment_id;
    opt.ClientCredentials.ClientId = client_id;
    opt.ClientCredentials.ClientSecret = client_secret;
    opt.bIsServer = EOS_FALSE;
    opt.Flags = EOS_PF_DISABLE_OVERLAY;
    opt.CacheDirectory = cache_dir;
    opt.TickBudgetInMilliseconds = 0;
    opt.RTCOptions = NULL;   // no voice chat
    g_platform = p_EOS_Platform_Create(&opt);
    if (!g_platform) {
        snprintf(g_error, sizeof g_error, "Epic's platform did not start (check the product IDs).");
        return 0;
    }
    g_connect = p_EOS_Platform_GetConnectInterface(g_platform);
    g_auth = p_EOS_Platform_GetAuthInterface(g_platform);
    g_lobby = p_EOS_Platform_GetLobbyInterface(g_platform);
    g_p2p = p_EOS_Platform_GetP2PInterface(g_platform);

    // NAT punching first, Epic's relays when that fails.
    EOS_P2P_SetRelayControlOptions relay;
    memset(&relay, 0, sizeof relay);
    relay.ApiVersion = EOS_P2P_SETRELAYCONTROL_API_LATEST;
    relay.RelayControl = EOS_RC_AllowRelays;
    p_EOS_P2P_SetRelayControl(g_p2p, &relay);

    memset(&g_socket, 0, sizeof g_socket);
    g_socket.ApiVersion = EOS_P2P_SOCKETID_API_LATEST;
    snprintf(g_socket.SocketName, sizeof g_socket.SocketName, "GEZ");
    snprintf(g_error, sizeof g_error, "%s", "");
    return 1;
}

void gez_eos_tick(void) {
    if (g_platform) p_EOS_Platform_Tick(g_platform);
}

// ---- Connections -------------------------------------------------------

static void EOS_CALL on_connection_request(const EOS_P2P_OnIncomingConnectionRequestInfo* d) {
    // Only people who found the lobby by its code know to connect; accept them.
    EOS_P2P_AcceptConnectionOptions o;
    memset(&o, 0, sizeof o);
    o.ApiVersion = EOS_P2P_ACCEPTCONNECTION_API_LATEST;
    o.LocalUserId = d->LocalUserId;
    o.RemoteUserId = d->RemoteUserId;
    o.SocketId = &g_socket;
    p_EOS_P2P_AcceptConnection(g_p2p, &o);
}

static void EOS_CALL on_connection_closed(const EOS_P2P_OnRemoteConnectionClosedInfo* d) {
    char peer[64];
    user_to_string(d->RemoteUserId, peer, sizeof peer);
    push_event(GEZ_EOS_EVENT_PEER_CLOSED, peer);
}

static void logged_in(EOS_ProductUserId user) {
    g_user = user;
    user_to_string(user, g_local_user, sizeof g_local_user);
    EOS_P2P_AddNotifyPeerConnectionRequestOptions req;
    memset(&req, 0, sizeof req);
    req.ApiVersion = EOS_P2P_ADDNOTIFYPEERCONNECTIONREQUEST_API_LATEST;
    req.LocalUserId = g_user;
    req.SocketId = &g_socket;
    p_EOS_P2P_AddNotifyPeerConnectionRequest(g_p2p, &req, NULL, on_connection_request);
    EOS_P2P_AddNotifyPeerConnectionClosedOptions cl;
    memset(&cl, 0, sizeof cl);
    cl.ApiVersion = EOS_P2P_ADDNOTIFYPEERCONNECTIONCLOSED_API_LATEST;
    cl.LocalUserId = g_user;
    cl.SocketId = &g_socket;
    p_EOS_P2P_AddNotifyPeerConnectionClosed(g_p2p, &cl, NULL, on_connection_closed);
    push_event(GEZ_EOS_EVENT_LOGGED_IN, g_local_user);
}

// ---- Signing in --------------------------------------------------------

static void EOS_CALL on_create_user(const EOS_Connect_CreateUserCallbackInfo* d) {
    if (d->ResultCode == EOS_Success) logged_in(d->LocalUserId);
    else fail(GEZ_EOS_EVENT_LOGIN_FAILED, "Could not create the Epic player", d->ResultCode);
}

static void EOS_CALL on_connect_login(const EOS_Connect_LoginCallbackInfo* d) {
    if (d->ResultCode == EOS_Success) {
        logged_in(d->LocalUserId);
    } else if (d->ResultCode == EOS_InvalidUser && d->ContinuanceToken) {
        // First time on this device: make the (anonymous) Epic player.
        EOS_Connect_CreateUserOptions o;
        memset(&o, 0, sizeof o);
        o.ApiVersion = EOS_CONNECT_CREATEUSER_API_LATEST;
        o.ContinuanceToken = d->ContinuanceToken;
        p_EOS_Connect_CreateUser(g_connect, &o, NULL, on_create_user);
    } else {
        fail(GEZ_EOS_EVENT_LOGIN_FAILED, "Epic sign-in failed", d->ResultCode);
    }
}

static void connect_login(EOS_EExternalCredentialType type, const char* token) {
    EOS_Connect_Credentials cred;
    memset(&cred, 0, sizeof cred);
    cred.ApiVersion = EOS_CONNECT_CREDENTIALS_API_LATEST;
    cred.Type = type;
    cred.Token = token;
    EOS_Connect_UserLoginInfo info;
    memset(&info, 0, sizeof info);
    info.ApiVersion = EOS_CONNECT_USERLOGININFO_API_LATEST;
    info.DisplayName = g_display_name;
    EOS_Connect_LoginOptions o;
    memset(&o, 0, sizeof o);
    o.ApiVersion = EOS_CONNECT_LOGIN_API_LATEST;
    o.Credentials = &cred;
    o.UserLoginInfo = type == EOS_ECT_DEVICEID_ACCESS_TOKEN ? &info : NULL;
    p_EOS_Connect_Login(g_connect, &o, NULL, on_connect_login);
}

static void EOS_CALL on_device_id(const EOS_Connect_CreateDeviceIdCallbackInfo* d) {
    if (d->ResultCode == EOS_Success || d->ResultCode == EOS_DuplicateNotAllowed) {
        connect_login(EOS_ECT_DEVICEID_ACCESS_TOKEN, NULL);
    } else {
        fail(GEZ_EOS_EVENT_LOGIN_FAILED, "Could not make this computer's device ID", d->ResultCode);
    }
}

void gez_eos_login_device(const char* display_name, const char* device_model) {
    if (!g_platform) { push_event(GEZ_EOS_EVENT_LOGIN_FAILED, g_error); return; }
    snprintf(g_display_name, sizeof g_display_name, "%s", display_name && *display_name ? display_name : "Player");
    EOS_Connect_CreateDeviceIdOptions o;
    memset(&o, 0, sizeof o);
    o.ApiVersion = EOS_CONNECT_CREATEDEVICEID_API_LATEST;
    o.DeviceModel = device_model && *device_model ? device_model : "Desktop";
    p_EOS_Connect_CreateDeviceId(g_connect, &o, NULL, on_device_id);
}

static void EOS_CALL on_auth_login(const EOS_Auth_LoginCallbackInfo* d) {
    if (d->ResultCode != EOS_Success) {
        fail(GEZ_EOS_EVENT_LOGIN_FAILED, "Developer Authentication Tool sign-in failed", d->ResultCode);
        return;
    }
    EOS_Auth_CopyIdTokenOptions o;
    memset(&o, 0, sizeof o);
    o.ApiVersion = EOS_AUTH_COPYIDTOKEN_API_LATEST;
    o.AccountId = d->LocalUserId;
    EOS_Auth_IdToken* token = NULL;
    EOS_EResult r = p_EOS_Auth_CopyIdToken(g_auth, &o, &token);
    if (r != EOS_Success || !token) {
        fail(GEZ_EOS_EVENT_LOGIN_FAILED, "No Epic ID token", r);
        return;
    }
    connect_login(EOS_ECT_EPIC_ID_TOKEN, token->JsonWebToken);
    p_EOS_Auth_IdToken_Release(token);
}

void gez_eos_login_devauth(const char* host_port, const char* credential) {
    if (!g_platform) { push_event(GEZ_EOS_EVENT_LOGIN_FAILED, g_error); return; }
    snprintf(g_display_name, sizeof g_display_name, "%s", credential ? credential : "Player");
    EOS_Auth_Credentials cred;
    memset(&cred, 0, sizeof cred);
    cred.ApiVersion = EOS_AUTH_CREDENTIALS_API_LATEST;
    cred.Type = EOS_LCT_Developer;
    cred.Id = host_port;
    cred.Token = credential;
    EOS_Auth_LoginOptions o;
    memset(&o, 0, sizeof o);
    o.ApiVersion = EOS_AUTH_LOGIN_API_LATEST;
    o.Credentials = &cred;
    o.ScopeFlags = EOS_AS_BasicProfile;
    p_EOS_Auth_Login(g_auth, &o, NULL, on_auth_login);
}

// ---- Lobbies -----------------------------------------------------------

static void EOS_CALL on_update_lobby(const EOS_Lobby_UpdateLobbyCallbackInfo* d) {
    if (d->ResultCode == EOS_Success) push_event(GEZ_EOS_EVENT_LOBBY_READY, g_local_user);
    else fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not set the join code", d->ResultCode);
}

static void EOS_CALL on_create_lobby(const EOS_Lobby_CreateLobbyCallbackInfo* d) {
    if (d->ResultCode != EOS_Success) {
        fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not open a lobby", d->ResultCode);
        return;
    }
    snprintf(g_lobby_id, sizeof g_lobby_id, "%s", d->LobbyId);
    g_is_lobby_owner = 1;
    EOS_Lobby_UpdateLobbyModificationOptions mo;
    memset(&mo, 0, sizeof mo);
    mo.ApiVersion = EOS_LOBBY_UPDATELOBBYMODIFICATION_API_LATEST;
    mo.LocalUserId = g_user;
    mo.LobbyId = g_lobby_id;
    EOS_HLobbyModification mod = NULL;
    EOS_EResult r = p_EOS_Lobby_UpdateLobbyModification(g_lobby, &mo, &mod);
    if (r != EOS_Success) { fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not change the lobby", r); return; }
    EOS_Lobby_AttributeData attr;
    memset(&attr, 0, sizeof attr);
    attr.ApiVersion = EOS_LOBBY_ATTRIBUTEDATA_API_LATEST;
    attr.Key = "GEZCODE";
    attr.Value.AsUtf8 = g_pending_code;
    attr.ValueType = EOS_AT_STRING;
    EOS_LobbyModification_AddAttributeOptions ao;
    memset(&ao, 0, sizeof ao);
    ao.ApiVersion = EOS_LOBBYMODIFICATION_ADDATTRIBUTE_API_LATEST;
    ao.Attribute = &attr;
    ao.Visibility = EOS_LAT_PUBLIC;
    r = p_EOS_LobbyModification_AddAttribute(mod, &ao);
    if (r != EOS_Success) {
        p_EOS_LobbyModification_Release(mod);
        fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not set the join code", r);
        return;
    }
    EOS_Lobby_UpdateLobbyOptions uo;
    memset(&uo, 0, sizeof uo);
    uo.ApiVersion = EOS_LOBBY_UPDATELOBBY_API_LATEST;
    uo.LobbyModificationHandle = mod;
    p_EOS_Lobby_UpdateLobby(g_lobby, &uo, NULL, on_update_lobby);
    p_EOS_LobbyModification_Release(mod);
}

void gez_eos_create_lobby(const char* bucket, const char* code, uint32_t max_members) {
    if (!g_user) { push_event(GEZ_EOS_EVENT_LOBBY_FAILED, "Not signed in to Epic."); return; }
    snprintf(g_pending_code, sizeof g_pending_code, "%s", code);
    EOS_Lobby_CreateLobbyOptions o;
    memset(&o, 0, sizeof o);
    o.ApiVersion = EOS_LOBBY_CREATELOBBY_API_LATEST;
    o.LocalUserId = g_user;
    o.MaxLobbyMembers = max_members;
    o.PermissionLevel = EOS_LPL_PUBLICADVERTISED;
    o.bPresenceEnabled = EOS_FALSE;
    o.bAllowInvites = EOS_FALSE;
    o.BucketId = bucket;
    o.bDisableHostMigration = EOS_TRUE;
    o.bEnableRTCRoom = EOS_FALSE;
    o.bEnableJoinById = EOS_FALSE;
    p_EOS_Lobby_CreateLobby(g_lobby, &o, NULL, on_create_lobby);
}

static EOS_HLobbyDetails g_join_details = NULL;

static void EOS_CALL on_join_lobby(const EOS_Lobby_JoinLobbyCallbackInfo* d) {
    if (d->ResultCode != EOS_Success) {
        if (g_join_details) { p_EOS_LobbyDetails_Release(g_join_details); g_join_details = NULL; }
        fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not join that game", d->ResultCode);
        return;
    }
    snprintf(g_lobby_id, sizeof g_lobby_id, "%s", d->LobbyId);
    g_is_lobby_owner = 0;
    char owner[64] = "";
    if (g_join_details) {
        EOS_LobbyDetails_GetLobbyOwnerOptions oo;
        memset(&oo, 0, sizeof oo);
        oo.ApiVersion = EOS_LOBBYDETAILS_GETLOBBYOWNER_API_LATEST;
        user_to_string(p_EOS_LobbyDetails_GetLobbyOwner(g_join_details, &oo), owner, sizeof owner);
        p_EOS_LobbyDetails_Release(g_join_details);
        g_join_details = NULL;
    }
    if (!owner[0]) { push_event(GEZ_EOS_EVENT_LOBBY_FAILED, "The game has no host."); return; }
    push_event(GEZ_EOS_EVENT_LOBBY_READY, owner);
}

static void EOS_CALL on_find(const EOS_LobbySearch_FindCallbackInfo* d) {
    EOS_HLobbySearch search = g_search;
    g_search = NULL;
    if (d->ResultCode != EOS_Success) {
        if (search) p_EOS_LobbySearch_Release(search);
        if (d->ResultCode == EOS_NotFound) push_event(GEZ_EOS_EVENT_LOBBY_FAILED, "No game with that code.");
        else fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not look for the game", d->ResultCode);
        return;
    }
    EOS_LobbySearch_GetSearchResultCountOptions co;
    memset(&co, 0, sizeof co);
    co.ApiVersion = EOS_LOBBYSEARCH_GETSEARCHRESULTCOUNT_API_LATEST;
    if (p_EOS_LobbySearch_GetSearchResultCount(search, &co) == 0) {
        p_EOS_LobbySearch_Release(search);
        push_event(GEZ_EOS_EVENT_LOBBY_FAILED, "No game with that code.");
        return;
    }
    EOS_LobbySearch_CopySearchResultByIndexOptions io;
    memset(&io, 0, sizeof io);
    io.ApiVersion = EOS_LOBBYSEARCH_COPYSEARCHRESULTBYINDEX_API_LATEST;
    io.LobbyIndex = 0;
    EOS_EResult r = p_EOS_LobbySearch_CopySearchResultByIndex(search, &io, &g_join_details);
    p_EOS_LobbySearch_Release(search);
    if (r != EOS_Success) { fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not read the game", r); return; }
    EOS_Lobby_JoinLobbyOptions jo;
    memset(&jo, 0, sizeof jo);
    jo.ApiVersion = EOS_LOBBY_JOINLOBBY_API_LATEST;
    jo.LobbyDetailsHandle = g_join_details;
    jo.LocalUserId = g_user;
    jo.bPresenceEnabled = EOS_FALSE;
    p_EOS_Lobby_JoinLobby(g_lobby, &jo, NULL, on_join_lobby);
}

static EOS_EResult search_param(EOS_HLobbySearch s, const char* key, const char* value) {
    EOS_Lobby_AttributeData attr;
    memset(&attr, 0, sizeof attr);
    attr.ApiVersion = EOS_LOBBY_ATTRIBUTEDATA_API_LATEST;
    attr.Key = key;
    attr.Value.AsUtf8 = value;
    attr.ValueType = EOS_AT_STRING;
    EOS_LobbySearch_SetParameterOptions po;
    memset(&po, 0, sizeof po);
    po.ApiVersion = EOS_LOBBYSEARCH_SETPARAMETER_API_LATEST;
    po.Parameter = &attr;
    po.ComparisonOp = EOS_CO_EQUAL;
    return p_EOS_LobbySearch_SetParameter(s, &po);
}

void gez_eos_join_lobby(const char* bucket, const char* code) {
    if (!g_user) { push_event(GEZ_EOS_EVENT_LOBBY_FAILED, "Not signed in to Epic."); return; }
    if (g_search) return;  // already looking
    EOS_Lobby_CreateLobbySearchOptions so;
    memset(&so, 0, sizeof so);
    so.ApiVersion = EOS_LOBBY_CREATELOBBYSEARCH_API_LATEST;
    so.MaxResults = 1;
    EOS_EResult r = p_EOS_Lobby_CreateLobbySearch(g_lobby, &so, &g_search);
    if (r != EOS_Success) { fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not look for games", r); return; }
    r = search_param(g_search, EOS_LOBBY_SEARCH_BUCKET_ID, bucket);
    if (r == EOS_Success) r = search_param(g_search, "GEZCODE", code);
    if (r != EOS_Success) {
        p_EOS_LobbySearch_Release(g_search);
        g_search = NULL;
        fail(GEZ_EOS_EVENT_LOBBY_FAILED, "Could not look for games", r);
        return;
    }
    EOS_LobbySearch_FindOptions fo;
    memset(&fo, 0, sizeof fo);
    fo.ApiVersion = EOS_LOBBYSEARCH_FIND_API_LATEST;
    fo.LocalUserId = g_user;
    p_EOS_LobbySearch_Find(g_search, &fo, NULL, on_find);
}

static void EOS_CALL on_left(const EOS_Lobby_LeaveLobbyCallbackInfo* d) { (void)d; }
static void EOS_CALL on_destroyed(const EOS_Lobby_DestroyLobbyCallbackInfo* d) { (void)d; }

void gez_eos_leave_lobby(void) {
    if (!g_user || !g_lobby_id[0]) return;
    if (g_is_lobby_owner) {
        EOS_Lobby_DestroyLobbyOptions o;
        memset(&o, 0, sizeof o);
        o.ApiVersion = EOS_LOBBY_DESTROYLOBBY_API_LATEST;
        o.LocalUserId = g_user;
        o.LobbyId = g_lobby_id;
        p_EOS_Lobby_DestroyLobby(g_lobby, &o, NULL, on_destroyed);
    } else {
        EOS_Lobby_LeaveLobbyOptions o;
        memset(&o, 0, sizeof o);
        o.ApiVersion = EOS_LOBBY_LEAVELOBBY_API_LATEST;
        o.LocalUserId = g_user;
        o.LobbyId = g_lobby_id;
        p_EOS_Lobby_LeaveLobby(g_lobby, &o, NULL, on_left);
    }
    EOS_P2P_CloseConnectionsOptions c;
    memset(&c, 0, sizeof c);
    c.ApiVersion = EOS_P2P_CLOSECONNECTIONS_API_LATEST;
    c.LocalUserId = g_user;
    c.SocketId = &g_socket;
    p_EOS_P2P_CloseConnections(g_p2p, &c);
    g_lobby_id[0] = 0;
    g_is_lobby_owner = 0;
}

// ---- Packets -----------------------------------------------------------

int gez_eos_send(const char* peer, const void* data, uint32_t length) {
    if (!g_user || length > EOS_P2P_MAX_PACKET_SIZE) return 0;
    EOS_P2P_SendPacketOptions o;
    memset(&o, 0, sizeof o);
    o.ApiVersion = EOS_P2P_SENDPACKET_API_LATEST;
    o.LocalUserId = g_user;
    o.RemoteUserId = p_EOS_ProductUserId_FromString(peer);
    o.SocketId = &g_socket;
    o.Channel = 0;
    o.DataLengthBytes = length;
    o.Data = data;
    o.bAllowDelayedDelivery = EOS_TRUE;
    o.Reliability = EOS_PR_ReliableOrdered;
    o.bDisableAutoAcceptConnection = EOS_FALSE;
    EOS_EResult r = p_EOS_P2P_SendPacket(g_p2p, &o);
    if (r != EOS_Success) {
        snprintf(g_error, sizeof g_error, "Could not send (%s)", result_text(r));
        return 0;
    }
    return 1;
}

int gez_eos_receive(char* peer_out, uint32_t peer_capacity, void* buffer, uint32_t capacity) {
    if (!g_user) return -1;
    EOS_P2P_GetNextReceivedPacketSizeOptions so;
    memset(&so, 0, sizeof so);
    so.ApiVersion = EOS_P2P_GETNEXTRECEIVEDPACKETSIZE_API_LATEST;
    so.LocalUserId = g_user;
    so.RequestedChannel = NULL;
    uint32_t size = 0;
    if (p_EOS_P2P_GetNextReceivedPacketSize(g_p2p, &so, &size) != EOS_Success) return -1;
    if (size > capacity) return -1;
    EOS_P2P_ReceivePacketOptions ro;
    memset(&ro, 0, sizeof ro);
    ro.ApiVersion = EOS_P2P_RECEIVEPACKET_API_LATEST;
    ro.LocalUserId = g_user;
    ro.MaxDataSizeBytes = capacity;
    ro.RequestedChannel = NULL;
    EOS_ProductUserId from = NULL;
    EOS_P2P_SocketId socket;
    memset(&socket, 0, sizeof socket);
    uint8_t channel = 0;
    uint32_t written = 0;
    if (p_EOS_P2P_ReceivePacket(g_p2p, &ro, &from, &socket, &channel, buffer, &written) != EOS_Success) return -1;
    user_to_string(from, peer_out, (int32_t)peer_capacity);
    return (int)written;
}

#endif

#ifdef GEZ_EOS
void gez_eos_shutdown(void) {
    if (!g_platform) return;
    p_EOS_Logging_SetCallback(NULL);
    p_EOS_Platform_Release(g_platform);
    g_platform = NULL;
    p_EOS_Shutdown();
}
#endif
