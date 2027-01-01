'use strict';

const encode = text => new TextEncoder().encode(text);
const hex = n => n.toString(16).padStart(8,'0');

// A single receiver owns both protocol lines and raw application stdout.
// UART boundaries can split any message, or combine RUN, output and EXIT.
class BootLink {
    constructor(port, events) {
        this.port = port;
        this.events = events;
        this.decoder = new TextDecoder();
        this.rx = '';
        this.running = false;
        this.closed = false;
        this.stepLimit = 12000000;
    }

    async open(boot) {
        if (this.port) {
            await this.port.open({baudRate:115200, dataBits:8, stopBits:1, parity:'none', flowControl:'none'});
            this.writer = this.port.writable.getWriter();
            this.reader = this.port.readable.getReader();
            this.readLoop();
            await this.request('RVBOOT1', encode('?'));
        } else {
            this.vm = new Worker('/vm.js');
            this.vm.onmessage = ({data}) => {
                if (data.error) this.fail(Error(data.error));
                else this.receive(data.out);
            };
            this.vm.onerror = () => this.fail(Error('模拟器加载失败'));
            await this.request('RVBOOT1', null, boot);
        }
    }

    async readLoop() {
        try {
            while (!this.closed) {
                const {value,done} = await this.reader.read();
                if (done) throw Error('串口已断开');
                this.receive(value);
            }
        } catch (e) {
            this.fail(e);
        } finally {
            this.reader.releaseLock();
        }
    }

    fail(e) {
        if (this.closed) return;
        this.pending?.finish(e);
        this.events.error(e);
    }

    async close() {
        this.closed = true;
        this.pending?.finish(Error('已断开连接'));
        this.vm?.terminate();
        try { await this.reader?.cancel(); } catch {}
        this.writer?.releaseLock();
        try { await this.port?.close(); } catch {}
    }

    async write(bytes,boot) {
        if (this.closed) throw Error('连接已关闭');
        if (this.vm) this.vm.postMessage({bytes,boot,stepLimit:this.stepLimit});
        else await this.writer.write(bytes);
    }

    request(expected, bytes, boot) {
        if (this.pending || this.running) throw Error('目标忙');
        return new Promise((resolve,reject) => {
            const timer = setTimeout(() => finish(Error('等待 '+expected+' 超时')), 4500);
            const finish = error => {
                clearTimeout(timer);
                if (this.pending?.finish === finish) this.pending = null;
                if (error) reject(error);
                else resolve();
            };
            this.pending = {expected,finish};
            this.write(bytes,boot).catch(finish);
        });
    }

    async upload(image,stepLimit=12000000) {
        this.stepLimit = stepLimit;
        const bytes = Uint8Array.from(atob(image.bin), c => c.charCodeAt(0));
        const id = crypto.getRandomValues(new Uint32Array(1))[0];
        this.exitLength = '\x1eEXIT 0x00000000 0x00000000\nRVBOOT1\n'.length;
        this.exit = new RegExp('^\\x1eEXIT 0x'+hex(id)+' 0x([0-9a-f]{8})\\nRVBOOT1\\n');
        const header = new DataView(new ArrayBuffer(13));
        header.setUint8(0,76); // L
        header.setUint32(1,bytes.length,true);
        header.setUint32(5,image.crc,true);
        header.setUint32(9,id,true);
        await this.request('SEND',new Uint8Array(header.buffer));
        for (let i = 0; i < bytes.length; i += 512) {
            const end = Math.min(i+512,bytes.length);
            await this.request(end === bytes.length ? 'READY' : 'NEXT',bytes.subarray(i,end));
            this.events.progress(end,bytes.length);
        }
        await this.request('RUN', encode('G'));
    }

    receive(bytes) {
        if (this.closed) return;
        this.rx += this.decoder.decode(bytes,{stream:true});
        while (this.rx) {
            if (this.running) {
                const start = this.rx.indexOf('\x1e');
                if (start !== 0) {
                    const n = start < 0 ? this.rx.length : start;
                    this.events.stdout(this.rx.slice(0,n));
                    this.rx = this.rx.slice(n);
                    continue;
                }
                const end = this.rx.match(this.exit);
                if (!end) {
                    // Preserve a partial exit record, including its trailing banner.
                    if (this.rx.length < this.exitLength && !this.rx.includes('\x1e',1)) return;
                    this.events.stdout(this.rx[0]);
                    this.rx = this.rx.slice(1);
                    continue;
                }
                this.running = false;
                this.rx = this.rx.slice(end[0].length);
                this.events.done(parseInt(end[1],16) | 0);
                continue;
            }
            const nl = this.rx.indexOf('\n');
            if (nl < 0) {
                if (this.rx.length > 256) this.rx = this.rx.slice(-256);
                return;
            }
            const line = this.rx.slice(0,nl).replace(/\r$/,'');
            this.rx = this.rx.slice(nl+1);
            if (this.pending && line === this.pending.expected) {
                if (line === 'RUN') {
                    this.running = true;
                    this.events.start();
                }
                this.pending.finish();
            } else if (line.startsWith('ERR ')) {
                this.pending?.finish(Error(line));
            }
        }
    }
}
