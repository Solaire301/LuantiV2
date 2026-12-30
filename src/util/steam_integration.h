#pragma once

#include <string>

namespace steam_integration
{
	bool init();
	void shutdown();
	void run_callbacks();

	bool is_available();
	bool request_current_stats();
	bool unlock_achievement(const std::string &achievement_id);
}