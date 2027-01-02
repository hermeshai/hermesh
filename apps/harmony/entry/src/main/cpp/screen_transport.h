// Pure C++ helpers for screen_napi.cpp: exit status decision and non-blocking outbound frame queue.
#pragma once

#include <condition_variable>
#include <cstdint>
#include <cstring>
#include <deque>
#include <mutex>
#include <string>
#include <vector>

inline std::string escapeScreenJson(const std::string &s) {
    std::string out;
    out.reserve(s.size());
    for (char c : s) {
        if (c == '"' || c == '\\') out.push_back('\\');
        if (c == '\n' || c == '\r') {
            out.push_back(' ');
        } else {
            out.push_back(c);
        }
    }
    return out;
}

// Decides the terminal JSON status emitted when the reader loop exits.
// Returns empty string when the session was closed explicitly by ScreenClose or already emitted fallback.
// Otherwise always reports {"phase":"failed","error":"..."} so UI never hangs in "Connecting…".
inline std::string decideScreenExitStatus(bool externalClosed, bool fallbackSent, const std::string &failReason) {
    if (externalClosed || fallbackSent) {
        return "";
    }
    const std::string reason = failReason.empty() ? "Connection lost" : failReason;
    return std::string("{\"phase\":\"failed\",\"error\":\"") + escapeScreenJson(reason) + "\"}";
}

// Thread-safe non-blocking outbound frame queue drained by a dedicated writer thread.
class ScreenWriteQueue {
public:
    static constexpr size_t kMaxPendingFrames = 256;

    static std::vector<uint8_t> encodeFrame(uint8_t kind, const uint8_t *payload, size_t len) {
        const uint32_t total = static_cast<uint32_t>(len + 1);
        std::vector<uint8_t> frame(5 + len);
        frame[0] = static_cast<uint8_t>((total >> 24) & 0xFF);
        frame[1] = static_cast<uint8_t>((total >> 16) & 0xFF);
        frame[2] = static_cast<uint8_t>((total >> 8) & 0xFF);
        frame[3] = static_cast<uint8_t>(total & 0xFF);
        frame[4] = kind;
        if (len > 0 && payload) {
            std::memcpy(frame.data() + 5, payload, len);
        }
        return frame;
    }

    bool enqueue(uint8_t kind, const uint8_t *payload, size_t len) {
        auto frame = encodeFrame(kind, payload, len);
        std::lock_guard<std::mutex> lk(mu_);
        if (closed_) return false;
        if (queue_.size() >= kMaxPendingFrames) {
            // Drop oldest frame under extreme backpressure instead of blocking UI thread.
            queue_.pop_front();
        }
        queue_.push_back(std::move(frame));
        cv_.notify_one();
        return true;
    }

    bool pop(std::vector<uint8_t> &out) {
        std::unique_lock<std::mutex> lk(mu_);
        cv_.wait(lk, [&]() { return closed_ || !queue_.empty(); });
        if (queue_.empty()) {
            return false;
        }
        out = std::move(queue_.front());
        queue_.pop_front();
        return true;
    }

    void close() {
        std::lock_guard<std::mutex> lk(mu_);
        closed_ = true;
        queue_.clear();
        cv_.notify_all();
    }

    bool isClosed() const {
        std::lock_guard<std::mutex> lk(mu_);
        return closed_;
    }

private:
    mutable std::mutex mu_;
    std::condition_variable cv_;
    std::deque<std::vector<uint8_t>> queue_;
    bool closed_ = false;
};
