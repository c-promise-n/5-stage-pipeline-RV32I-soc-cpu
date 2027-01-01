'use strict';
const $ = id => document.getElementById(id);
const source = $('source');
let config, image, link, busy = false, online = false, writing = false;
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
    $('target').textContent = hardware ? (online ? '实板在线 · 115200' : '串口握手中') :
        (online ? '本地模拟' : '未连接');
    $('target').classList.toggle('online',hardware && online);
    $('connect').textContent = hardware ? '断开串口' : '连接开发板';
    $('connect').disabled = busy || !config;
    $('reset').textContent = hardware ? '复位说明' : '复位模拟器';
    $('reset').disabled = busy || !config;
    $('build').disabled = busy || running || !config;
    $('run').disabled = $('build').disabled || !online;
    $('input').disabled = $('submit').disabled = !running || writing;
    $('input').placeholder = running ? '输入数据，按 Enter 发送' : '程序运行后，在这里输入数据';
    $('asmTab').disabled = $('export').disabled = !image;
    $('example').disabled = $('open').disabled = $('library').disabled = busy || !config;
    source.readOnly = busy;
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
    if (event.key === 'Tab' && !busy) {
        event.preventDefault();
        source.setRangeText('    ',source.selectionStart,source.selectionEnd,'end');
        edit();
    }
};
function loadCode(text) {
    if (text.length > 65536) return print('文件超过 65536 字符。\n','err');
    if (source.value && source.value !== text && !Object.values(config.examples).includes(source.value) &&
        !confirm('替换当前草稿？如需保留，请先保存源码。')) return;
    source.value = text;
    source.scrollTop = source.scrollLeft = 0;
    edit();
}
$('example').onchange = e => {
    if (e.target.value) loadCode(config.examples[e.target.value]);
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

async function drop(target,error) {
    if (target !== link) return;
    online = false;
    link = null;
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
            controls();
            $('input').focus();
        },
        stdout: text => print(text),
        done(code) {
            print('程序结束 · 返回值 '+code+' · Bootloader 已就绪\n','ok');
            statusText('运行结束 · 返回值 '+code);
            $('input').value = '';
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

async function build(run) {
    const target = link;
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
        if (run && target === link && online) {
            try {
                statusText('开始下载…');
                await target.upload(image);
            } catch(e) {
                await drop(target,e);
            }
        }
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
    if (!link?.running || writing) return;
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
    edit();
    await attach(null);
    if (config.error) print(config.error+'\n','err');
    else print('点击“编译并运行”启动程序。交互加法示例可输入 17 25。\n','note');
}
init().catch(e => print(e.message+'\n','err'));
