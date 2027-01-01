package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	_ "embed"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"syscall"
	"time"
)

//go:embed runtime.zip
var payload []byte

func shortPath(path string) string {
	p, err := syscall.UTF16PtrFromString(path)
	if err != nil {
		return path
	}
	buf := make([]uint16, 32768)
	n, err := syscall.GetShortPathName(p, &buf[0], uint32(len(buf)))
	if err == nil && n > 0 && n < uint32(len(buf)) {
		return syscall.UTF16ToString(buf[:n])
	}
	return path
}

func unpack(root string, item *zip.File) error {
	if !filepath.IsLocal(item.Name) {
		return fmt.Errorf("invalid runtime path")
	}
	path := filepath.Join(root, item.Name)
	if err := os.MkdirAll(filepath.Dir(path), 0700); err != nil {
		return err
	}
	input, err := item.Open()
	if err != nil {
		return err
	}
	defer input.Close()
	output, err := os.OpenFile(path, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0600)
	if err != nil {
		return err
	}
	_, err = io.Copy(output, input)
	closeErr := output.Close()
	if err != nil {
		return err
	}
	return closeErr
}

// Only publish a complete runtime. A crashed first launch cannot leave a
// partially extracted compiler in the folder used for subsequent launches.
func runtimeDir() (string, error) {
	base, err := os.UserCacheDir()
	if err != nil {
		return "", err
	}
	base = filepath.Join(base, "RV32I-Studio")
	if err = os.MkdirAll(base, 0700); err != nil {
		return "", err
	}
	hash := sha256.Sum256(payload)
	dst := filepath.Join(base, fmt.Sprintf("rv-%x", hash[:8]))
	ready := func() bool {
		for _, name := range []string{"ready", "gcc/bin/riscv-none-elf-gcc.exe", "sw/boot/runtime/link.ld"} {
			if _, err := os.Stat(filepath.Join(dst, name)); err != nil {
				return false
			}
		}
		return true
	}
	if !ready() {
		fmt.Println("正在展开内置 RV32I 编译器，首次启动请稍候…")
		z, err := zip.NewReader(bytes.NewReader(payload), int64(len(payload)))
		if err != nil {
			return "", err
		}
		tmp, err := os.MkdirTemp(base, "setup-")
		if err != nil {
			return "", err
		}
		defer os.RemoveAll(tmp)
		for _, item := range z.File {
			if err = unpack(tmp, item); err != nil {
				return "", err
			}
		}
		if err = os.WriteFile(filepath.Join(tmp, "ready"), hash[:], 0600); err != nil {
			return "", err
		}
		for attempt := 0; attempt < 20; attempt++ {
			err = os.Rename(tmp, dst)
			if err == nil || ready() {
				break
			}
			var errno syscall.Errno
			if !errors.As(err, &errno) || (errno != 5 && errno != 32) {
				break
			}
			time.Sleep(250 * time.Millisecond)
		}
		if err != nil && !ready() {
			return "", fmt.Errorf("%w\n请关闭程序后移除损坏的缓存目录 %s 再试", err, dst)
		}
	}
	return shortPath(dst), nil
}
