package acp

import (
	"bytes"
	"cmp"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"syscall"
	"time"

	"github.com/hermeshai/hermesh/internal/runtime"
)

type antigravityMode uint8

const (
	antigravityNone antigravityMode = iota
	antigravityCLI
	antigravityStandalone
)

const antigravityACPDir = "antigravity-acp"

func (p *Provider) antigravityCandidates(ctx context.Context) []launch {
	var standaloneArgs []string
	if p.fallback != nil {
		standaloneArgs = p.fallback.args
	}
	if b := p.effectiveBinary(); b != "" {
		if isAgyBinary(b) {
			return []launch{{bin: b, args: p.Args, mode: antigravityCLI}}
		}
		return []launch{{bin: b, args: standaloneArgs, mode: antigravityStandalone}}
	}
	var agy launch
	for _, bin := range p.lookAll(p.Command, antigravityCLIPaths()...) {
		ok, err := p.agySupportsACP(ctx, bin)
		if ok || (err != nil && agy.bin == "") {
			agy = launch{bin: bin, args: p.Args, mode: antigravityCLI, probeErr: err}
		}
		if ok {
			break
		}
	}
	var out []launch
	if agy.bin != "" {
		out = append(out, agy)
	}
	if p.fallback != nil {
		if bins := p.lookAll(p.fallback.command, p.fallback.paths...); len(bins) > 0 {
			out = append(out, launch{bin: bins[0], args: p.fallback.args, mode: antigravityStandalone})
		}
	}
	return out
}

func antigravityReady(info runtime.Info) bool {
	return info.Available && info.LoggedIn && info.ModelsState != runtime.ModelsError
}

const agyUsageCooldown = time.Minute

func (p *Provider) discoverAntigravity(ctx context.Context) runtime.Info {
	candidates := p.antigravityCandidates(ctx)
	env := p.probeEnv()
	info, _ := p.selectAntigravity(ctx, candidates, env)
	return info
}

func (p *Provider) usageNow() time.Time {
	if p.now != nil {
		return p.now()
	}
	return time.Now()
}

func (p *Provider) usageWait() time.Duration {
	if p.usageCooldown > 0 {
		return p.usageCooldown
	}
	return agyUsageCooldown
}

// ReadLimits asks the official unmodified agy CLI for its account's quota
// (`agy usage --json`, falling back to `agy -p /usage --output-format json` on
// older CLI versions), only when the owner opens Limits. Concurrent calls
// serialize and repeated calls within agyUsageCooldown return nil, nil so the
// machine keeps its recent snapshot without re-running the CLI. Non-Antigravity
// agents and the standalone ACP archive return nil, nil; a failed query returns
// its reason so the caller can say why the limits stayed stale.
func (p *Provider) ReadLimits(ctx context.Context) (*runtime.Limits, error) {
	if p.Name() != "antigravity" {
		return nil, nil
	}
	env := p.probeEnv()
	chosen := p.resolveAntigravityStart(ctx, env)
	if chosen.mode != antigravityCLI || chosen.bin == "" || chosen.probeErr != nil {
		return nil, nil
	}
	probeEnv := append(env[:len(env):len(env)], chosen.env...)
	key := modelContext(chosen.bin, probeEnv)

	p.usageMu.Lock()
	defer p.usageMu.Unlock()
	if p.usageKey == key && !p.usageAt.IsZero() && p.usageNow().Sub(p.usageAt) < p.usageWait() {
		return nil, nil
	}
	lim, err := agyUsage(ctx, probeEnv, chosen)
	if ctx.Err() == nil {
		p.usageKey = key
		p.usageAt = p.usageNow()
	}
	return lim, err
}

// agyUsage asks agy for its account's quota without starting a conversation:
// first the CLI's structured `agy usage --json` (or `agy -p /usage
// --output-format json` on older CLIs), then the `/usage` slash command over
// ACP. agy 1.6.4 rejects the CLI quota query for some eligible accounts with
// a location check, while ACP sessions and `/usage` still work there.
func agyUsage(ctx context.Context, env []string, cmd launch) (*runtime.Limits, error) {
	cliCtx, cancelCLI := context.WithTimeout(ctx, 20*time.Second)
	lim, cliErr := agyUsageCLI(cliCtx, env, cmd.bin)
	cancelCLI()
	if cliErr == nil {
		return lim, nil
	}
	if ctx.Err() != nil {
		return nil, cliErr
	}
	acpCtx, cancelACP := context.WithTimeout(ctx, 20*time.Second)
	defer cancelACP()
	lim, acpErr := agyUsageACP(acpCtx, env, cmd)
	if acpErr == nil {
		return lim, nil
	}
	return nil, fmt.Errorf("%v; /usage fallback: %w", cliErr, acpErr)
}

// agyUsageCLI asks the official agy CLI for its account's quota without
// starting a conversation (`agy usage --json`, added in agy 1.5.22; falling
// back to `agy -p /usage --output-format json` when an older CLI rejects the
// `usage` subcommand). It returns the reason when the CLI fails or says no
// windows.
func agyUsageCLI(ctx context.Context, env []string, bin string) (*runtime.Limits, error) {
	out, problem, detail := runtime.Probe(ctx, env, bin, "usage", "--json")
	if problem == runtime.ProblemNone {
		lim := usageFrom(out)
		if lim == nil {
			return nil, errors.New("agy usage --json: answer has no quota windows")
		}
		return lim, nil
	}
	if !isUnknownSubcommand(detail) {
		if detail == "" {
			detail = "agy usage --json failed"
		}
		return nil, errors.New(detail)
	}
	out, problem, detail = runtime.Probe(ctx, env, bin, "-p", "/usage", "--output-format", "json")
	if problem != runtime.ProblemNone {
		if detail == "" {
			detail = "agy -p /usage failed"
		}
		return nil, errors.New(detail)
	}
	lim := usageFrom(out)
	if lim == nil {
		return nil, errors.New("agy -p /usage: answer has no quota windows")
	}
	return lim, nil
}

// agyUsageACP asks the same quota through a throwaway ACP session's `/usage`
// slash command. That path does not run the CLI's location eligibility check.
func agyUsageACP(ctx context.Context, env []string, cmd launch) (*runtime.Limits, error) {
	dir, err := os.MkdirTemp("", "hermesh-agy-usage-")
	if err != nil {
		return nil, err
	}
	defer os.RemoveAll(dir)
	proc, err := runtime.StartProc(ctx, cmd.bin, cmd.acpArgs(), dir, env)
	if err != nil {
		return nil, err
	}
	defer proc.Stop(time.Second)
	s := newProbeSession(proc, ctx)
	go s.readLoop()

	res, err := s.call(ctx, "initialize", map[string]any{
		"protocolVersion":    1,
		"clientCapabilities": map[string]any{},
		"clientInfo":         map[string]any{"name": "hermesh", "version": "2.0.0"},
	})
	if err != nil {
		return nil, err
	}
	var init struct {
		AuthMethods []acpAuthMethod `json:"authMethods"`
	}
	_ = json.Unmarshal(res, &init)
	if authID := selectAuthMethod("antigravity", nil, init.AuthMethods, env); authID != "" {
		if _, err := s.call(ctx, "authenticate", map[string]any{"methodId": authID}); err != nil {
			return nil, err
		}
	}
	res, err = s.call(ctx, "session/new", map[string]any{"cwd": dir, "mcpServers": []any{}})
	if err != nil {
		return nil, err
	}
	var nr struct {
		SessionID string `json:"sessionId"`
	}
	_ = json.Unmarshal(res, &nr)
	if nr.SessionID == "" {
		return nil, errors.New("agy /usage: session/new returned empty sessionId")
	}
	if _, err := s.call(ctx, "session/prompt", map[string]any{
		"sessionId": nr.SessionID,
		"prompt":    []any{map[string]any{"type": "text", "text": "/usage"}},
	}); err != nil {
		return nil, err
	}
	var text strings.Builder
	for {
		select {
		case ev, ok := <-s.events:
			if !ok {
				if lim := usageFromACPText(text.String()); lim != nil {
					return lim, nil
				}
				return nil, errors.New("agy /usage: answer has no quota windows")
			}
			if ev.Kind == runtime.EventAssistantDelta {
				text.WriteString(ev.Text)
			}
		default:
			if lim := usageFromACPText(text.String()); lim != nil {
				return lim, nil
			}
			return nil, errors.New("agy /usage: answer has no quota windows")
		}
	}
}

// usageFromACPText reads the `/usage` summary an ACP session answers, e.g.
//
//   - **Gemini Models**
//   - Weekly Limit Remaining: 65% (resets 2027-01-04 10:55 CST)
//   - Five Hour Limit Remaining: 59% (resets 2026-12-28 23:54 CST)
func usageFromACPText(text string) *runtime.Limits {
	type groupWindows struct {
		name string
		ws   []runtime.LimitWindow
	}
	var groups []*groupWindows
	current := -1
	for _, line := range strings.Split(text, "\n") {
		line = strings.TrimSpace(line)
		if strings.HasPrefix(line, "- **") && strings.HasSuffix(line, "**") {
			name := strings.TrimSpace(strings.TrimSuffix(strings.TrimPrefix(line, "- **"), "**"))
			if name == "" {
				current = -1
				continue
			}
			groups = append(groups, &groupWindows{name: name})
			current = len(groups) - 1
			continue
		}
		if current < 0 || !strings.HasPrefix(line, "- ") {
			continue
		}
		label, rest, ok := strings.Cut(strings.TrimPrefix(line, "- "), ":")
		if !ok {
			continue
		}
		minutes, ok := usageWindowMinutes(strings.TrimSpace(label))
		if !ok {
			continue
		}
		pctText, rest, ok := strings.Cut(strings.TrimSpace(rest), "%")
		if !ok {
			continue
		}
		remaining, err := strconv.Atoi(strings.TrimSpace(pctText))
		if err != nil {
			continue
		}
		used := uint32(max(0, min(100, 100-remaining)))
		var at time.Time
		if i := strings.Index(rest, "(resets "); i >= 0 {
			if s := strings.TrimSuffix(strings.TrimSpace(rest[i+len("(resets "):]), ")"); s != "" {
				at = parseUsageResetTime(s)
			}
		}
		groups[current].ws = append(groups[current].ws, runtime.LimitWindow{Minutes: minutes, UsedPercent: used, ResetsAt: at, Group: groups[current].name})
	}
	var lim runtime.Limits
	for _, g := range groups {
		if len(g.ws) == 0 {
			continue
		}
		slices.SortFunc(g.ws, func(a, b runtime.LimitWindow) int { return cmp.Compare(a.Minutes, b.Minutes) })
		lim.Windows = append(lim.Windows, g.ws...)
	}
	if len(lim.Windows) == 0 {
		return nil
	}
	return &lim
}

func usageWindowMinutes(label string) (uint32, bool) {
	switch strings.ToLower(strings.TrimSpace(label)) {
	case "five hour limit remaining", "5 hour limit remaining", "5-hour limit remaining":
		return 5 * 60, true
	case "weekly limit remaining":
		return 7 * 24 * 60, true
	}
	return 0, false
}

// parseUsageResetTime parses the local wall-clock reset time `/usage` prints
// ("2026-12-28 23:54 CST" or "2026-12-28 23:54").
func parseUsageResetTime(s string) time.Time {
	fields := strings.Fields(s)
	if len(fields) >= 2 {
		if at, err := time.ParseInLocation("2006-01-02 15:04", strings.Join(fields[:2], " "), time.Local); err == nil {
			return at
		}
	}
	return time.Time{}
}

func isUnknownSubcommand(detail string) bool {
	lower := strings.ToLower(detail)
	return strings.Contains(lower, "unexpected argument") || strings.Contains(lower, "unknown command")
}

// usageWindows are the windows /usage names, by their length; one it names
// otherwise is left out.
var usageWindows = map[string]uint32{"5h": 5 * 60, "weekly": 7 * 24 * 60}

// usageFrom reads /usage's answer (agy 1.5.16,
// testdata/agy-1.5.16-usage.json): groups of models, each counted apart,
// with a window a bucket: what is left of it (0 to 1) and when it is whole
// again (RFC 3339).
func usageFrom(out []byte) *runtime.Limits {
	var a struct {
		Command struct {
			Name string
			Data struct {
				Groups []struct {
					Name    string
					Buckets []struct {
						Window            string
						RemainingFraction *float64 `json:"remaining_fraction"`
						ResetTime         string   `json:"reset_time"`
					}
				}
			}
		}
	}
	if json.Unmarshal(out, &a) != nil || a.Command.Name != "usage" {
		return nil
	}
	var lim runtime.Limits
	for _, g := range a.Command.Data.Groups {
		var ws []runtime.LimitWindow
		for _, b := range g.Buckets {
			m, ok := usageWindows[b.Window]
			if !ok || b.RemainingFraction == nil {
				continue
			}
			var at time.Time
			if b.ResetTime != "" {
				var err error
				at, err = time.Parse(time.RFC3339, b.ResetTime)
				if err != nil {
					continue
				}
			}
			ws = append(ws, runtime.LimitWindow{Minutes: m, UsedPercent: uint32(min(100, max(0, math.Round((1-*b.RemainingFraction)*100)))), ResetsAt: at, Group: g.Name})
		}
		slices.SortFunc(ws, func(a, b runtime.LimitWindow) int { return cmp.Compare(a.Minutes, b.Minutes) })
		lim.Windows = append(lim.Windows, ws...)
	}
	if len(lim.Windows) == 0 {
		return nil
	}
	return &lim
}

func (p *Provider) selectAntigravity(ctx context.Context, candidates []launch, env []string) (runtime.Info, launch) {
	if len(candidates) == 0 {
		return p.notFoundInfo(), launch{}
	}
	stamp := antigravityCandidatesStamp(candidates, env)
	if len(candidates) == 1 {
		info := p.discoverLaunch(ctx, candidates[0], env)
		p.setChosen(stamp, candidates[0])
		return info, candidates[0]
	}
	infoAgy := p.discoverLaunch(ctx, candidates[0], env)
	if antigravityReady(infoAgy) {
		p.setChosen(stamp, candidates[0])
		return infoAgy, candidates[0]
	}
	infoStandalone := p.discoverLaunch(ctx, candidates[1], env)
	if antigravityReady(infoStandalone) ||
		(!infoAgy.Available && infoStandalone.Available) ||
		(!infoAgy.LoggedIn && infoStandalone.Available && infoStandalone.LoggedIn) {
		p.setChosen(stamp, candidates[1])
		return infoStandalone, candidates[1]
	}
	p.setChosen(stamp, candidates[0])
	return infoAgy, candidates[0]
}

func (p *Provider) resolveAntigravityStart(ctx context.Context, env []string) launch {
	candidates := p.antigravityCandidates(ctx)
	if len(candidates) == 0 {
		return launch{}
	}
	if len(candidates) == 1 {
		return candidates[0]
	}
	probeEnv := env
	if probeEnv == nil {
		probeEnv = p.probeEnv()
	}
	stamp := antigravityCandidatesStamp(candidates, probeEnv)
	if chosen, ok := p.getChosen(stamp); ok {
		return chosen
	}
	if candidates[0].probeErr == nil && !antigravityStandaloneConfigured(probeEnv) {
		return candidates[0]
	}
	_, chosen := p.selectAntigravity(ctx, candidates, probeEnv)
	return chosen
}

func (p *Provider) resolveAntigravityLogin(ctx context.Context) launch {
	candidates := p.antigravityCandidates(ctx)
	if len(candidates) == 0 {
		return launch{}
	}
	if candidates[0].probeErr != nil && len(candidates) > 1 {
		return candidates[1]
	}
	return candidates[0]
}

func (p *Provider) getChosen(stamp string) (launch, bool) {
	p.acpMu.Lock()
	defer p.acpMu.Unlock()
	if stamp != "" && p.chosenStamp == stamp && p.chosenLaunch.bin != "" {
		return p.chosenLaunch, true
	}
	return launch{}, false
}

func (p *Provider) setChosen(stamp string, l launch) {
	if stamp == "" || l.bin == "" {
		return
	}
	p.acpMu.Lock()
	defer p.acpMu.Unlock()
	p.chosenStamp = stamp
	p.chosenLaunch = l
}

func (p *Provider) clearChosen() {
	p.acpMu.Lock()
	p.chosenStamp = ""
	p.chosenLaunch = launch{}
	p.acpMu.Unlock()
	p.usageMu.Lock()
	p.usageKey = ""
	p.usageAt = time.Time{}
	p.usageMu.Unlock()
}

// ResetCache clears cached ACP model lists and Antigravity binary selection so
// the next discovery check probes fresh authentication and model state.
func (p *Provider) ResetCache() {
	p.invalidateAuth()
}

func (p *Provider) invalidateAuth() {
	if p == nil {
		return
	}
	if p.Name() == "antigravity" {
		p.clearChosen()
	}
	p.clearModels()
}

func antigravityCandidatesStamp(candidates []launch, env []string) string {
	var parts []string
	for _, c := range candidates {
		if c.probeErr != nil {
			return ""
		}
		parts = append(parts, binaryStamp(c.bin), modelContext(c.bin, env))
	}
	return strings.Join(parts, "\x1f")
}

func antigravityCLIPaths() []string {
	if local := os.Getenv("LOCALAPPDATA"); local != "" {
		return []string{filepath.Join(local, "agy", "bin", "agy.exe")}
	}
	return nil
}

func isAgyBinary(bin string) bool {
	base := filepath.Base(bin)
	if i := strings.LastIndexByte(base, '\\'); i >= 0 {
		base = base[i+1:]
	}
	ext := strings.ToLower(filepath.Ext(base))
	if ext == ".exe" || ext == ".cmd" || ext == ".bat" {
		base = base[:len(base)-len(ext)]
	}
	return strings.EqualFold(base, "agy")
}

func binaryStamp(bin string) string {
	target, err := filepath.EvalSymlinks(bin)
	if err != nil {
		target = bin
	}
	st, err := os.Stat(target)
	if err != nil {
		return ""
	}
	return bin + "\x00" + target + "\x00" + strconv.FormatInt(st.Size(), 10) + "\x00" + strconv.FormatInt(st.ModTime().UnixNano(), 10)
}

func (p *Provider) agySupportsACP(ctx context.Context, bin string) (bool, error) {
	stamp := binaryStamp(bin)
	if stamp != "" {
		p.acpMu.Lock()
		ok, cached := p.acpProbe[stamp]
		p.acpMu.Unlock()
		if cached {
			return ok, nil
		}
	}
	if ctx == nil {
		ctx = context.Background()
	}
	probeCtx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	stdout, stderr, err := runtime.RunCommand(probeCtx, bin, []string{"acp", "--help"}, "", p.probeEnv())
	if err != nil {
		if probeErr := probeCtx.Err(); probeErr != nil {
			if errors.Is(probeErr, context.DeadlineExceeded) {
				return false, fmt.Errorf("agy acp --help timed out: %w", probeErr)
			}
			return false, fmt.Errorf("agy acp --help probe failed: %w", probeErr)
		}
		if errors.Is(err, syscall.EAGAIN) {
			return false, fmt.Errorf("agy acp --help probe failed: %w", err)
		}
		if stamp != "" {
			p.cacheACPProbe(stamp, false)
		}
		return false, nil
	}
	out := strings.ToLower(string(stdout) + "\n" + string(stderr))
	ok := strings.Contains(out, "acp")
	if stamp != "" {
		p.cacheACPProbe(stamp, ok)
	}
	return ok, nil
}

func (p *Provider) cacheACPProbe(stamp string, ok bool) {
	p.acpMu.Lock()
	defer p.acpMu.Unlock()
	if p.acpProbe == nil {
		p.acpProbe = map[string]bool{}
	}
	p.acpProbe[stamp] = ok
}

func geminiHome(env []string) string {
	home, _ := os.UserHomeDir()
	dir := filepath.Join(home, ".gemini")
	for _, e := range env {
		if v, ok := strings.CutPrefix(e, "GEMINI_HOME="); ok && v != "" {
			dir = v
		}
	}
	return dir
}

func antigravityStandaloneConfigured(env []string) bool {
	b, err := os.ReadFile(filepath.Join(geminiHome(env), antigravityACPDir, "settings.json"))
	if err != nil {
		return false
	}
	b = bytes.TrimPrefix(b, []byte{0xef, 0xbb, 0xbf})
	var settings struct {
		Auth struct {
			Type string `json:"type"`
		} `json:"auth"`
	}
	return json.Unmarshal(b, &settings) == nil && settings.Auth.Type != ""
}

func (s *session) isAntigravitySession() bool {
	return (s.prov != nil && s.prov.Name() == "antigravity") || isAgyBinary(s.bin)
}

func (s *session) antigravityAppDataRoot() string {
	if !s.isAntigravitySession() {
		return ""
	}
	appDir := "antigravity-cli"
	for i := 0; i < len(s.args); i++ {
		a := s.args[i]
		for _, flag := range []string{"--app-data-dir", "--app_data_dir"} {
			if a == flag && i+1 < len(s.args) && strings.TrimSpace(s.args[i+1]) != "" {
				appDir = strings.TrimSpace(s.args[i+1])
			} else if v, ok := strings.CutPrefix(a, flag+"="); ok && strings.TrimSpace(v) != "" {
				appDir = strings.TrimSpace(v)
			}
		}
	}
	if filepath.IsAbs(appDir) {
		return filepath.Clean(appDir)
	}
	home := geminiHome(s.env)
	if home == "" {
		return ""
	}
	return filepath.Join(home, appDir)
}

func (s *session) defaultAntigravityMessagesDir() string {
	sid := strings.TrimSpace(s.sessionID)
	if sid == "" || sid == "." || sid == ".." || strings.ContainsAny(sid, `/\`) {
		return ""
	}
	root := s.antigravityAppDataRoot()
	if root == "" {
		return ""
	}
	brainDir := filepath.Join(root, "brain", sid)
	if st, err := os.Stat(brainDir); err != nil || !st.IsDir() {
		if !isAgyBinary(s.bin) {
			if home := geminiHome(s.env); home != "" {
				alt := filepath.Join(home, antigravityACPDir, "brain", sid)
				if st2, err2 := os.Stat(alt); err2 == nil && st2.IsDir() {
					return filepath.Join(alt, ".system_generated", "messages")
				}
			}
		}
		return ""
	}
	return filepath.Join(brainDir, ".system_generated", "messages")
}

func (s *session) initAntigravitySession(isResume bool) {
	if !s.isAntigravitySession() {
		return
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if !isResume {
		// Brand-new sessions must never snapshot lazily-created Turn-1 messages or
		// subagent descriptors as pre-existing stale state.
		s.agyInitDone = true
	}
	s.ensureAgyMessagesDirLocked()
	s.agyInitDone = true
	if isResume && s.agyMessagesDir != "" && len(s.agyInitialMsgs) > 0 {
		if s.seenTaskMsgs == nil {
			s.seenTaskMsgs = make(map[string]int, len(s.agyInitialMsgs))
		}
		for k, v := range s.agyInitialMsgs {
			if v {
				s.seenTaskMsgs[k] = -1
			}
		}
	}
}

func (s *session) resolveAgyLogPath() string {
	s.agyLogMu.Lock()
	defer s.agyLogMu.Unlock()
	if s.agyLogPath != "" {
		return s.agyLogPath
	}
	for i := 0; i < len(s.args); i++ {
		a := s.args[i]
		for _, flag := range []string{"--log-file", "--cli_log_file"} {
			if a == flag && i+1 < len(s.args) {
				if p := strings.TrimSpace(s.args[i+1]); p != "" {
					s.agyLogPath = p
					return p
				}
			}
			if v, ok := strings.CutPrefix(a, flag+"="); ok {
				if p := strings.TrimSpace(v); p != "" {
					s.agyLogPath = p
					return p
				}
			}
		}
	}
	root := s.antigravityAppDataRoot()
	if root == "" || s.proc == nil || s.proc.Pgid() <= 0 {
		return ""
	}
	if s.spec.ReadOnly {
		root = filepath.Join(root, sideAgent)
	}
	logDir := filepath.Join(root, "log")
	suffix := fmt.Sprintf("-%d.log", s.proc.Pgid())
	entries, err := os.ReadDir(logDir)
	if err != nil {
		return ""
	}
	var best string
	for _, ent := range entries {
		if !ent.IsDir() && strings.HasSuffix(ent.Name(), suffix) {
			best = filepath.Join(logDir, ent.Name())
		}
	}
	if best != "" {
		s.agyLogPath = best
	}
	return best
}

func (s *session) checkpointAgyLog() {
	p := s.resolveAgyLogPath()
	if p == "" {
		return
	}
	if st, err := os.Stat(p); err == nil {
		s.agyLogOffset.Store(st.Size())
	}
}

func (s *session) recentAgyRetryNotice() string {
	p := s.resolveAgyLogPath()
	if p == "" {
		return ""
	}
	f, err := os.Open(p)
	if err != nil {
		return ""
	}
	defer f.Close()
	st, err := f.Stat()
	if err != nil {
		return ""
	}
	size := st.Size()
	start := s.agyLogOffset.Load()
	if size <= start {
		return ""
	}
	const maxTail = 16 << 10
	if size-start > maxTail {
		start = size - maxTail
	}
	buf := make([]byte, size-start)
	n, _ := f.ReadAt(buf, start)
	if n <= 0 {
		return ""
	}
	lines := strings.Split(string(buf[:n]), "\n")
	for i := len(lines) - 1; i >= 0; i-- {
		line := strings.TrimSpace(lines[i])
		if line == "" {
			continue
		}
		// Once a subsequent model stream or tool step succeeds, earlier retry lines are obsolete.
		if (strings.Contains(line, "streamGenerateContent") && strings.Contains(line, "ResponseID:")) ||
			strings.Contains(line, "Tool confirmation for conversation") {
			return ""
		}
		if notice := runtime.TransientNoticeFromStderr(line); notice != "" {
			return notice
		}
	}
	return ""
}
