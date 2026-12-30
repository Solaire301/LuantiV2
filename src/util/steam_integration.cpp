#include "steam_integration.h"

#include "log.h"

#ifdef HAVE_STEAMWORKS
#include <steam/steam_api.h>
#endif

namespace steam_integration
{

#ifdef HAVE_STEAMWORKS
static bool g_steam_initialized = false;
static bool g_stats_ready = false;

class SteamStatsCallbackHandler
{
public:
	SteamStatsCallbackHandler()
		: m_userStatsReceived(this, &SteamStatsCallbackHandler::onUserStatsReceived),
		  m_userStatsStored(this, &SteamStatsCallbackHandler::onUserStatsStored)
	{
	}

	void onUserStatsReceived(UserStatsReceived_t *pCallback)
	{
		if (!pCallback)
			return;

		if (pCallback->m_eResult == k_EResultOK) {
			actionstream << "[Steam] User stats received successfully" << std::endl;
			g_stats_ready = true;
		} else {
			warningstream << "[Steam] User stats receive failed with result: "
				<< pCallback->m_eResult << std::endl;
			g_stats_ready = false;
		}
	}

	void onUserStatsStored(UserStatsStored_t *pCallback)
	{
		if (!pCallback)
			return;

		if (pCallback->m_eResult == k_EResultOK) {
			actionstream << "[Steam] User stats stored successfully" << std::endl;
		} else {
			warningstream << "[Steam] User stats store failed with result: "
				<< pCallback->m_eResult << std::endl;
		}
	}

private:
	CCallback<SteamStatsCallbackHandler, UserStatsReceived_t, false> m_userStatsReceived;
	CCallback<SteamStatsCallbackHandler, UserStatsStored_t, false> m_userStatsStored;
};

static SteamStatsCallbackHandler g_callback_handler;
#endif

bool init()
{
#ifdef HAVE_STEAMWORKS
	if (g_steam_initialized)
		return true;

	if (!SteamAPI_Init()) {
		warningstream << "[Steam] SteamAPI_Init() failed in steam_integration::init()" << std::endl;
		return false;
	}

	g_steam_initialized = true;
	actionstream << "[Steam] SteamAPI_Init() succeeded in steam_integration::init()" << std::endl;

	request_current_stats();
	run_callbacks();
	return true;
#else
	return false;
#endif
}

void shutdown()
{
#ifdef HAVE_STEAMWORKS
	if (!g_steam_initialized)
		return;

	SteamAPI_Shutdown();
	g_steam_initialized = false;
	g_stats_ready = false;
	actionstream << "[Steam] SteamAPI_Shutdown()" << std::endl;
#endif
}

void run_callbacks()
{
#ifdef HAVE_STEAMWORKS
	if (g_steam_initialized)
		SteamAPI_RunCallbacks();
#endif
}

bool is_available()
{
#ifdef HAVE_STEAMWORKS
	return g_steam_initialized;
#else
	return false;
#endif
}

bool request_current_stats()
{
#ifdef HAVE_STEAMWORKS
	if (!g_steam_initialized || !SteamUserStats() || !SteamUser()) {
		warningstream << "[Steam] request_current_stats() failed: Steam not initialized or interfaces unavailable" << std::endl;
		return false;
	}

	bool ok = SteamUserStats()->RequestUserStats(SteamUser()->GetSteamID());
	if (!ok) {
		warningstream << "[Steam] RequestUserStats() returned false" << std::endl;
		return false;
	}

	actionstream << "[Steam] RequestUserStats() sent" << std::endl;
	return true;
#else
	return false;
#endif
}

bool unlock_achievement(const std::string &achievement_id)
{
#ifdef HAVE_STEAMWORKS
	if (!g_steam_initialized || !SteamUserStats()) {
		warningstream << "[Steam] unlock_achievement failed: Steam not initialized or SteamUserStats unavailable" << std::endl;
		return false;
	}

	run_callbacks();

	if (!g_stats_ready) {
		warningstream << "[Steam] unlock_achievement failed: stats not ready yet for " << achievement_id << std::endl;
		return false;
	}

	bool already_unlocked = false;
	if (SteamUserStats()->GetAchievement(achievement_id.c_str(), &already_unlocked) && already_unlocked) {
		actionstream << "[Steam] Achievement already unlocked: " << achievement_id << std::endl;
		return true;
	}

	if (!SteamUserStats()->SetAchievement(achievement_id.c_str())) {
		warningstream << "[Steam] SetAchievement failed for: " << achievement_id << std::endl;
		return false;
	}

	if (!SteamUserStats()->StoreStats()) {
		warningstream << "[Steam] StoreStats failed after unlocking: " << achievement_id << std::endl;
		return false;
	}

	actionstream << "[Steam] Achievement unlocked: " << achievement_id << std::endl;
	return true;
#else
	(void)achievement_id;
	return false;
#endif
}

} // namespace steam_integration