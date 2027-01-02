// Computer Control transport & hardware H.264 decoder for HarmonyOS:
//   - Connects to the core's abstract Unix socket (@hermesh-screen-*) and verifies SO_PEERCRED
//     (peer PID == getpid() && peer UID == getuid()) BEFORE sending the secret Bearer token.
//   - Upgrades to hermesh-screen bidirectional binary framing ('v', 'g', 'e', 'p' in; 'i', 'm', 'k' out).
//   - Binds OH_VideoDecoder ("video/avc") directly to XComponent's OHNativeWindow* with low-latency mode
//     and automatic standard-mode fallback.
#include "napi_common.h"
#include "screen_parts.h"
#include "screen_transport.h"
#include <native_buffer/native_buffer.h>
#include <poll.h>
#include <ace/xcomponent/native_interface_xcomponent.h>
#include <native_window/external_window.h>
#include <multimedia/player_framework/native_avcodec_videodecoder.h>
#include <multimedia/player_framework/native_avcodec_base.h>
#include <multimedia/player_framework/native_avformat.h>
#include <multimedia/player_framework/native_avbuffer.h>

#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdio>
#include <cstring>
#include <deque>
#include <functional>
#include <memory>
#include <mutex>
#include <pthread.h>
#include <sstream>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <unordered_map>

namespace {

static std::mutex g_surfaceMu;
static OHNativeWindow *g_surfaceWindow = nullptr;
static std::atomic<uint64_t> g_surfaceGen{0};

static void OnSurfaceCreatedCB(OH_NativeXComponent *, void *window) {
    std::lock_guard<std::mutex> lk(g_surfaceMu);
    g_surfaceWindow = static_cast<OHNativeWindow *>(window);
    g_surfaceGen.fetch_add(1);
}

static void OnSurfaceChangedCB(OH_NativeXComponent *, void *window) {
    std::lock_guard<std::mutex> lk(g_surfaceMu);
    g_surfaceWindow = static_cast<OHNativeWindow *>(window);
}

static void OnSurfaceDestroyedCB(OH_NativeXComponent *, void *) {
    std::lock_guard<std::mutex> lk(g_surfaceMu);
    g_surfaceWindow = nullptr;
    g_surfaceGen.fetch_add(1);
}

static void DispatchTouchEventCB(OH_NativeXComponent *, void *) {}

static OH_NativeXComponent_Callback g_xcCallback = {
    .OnSurfaceCreated = OnSurfaceCreatedCB,
    .OnSurfaceChanged = OnSurfaceChangedCB,
    .OnSurfaceDestroyed = OnSurfaceDestroyedCB,
    .DispatchTouchEvent = DispatchTouchEventCB,
};

static bool presentParts(const ScreenParts &parts) {
    OHNativeWindow *win;
    {
        std::lock_guard<std::mutex> lk(g_surfaceMu);
        win = g_surfaceWindow;
        if (!win || OH_NativeWindow_NativeObjectReference(win) != 0) return false;
    }
    OHNativeWindowBuffer *buf = nullptr;
    int fence = -1;
    const uint64_t usage = NATIVEBUFFER_USAGE_CPU_WRITE | NATIVEBUFFER_USAGE_HW_TEXTURE;
    bool ok = OH_NativeWindow_NativeWindowHandleOpt(win, SET_BUFFER_GEOMETRY, parts.width, parts.height) == 0 &&
              OH_NativeWindow_NativeWindowHandleOpt(win, SET_FORMAT, NATIVEBUFFER_PIXEL_FMT_RGBA_8888) == 0 &&
              OH_NativeWindow_NativeWindowHandleOpt(win, SET_USAGE, usage) == 0 &&
              OH_NativeWindow_NativeWindowRequestBuffer(win, &buf, &fence) == 0;
    if (fence >= 0) {
        pollfd wait{fence, POLLIN, 0};
        ok = ok && poll(&wait, 1, 250) > 0 && (wait.revents & POLLIN);
        ::close(fence);
    }
    if (ok) {
        const auto *handle = OH_NativeWindow_GetBufferHandleFromNative(buf);
        OH_NativeBuffer *buffer = nullptr;
        void *data = nullptr;
        ok = handle && handle->format == NATIVEBUFFER_PIXEL_FMT_RGBA_8888 &&
             handle->stride >= parts.width * 4 && int64_t(handle->stride) * parts.height <= handle->size &&
             OH_NativeBuffer_FromNativeWindowBuffer(buf, &buffer) == 0 &&
             OH_NativeBuffer_Map(buffer, &data) == 0;
        if (ok) {
            parts.draw(static_cast<uint8_t *>(data), handle->stride);
            OH_NativeBuffer_Unmap(buffer);
            ok = OH_NativeWindow_NativeWindowFlushBuffer(win, buf, -1, Region{}) == 0;
        }
    }
    if (!ok && buf) OH_NativeWindow_NativeWindowAbortBuffer(win, buf);
    OH_NativeWindow_NativeObjectUnreference(win);
    return ok;
}

struct AvcDecoder {
    OH_AVCodec *dec = nullptr;
    std::mutex qMu;
    std::condition_variable qCv;
    std::deque<uint32_t> freeIn;
    std::deque<OH_AVBuffer *> freeBuf;
    bool running = false;
    bool partsMode = false;
    std::atomic<bool> errorFlag{false};
    uint64_t surfaceGen = 0;
    std::vector<uint8_t> lastSps;
    OH_AVBuffer *output = nullptr;
    uint32_t outputIndex = 0;
    ScreenParts parts;
    std::function<void()> onFirstFrame;

    static std::vector<uint8_t> extractSps(const uint8_t *data, size_t len) {
        std::vector<uint8_t> sps;
        size_t i = 0;
        while (i + 4 < len) {
            size_t sc = 0;
            if (data[i] == 0 && data[i + 1] == 0 && data[i + 2] == 1) {
                sc = 3;
            } else if (i + 4 < len && data[i] == 0 && data[i + 1] == 0 && data[i + 2] == 0 && data[i + 3] == 1) {
                sc = 4;
            } else {
                i++;
                continue;
            }
            size_t nalStart = i + sc;
            if (nalStart >= len) break;
            size_t nalEnd = nalStart + 1;
            while (nalEnd + 3 <= len) {
                if (data[nalEnd] == 0 && data[nalEnd + 1] == 0 &&
                    (data[nalEnd + 2] == 1 || (nalEnd + 3 < len && data[nalEnd + 2] == 0 && data[nalEnd + 3] == 1))) {
                    break;
                }
                nalEnd++;
            }
            if (nalEnd + 3 > len) nalEnd = len;
            if ((data[nalStart] & 0x1F) == 7 && nalEnd > nalStart) {
                sps.assign(data + nalStart, data + nalEnd);
                return sps;
            }
            i = nalEnd;
        }
        return sps;
    }

    static void OnError(OH_AVCodec *, int32_t, void *userData) {
        auto *self = static_cast<AvcDecoder *>(userData);
        if (!self) return;
        self->errorFlag.store(true);
        std::lock_guard<std::mutex> lk(self->qMu);
        self->running = false;
        self->qCv.notify_all();
    }
    static void OnStreamChanged(OH_AVCodec *, OH_AVFormat *, void *) {}
    static void OnNeedInputBuffer(OH_AVCodec *, uint32_t index, OH_AVBuffer *buffer, void *userData) {
        auto *self = static_cast<AvcDecoder *>(userData);
        std::lock_guard<std::mutex> lk(self->qMu);
        self->freeIn.push_back(index);
        self->freeBuf.push_back(buffer);
        self->qCv.notify_one();
    }
    static void OnNewOutputBuffer(OH_AVCodec *codec, uint32_t index, OH_AVBuffer *buffer, void *context) {
        auto *self = static_cast<AvcDecoder *>(context);
        if (!self->partsMode) {
            OH_VideoDecoder_RenderOutputBuffer(codec, index);
            if (self->onFirstFrame) self->onFirstFrame();
            return;
        }
        // Only one picture is submitted at a time. The worker must apply its
        // mask before processing any subsequent save/restore message.
        std::lock_guard<std::mutex> lk(self->qMu);
        self->output = buffer;
        self->outputIndex = index;
        self->qCv.notify_one();
    }

    bool start(bool flow = false) {
        partsMode = flow;
        errorFlag.store(false);
        {
            std::lock_guard<std::mutex> lk(qMu);
            freeIn.clear();
            freeBuf.clear();
            output = nullptr;
            outputIndex = 0;
        }
        OHNativeWindow *win = nullptr;
        {
            std::lock_guard<std::mutex> lk(g_surfaceMu);
            win = g_surfaceWindow;
            surfaceGen = g_surfaceGen.load();
        }
        if (!flow && !win) return false;
        dec = OH_VideoDecoder_CreateByMime(OH_AVCODEC_MIMETYPE_VIDEO_AVC);
        if (!dec) return false;

        OH_AVCodecCallback cb = {OnError, OnStreamChanged, OnNeedInputBuffer, OnNewOutputBuffer};
        OH_VideoDecoder_RegisterCallback(dec, cb, this);

        auto configure = [&](bool lowLatency) -> bool {
            OH_AVFormat *fmt = OH_AVFormat_Create();
            OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_WIDTH, 1920);
            OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_HEIGHT, 1080);
            OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_PIXEL_FORMAT, AV_PIXEL_FORMAT_NV12);
            if (lowLatency) {
                OH_AVFormat_SetIntValue(fmt, OH_MD_KEY_VIDEO_ENABLE_LOW_LATENCY, 1);
            }
            int32_t rc = OH_VideoDecoder_Configure(dec, fmt);
            OH_AVFormat_Destroy(fmt);
            return rc == AV_ERR_OK;
        };

        if (!configure(true) && !configure(false)) {
            OH_VideoDecoder_Destroy(dec);
            dec = nullptr;
            return false;
        }
        if (win && !flow) {
            OH_VideoDecoder_SetSurface(dec, win);
        }
        if (OH_VideoDecoder_Prepare(dec) != AV_ERR_OK || OH_VideoDecoder_Start(dec) != AV_ERR_OK) {
            OH_VideoDecoder_Destroy(dec);
            dec = nullptr;
            return false;
        }
        running = true;
        return true;
    }

    bool feed(const uint8_t *annexB, size_t len, bool isKey) {
        if (!running || !dec || len == 0 || errorFlag.load()) return false;
        uint32_t idx = 0;
        OH_AVBuffer *buf = nullptr;
        {
            std::unique_lock<std::mutex> lk(qMu);
            if (!qCv.wait_for(lk, std::chrono::milliseconds(150), [&]() { return !freeIn.empty() || !running || errorFlag.load(); })) {
                return false;
            }
            if (!running || errorFlag.load() || freeIn.empty()) return false;
            idx = freeIn.front();
            buf = freeBuf.front();
            freeIn.pop_front();
            freeBuf.pop_front();
        }
        uint8_t *dst = OH_AVBuffer_GetAddr(buf);
        int32_t cap = OH_AVBuffer_GetCapacity(buf);
        if (!dst || cap < static_cast<int32_t>(len)) return false;
        memcpy(dst, annexB, len);
        OH_AVCodecBufferAttr attr = {};
        attr.pts = 0;
        attr.size = static_cast<int32_t>(len);
        attr.offset = 0;
        attr.flags = isKey ? AVCODEC_BUFFER_FLAGS_SYNC_FRAME : AVCODEC_BUFFER_FLAGS_NONE;
        OH_AVBuffer_SetBufferAttr(buf, &attr);
        return OH_VideoDecoder_PushInputBuffer(dec, idx) == AV_ERR_OK;
    }

    bool takeParts(const uint8_t *msg, size_t size) {
        if (size < 13) return false;
        if (*msg == 's' || *msg == 'r') {
            return size >= 14 && parts.page(*msg, msg[13]) && (*msg == 's' || presentParts(parts));
        }
        uint32_t mask = (uint32_t(msg[10]) << 16) | (uint32_t(msg[11]) << 8) | msg[12];
        if (*msg == 'w') {
            return !parts.preview(msg + 13, size - 13, mask) || presentParts(parts);
        }
        if (*msg != 'p') return true;
        bool key = size > 17 && (msg[17] & 31) == 7;
        // A new SPS means the stream/resolution changed: rebuild the decoder before feeding the keyframe.
        if (key) {
            auto sps = extractSps(msg + 13, size - 13);
            if (!sps.empty()) {
                if (running && !lastSps.empty() && sps != lastSps) {
                    stop();
                }
                lastSps = std::move(sps);
            }
        }
        if (!running) {
            // Wait for a keyframe in parts mode instead of falling back to the standard stream.
            if (!key) return true;
            if (!start(true)) return false;
        }
        if (!partsMode || !feed(msg + 13, size - 13, key)) {
            stop();
            lastSps.clear();
            return false;
        }
        std::unique_lock<std::mutex> lock(qMu);
        if (!qCv.wait_for(lock, std::chrono::milliseconds(800), [&] { return output != nullptr; })) return false;
        auto *buf = output;
        uint32_t index = outputIndex;
        output = nullptr;
        lock.unlock();
        OH_AVFormat *fmt = OH_VideoDecoder_GetOutputDescription(dec);
        int32_t w = 0, h = 0, stride = 0, slice = 0, format = 0;
        if (fmt) {
            OH_AVFormat_GetIntValue(fmt, OH_MD_KEY_VIDEO_PIC_WIDTH, &w);
            OH_AVFormat_GetIntValue(fmt, OH_MD_KEY_VIDEO_PIC_HEIGHT, &h);
            OH_AVFormat_GetIntValue(fmt, OH_MD_KEY_VIDEO_STRIDE, &stride);
            OH_AVFormat_GetIntValue(fmt, OH_MD_KEY_VIDEO_SLICE_HEIGHT, &slice);
            OH_AVFormat_GetIntValue(fmt, OH_MD_KEY_PIXEL_FORMAT, &format);
            OH_AVFormat_Destroy(fmt);
        }
        bool ok = format == AV_PIXEL_FORMAT_NV12 && parts.update(mask, OH_AVBuffer_GetAddr(buf),
            OH_AVBuffer_GetCapacity(buf), w, h, stride, slice);
        OH_VideoDecoder_FreeOutputBuffer(dec, index);
        if (ok && presentParts(parts)) {
            if (onFirstFrame) onFirstFrame();
            return true;
        }
        return false;
    }

    void stop() {
        {
            std::lock_guard<std::mutex> lk(qMu);
            running = false;
            qCv.notify_all();
        }
        if (dec) {
            OH_VideoDecoder_Stop(dec);
            OH_VideoDecoder_Destroy(dec);
            dec = nullptr;
        }
    }
};

static std::string urlEncode(const std::string &s) {
    std::ostringstream oss;
    static const char hex[] = "0123456789ABCDEF";
    for (unsigned char c : s) {
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~') {
            oss << static_cast<char>(c);
        } else {
            oss << '%' << hex[c >> 4] << hex[c & 15];
        }
    }
    return oss.str();
}

struct StatusMsg { std::string json; };
struct EventMsg { std::vector<uint8_t> proto; bool preview; };

struct ScreenSessionHandle {
    int id = 0;
    std::string socketName;
    std::string token;
    std::string machineId;
    std::string deviceName;
    bool pointer = false;
    bool flow = false;
    std::atomic<bool> firstFrameSent{false};
    std::chrono::steady_clock::time_point lastKfReq{};

    int fd = -1;
    std::mutex fdMu;
    std::atomic<bool> externalClosed{false};
    std::atomic<bool> closed{false};
    ScreenWriteQueue writeQueue;
    napi_threadsafe_function statusTsfn = nullptr;
    napi_threadsafe_function eventTsfn = nullptr;

    void emitStatus(const std::string &j) {
        if (statusTsfn) {
            auto *m = new StatusMsg{j};
            if (napi_call_threadsafe_function(statusTsfn, m, napi_tsfn_nonblocking) != napi_ok) {
                delete m;
            }
        }
    }

    void emitEvent(const uint8_t *p, size_t n, bool preview = false) {
        if (eventTsfn) {
            auto *m = new EventMsg{std::vector<uint8_t>(p, p + n), preview};
            if (napi_call_threadsafe_function(eventTsfn, m, napi_tsfn_nonblocking) != napi_ok) {
                delete m;
            }
        }
    }

    void sendFrame(uint8_t kind, const uint8_t *payload, size_t len) {
        if (closed.load() || externalClosed.load()) return;
        writeQueue.enqueue(kind, payload, len);
    }

    bool writeRawAll(int sock, const uint8_t *data, size_t len) {
        size_t off = 0;
        while (off < len) {
            if (closed.load() || externalClosed.load()) return false;
            ssize_t w = ::send(sock, data + off, len - off, MSG_NOSIGNAL);
            if (w <= 0) return false;
            off += static_cast<size_t>(w);
        }
        return true;
    }

    void closeSocket(bool fromExternal = false) {
        if (fromExternal) {
            externalClosed.store(true);
        }
        closed.store(true);
        writeQueue.close();
        std::lock_guard<std::mutex> lk(fdMu);
        if (fd >= 0) {
            ::shutdown(fd, SHUT_RDWR);
            ::close(fd);
            fd = -1;
        }
    }
};

static void StatusJsCb(napi_env env, napi_value jsCb, void *, void *data) {
    auto *m = static_cast<StatusMsg *>(data);
    if (env && jsCb && m) {
        napi_value arg = NapiMakeString(env, m->json);
        napi_value undef;
        napi_get_undefined(env, &undef);
        napi_call_function(env, undef, jsCb, 1, &arg, nullptr);
    }
    delete m;
}

static void EventJsCb(napi_env env, napi_value jsCb, void *, void *data) {
    auto *m = static_cast<EventMsg *>(data);
    if (env && jsCb && m) {
        void *abData = nullptr;
        napi_value ab = nullptr;
        napi_create_arraybuffer(env, m->proto.size(), &abData, &ab);
        if (!m->proto.empty() && abData) {
            memcpy(abData, m->proto.data(), m->proto.size());
        }
        napi_value undef;
        napi_get_undefined(env, &undef);
        napi_value args[] = {ab, nullptr};
        napi_get_boolean(env, m->preview, &args[1]);
        napi_call_function(env, undef, jsCb, 2, args, nullptr);
    }
    delete m;
}

static int dialVerifiedScreenSocket(const std::string &name, std::string &errOut) {
    int s = ::socket(AF_UNIX, SOCK_STREAM, 0);
    if (s < 0) {
        errOut = "socket failed";
        return -1;
    }
    struct sockaddr_un addr = {};
    addr.sun_family = AF_UNIX;
    socklen_t slen = sizeof(addr);
    if (!name.empty() && name[0] == '/') {
        strncpy(addr.sun_path, name.c_str(), sizeof(addr.sun_path) - 1);
    } else {
        // Linux / HarmonyOS abstract namespace socket (@hermesh-screen-*).
        addr.sun_path[0] = '\0';
        size_t copyLen = std::min(name.size(), sizeof(addr.sun_path) - 2);
        memcpy(addr.sun_path + 1, name.data(), copyLen);
        slen = static_cast<socklen_t>(offsetof(struct sockaddr_un, sun_path) + 1 + copyLen);
    }
    if (::connect(s, reinterpret_cast<struct sockaddr *>(&addr), slen) != 0) {
        ::close(s);
        errOut = "The Hermesh core is not running";
        return -1;
    }
    // Mandatory peer credential verification before writing the secret Bearer token.
    struct ucred cred = {};
    socklen_t clen = sizeof(cred);
    if (::getsockopt(s, SOL_SOCKET, SO_PEERCRED, &cred, &clen) != 0 ||
        cred.pid != ::getpid() || cred.uid != ::getuid()) {
        ::close(s);
        errOut = "Screen socket peer credential mismatch";
        return -1;
    }
    return s;
}

static std::mutex g_sessMu;
static std::atomic<int> g_nextSessId{1};
static std::unordered_map<int, std::shared_ptr<ScreenSessionHandle>> g_sessions;

struct ScreenWriterArgs {
    std::shared_ptr<ScreenSessionHandle> session;
    int sock;
};

static void *ScreenWriterThread(void *arg) {
    std::unique_ptr<ScreenWriterArgs> wa(static_cast<ScreenWriterArgs *>(arg));
    std::vector<uint8_t> frame;
    while (wa->session->writeQueue.pop(frame)) {
        if (!wa->session->writeRawAll(wa->sock, frame.data(), frame.size())) {
            break;
        }
    }
    return nullptr;
}

static void *ScreenWorkerThread(void *arg) {
    std::unique_ptr<std::shared_ptr<ScreenSessionHandle>> holder(
        static_cast<std::shared_ptr<ScreenSessionHandle> *>(arg));
    std::shared_ptr<ScreenSessionHandle> s = *holder;
    std::string dialErr;
    int sock = dialVerifiedScreenSocket(s->socketName, dialErr);
    if (sock < 0) {
        std::string exitJson = decideScreenExitStatus(s->externalClosed.load(), false, dialErr);
        if (!exitJson.empty()) {
            s->emitStatus(exitJson);
        }
        s->closeSocket(false);
        napi_release_threadsafe_function(s->statusTsfn, napi_tsfn_release);
        napi_release_threadsafe_function(s->eventTsfn, napi_tsfn_release);
        {
            std::lock_guard<std::mutex> lk(g_sessMu);
            g_sessions.erase(s->id);
        }
        return nullptr;
    }
    {
        std::lock_guard<std::mutex> lk(s->fdMu);
        if (s->closed.load() || s->externalClosed.load()) {
            ::close(sock);
            sock = -1;
        } else {
            s->fd = sock;
        }
    }

    std::string req = "GET /screen/" + urlEncode(s->machineId) +
                      "?name=" + urlEncode(s->deviceName) +
                      "&pointer=" + (s->pointer ? "1" : "0") +
                      "&flow=" + (s->flow ? "1" : "0") +
                      " HTTP/1.1\r\nHost: hermesh\r\nAuthorization: Bearer " + s->token +
                      "\r\nConnection: Upgrade\r\nUpgrade: hermesh-screen\r\n\r\n";
    bool writerStarted = false;
    pthread_t writerTid{};
    if (sock >= 0) {
        if (!s->writeRawAll(sock, reinterpret_cast<const uint8_t *>(req.data()), req.size())) {
            s->closeSocket(false);
        } else {
            auto *wa = new ScreenWriterArgs{s, sock};
            if (pthread_create(&writerTid, nullptr, ScreenWriterThread, wa) == 0) {
                writerStarted = true;
            } else {
                delete wa;
            }
        }
    }

    std::vector<uint8_t> buf;
    buf.reserve(512 * 1024);
    uint8_t chunk[65536];
    bool upgraded = false;
    bool loopStop = false;
    bool fallbackSent = false;
    std::string failReason;
    AvcDecoder decoder;
    decoder.onFirstFrame = [s]() {
        if (!s->firstFrameSent.exchange(true)) {
            s->emitStatus(R"({"phase":"first_frame"})");
        }
    };
    bool decoderStarted = false;

    while (!loopStop && !s->closed.load() && !s->externalClosed.load()) {
        ssize_t n = ::recv(sock, chunk, sizeof(chunk), 0);
        if (n <= 0) break;
        buf.insert(buf.end(), chunk, chunk + n);

        if (!upgraded) {
            for (size_t i = 0; i + 3 < buf.size(); i++) {
                if (buf[i] == '\r' && buf[i + 1] == '\n' && buf[i + 2] == '\r' && buf[i + 3] == '\n') {
                    std::string head(reinterpret_cast<const char *>(buf.data()), i);
                    if (head.rfind("HTTP/1.1 101", 0) != 0) {
                        failReason = "The Hermesh core refused the session";
                        loopStop = true;
                        break;
                    }
                    buf.erase(buf.begin(), buf.begin() + static_cast<std::ptrdiff_t>(i + 4));
                    upgraded = true;
                    // Wait for the first video message to select surface or buffer mode.
                    break;
                }
            }
        }

        if (upgraded) {
            size_t pos = 0;
            while (buf.size() - pos >= 5) {
                uint32_t mlen = (static_cast<uint32_t>(buf[pos]) << 24) |
                                (static_cast<uint32_t>(buf[pos + 1]) << 16) |
                                (static_cast<uint32_t>(buf[pos + 2]) << 8) |
                                static_cast<uint32_t>(buf[pos + 3]);
                if (mlen < 1 || mlen > 32 * 1024 * 1024) {
                    failReason = "Protocol error";
                    loopStop = true;
                    break;
                }
                if (buf.size() - pos < 4 + mlen) break;
                uint8_t kind = buf[pos + 4];
                const uint8_t *payload = buf.data() + pos + 5;
                size_t plen = mlen - 1;

                if (kind == 'g' && s->flow) {
                    if (!decoder.takeParts(payload, plen)) {
                        // Unsupported decoder layout, lost reference or surface failure.
                        // Reconnect without flow rather than showing an incomplete page.
                        s->emitStatus(R"({"phase":"fallback"})");
                        fallbackSent = true;
                        loopStop = true;
                        break;
                    }
                    // Keep the compressed video on the worker. Only tile timestamps
                    // and small caret reports cross into the keyboard overlay.
                    if (*payload == 'c' && plen <= 4096) s->emitEvent(payload, plen, true);
                    if (*payload == 'p' || *payload == 'r') s->emitEvent(payload, 13, true);
                } else if (kind == 0x76) { // 'v': [1B flags + 8B ts + Annex-B H.264]
                    if (plen > 9) {
                        auto requestKeyframeThrottled = [&]() {
                            auto now = std::chrono::steady_clock::now();
                            if (now - s->lastKfReq >= std::chrono::milliseconds(250)) {
                                s->lastKfReq = now;
                                s->sendFrame(0x6B, nullptr, 0);
                            }
                        };
                        const uint8_t *annexB = payload + 9;
                        size_t annexLen = plen - 9;
                        bool isKey = (payload[0] & 1) != 0;
                        uint64_t curSurfGen = g_surfaceGen.load();
                        if (decoderStarted && (decoder.errorFlag.load() || decoder.surfaceGen != curSurfGen)) {
                            decoder.stop();
                            decoder.lastSps.clear();
                            decoderStarted = false;
                            requestKeyframeThrottled();
                        }
                        if (isKey) {
                            auto sps = AvcDecoder::extractSps(annexB, annexLen);
                            if (decoderStarted && !sps.empty() && !decoder.lastSps.empty() && sps != decoder.lastSps) {
                                decoder.stop();
                                decoderStarted = false;
                            }
                            if (!sps.empty()) {
                                decoder.lastSps = std::move(sps);
                            }
                        }
                        if (!decoderStarted) {
                            if (!isKey) {
                                requestKeyframeThrottled();
                            } else {
                                decoderStarted = decoder.start();
                                if (!decoderStarted) {
                                    requestKeyframeThrottled();
                                }
                            }
                        }
                        if (decoderStarted && !decoder.feed(annexB, annexLen, isKey)) {
                            decoder.stop();
                            decoder.lastSps.clear();
                            decoderStarted = false;
                            requestKeyframeThrottled();
                        }
                    }
                } else if (kind == 0x65) { // 'e': Screen.ScreenEvent protobuf
                    s->emitEvent(payload, plen);
                } else if (kind == 0x70) { // 'p': ScreenLink status JSON
                    std::string j(reinterpret_cast<const char *>(payload), plen);
                    s->emitStatus(j);
                }
                pos += 4 + mlen;
            }
            if (pos > 0) {
                buf.erase(buf.begin(), buf.begin() + static_cast<std::ptrdiff_t>(pos));
            }
        }
    }

    decoder.stop();
    std::string exitJson = decideScreenExitStatus(s->externalClosed.load(), fallbackSent, failReason);
    if (!exitJson.empty()) {
        s->emitStatus(exitJson);
    }
    s->closeSocket(false);
    if (writerStarted) {
        pthread_join(writerTid, nullptr);
    }
    napi_release_threadsafe_function(s->statusTsfn, napi_tsfn_release);
    napi_release_threadsafe_function(s->eventTsfn, napi_tsfn_release);
    {
        std::lock_guard<std::mutex> lk(g_sessMu);
        g_sessions.erase(s->id);
    }
    return nullptr;
}

static napi_value ScreenOpen(napi_env env, napi_callback_info info) {
    size_t argc = 8;
    napi_value argv[8];
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);

    auto s = std::make_shared<ScreenSessionHandle>();
    s->id = g_nextSessId.fetch_add(1);
    s->socketName = NapiGetString(env, argv[0]);
    s->token = NapiGetString(env, argv[1]);
    s->machineId = NapiGetString(env, argv[2]);
    s->deviceName = NapiGetString(env, argv[3]);
    napi_get_value_bool(env, argv[4], &s->pointer);
    napi_get_value_bool(env, argv[5], &s->flow);

    napi_value n1 = NapiMakeString(env, "HermeshScreenStatus");
    napi_value n2 = NapiMakeString(env, "HermeshScreenEvent");
    napi_create_threadsafe_function(env, argv[6], nullptr, n1, 64, 1, s.get(), nullptr, s.get(), StatusJsCb, &s->statusTsfn);
    napi_create_threadsafe_function(env, argv[7], nullptr, n2, 64, 1, s.get(), nullptr, s.get(), EventJsCb, &s->eventTsfn);

    {
        std::lock_guard<std::mutex> lk(g_sessMu);
        g_sessions[s->id] = s;
    }

    auto *workerArg = new std::shared_ptr<ScreenSessionHandle>(s);
    pthread_attr_t attr;
    pthread_attr_init(&attr);
    pthread_attr_setdetachstate(&attr, PTHREAD_CREATE_DETACHED);
    pthread_t tid;
    if (pthread_create(&tid, &attr, ScreenWorkerThread, workerArg) != 0) {
        delete workerArg;
        std::lock_guard<std::mutex> lk(g_sessMu);
        g_sessions.erase(s->id);
    }
    pthread_attr_destroy(&attr);

    napi_value out = nullptr;
    napi_create_int32(env, s->id, &out);
    return out;
}

static napi_value ScreenSendInput(napi_env env, napi_callback_info info) {
    size_t argc = 3;
    napi_value argv[3];
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    int32_t id = 0;
    int32_t kind = 0x69;
    napi_get_value_int32(env, argv[0], &id);
    napi_get_value_int32(env, argv[1], &kind);
    auto bytes = NapiGetBytes(env, argv[2]);

    std::shared_ptr<ScreenSessionHandle> sess;
    {
        std::lock_guard<std::mutex> lk(g_sessMu);
        auto it = g_sessions.find(id);
        if (it != g_sessions.end()) {
            sess = it->second;
        }
    }
    if (sess) {
        sess->sendFrame(static_cast<uint8_t>(kind & 0xFF), bytes.empty() ? nullptr : bytes.data(), bytes.size());
    }
    napi_value undef;
    napi_get_undefined(env, &undef);
    return undef;
}

static napi_value ScreenRequestKeyframe(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1];
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    int32_t id = 0;
    napi_get_value_int32(env, argv[0], &id);

    std::shared_ptr<ScreenSessionHandle> sess;
    {
        std::lock_guard<std::mutex> lk(g_sessMu);
        auto it = g_sessions.find(id);
        if (it != g_sessions.end()) {
            sess = it->second;
        }
    }
    if (sess) {
        sess->sendFrame(0x6B, nullptr, 0);
    }
    napi_value undef;
    napi_get_undefined(env, &undef);
    return undef;
}

static napi_value ScreenClose(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1];
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    int32_t id = 0;
    napi_get_value_int32(env, argv[0], &id);

    std::shared_ptr<ScreenSessionHandle> sess;
    {
        std::lock_guard<std::mutex> lk(g_sessMu);
        auto it = g_sessions.find(id);
        if (it != g_sessions.end()) {
            sess = it->second;
        }
    }
    if (sess) {
        sess->closeSocket(true);
    }
    napi_value undef;
    napi_get_undefined(env, &undef);
    return undef;
}

} // namespace

void RegisterScreenNapi(napi_env env, napi_value exports) {
    napi_value exportInst = nullptr;
    if (napi_get_named_property(env, exports, OH_NATIVE_XCOMPONENT_OBJ, &exportInst) == napi_ok && exportInst != nullptr) {
        OH_NativeXComponent *nativeXComp = nullptr;
        if (napi_unwrap(env, exportInst, reinterpret_cast<void **>(&nativeXComp)) == napi_ok && nativeXComp != nullptr) {
            OH_NativeXComponent_RegisterCallback(nativeXComp, &g_xcCallback);
        }
    }
    NapiExportFn(env, exports, "screenOpen", ScreenOpen);
    NapiExportFn(env, exports, "screenSendInput", ScreenSendInput);
    NapiExportFn(env, exports, "screenRequestKeyframe", ScreenRequestKeyframe);
    NapiExportFn(env, exports, "screenClose", ScreenClose);
}
