'use strict';
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');
const assert = require('node:assert/strict');
const root = path.join(__dirname, '..');
const web = name => fs.readFileSync(path.join(root,'web',name+'.js'),'utf8');
const BootLink = vm.runInThisContext(web('link')+'\nBootLink');
const {MANDEL_STEPS,VIEWS,viewPoint,changeView} = vm.runInThisContext(
    web('explorer')+'\n({MANDEL_STEPS,VIEWS,viewPoint,changeView})');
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
    const out = Uint8Array.from(cpu(bytes,connection.stepLimit),c=>c.charCodeAt(0));
    connection.receive(out);
};

async function runMode(mode,parameters='-2048 0 12288 64 16384') {
    await connection.upload(app,MANDEL_STEPS);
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
    // A 256:160 image centered inside both tall and wide canvas elements.
    const tall = {left:10,top:20,width:512,height:400};
    const wide = {left:0,top:0,width:600,height:320};
    assert.equal(viewPoint(tall,266,59),null);
    assert.equal(viewPoint(wide,43,160),null);
    const anchor = viewPoint(tall,394,140);
    assert.deepEqual(anchor,{x:.25,y:.25});
    assert.deepEqual(viewPoint(wide,428,80),anchor);
    const closer = changeView(VIEWS.full,anchor,.5);
    assert.deepEqual(closer,[-512,960,6144,64,16384]);
    assert.deepEqual(changeView(closer,anchor,2),VIEWS.full);
    assert.deepEqual(changeView(VIEWS.full,anchor,1,true),[1024,1920,12288,64,16384]);
    assert.equal(changeView(VIEWS.full,anchor,1/64)[2],1024);
    assert.deepEqual(changeView([8192,8192,16384,8,4096],anchor,2,true),[8192,8192,16384,8,4096]);


    await connection.request('RVBOOT1',new Uint8Array());
    const render = await runMode(0);
    assert.match(render,/^@READY$/m);
    assert.match(render,/^@MNDL,2,256,160,64$/m);
    assert.equal((render.match(/^@R[0-9a-f]{512}$/gm) || []).length,160);
    assert.match(render,/^@DONE,898001,c3a7ffc6$/m);
    assert.match(render,/^@CFG,-2048,0,12288,64,16384$/m);
    assert.match(render,/Mandelbrot frame sent/);

    const stress = await runMode(1);
    assert.match(stress,/^@STRESS,2,1796002,c3a7ffc6$/m);
    assert.match(stress,/PASS: stress calculation verified/);

    // The high nibble of this FNV value is zero. Keep all eight digits on the wire.
    const short = '-2048 0 12288 16 16384';
    assert.match(await runMode(0,short), /^@DONE,334167,015c93fc$/m);
    assert.match(await runMode(1,short), /^@STRESS,2,668334,015c93fc$/m);

    for (const [name,total] of [['north',904659],['coast',1201344],['west',1047142]]) {
        const view = await runMode(0,VIEWS[name].join(' '));
        assert.ok(view.includes('@DONE,'+total+','),name);
    }

    const zoom = await runMode(0,'-2253 205 2048 32 12288');
    assert.match(zoom,/^@CFG,-2253,205,2048,32,12288$/m);
    assert.match(zoom,/^@MNDL,2,256,160,32$/m);
    assert.equal((zoom.match(/^@R[0-9a-f]{512}$/gm) || []).length,160);

    await connection.upload(app,MANDEL_STEPS);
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
