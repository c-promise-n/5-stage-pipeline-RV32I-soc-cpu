// RV32I functional preview. UART reads suspend the worker until the next packet.
// No cycle or FIFO timing model. Both targets execute the same loader and application.
'use strict';
function makeCPU(boot, onExitCode = () => {}, emit){
 const m=new DataView(new ArrayBuffer(32768)),r=new Int32Array(32);
 boot.trim().split(/\s+/).forEach((h,i)=>m.setUint32(i*4,parseInt(h,16),true));
 let pc=0;
 return function run(input,stepLimit=12000000){
  let pos=0,output='',idle=0,sent=0;
  for(let steps=0;steps<stepLimit;steps++){
   const w=m.getUint32(pc,true), op=w&127,d=w>>>7&31,f=w>>>12&7;
   const a=r[w>>>15&31],b=r[w>>>20&31],imm=w>>20,hi=w>>>25;
   let next=pc+4, addr,v;
   switch(op){
   case 0x37:v=w&-4096;break;
   case 0x17:v=pc+(w&-4096);break;
   case 0x6f:
    v=next;next=pc+((w>>31<<20)|(w&0xff000)|(w>>>9&0x800)|(w>>>20&0x7fe));break;
   case 0x67:v=next;next=(a+imm)&~1;break;
   case 0x63:
    if([a===b,a!==b,false,false,a<b,a>=b,(a>>>0)<(b>>>0),(a>>>0)>=(b>>>0)][f])
     next=pc+((w>>31<<12)|(w<<4&0x800)|(w>>>20&0x7e0)|(w>>>7&0x1e));
    break;
   case 0x13:case 0x33:{
    const y=op===0x13?imm:b;
    switch(f){
     case 0:v=op===0x33&&hi===32?a-y:a+y;break;
     case 1:v=a<<y;break;
     case 2:v=+(a<y);break;
     case 3:v=+((a>>>0)<(y>>>0));break;
     case 4:v=a^y;break;
     case 5:v=hi===32?a>>y:a>>>y;break;
     case 6:v=a|y;break;
     case 7:v=a&y;break;
    }break;
   }
   case 3:
    addr=(a+imm)>>>0;
    if(addr===0x80000008){
     v=pos<input.length?0:2;
     if(v===2 && ++idle>32)return output;
    }else if(addr===0x80000004){v=input[pos++];idle=0}
    else if(f===0)v=m.getInt8(addr);
    else if(f===1)v=m.getInt16(addr,true);
    else if(f===2)v=m.getInt32(addr,true);
    else if(f===4)v=m.getUint8(addr);
    else if(f===5)v=m.getUint16(addr,true);
    break;
   case 0x23:
    addr=(a+((w>>25<<5)|(w>>>7&31)))>>>0;
    if(addr===0x80000000){
     if(++sent>131072)throw Error('单次输出超过 128 KiB');
     output+=String.fromCharCode(b&255);idle=0;
     // Forward the config echo before computing pixels, then stream rows.
     // Keep the output limit cumulative across all chunks of this input.
     if(emit && stepLimit>12000000 && (b&255)===10 && (sent<256 || output.length>=512)){
      emit(output);
      output='';
     }
    }
    else if(addr===0x80002010 && f===2)onExitCode(b>>>0); // exit_reg does not halt the CPU
    else if(f===0)m.setUint8(addr,b);
    else if(f===1)m.setUint16(addr,b,true);
    else m.setInt32(addr,b,true);
    break;
   default:throw Error('未知指令 PC=0x'+pc.toString(16));
   }
   if(d && v!==undefined)r[d]=v;
   pc=next;
  }
  throw Error('本地执行超过 '+stepLimit.toLocaleString('zh-CN')+' 条指令预算，请复位模拟器。');
 }
}

let cpu;
function sendChunk(raw) {
 if(raw) postMessage({out:Uint8Array.from(raw, c => c.charCodeAt(0))});
}
onmessage = ({data}) => {
 try {
  if (data.boot) cpu = makeCPU(data.boot, undefined, sendChunk);
  sendChunk(cpu(data.bytes || new Uint8Array(),data.stepLimit));
 } catch (error) {
  postMessage({error:error.message});
 }
};
