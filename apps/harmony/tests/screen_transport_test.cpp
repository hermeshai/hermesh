// Run with: c++ -std=c++17 -pthread apps/harmony/tests/screen_transport_test.cpp -o /tmp/screen_transport_test && /tmp/screen_transport_test
#include "../entry/src/main/cpp/screen_transport.h"
#include <cassert>
#include <thread>
#include <vector>

static void testExitStatusDecision() {
    // Explicit ScreenClose must stay silent.
    assert(decideScreenExitStatus(true, false, "The Hermesh core refused the session").empty());
    assert(decideScreenExitStatus(true, false, "").empty());

    // Fallback already emitted must not emit failed.
    assert(decideScreenExitStatus(false, true, "").empty());
    assert(decideScreenExitStatus(false, true, "anything").empty());

    // Non-101 HTTP rejection must surface {"phase":"failed","error":"..."}.
    std::string refused = decideScreenExitStatus(false, false, "The Hermesh core refused the session");
    assert(refused == "{\"phase\":\"failed\",\"error\":\"The Hermesh core refused the session\"}");

    // Unexpected EOF (empty failReason) must surface {"phase":"failed","error":"Connection lost"}.
    std::string eof = decideScreenExitStatus(false, false, "");
    assert(eof == "{\"phase\":\"failed\",\"error\":\"Connection lost\"}");

    // Quotes and newlines in error text are JSON-escaped.
    std::string escaped = decideScreenExitStatus(false, false, "bad \"hdr\"\nline");
    assert(escaped == "{\"phase\":\"failed\",\"error\":\"bad \\\"hdr\\\" line\"}");
}

static void testWriteQueueFifoAndClose() {
    ScreenWriteQueue q;
    const uint8_t p1[] = {1, 2, 3};
    const uint8_t p2[] = {9, 8};
    assert(q.enqueue(0x69, p1, sizeof(p1)));
    assert(q.enqueue(0x6B, nullptr, 0));
    assert(q.enqueue(0x6D, p2, sizeof(p2)));

    std::vector<uint8_t> f;
    assert(q.pop(f));
    assert(f.size() == 8 && f[3] == 4 && f[4] == 0x69 && f[5] == 1 && f[6] == 2 && f[7] == 3);

    assert(q.pop(f));
    assert(f.size() == 5 && f[3] == 1 && f[4] == 0x6B);

    assert(q.pop(f));
    assert(f.size() == 7 && f[3] == 3 && f[4] == 0x6D && f[5] == 9 && f[6] == 8);

    // Concurrent consumer unblocks cleanly on close().
    bool popReturned = true;
    std::thread consumer([&]() {
        std::vector<uint8_t> out;
        popReturned = q.pop(out);
    });
    q.close();
    consumer.join();
    assert(!popReturned);
    assert(q.isClosed());
    assert(!q.enqueue(0x69, p1, sizeof(p1)));
}

static void testWriteQueueBackpressureBoundsMemory() {
    ScreenWriteQueue q;
    for (uint32_t i = 0; i < ScreenWriteQueue::kMaxPendingFrames + 10; ++i) {
        uint8_t b = static_cast<uint8_t>(i & 0xFF);
        assert(q.enqueue(0x69, &b, 1));
    }
    size_t count = 0;
    uint8_t firstByte = 0;
    std::vector<uint8_t> f;
    while (count < ScreenWriteQueue::kMaxPendingFrames) {
        assert(q.pop(f));
        if (count == 0) firstByte = f[5];
        ++count;
    }
    assert(count == ScreenWriteQueue::kMaxPendingFrames);
    assert(firstByte == 10); // Oldest 10 frames dropped under backpressure
}

int main() {
    testExitStatusDecision();
    testWriteQueueFifoAndClose();
    testWriteQueueBackpressureBoundsMemory();
    return 0;
}
