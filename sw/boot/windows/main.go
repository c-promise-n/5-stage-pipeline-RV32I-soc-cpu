package main

import (
	"embed"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"mime"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
	"time"
)

//go:embed web/* config.json
var files embed.FS

type studio struct {
	root, host, version, boot string
	examples                  map[string]string
	lock                      sync.Mutex
}

func send(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	json.NewEncoder(w).Encode(body)
}

func (s *studio) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if r.Host != s.host {
		http.Error(w, "Invalid host", 403)
		return
	}
	w.Header().Set("Cache-Control", "no-store")
	w.Header().Set("X-Content-Type-Options", "nosniff")
	w.Header().Set("Content-Security-Policy", "default-src 'self'; img-src 'self' data:; frame-ancestors 'none'; object-src 'none'")
	if r.Method == "GET" {
		switch r.URL.Path {
		case "/config":
			send(w, 200, map[string]any{"boot": s.boot, "version": s.version, "examples": s.examples})
		case "/", "/style.css", "/app.js", "/link.js", "/explorer.js", "/vm.js":
			path := r.URL.Path
			if path == "/" {
				path = "/index.html"
			}
			data, err := files.ReadFile("web" + path)
			if err != nil {
				http.NotFound(w, r)
				return
			}
			typ := map[string]string{".css": "text/css", ".html": "text/html", ".js": "text/javascript"}[filepath.Ext(path)]
			w.Header().Set("Content-Type", typ+"; charset=utf-8")
			w.Write(data)
		default:
			http.NotFound(w, r)
		}
		return
	}
	if r.Method != "POST" || r.URL.Path != "/compile" || r.Header.Get("Origin") != "http://"+s.host {
		http.Error(w, "Forbidden", 403)
		return
	}
	kind, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if kind != "application/json" {
		http.Error(w, "Invalid content type", 415)
		return
	}
	body, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 131072))
	if err != nil {
		http.Error(w, "Request too large", 413)
		return
	}
	var job struct{ Source, Library string }
	if json.Unmarshal(body, &job) != nil || len(job.Source) == 0 || len([]rune(job.Source)) > 65536 {
		send(w, 400, map[string]string{"error": "请提供 1 到 65536 个字符的 C 程序"})
		return
	}
	s.lock.Lock()
	result, err := s.compile(r.Context(), job.Source, job.Library)
	s.lock.Unlock()
	if err != nil {
		send(w, 400, map[string]string{"error": err.Error()})
		return
	}
	send(w, 200, result)
}

func launch(url string) {
	for _, rel := range []string{"Microsoft/Edge/Application/msedge.exe", "Google/Chrome/Application/chrome.exe"} {
		for _, key := range []string{"ProgramFiles(x86)", "ProgramFiles", "LOCALAPPDATA"} {
			base := os.Getenv(key)
			if base == "" {
				continue
			}
			exe := filepath.Join(base, rel)
			if _, err := os.Stat(exe); err != nil {
				continue
			}
			cmd := exec.Command(exe, "--app="+url)
			if cmd.Start() == nil {
				go cmd.Wait()
				return
			}
		}
	}
	fmt.Println("请使用桌面版 Edge 或 Chrome 打开上面的网址。")
}

func run() error {
	test := flag.Bool("self-test", false, "compile all included examples and exit")
	silent := flag.Bool("no-browser", false, "do not open the browser")
	flag.Parse()
	fmt.Println("RV32I Studio    |    Basys 3    |    Windows x64")
	root, err := runtimeDir()
	if err != nil {
		return err
	}
	s := &studio{root: root}
	cfg, err := files.ReadFile("config.json")
	if err != nil {
		return err
	}
	var c struct {
		Boot     string
		Examples map[string]string
	}
	if err = json.Unmarshal(cfg, &c); err != nil {
		return err
	}
	s.boot, s.examples = c.Boot, c.Examples
	if err = s.check(); err != nil {
		return err
	}
	if *test {
		return s.test()
	}
	// Use a stable origin for draft storage. Never redirect to an unrelated
	// process that happens to own our preferred port.
	ln, err := net.Listen("tcp4", "127.0.0.1:8765")
	if err != nil {
		ln, err = net.Listen("tcp4", "127.0.0.1:0")
		if err != nil {
			return err
		}
	}
	defer ln.Close()
	s.host = ln.Addr().String()
	url := "http://" + s.host + "/"
	fmt.Println("\n本机地址  " + url)
	fmt.Println("请保留本窗口。演示结束后，先断开串口，再关闭本窗口。")
	fmt.Println("黄色 = 本地模拟    绿色 = 实板在线\n" + strings.Repeat("─", 48))
	if !*silent {
		launch(url)
	}
	server := http.Server{Handler: s, ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 12 * time.Second, IdleTimeout: 30 * time.Second, MaxHeaderBytes: 16384}
	return server.Serve(ln)
}

func main() {
	if err := run(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		fmt.Fprintln(os.Stderr, "启动失败 / Error:", err)
		if len(os.Args) == 1 {
			fmt.Println("按 Enter 退出。")
			fmt.Scanln()
		}
		os.Exit(1)
	}
}
