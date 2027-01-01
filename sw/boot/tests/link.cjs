// Optional Node.js 20+ regression. The serial transport below intentionally
// splits UTF-8 output and the exit frame at every possible byte boundary.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');
const assert = require('node:assert/strict');
const root = path.join(__dirname, '..');
const web = name => fs.readFileSync(path.join(root,'web',name+'.js'),'utf8');
const BootLink = vm.runInThisContext(web('link')+'\nBootLink');
const makeCPU = vm.runInNewContext(web('vm')+'\nmakeCPU',{onmessage:null});
const rom = fs.readFileSync(path.join(root,'boot.hex'),'utf8');
const exits = [];
const cpu = makeCPU(rom,code => exits.push(code));
const app = JSON.parse(execFileSync(process.env.PYTHON || 'python3',
    ['-c','from build import compile_image; import json,sys; print(json.dumps(compile_image(sys.stdin.read())))'],
    {cwd:root, input:'#include <stdio.h>\nint main(void){int n; printf("请输入数字"); if(scanf("%d",&n)!=1) return 1; printf("%d",n+1); return -7;}'}));

async function test() {
    let result, output = '', fragmented = true;
    const connection = new BootLink(null, {
        stdout: s=>output+=s, start() {}, done: n=>result=n, progress() {}
    });
    connection.write = async bytes => {
        const data = Uint8Array.from(cpu(bytes),c=>c.charCodeAt(0));
        if (fragmented) {
            for (const byte of data) connection.receive(Uint8Array.of(byte));
        } else connection.receive(data);
    };
    await connection.request('RVBOOT1',new Uint8Array());
    await assert.rejects(connection.upload({...app,crc:app.crc^1}), /ERR CRC/);
    assert.deepEqual(exits,[]);
    for (fragmented of [true,false]) {
        output = '';
        result = undefined;
        await connection.upload(app);
        assert.equal(output,'请输入数字');
        assert.equal(connection.running,true);
        await connection.write(new TextEncoder().encode('41\n'));
        assert.equal(result,-7);
        assert.equal(output,'请输入数字42');
        assert.equal(connection.running,false);
    }
    assert.deepEqual(exits,[0xfffffff9,0xfffffff9]);
    console.log('PASS boot.hex, CRC rejection, repeat upload, UTF-8 serial chunks, signed exit');
}
test().catch(e=>{console.error(e);process.exitCode=1;});
