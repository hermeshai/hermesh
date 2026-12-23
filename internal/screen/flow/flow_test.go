package flow

import (
	"bytes"
	"encoding/binary"
	"math/rand"
	"sync/atomic"
	"testing"
	"testing/synctest"
	"time"
)

// line carries packets one way: bps, a delay that varies, and losses.
type line struct {
	bps          float64
	delay, vary  time.Duration
	loss         float64
	dead         func(time.Duration) bool
	rnd          *rand.Rand
	start, clear time.Time
}

func (l *line) send(size int, arrive func()) {
	now := time.Now()
	if l.start.IsZero() {
		l.start, l.clear = now, now
	}
	if l.clear.Before(now) {
		l.clear = now
	}
	l.clear = l.clear.Add(time.Duration(float64(size) * 8 / l.bps * float64(time.Second)))
	if l.rnd.Float64() < l.loss || l.clear.Sub(now) > time.Second || l.dead != nil && l.dead(now.Sub(l.start)) {
		return
	}
	time.AfterFunc(l.clear.Sub(now)+l.delay+time.Duration(l.rnd.Float64()*float64(l.vary)), arrive)
}

// run sends messages for a while over lines (there and back of each path)
// and returns when each arrived; each must be whole, and in order.
func run(t *testing.T, size func(bps float64) int, lines ...*line) (arrived []time.Duration, s *Sender) {
	t.Helper()
	start := time.Now()
	s = NewSender()
	r := NewReceiver(func(b []byte) {
		if n := binary.BigEndian.Uint32(b); int(n) != len(arrived) || !bytes.Equal(b[4:], bytes.Repeat([]byte{byte(n)}, len(b)-4)) {
			t.Fatalf("message %d came as number %d, or not whole", n, len(arrived))
		}
		arrived = append(arrived, time.Since(start))
	})
	for ; len(lines) > 0; lines = lines[2:] {
		there, back, i := lines[0], lines[1], 0
		i = s.AddPath(func(b []byte) { there.send(len(b)+overhead-header, func() { r.Arrive(i, b) }) })
		r.AddPath(func(b []byte) { back.send(len(b)+overhead-header, func() { s.Ack(i, b) }) })
	}
	done := make(chan struct{})
	go s.Run(done)
	sent := 0
	for time.Since(start) < 20*time.Second {
		if ok, bps := s.Room(); ok {
			b := bytes.Repeat([]byte{byte(sent)}, size(bps))
			binary.BigEndian.PutUint32(b, uint32(sent))
			s.Send(b)
			sent++
		}
		time.Sleep(2 * time.Millisecond)
	}
	time.Sleep(20 * time.Second)
	close(done)
	synctest.Wait()
	if len(arrived) != sent {
		t.Fatalf("%d messages of %d arrived", len(arrived), sent)
	}
	return arrived, s
}

func fifth(bps float64) int { return max(300, int(bps/8/5)) }

func both(l line, seed int64) (*line, *line) {
	a, b := l, l
	a.rnd, b.rnd = rand.New(rand.NewSource(seed)), rand.New(rand.NewSource(seed+1))
	return &a, &b
}

func TestArrivesWholeAndInOrder(t *testing.T) {
	for name, l := range map[string]line{
		"slow":    {bps: 100e3, delay: 200 * time.Millisecond, loss: .05},
		"losses":  {bps: 1e6, delay: 50 * time.Millisecond, loss: .1},
		"jitter":  {bps: 5e6, delay: 100 * time.Millisecond, vary: 150 * time.Millisecond, loss: .01},
		"distant": {bps: 5e6, delay: 150 * time.Millisecond},
	} {
		t.Run(name, func(t *testing.T) {
			synctest.Test(t, func(t *testing.T) {
				there, back := both(l, 1)
				run(t, fifth, there, back)
			})
		})
	}
}

// What a path carries is found, and a packet lost at random does not count
// against it.
func TestMeasures(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		there, back := both(line{bps: 2e6, delay: 60 * time.Millisecond, loss: .03}, 1)
		_, s := run(t, fifth, there, back)
		if got := s.Stats()[0]; got.Bps < 1.5e6 || got.Bps > 2.5e6 || got.MinRTT < 120*time.Millisecond || got.MinRTT > 150*time.Millisecond {
			t.Fatalf("a path of 2 Mbps and 120 ms was taken for %.0f kbps and %v", got.Bps/1000, got.MinRTT)
		}
	})
}

// One path goes silent: the other has what was on its way there at once.
func TestTakesOver(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		wifi, wifiBack := both(line{bps: 8e6, delay: 15 * time.Millisecond, dead: func(d time.Duration) bool { return d > 8*time.Second }}, 1)
		cell, cellBack := both(line{bps: 4e6, delay: 40 * time.Millisecond}, 3)
		arrived, s := run(t, func(float64) int { return 5000 }, wifi, wifiBack, cell, cellBack)
		var last, longest time.Duration
		for _, at := range arrived {
			longest, last = max(longest, at-last), at
		}
		// 90 ms to notice, then what was on its way by a path that rested: 215 to 407 ms in 200 runs.
		if longest > 500*time.Millisecond {
			t.Fatalf("nothing arrived for %v", longest)
		}
		if st := s.Stats(); !st[1].Main || !st[0].Silent {
			t.Fatalf("the path that went silent still carries: %+v", st)
		}
	})
}

// What comes from the other end is only as good as the network.
func TestIgnoresNonsense(t *testing.T) {
	s, r := NewSender(), NewReceiver(func([]byte) { t.Fatal("delivered") })
	s.AddPath(func([]byte) {})
	r.AddPath(func([]byte) {})
	ack := make([]byte, ackSize)
	binary.BigEndian.PutUint32(ack, 1<<31)
	for _, b := range [][]byte{nil, {1}, ack} {
		s.Ack(0, b)
		s.Ack(7, b)
		r.Arrive(0, b)
		r.Arrive(7, b)
	}
	packet := func(pn, msg uint32, at, n uint16) []byte {
		b := binary.BigEndian.AppendUint32(nil, pn)
		b = binary.BigEndian.AppendUint32(b, msg)
		return binary.BigEndian.AppendUint16(binary.BigEndian.AppendUint16(b, at), n)
	}
	r.Arrive(0, packet(1, 1, 5, 2))         // a part past the end
	r.Arrive(0, packet(2, 1, 0, 65535))     // larger than any message
	r.Arrive(0, packet(3, 1<<30, 0, 1))     // far ahead
	r.Arrive(0, packet(4, 1, 0, 0))         // of no parts
	r.Arrive(0, packet(1<<31, 1<<31, 0, 1)) // a number out of nowhere
	if len(r.parts) != 0 {
		t.Fatalf("%d messages kept", len(r.parts))
	}
}

// A path is replaced while it has something on its way: that goes again.
func TestReplacesAPath(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		done := make(chan struct{})
		defer close(done)
		s := NewSender()
		var got atomic.Int32
		r := NewReceiver(func([]byte) { got.Add(1) })
		s.AddPath(func([]byte) {}) // nothing arrives
		r.AddPath(func([]byte) {})
		go s.Run(done)
		for range 5 {
			s.Send(make([]byte, 3000))
		}
		time.Sleep(100 * time.Millisecond)
		r.SetPath(0, func(b []byte) { go s.Ack(0, b) })
		s.SetPath(0, func(b []byte) { go r.Arrive(0, b) })
		time.Sleep(2 * time.Second)
		if n := got.Load(); n != 5 {
			t.Fatalf("%d of 5 messages arrived", n)
		}
		if !r.Carried(0, 5*time.Second) || r.Carried(1, 5*time.Second) {
			t.Fatal("which path carried is not known")
		}
	})
}
