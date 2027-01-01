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
const python = process.env.PYTHON || (process.platform === 'win32' ? 'python' : 'python3');
const source = fs.readFileSync(path.join(root,'examples','mandelbrot.c'),'utf8');
const app = JSON.parse(execFileSync(python,
    ['-c','from build import compile_image; import json,sys; print(json.dumps(compile_image(sys.stdin.read())))'],
    {cwd:root,input:source,encoding:'utf8'}));
const cpu = makeCPU(rom);
let output = '', result;
const connection = new BootLink(null,{
    stdout: text => output += text,
    start() {},
    done: code => result = code,
    progress() {}
});
connection.write = async bytes => {
    const out = Uint8Array.from(cpu(bytes),c=>c.charCodeAt(0));
    connection.receive(out);
};

async function runMode(mode,parameters='-2048 0 12288 64 16384') {
    await connection.upload(app,100000000);
    await connection.write(new TextEncoder().encode(mode+'\n'));
    await connection.write(new TextEncoder().encode(parameters+'\n'));
    assert.equal(result,0);
    assert.equal(connection.running,false);
    const runOutput = output;
    output = '';
    result = undefined;
    return runOutput;
}

async function test() {
    await connection.request('RVBOOT1',new Uint8Array());
    const render = await runMode(0);
    assert.match(render,/^@READY$/m);
    assert.match(render,/^@MNDL,2,256,160,64$/m);
    assert.equal((render.match(/^@R[0-9a-f]{512}$/gm) || []).length,160);
    assert.match(render,/^@DONE,\d+,[0-9a-f]{8}$/m);
    assert.match(render,/^@CFG,-2048,0,12288,64,16384$/m);
    assert.match(render,/PASS: Mandelbrot calculation verified/);

    const stress = await runMode(1);
    assert.match(stress,/^@STRESS,2,\d+,[0-9a-f]{8}$/m);
    assert.match(stress,/PASS: stress calculation verified/);

    const zoom = await runMode(0,'-2253 205 2048 32 12288');
    assert.match(zoom,/^@CFG,-2253,205,2048,32,12288$/m);
    assert.match(zoom,/^@MNDL,2,256,160,32$/m);
    assert.equal((zoom.match(/^@R[0-9a-f]{512}$/gm) || []).length,160);

    await connection.upload(app,100000000);
    await connection.write(new TextEncoder().encode('0\n'));
    await connection.write(new TextEncoder().encode('-2048 0 999 64 16384\n'));
    assert.equal(result,2);
    assert.match(output,/FAIL: invalid parameters/);
    console.log(`PASS Mandelbrot render and stress · BIN ${app.size} B · RAM ${app.ram} B`);
}

test().catch(error => {
    console.error(error);
    process.exitCode = 1;
});
