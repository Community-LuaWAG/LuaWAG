#pragma once

#include <cstdint>
#include <string>

namespace wag::platform::steam {

struct init_result {
    bool ok = false;
    std::string error;
};

/// Steam 构建中初始化 Steamworks。
/// 非 Steam 构建返回 {false, "非 Steam 构建"}，但调用方不应调用它。
init_result initialize();

void shutdown();

/// 主循环内的回调泵；非 Steam 构建为空实现。
void pump();

[[nodiscard]] bool initialized() noexcept;

[[nodiscard]] bool overlay_active() noexcept;

[[nodiscard]] std::string user_id();
[[nodiscard]] std::string user_name();

[[nodiscard]] bool achievement_unlock(const std::string& name);
[[nodiscard]] bool achievement_is_unlocked(const std::string& name,
                                           bool& unlocked);
[[nodiscard]] bool stat_set_int(const std::string& name, std::int32_t value);
[[nodiscard]] bool stat_get_int(const std::string& name, std::int32_t& value);
[[nodiscard]] bool store_stats();

} // namespace wag::platform::steam
