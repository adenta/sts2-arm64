// libsteam_api.so shim for Slay the Spire 2 on arm64.
// The game's Steamworks.NET was built against an older SDK than the Frame's arm64 libsteam_api.
// These are the flat-API functions it imports that the newer library dropped. Everything else
// resolves through DT_NEEDED libsteam_apX.so (the real library, soname renamed to keep the length).
// Steamworks.NET's CSteamAPIContext.Init() fails on NULL interfaces, so the two dropped interface
// getters return a dummy object; its methods are stubs here too. The list = Steamworks.NET's
// imports minus the real library's exports (docs/HOW_IT_WORKS.md).
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static const char *map_version(const char *v);
static uint64_t dummy_interface[8];
#define STUB(name) uint64_t name(void) { return 0; }
#define IFACE(name) void *name(void) { return dummy_interface; }

STUB(SteamAPI_CheckCallbackRegistered_t)
IFACE(SteamAPI_ISteamClient_GetISteamGameSearch)
IFACE(SteamAPI_ISteamClient_GetISteamMusicRemote)
STUB(SteamAPI_ISteamFriends_GetUserRestrictions)
STUB(SteamAPI_ISteamFriends_SetPersonaName)
STUB(SteamAPI_ISteamGameSearch_AcceptGame)
STUB(SteamAPI_ISteamGameSearch_AddGameSearchParams)
STUB(SteamAPI_ISteamGameSearch_CancelRequestPlayersForGame)
STUB(SteamAPI_ISteamGameSearch_DeclineGame)
STUB(SteamAPI_ISteamGameSearch_EndGame)
STUB(SteamAPI_ISteamGameSearch_EndGameSearch)
STUB(SteamAPI_ISteamGameSearch_HostConfirmGameStart)
STUB(SteamAPI_ISteamGameSearch_RequestPlayersForGame)
STUB(SteamAPI_ISteamGameSearch_RetrieveConnectionDetails)
STUB(SteamAPI_ISteamGameSearch_SearchForGameSolo)
STUB(SteamAPI_ISteamGameSearch_SearchForGameWithLobby)
STUB(SteamAPI_ISteamGameSearch_SetConnectionDetails)
STUB(SteamAPI_ISteamGameSearch_SetGameHostParams)
STUB(SteamAPI_ISteamGameSearch_SubmitPlayerResult)
STUB(SteamAPI_ISteamMusicRemote_BActivationSuccess)
STUB(SteamAPI_ISteamMusicRemote_BIsCurrentMusicRemote)
STUB(SteamAPI_ISteamMusicRemote_CurrentEntryDidChange)
STUB(SteamAPI_ISteamMusicRemote_CurrentEntryIsAvailable)
STUB(SteamAPI_ISteamMusicRemote_CurrentEntryWillChange)
STUB(SteamAPI_ISteamMusicRemote_DeregisterSteamMusicRemote)
STUB(SteamAPI_ISteamMusicRemote_EnableLooped)
STUB(SteamAPI_ISteamMusicRemote_EnablePlayNext)
STUB(SteamAPI_ISteamMusicRemote_EnablePlayPrevious)
STUB(SteamAPI_ISteamMusicRemote_EnablePlaylists)
STUB(SteamAPI_ISteamMusicRemote_EnableQueue)
STUB(SteamAPI_ISteamMusicRemote_EnableShuffled)
STUB(SteamAPI_ISteamMusicRemote_PlaylistDidChange)
STUB(SteamAPI_ISteamMusicRemote_PlaylistWillChange)
STUB(SteamAPI_ISteamMusicRemote_QueueDidChange)
STUB(SteamAPI_ISteamMusicRemote_QueueWillChange)
STUB(SteamAPI_ISteamMusicRemote_RegisterSteamMusicRemote)
STUB(SteamAPI_ISteamMusicRemote_ResetPlaylistEntries)
STUB(SteamAPI_ISteamMusicRemote_ResetQueueEntries)
STUB(SteamAPI_ISteamMusicRemote_SetCurrentPlaylistEntry)
STUB(SteamAPI_ISteamMusicRemote_SetCurrentQueueEntry)
STUB(SteamAPI_ISteamMusicRemote_SetDisplayName)
STUB(SteamAPI_ISteamMusicRemote_SetPNGIcon_64x64)
STUB(SteamAPI_ISteamMusicRemote_SetPlaylistEntry)
STUB(SteamAPI_ISteamMusicRemote_SetQueueEntry)
STUB(SteamAPI_ISteamMusicRemote_UpdateCurrentEntryCoverArt)
STUB(SteamAPI_ISteamMusicRemote_UpdateCurrentEntryElapsedSeconds)
STUB(SteamAPI_ISteamMusicRemote_UpdateCurrentEntryText)
STUB(SteamAPI_ISteamMusicRemote_UpdateLooped)
STUB(SteamAPI_ISteamMusicRemote_UpdatePlaybackStatus)
STUB(SteamAPI_ISteamMusicRemote_UpdateShuffled)
STUB(SteamAPI_ISteamMusicRemote_UpdateVolume)
STUB(SteamAPI_ISteamNetworkingConnectionSignaling_Release)
STUB(SteamAPI_ISteamNetworkingConnectionSignaling_SendSignal)
STUB(SteamAPI_ISteamNetworkingSignalingRecvContext_OnConnectRequest)
STUB(SteamAPI_ISteamNetworkingSignalingRecvContext_SendRejectionSignal)
STUB(SteamAPI_ISteamRemotePlay_BStartRemotePlayTogether)
STUB(SteamAPI_ISteamTimeline_AddTimelineEvent)
STUB(SteamAPI_ISteamTimeline_ClearTimelineStateDescription)
STUB(SteamAPI_ISteamTimeline_SetTimelineStateDescription)
STUB(SteamAPI_ISteamUserStats_RequestCurrentStats)
STUB(SteamAPI_ISteamUtils_IsSteamRunningOnSteamDeck)
STUB(SteamAPI_SteamNetworkingIdentity_GetStadiaID)
STUB(SteamAPI_SteamNetworkingIdentity_SetStadiaID)

// Steamworks.NET's InitEx passes its interface-version list, starting with "SteamClient021".
// The newer libsteam_api checks each entry with steamclient's Steam_IsKnownInterface(), and the
// Frame's arm64 steamclient answers 0 for every SteamClient0xx (CreateInterface still serves them),
// so init fails with "No SteamClient021". Drop SteamClient entries from the list, then forward.
int SteamInternal_SteamAPI_Init(const char *versions, char *err_msg)
{
	static int (*real)(const char *, char *);
	if (!real)
	{
		void *h = dlopen("libsteam_apX.so", RTLD_NOW | RTLD_NOLOAD);
		if (h) real = (int (*)(const char *, char *))dlsym(h, "SteamInternal_SteamAPI_Init");
	}
	if (!real)
	{
		if (err_msg) strcpy(err_msg, "steam shim: real SteamInternal_SteamAPI_Init not found");
		return 1;
	}
	char list[8192], *out = list;
	for (const char *p = versions; p && *p; p += strlen(p) + 1)
	{
		size_t n = strlen(p) + 1;
		if (!strncmp(p, "SteamClient", 11) || out + n >= list + sizeof(list) - 1) continue;
		memcpy(out, p, n);
		out += n;
	}
	*out = 0;
	int r = real(list, err_msg);
	fprintf(stderr, "steam shim: SteamInternal_SteamAPI_Init -> %d%s%s\n", r, err_msg && *err_msg ? ": " : "", err_msg ? err_msg : "");
	return r;
}

// Same check again: Steamworks.NET gets its ISteamClient via SteamInternal_CreateInterface("SteamClient021"),
// which the newer libsteam_api refuses. steamclient.so's own CreateInterface serves it, so on a NULL for a
// SteamClient version ask the already-loaded steamclient.so directly (found via dl_iterate_phdr).
#include <link.h>

static int find_steamclient(struct dl_phdr_info *info, size_t size, void *data)
{
	size_t n = strlen(info->dlpi_name);
	if (n >= 15 && !strcmp(info->dlpi_name + n - 15, "/steamclient.so"))
	{
		*(const char **)data = info->dlpi_name;
		return 1;
	}
	return 0;
}

void *SteamInternal_CreateInterface(const char *version)
{
	static void *(*real)(const char *);
	if (!real)
	{
		void *h = dlopen("libsteam_apX.so", RTLD_NOW | RTLD_NOLOAD);
		if (h) real = (void *(*)(const char *))dlsym(h, "SteamInternal_CreateInterface");
	}
	if (version && !strncmp(version, "SteamClient", 11)) version = map_version(version);
	void *p = real ? real(version) : NULL;
	if (!p && version && !strncmp(version, "SteamClient", 11))
	{
		const char *path = NULL;
		dl_iterate_phdr(find_steamclient, &path);
		void *h = path ? dlopen(path, RTLD_NOW | RTLD_NOLOAD) : NULL;
		void *(*ci)(const char *, int *) = h ? (void *(*)(const char *, int *))dlsym(h, "CreateInterface") : NULL;
		p = ci ? ci(version, NULL) : NULL;
		fprintf(stderr, "steam shim: %s via %s -> %p\n", version, path ? path : "(steamclient.so not loaded)", p);
	}
	return p;
}

// ---- interface versions: hand out the versions this libsteam_api was built for ----
// Steamworks.NET asks for older interface versions (SteamClient021, SteamUtils010, ...), but this
// library's flat SteamAPI_ISteamX_* functions assume its own versions' vtables. Mismatched objects call
// the wrong slots (GetISteamHTTP on a SteamClient021 object returned NULL). So every version string
// that reaches steamclient is swapped for the library's own one with the same prefix.
static const char *lib_versions[] = {
	"STEAMAPPS_INTERFACE_VERSION009", "STEAMHTMLSURFACE_INTERFACE_VERSION_005", "STEAMHTTP_INTERFACE_VERSION003",
	"STEAMINVENTORY_INTERFACE_V003", "STEAMMUSIC_INTERFACE_VERSION001", "STEAMPARENTALSETTINGS_INTERFACE_VERSION001",
	"STEAMREMOTEPLAY_INTERFACE_VERSION004", "STEAMREMOTESTORAGE_INTERFACE_VERSION016", "STEAMSCREENSHOTS_INTERFACE_VERSION003",
	"STEAMTIMELINE_INTERFACE_V004", "STEAMUGC_INTERFACE_VERSION021", "STEAMUSERSTATS_INTERFACE_VERSION013",
	"STEAMVIDEO_INTERFACE_V007", "SteamClient023", "SteamController008", "SteamFriends018", "SteamInput007",
	"SteamMatchMaking009", "SteamMatchMakingServers003", "SteamNetworking006", "SteamNetworkingMessages002",
	"SteamNetworkingSockets013", "SteamNetworkingUtils004", "SteamParties002", "SteamUser023", "SteamUtils011", 0 };

static size_t prefix_len(const char *v)
{
	size_t n = strlen(v);
	while (n && v[n - 1] >= '0' && v[n - 1] <= '9') n--;
	return n;
}

static const char *map_version(const char *v)
{
	size_t n = prefix_len(v);
	for (int i = 0; lib_versions[i]; i++)
		if (prefix_len(lib_versions[i]) == n && !strncmp(lib_versions[i], v, n))
		{
			if (strcmp(lib_versions[i], v)) fprintf(stderr, "steam shim: %s -> %s\n", v, lib_versions[i]);
			return lib_versions[i];
		}
	return v;
}

// a version-string argument, as opposed to a small HSteamUser/HSteamPipe handle
static void *map_arg(void *a)
{
	const char *s = a;
	return (uintptr_t)a > 0x100000 && (s[0] == 'S') ? (void *)map_version(s) : a;
}

static void *real_sym(const char *name)
{
	void *h = dlopen("libsteam_apX.so", RTLD_NOW | RTLD_NOLOAD);
	return h ? dlsym(h, name) : NULL;
}

#define MAPPED(name) \
	void *name(void *a, void *b, void *c, void *d) \
	{ \
		static void *(*f)(void *, void *, void *, void *); \
		if (!f) f = (void *(*)(void *, void *, void *, void *))real_sym(#name); \
		void *r = f ? f(a, b, map_arg(c), map_arg(d)) : NULL; \
		if (!r) fprintf(stderr, "steam shim: %s -> NULL\n", #name); \
		return r; \
	}

MAPPED(SteamAPI_ISteamClient_GetISteamApps)
MAPPED(SteamAPI_ISteamClient_GetISteamController)
MAPPED(SteamAPI_ISteamClient_GetISteamFriends)
MAPPED(SteamAPI_ISteamClient_GetISteamGenericInterface)
MAPPED(SteamAPI_ISteamClient_GetISteamHTMLSurface)
MAPPED(SteamAPI_ISteamClient_GetISteamHTTP)
MAPPED(SteamAPI_ISteamClient_GetISteamInput)
MAPPED(SteamAPI_ISteamClient_GetISteamInventory)
MAPPED(SteamAPI_ISteamClient_GetISteamMatchmaking)
MAPPED(SteamAPI_ISteamClient_GetISteamMatchmakingServers)
MAPPED(SteamAPI_ISteamClient_GetISteamMusic)
MAPPED(SteamAPI_ISteamClient_GetISteamNetworking)
MAPPED(SteamAPI_ISteamClient_GetISteamParentalSettings)
MAPPED(SteamAPI_ISteamClient_GetISteamParties)
MAPPED(SteamAPI_ISteamClient_GetISteamRemotePlay)
MAPPED(SteamAPI_ISteamClient_GetISteamRemoteStorage)
MAPPED(SteamAPI_ISteamClient_GetISteamScreenshots)
MAPPED(SteamAPI_ISteamClient_GetISteamUGC)
MAPPED(SteamAPI_ISteamClient_GetISteamUser)
MAPPED(SteamAPI_ISteamClient_GetISteamUserStats)
MAPPED(SteamAPI_ISteamClient_GetISteamUtils)
MAPPED(SteamAPI_ISteamClient_GetISteamVideo)
