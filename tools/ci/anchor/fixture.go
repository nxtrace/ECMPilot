// SPDX-License-Identifier: GPL-3.0-only
// Closed-loop traffic and measurements in the disposable OpenWrt guest.
package main

import (
	"bufio"
	"encoding/binary"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync/atomic"
	"syscall"
	"time"
)

func check(err error) {
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
func require(ok bool) {
	if !ok {
		check(errors.New("fixture invariant failed"))
	}
}

func number(v string) int {
	n, err := strconv.Atoi(v)
	check(err)
	return n
}
func output(path string) *os.File {
	f, err := os.OpenFile("evidence/"+path, os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0600)
	check(err)
	return f
}

// Record only IPv4/TCP metadata on the two synthetic paths. A SYN's sequence
// number links the two sides of the upstream NAT without relying on port reuse.
func watch(device, label string) {
	iface, err := net.InterfaceByName(device)
	check(err)
	const all = 0x0300 // htons(ETH_P_ALL) on the little-endian guest
	fd, err := syscall.Socket(syscall.AF_PACKET, syscall.SOCK_DGRAM, all)
	check(err)
	check(syscall.Bind(fd, &syscall.SockaddrLinklayer{Protocol: all, Ifindex: iface.Index}))
	file := output(label + ".log")
	go func() {
		var buf [2048]byte
		for {
			n, _, err := syscall.Recvfrom(fd, buf[:], 0)
			if err == syscall.EINTR {
				continue
			}
			check(err)
			t := time.Now().UnixMicro()
			if n < 40 || buf[0]>>4 != 4 || buf[9] != 6 {
				continue
			}
			h := 4 * int(buf[0]&15)
			if h < 20 || h+20 > n {
				continue
			}
			route, peer := ">", 16
			if buf[12] == 192 {
				route, peer = "<", 12
			}
			if buf[peer] != 192 || buf[peer+1] != 0 || buf[peer+2] != 2 {
				continue
			}
			tcp := buf[h:n]
			be := binary.BigEndian
			src, dst := be.Uint16(tcp[0:]), be.Uint16(tcp[2:])
			if route == "<" {
				src, dst = dst, src
			}
			flags := tcp[13]
			if dst < 34125 && flags&7 == 0 {
				continue
			}
			length := int(be.Uint16(buf[2:]))
			payload := length - h - int(tcp[12]>>4)*4
			fmt.Fprintln(file, t, route, src, dst, be.Uint32(tcp[4:]), be.Uint32(tcp[8:]), flags, length, payload)
		}
	}()
}

func listen(address string, id *atomic.Uint64) {
	l, err := net.Listen("tcp4", address)
	check(err)
	go func() {
		for {
			c, err := l.Accept()
			check(err)
			// Keepalive traffic on the anchor should originate at the router.
			check(c.(*net.TCPConn).SetKeepAlive(false))
			go func(c net.Conn, serial uint64) {
				defer c.Close()
				in := bufio.NewScanner(c)
				for in.Scan() {
					if _, err := fmt.Fprintln(c, c.RemoteAddr(), serial, in.Text()); err != nil {
						return
					}
				}
			}(c, id.Add(1))
		}
	}()
}

func serve(link string) {
	watch("srvpeer", "outside"+link)
	var serial atomic.Uint64
	for p := 443; p <= 449; p++ {
		listen(fmt.Sprintf("192.0.2.20:%d", p), &serial)
	}
	listen("192.0.2.32:34127", &serial)
	fmt.Println("READY")
	select {}
}

func call(link, kind string, service, source int, hold bool) {
	require(source >= 0 && source <= 65535 && service >= 443 && service <= 449)
	host := []string{"203.0.113.2", "203.0.113.3"}[number(link)]
	dst := fmt.Sprintf("192.0.2.20:%d", service)
	if kind == "pin" {
		dst = "192.0.2.32:34127"
		host = []string{"198.51.100.1", "198.51.100.5"}[number(link)]
	} else {
		_, err := net.InterfaceByName("lanpeer")
		check(err)
	}
	d := net.Dialer{LocalAddr: &net.TCPAddr{IP: net.ParseIP(host), Port: source}, Timeout: 4 * time.Second, KeepAlive: -1}
	before := time.Now()
	c, err := d.Dial("tcp4", dst)
	check(err)
	elapsed := time.Since(before).Microseconds()
	defer c.Close()
	in := bufio.NewReader(c)
	var first string
	for n := 1; ; n++ {
		check(c.SetDeadline(time.Now().Add(4 * time.Second)))
		_, err = fmt.Fprintln(c, n)
		check(err)
		reply, err := in.ReadString('\n')
		check(err)
		fields := strings.Fields(reply)
		require(len(fields) == 3 && number(fields[2]) == n)
		peer := fields[0] + " " + fields[1]
		if n == 1 {
			first = peer
		}
		require(peer == first)
		fmt.Println(before.UnixMicro(), link, c.LocalAddr(), dst, peer, n, elapsed)
		if !hold {
			return
		}
		time.Sleep(time.Second)
	}
}

func sample() {
	watch("test0", "inside0")
	watch("test1", "inside1")
	out := output("samples.jsonl")
	enc := json.NewEncoder(out)
	var last int64
	fmt.Println("READY")
	for {
		now := time.Now().Unix()
		r := map[string]any{"at": now}
		if b, err := os.ReadFile("/var/run/ecmp-optimizer/status.json"); err == nil && json.Valid(b) {
			var s struct{ Updated int64 }
			check(json.Unmarshal(b, &s))
			if s.Updated != last {
				r["status"] = json.RawMessage(b)
				last = s.Updated
			}
		}
		const group = "/sys/fs/cgroup/services/ecmp-optimizer/"
		if b, err := os.ReadFile(group + "optimizer/cgroup.procs"); err == nil {
			for _, pid := range strings.Fields(string(b)) {
				cmd, _ := os.ReadFile("/proc/" + pid + "/comm")
				if strings.TrimSpace(string(cmd)) != "ecmp-optimizer" {
					continue
				}
				files, err := os.ReadDir("/proc/" + pid + "/fd")
				if err != nil {
					continue
				}
				sockets := 0
				for _, fd := range files {
					dst, _ := os.Readlink("/proc/" + pid + "/fd/" + fd.Name())
					if strings.HasPrefix(dst, "socket:[") {
						sockets++
					}
				}
				r["pid"], r["fds"], r["sockets"] = pid, len(files), sockets
			}
		}
		for file, field := range map[string]string{group + "cpu.stat": "usage_usec", group + "memory.stat": "sock", "/proc/meminfo": "MemAvailable:"} {
			b, _ := os.ReadFile(file)
			for _, line := range strings.Split(string(b), "\n") {
				f := strings.Fields(line)
				if len(f) > 1 && f[0] == field {
					r[field] = number(f[1])
				}
			}
		}
		b, _ := os.ReadFile("/proc/net/sockstat")
		for _, line := range strings.Split(string(b), "\n") {
			f := strings.Fields(line)
			if len(f) > 1 && f[0] == "TCP:" {
				for i := 1; i+1 < len(f); i += 2 {
					r["tcp_"+f[i]] = number(f[i+1])
				}
			}
		}
		r["page_size"] = os.Getpagesize()
		b, _ = os.ReadFile("/proc/sys/net/netfilter/nf_conntrack_count")
		r["ct"] = number(strings.TrimSpace(string(b)))
		check(enc.Encode(r))
		time.Sleep(2 * time.Second)
	}
}

func main() {
	cwd, err := os.Getwd()
	check(err)
	boot, err := os.ReadFile("/proc/cmdline")
	check(err)
	devices, err := filepath.Glob("/sys/class/net/*/device")
	check(err)
	_, err = os.Stat("/sys/class/block/vdc")
	check(err)
	require(cwd == "/root/ci" && len(devices) == 0 && strings.Contains(string(boot), "ecmpilot_anchor_lab=1"))
	args := os.Args[1:]
	if len(args) == 1 && args[0] == "sample" {
		sample()
		return
	}
	require(len(args) >= 2 && (args[1] == "0" || args[1] == "1"))
	switch args[0] {
	case "serve":
		serve(args[1])
	case "pin":
		call(args[1], "pin", 443, 61234, true)
	case "once", "hold", "batch":
		require(len(args) == 4)
		if args[0] == "batch" {
			count := number(args[3])
			require(count > 0 && count <= 64)
			for range count {
				call(args[1], "once", number(args[2]), 0, false)
				time.Sleep(150 * time.Millisecond)
			}
		} else {
			call(args[1], args[0], number(args[2]), number(args[3]), args[0] == "hold")
		}
	default:
		require(false)
	}
}
