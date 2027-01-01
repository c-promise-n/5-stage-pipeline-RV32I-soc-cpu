'use strict';
const $ = id => document.getElementById(id);
const source = $('source');
let config, image, link, busy = false, online = false, writing = false;
let activeExample = '', runExample = '', demoRx = '', demoFrame = null, demoConfig = null, demoStarted = 0;
let demoResultReceived = false, demoModeSent = false;
const statusText = text => $('status').textContent = text;

function print(text, style='') {
    const log = $('log');
    const wasBottom = log.scrollHeight-log.scrollTop-log.clientHeight < 36;
    if (style && style !== 'echo' && log.lastChild && !log.lastChild.textContent.endsWith('\n')) text = '\n'+text;
    if (log.lastChild?.className === style && log.lastChild.textContent.length < 4096) {
        log.lastChild.firstChild.appendData(text);
    } else {
        const span = document.createElement('span');
        span.className = style;
        span.append(document.createTextNode(text));
        log.append(span);
    }
    while (log.childElementCount > 256) log.firstChild.remove();
    if (wasBottom) log.scrollTop = log.scrollHeight;
}

function controls() {
    const hardware = !!link?.port;
    const running = !!link?.running;
    const mandelbrot = activeExample === 'mandelbrot';
    $('target').textContent = hardware ? (online ? '实板在线 · 115200' : '串口握手中') :
        (online ? '本地模拟' : '未连接');
    $('target').classList.toggle('online',hardware && online);
    $('connect').textContent = hardware ? '断开串口' : '连接开发板';
    $('connect').disabled = busy || !config;
    $('reset').textContent = hardware ? '复位说明' : '复位模拟器';
    $('reset').disabled = busy || !config;
    $('build').disabled = busy || running || !config;
    $('run').disabled = $('build').disabled || !online;
    $('input').disabled = $('submit').disabled = !running || writing || (runExample === 'mandelbrot' && !awaitingInput);
    $('input').placeholder = runExample === 'mandelbrot' && running ?
        awaitingInput ? '例如 -2048 0 12288 64 16384' : '程序运行中…' :
        (running ? '输入数据，按 Enter 发送' : '程序运行后，在这里输入数据');
    $('asmTab').disabled = $('export').disabled = !image;
    $('example').disabled = $('open').disabled = $('library').disabled = busy || running || !config;
    viewControls();
    $('console-title').textContent = mandelbrot ? '渲染命令行' : '交互终端';
    $('send').hidden = false;
    $('visualizer').hidden = !mandelbrot;
    $('right').classList.toggle('has-visualizer', mandelbrot);
    source.readOnly = busy || running;
}

function showSource(show) {
    $('code').hidden = !show;
    $('asm').hidden = show;
    $('srcTab').classList.toggle('active',show);
    $('asmTab').classList.toggle('active',!show);
}
$('srcTab').onclick = () => showSource(true);
$('asmTab').onclick = () => showSource(false);

function position() {
    const before = source.value.slice(0,source.selectionStart);
    $('cursor').textContent = '行 '+before.split('\n').length+'，列 '+(before.length-before.lastIndexOf('\n'));
}
function scrollCode() {
    $('lines').scrollTop = $('highlight').scrollTop = source.scrollTop;
    $('highlight').scrollLeft = source.scrollLeft;
}
source.onscroll = scrollCode;
document.addEventListener('selectionchange',position);

function edit() {
    resetVisualization();
    const code = source.value;
    const tokens = /\/\*[\s\S]*?(?:\*\/|$)|\/\/[^\n]*|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|#[ \t]*\w+|\b(?:void|char|short|int|long|unsigned|signed|const|volatile|static|return|if|else|while|for|do|switch|case|default|break|continue|struct|enum|typedef|sizeof|float|double)\b|\b(?:0x[\da-fA-F]+|\d+)\b|\b\w+(?=\s*\()/g;
    const parts = document.createDocumentFragment();
    let index = 0;
    for (const match of code.matchAll(tokens)) {
        const t = match[0];
        parts.append(code.slice(index,match.index));
        index = match.index+t.length;
        const span = document.createElement('span');
        span.className = t.startsWith('/') ? 'comment' : /^['"]/.test(t) ? 'str' :
            /^\d/.test(t) ? 'num' : /^\s*\(/.test(code.slice(index)) && !/^(if|while|for|switch|return)$/.test(t) ? 'fn' : 'kw';
        span.textContent = t;
        parts.append(span);
    }
    parts.append(code.slice(index)+'\n');
    $('highlight').replaceChildren(parts);
    $('lines').textContent = code.split('\n').map((_,i)=>i+1).join('\n')+'\n';
    try {
        localStorage.setItem('rv32i-draft',code);
        $('draft').textContent = '草稿已存至本机';
    } catch { $('draft').textContent = '请手动保存'; }
    image = null;
    $('asm').textContent = '';
    $('size').textContent = '—';
    $('usage').textContent = '— / 24 KiB';
    $('progress').value = 0;
    if (!link?.running) statusText('等待编译');
    showSource(true);
    position();
    scrollCode();
    controls();
}
source.oninput = edit;
$('library').onchange = edit;
source.onkeydown = event => {
    if (event.key === 'Tab' && !source.readOnly) {
        event.preventDefault();
        source.setRangeText('    ',source.selectionStart,source.selectionEnd,'end');
        edit();
    }
};
function loadCode(text, name='') {
    if (text.length > 65536) return print('文件超过 65536 字符。\n','err');
    if (source.value && source.value !== text && !Object.values(config.examples).includes(source.value) &&
        !confirm('替换当前草稿？如需保留，请先保存源码。')) return;
    activeExample = name;
    source.value = text;
    source.scrollTop = source.scrollLeft = 0;
    edit();
}
$('example').onchange = e => {
    if (e.target.value) loadCode(config.examples[e.target.value],e.target.value);
    e.target.value = '';
};
$('open').onclick = () => $('file').click();
$('file').onchange = async e => {
    const file = e.target.files[0];
    if (file) loadCode(await file.text());
    e.target.value = '';
};
function save(name,content) {
    const url = URL.createObjectURL(new Blob([content]));
    const a = document.createElement('a');
    a.download = name;
    a.href = url;
    a.click();
    setTimeout(()=>URL.revokeObjectURL(url),1000);
}
$('save').onclick = () => save('main.c',source.value);
$('export').onclick = () => save('main.bin',Uint8Array.from(atob(image.bin),c=>c.charCodeAt(0)));
$('clear').onclick = () => $('log').replaceChildren();

function visualStatus(text,good=false) {
    $('visual-status').textContent = text;
    $('visual-status').style.color = good ? '#08795b' : '';
}

function visualMessage(title,note) {
    $('visual-empty').hidden = false;
    $('visual-empty-title').textContent = title;
    $('visual-empty-note').textContent = note;
}

function q12(value) {
    return (value/4096).toFixed(3).replace(/\.?0+$/,'');
}

let view = VIEWS.full, redrawTimer;
let demoFailed = false, awaitingInput = false, sentView = false, canRedraw = false;
const stressMode = () => $('mandel-mode').value === 'stress';
const manualView = () => $('mandel-preset').value === 'manual';

function viewControls() {
    const locked = busy || !!link?.running;
    const zoom = !locked && canRedraw && !stressMode();
    $('mandel-mode').disabled = $('mandel-preset').disabled = locked;
    $('zoom-in').disabled = !zoom || view[2] <= 1024;
    $('zoom-out').disabled = !zoom || view[2] >= 16384;
    $('zoom-reset').disabled = locked;
    $('mandel-canvas').classList.toggle('interactive',zoom);
    const manual = manualView() && !demoConfig;
    $('zoom-scale').textContent = manual ? '—' : (12288/view[2]).toFixed(2)+'×';
    $('view-params').textContent = manual ? '等待手动输入' : view.join(' ');
    $('view-hint').textContent = stressMode() ? '两轮计算 · 无像素传输' :
        zoom ? '滚轮缩放 · 点击居中' : '图像校验后可缩放';
}

function cancelRedraw() {
    clearTimeout(redrawTimer);
    redrawTimer = undefined;
}

function chooseView(name, params) {
    cancelRedraw();
    $('mandel-preset').value = name;
    if (params) view = params;
    if (!params || !canRedraw || stressMode()) return resetVisualization();
    viewControls();
    visualStatus('即将重新计算…');
    // Coalesce wheel events before re-uploading the unchanged RV32I binary.
    redrawTimer = setTimeout(() => {
        redrawTimer = undefined;
        if (!canRedraw || busy || !online || !image || !link || link.running) return;
        transfer(link,'mandelbrot');
    },300);
}

$('mandel-preset').onchange = e => chooseView(e.target.value,VIEWS[e.target.value]);
$('mandel-mode').onchange = () => resetVisualization();
$('zoom-reset').onclick = () => chooseView('full',VIEWS.full);
function navigateView(factor,event) {
    if (!canRedraw || busy || link?.running || stressMode()) return;
    const point = event ? viewPoint(event.currentTarget.getBoundingClientRect(),event.clientX,event.clientY) : {x:0,y:0};
    if (!point) return;
    if (event) event.preventDefault();
    const next = changeView(view,point,factor,event?.type === 'click');
    if (next.some((n,i) => n !== view[i])) chooseView('custom',next);
}
$('zoom-in').onclick = () => navigateView(.5);
$('zoom-out').onclick = () => navigateView(2);
$('mandel-canvas').onclick = e => navigateView(1,e);
$('mandel-canvas').addEventListener('wheel',e => {
    if (e.ctrlKey || e.metaKey || !e.deltaY) return;
    const delta = e.deltaY * (e.deltaMode === 1 ? 32 : e.deltaMode === 2 ? 100 : 1);
    navigateView(2 ** Math.max(-1,Math.min(1,delta/100)),e);
},{passive:false});

function resetVisualization(started=false) {
    cancelRedraw();
    demoRx = '';
    demoFrame = demoConfig = null;
    demoResultReceived = demoModeSent = demoFailed = awaitingInput = sentView = canRedraw = false;
    $('visual-resolution').textContent = 'RV32I 定点计算 · 256 × 160';
    $('visual-work').textContent = $('visual-time').textContent = '—';
    $('visual-empty').hidden = true;
    const canvas = $('mandel-canvas');
    canvas.getContext('2d').clearRect(0,0,canvas.width,canvas.height);
    visualMessage(started ? '等待参数确认' : '准备就绪',
        started ? (manualView() ? '请在终端输入五个整数' : '正在发送视口参数') : '选择景点后点击「编译并运行」');
    visualStatus(started ? '等待参数确认' : '等待运行');
    viewControls();
}

function drawMandelRow(row) {
    const palette = [
        [9,17,34],[34,42,110],[48,94,196],[54,178,205],
        [118,220,168],[247,216,119],[231,119,104],[252,240,219]
    ];
    const ctx = $('mandel-canvas').getContext('2d');
    const image = ctx.createImageData(demoFrame.width,1);
    for (let x=0; x<demoFrame.width; ++x) {
        const iter = demoFrame.pixels[row*demoFrame.width+x];
        const offset = x*4;
        if (iter >= demoFrame.maxIter) {
            image.data.set([5,9,20,255],offset);
            continue;
        }
        const scaled = iter*(palette.length-1)/demoFrame.maxIter;
        const index = Math.floor(scaled), fraction = scaled-index;
        const a = palette[index], b = palette[Math.min(index+1,palette.length-1)];
        for (let channel=0; channel<3; ++channel)
            image.data[offset+channel] = Math.round(a[channel]+(b[channel]-a[channel])*fraction);
        image.data[offset+3] = 255;
    }
    ctx.putImageData(image,0,row);
    $('visual-empty').hidden = true;
}

function failVisualization(message) {
    demoFailed = true;
    visualStatus('数据校验失败');
    print('曼德勃罗可视化：'+message+'\n','err');
}

function handleDemoLine(line) {
    if (line === '@READY') {
        if (!demoModeSent) {
            demoModeSent = true;
            const mode = $('mandel-mode').value === 'stress' ? '1\n' : '0\n';
            const target = link;
            target?.write(encode(mode)).catch(e => drop(target,e));
        }
        return true;
    }
    if (line.startsWith('Viewport Q12:') && demoModeSent && !sentView) {
        sentView = true;
        if (manualView()) {
            awaitingInput = true;
            controls();
            $('input').focus();
            return false;
        }
        const params = view.join(' ')+'\n';
        print('Q12  '+params,'echo');
        const target = link;
        target.write(encode(params)).catch(e => drop(target,e));
        return true;
    }
    let match = line.match(/^@CFG,(-?\d+),(-?\d+),(\d+),(\d+),(\d+)$/);
    if (match) {
        const params = match.slice(1).map(Number);
        const [x,y,w,iterations,escape] = params;
        if (!sentView || demoConfig || (!manualView() && params.some((n,i) => n !== view[i])) ||
            Math.abs(x)>8192 || Math.abs(y)>8192 || w<1024 || w>16384 ||
            iterations<8 || iterations>128 || escape<4096 || escape>16384) {
            failVisualization('CPU 确认的视口参数不匹配。');
            return true;
        }
        demoStarted = performance.now();
        awaitingInput = false;
        demoConfig = {maxIter:iterations};
        view = params;
        controls();
        $('visual-resolution').textContent = '256 × 160 · 中心 ('+q12(x)+', '+q12(y)+') · '+iterations+' 次迭代';
        if (stressMode()) {
            visualMessage('CPU 压力测试','正在计算两帧 · 不传输像素');
            visualStatus('计算中');
        }
        return true;
    }
    match = line.match(/^@MNDL,2,(\d+),(\d+),(\d+)$/);
    if (match) {
        const width = Number(match[1]), height = Number(match[2]), maxIter = Number(match[3]);
        if (stressMode() || demoFrame || width !== 256 || height !== 160 || maxIter !== demoConfig?.maxIter) {
            failVisualization('图像尺寸或迭代参数不匹配。');
            return true;
        }
        demoFrame = {
            width, height, maxIter,
            checksum:2166136261, total:0, rows:0,
            pixels:new Uint8Array(width*height)
        };
        $('visual-work').textContent = '接收像素…';
        visualStatus('正在绘制');
        return true;
    }
    match = line.match(/^@R([0-9a-f]+)$/);
    if (match && demoFrame) {
        if (match[1].length !== demoFrame.width*2) {
            failVisualization('图像行宽不匹配。');
            return true;
        }
        if (demoFrame.rows >= demoFrame.height) {
            failVisualization('收到多余的图像行。');
            return true;
        }
        const row = demoFrame.rows++;
        for (let x=0; x<demoFrame.width; ++x) {
            const value = parseInt(match[1].slice(x*2,x*2+2),16);
            if (value > demoFrame.maxIter) {
                failVisualization('像素迭代值超出范围。');
                return true;
            }
            demoFrame.pixels[row*demoFrame.width+x] = value;
            demoFrame.total += value;
            demoFrame.checksum = Math.imul(demoFrame.checksum ^ value,16777619)>>>0;
        }
        drawMandelRow(row);
        $('visual-work').textContent = row+1+' / '+demoFrame.height+' 行';
        return true;
    }
    match = line.match(/^@DONE,(\d+),([0-9a-f]{8})$/);
    if (match && demoFrame) {
        demoResultReceived = true;
        const valid = !demoFailed && demoFrame.rows === demoFrame.height &&
            demoFrame.total === Number(match[1]) &&
            demoFrame.checksum === (parseInt(match[2],16)>>>0);
        if (valid) {
            $('visual-work').textContent = demoFrame.total.toLocaleString('zh-CN')+' 次迭代';
            $('visual-time').textContent = ((performance.now()-demoStarted)/1000).toFixed(2)+' s';
            visualStatus('图像校验通过',true);
            print('图像校验通过 · FNV-1a '+match[2]+'\n','ok');
        } else {
            visualMessage('图像校验失败','请重新运行并检查程序输出');
            failVisualization('像素数量或校验和不匹配。');
        }
        return true;
    }
    match = line.match(/^@STRESS,(\d+),(\d+),([0-9a-f]{8})$/);
    if (match) {
        demoResultReceived = true;
        const passes = Number(match[1]), total = Number(match[2]);
        const valid = !demoFailed && stressMode() && passes === 2 && demoConfig &&
            total >= 256*160*passes && total % passes === 0 &&
            total <= 256*160*demoConfig.maxIter*passes;
        if (valid) {
            $('visual-work').textContent = passes+' 轮 · '+total.toLocaleString('zh-CN')+' 次迭代';
            $('visual-time').textContent = ((performance.now()-demoStarted)/1000).toFixed(2)+' s';
            visualMessage('压力测试完成','重复计算 '+passes+' 帧 · 未传输像素');
            visualStatus('两轮结果一致',true);
            print('两轮计算一致 · FNV-1a '+match[3]+'\n','ok');
        } else {
            visualMessage('压力测试失败','请重新运行并检查程序输出');
            failVisualization('压力测试结果不匹配。');
        }
        return true;
    }
    if (line.startsWith('@CFG') || line.startsWith('@MNDL') || line.startsWith('@R') ||
        line.startsWith('@DONE') || line.startsWith('@STRESS')) {
        failVisualization('收到格式无效的数据。');
        return true;
    }
    return false;
}

function routeOutput(text,flush=false) {
    if (runExample !== 'mandelbrot') {
        print(text);
        return;
    }
    demoRx += text;
    let end;
    while ((end=demoRx.indexOf('\n')) >= 0) {
        const line = demoRx.slice(0,end).replace(/\r$/,'');
        demoRx = demoRx.slice(end+1);
        if (!handleDemoLine(line)) print(line+'\n');
    }
    if (flush && demoRx) {
        if (!handleDemoLine(demoRx)) print(demoRx);
        demoRx = '';
    } else if (demoRx.length > 4096) {
        print(demoRx.slice(0,-256),'err');
        demoRx = demoRx.slice(-256);
    }
}

async function drop(target,error) {
    if (target !== link) return;
    online = false;
    link = null;
    runExample = '';
    resetVisualization();
    if (error) {
        print(error.message+'\n'+(target.port ?
            '请确认烧录了 boot.hex，按下并松开 BTNC，再重新连接串口。' :
            '请检查程序并复位模拟器。')+'\n','err');
        statusText('连接中断');
    }
    controls();
    await target.close();
}

async function attach(port) {
    busy = true;
    if (link) await drop(link);
    const target = new BootLink(port,{
        error: e => drop(target,e),
        progress: (n,total) => statusText('传输中 · '+Math.round(100*n/total)+'%'),
        start() {
            statusText('程序运行中');
            print('CRC32 校验通过 · 程序入口 0x1000\n','ok');
            if (runExample === 'mandelbrot') {
                resetVisualization(true);
                const mode = $('mandel-mode').value;
                print('曼德勃罗 '+(mode === 'stress' ? '压力测试' : '图像渲染')+'已启动，等待程序就绪。\n','note');
            }
            controls();
            $('input').focus();
        },
        stdout: text => routeOutput(text),
        done(code) {
            routeOutput('',true);
            print('程序结束 · 返回值 '+code+' · Bootloader 已就绪\n','ok');
            canRedraw = runExample === 'mandelbrot' && code === 0 && demoResultReceived &&
                !demoFailed && !!demoFrame && !stressMode();
            if (runExample === 'mandelbrot' && code !== 0)
                visualStatus('程序失败 · 退出码 '+code);
            else if (runExample === 'mandelbrot' && !demoResultReceived)
                visualStatus('未收到有效结果');
            statusText('运行结束 · 返回值 '+code);
            $('input').value = '';
            runExample = '';
            controls();
        }
    });
    link = target;
    controls();
    try {
        await target.open(config.boot);
        if (target !== link) return;
        online = true;
        statusText('Bootloader 已就绪');
        print(port ? '实板握手成功 · RVBOOT1 · 115200 8N1\n' :
            '本地模拟 · RVBOOT1 已就绪 · 未使用实板\n','ok');
        if (port) print('如需中止程序，请按板上 BTNC 并重新连接。\n','note');
    } catch (e) {
        await drop(target,e);
    } finally {
        busy = false;
        controls();
    }
}
$('connect').onclick = async () => {
    cancelRedraw();
    if (link?.port) return attach(null);
    if (!navigator.serial) return print('请用桌面版 Edge 或 Chrome 打开本机地址。\n','err');
    try {
        const port = await navigator.serial.requestPort();
        await attach(port);
    } catch(e) {
        if (e.name !== 'NotFoundError') print(e.message+'\n','err');
    }
};
$('reset').onclick = () => {
    if (!link?.port) return attach(null);
    alert('请按下并松开 Basys 3 中央复位键 BTNC，点击“断开串口”，然后重新连接开发板。断开串口不会停止板上的程序。');
};

async function transfer(target,programExample) {
    busy = true;
    runExample = programExample;
    controls();
    statusText('开始下载…');
    try {
        await target.upload(image,programExample === 'mandelbrot' ? MANDEL_STEPS : 12000000);
    } catch(e) {
        await drop(target,e);
    } finally {
        busy = false;
        controls();
    }
}

async function build(run) {
    cancelRedraw();
    const target = link;
    const programExample = activeExample;
    busy = true;
    controls();
    statusText('编译中…');
    print('› 编译 main.c  ·  '+$('library').value+'  ·  '+$('target').textContent+'\n','note');
    try {
        const response = await fetch('/compile',{method:'POST',headers:{'Content-Type':'application/json'},
            body:JSON.stringify({source:source.value,library:$('library').value})});
        if (response.status === 413) throw Error('请求体超过 128 KiB');
        const result = await response.json();
        if (result.error) throw Error(result.error);
        image = result;
        $('size').textContent = 'BIN  '+image.size+' B';
        $('usage').textContent = (image.ram/1024).toFixed(2)+' / 24 KiB';
        $('progress').value = image.ram;
        $('asm').textContent = image.asm;
        if (image.notes) print(image.notes,'note');
        print('编译成功 · '+image.size+' B · CRC32 '+hex(image.crc)+'\n','note');
        statusText('编译成功');
        if (run && target === link && online) await transfer(target,programExample);
    } catch(e) {
        statusText('编译失败');
        print(e.message+'\n','err');
    } finally {
        busy = false;
        controls();
    }
}
$('run').onclick = () => build(true);
$('build').onclick = () => build(false);
$('send').onsubmit = async event => {
    event.preventDefault();
    if ($('input').disabled) return;
    const target = link;
    const line = $('input').value+'\n';
    if (encode(line).length > 128) return print('每行最多 127 字节，请分行发送。\n','err');
    $('input').value = '';
    writing = true;
    controls();
    print(line,'echo');
    try { await target.write(encode(line)); }
    catch(e) { await drop(target,e); }
    finally {
        writing = false;
        controls();
        if (link?.running) $('input').focus();
    }
};
document.onkeydown = event => {
    if (!(event.ctrlKey || event.metaKey)) return;
    if (event.key === 'Enter') { event.preventDefault(); $('run').click(); }
    if (event.key.toLowerCase() === 's') { event.preventDefault(); $('save').click(); }
};

async function init() {
    config = await (await fetch('/config')).json();
    $('compiler').textContent = config.version || '未找到交叉编译器';
    let draft;
    try { draft = localStorage.getItem('rv32i-draft'); } catch {}
    source.value = draft ?? config.examples.add;
    activeExample = Object.keys(config.examples).find(name => config.examples[name] === source.value) || '';
    edit();
    await attach(null);
    if (config.error) print(config.error+'\n','err');
    else print('点击“编译并运行”启动程序。交互加法示例可输入 17 25。\n','note');
}
init().catch(e => print(e.message+'\n','err'));
