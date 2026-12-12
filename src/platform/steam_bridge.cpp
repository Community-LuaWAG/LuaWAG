#include "platform/steam_bridge.hpp"

#include <memory>
#include <string>

#if defined(WAG_HAVE_STEAM)
#include <steam/steam_api.h>
#endif

namespace wag::platform::steam {
namespace {

bool g_initialized = false;
bool g_overlay_active = false;

#if defined(WAG_HAVE_STEAM)
class overlay_callback {
public:
    STEAM_CALLBACK(overlay_callback, OnGameOverlayActivated,
                   GameOverlayActivated_t);
};

void overlay_callback::OnGameOverlayActivated(
    GameOverlayActivated_t* callback) {
    g_overlay_active = callback != nullptr && callback->m_bActive != 0;
}

std::unique_ptr<overlay_callback> g_overlay_callback;

class stats_callback {
public:
    STEAM_CALLBACK(stats_callback, OnUserStatsReceived, UserStatsReceived_t);
};

void stats_callback::OnUserStatsReceived(UserStatsReceived_t* callback) {
    // 结果只用于诊断；API 调用本身仍以 Steam 的返回值为准。
    (void)callback;
}

std::unique_ptr<stats_callback> g_stats_callback;

std::string init_error_text(ESteamAPIInitResult result, const SteamErrMsg& err) {
    if (err[0] != '\0') {
        return std::string(err);
    }

    switch (result) {
    case k_ESteamAPIInitResult_NoSteamClient:
        return "Steam 客户端未运行或无法连接";
    case k_ESteamAPIInitResult_VersionMismatch:
        return "Steamworks 接口 / 版本不匹配";
    case k_ESteamAPIInitResult_FailedGeneric:
        return "SteamAPI_Init 失败（未知错误）";
    case k_ESteamAPIInitResult_OK:
        return {};
    default:
        return "未知错误";
    }
}
#endif

} // namespace

init_result initialize() {
#if defined(WAG_HAVE_STEAM)
    if (g_initialized) {
        return {true, {}};
    }

    SteamErrMsg err{};
    const ESteamAPIInitResult result = SteamAPI_InitEx(&err);
    if (result == k_ESteamAPIInitResult_OK) {
        g_initialized = true;
        g_overlay_active = false;
        g_overlay_callback = std::make_unique<overlay_callback>();
        g_stats_callback = std::make_unique<stats_callback>();
        return {true, {}};
    }

    return {false, init_error_text(result, err)};
#else
    return {false, "非 Steam 构建"};
#endif
}

void shutdown() {
#if defined(WAG_HAVE_STEAM)
    if (g_initialized) {
        g_stats_callback.reset();
        g_overlay_callback.reset();
        g_overlay_active = false;
        SteamAPI_Shutdown();
        g_initialized = false;
    }
#endif
}

void pump() {
#if defined(WAG_HAVE_STEAM)
    if (g_initialized) {
        SteamAPI_RunCallbacks();
    }
#endif
}

bool initialized() noexcept { return g_initialized; }

bool overlay_active() noexcept { return g_overlay_active; }

std::string user_id() {
#if defined(WAG_HAVE_STEAM)
    if (g_initialized) {
        const CSteamID id = SteamUser()->GetSteamID();
        return std::to_string(id.ConvertToUint64());
    }
#endif
    return {};
}

std::string user_name() {
#if defined(WAG_HAVE_STEAM)
    if (g_initialized) {
        const char* name = SteamFriends()->GetPersonaName();
        return name != nullptr ? std::string(name) : std::string();
    }
#endif
    return {};
}

bool achievement_unlock(const std::string& name) {
#if defined(WAG_HAVE_STEAM)
    return g_initialized && !name.empty() &&
           SteamUserStats()->SetAchievement(name.c_str());
#else
    (void)name;
    return false;
#endif
}

bool achievement_is_unlocked(const std::string& name, bool& unlocked) {
#if defined(WAG_HAVE_STEAM)
    unlocked = false;
    if (!g_initialized || name.empty()) {
        return false;
    }
    bool achieved = false;
    if (!SteamUserStats()->GetAchievement(name.c_str(), &achieved)) {
        return false;
    }
    unlocked = achieved;
    return true;
#else
    (void)name;
    unlocked = false;
    return false;
#endif
}

bool stat_set_int(const std::string& name, std::int32_t value) {
#if defined(WAG_HAVE_STEAM)
    return g_initialized && !name.empty() &&
           SteamUserStats()->SetStat(name.c_str(), value);
#else
    (void)name;
    (void)value;
    return false;
#endif
}

bool stat_get_int(const std::string& name, std::int32_t& value) {
#if defined(WAG_HAVE_STEAM)
    value = 0;
    if (!g_initialized || name.empty()) {
        return false;
    }
    std::int32_t got = 0;
    if (!SteamUserStats()->GetStat(name.c_str(), &got)) {
        return false;
    }
    value = got;
    return true;
#else
    (void)name;
    value = 0;
    return false;
#endif
}

bool store_stats() {
#if defined(WAG_HAVE_STEAM)
    return g_initialized && SteamUserStats()->StoreStats();
#else
    return false;
#endif
}

} // namespace wag::platform::steam
