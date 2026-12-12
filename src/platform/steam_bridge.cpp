#include "platform/steam_bridge.hpp"

#include <string>

#if defined(WAG_HAVE_STEAM)
#include <steam/steam_api.h>
#endif

namespace wag::platform::steam {
namespace {

bool g_initialized = false;

#if defined(WAG_HAVE_STEAM)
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

bool overlay_active() noexcept {
    // 回调接入前先保持安全值；后续由 GameOverlayActivated_t 更新。
    return false;
}

} // namespace wag::platform::steam
