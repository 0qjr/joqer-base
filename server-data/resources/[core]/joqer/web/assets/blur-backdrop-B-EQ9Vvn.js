import{A as e,E as t,S as n,u as r,w as i}from"./index-Bk7ziLIp.js";var a=e(t(),1),o=i(),s=4,c=3,l=40,u=.5,d=1e3,f=`
attribute vec2 a_pos;
varying vec2 v_uv;
uniform vec4 u_rect;
uniform float u_flip;
void main() {
	vec2 uv = a_pos * 0.5 + 0.5;
	float y = u_rect.y + (1.0 - uv.y) * u_rect.w;
	v_uv = vec2(u_rect.x + uv.x * u_rect.z, mix(y, 1.0 - y, u_flip));
	gl_Position = vec4(a_pos, 0.0, 1.0);
}`,p=`
precision mediump float;
varying vec2 v_uv;
uniform sampler2D u_tex;
uniform vec2 u_step;
void main() {
	gl_FragColor = 0.25 * (
		texture2D(u_tex, v_uv + vec2(-u_step.x, -u_step.y)) +
		texture2D(u_tex, v_uv + vec2(u_step.x, -u_step.y)) +
		texture2D(u_tex, v_uv + vec2(-u_step.x, u_step.y)) +
		texture2D(u_tex, v_uv + vec2(u_step.x, u_step.y)));
}`,m=`
	vec4 sum = vec4(0.0);
	float total = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			float w = exp(-float(x * x + y * y) / 8.0);
			sum += texture2D(u_tex, v_uv + vec2(float(x), float(y)) * u_step) * w;
			total += w;
		}
	}
	vec3 color = sum.rgb / total;`,h=`
precision mediump float;
varying vec2 v_uv;
uniform sampler2D u_tex;
uniform vec2 u_step;
void main() {`+m+`
	gl_FragColor = vec4(color, 1.0);
}`,g=`
precision highp float;
varying vec2 v_uv;
uniform sampler2D u_tex;
uniform vec2 u_step;
uniform vec4 u_box;
uniform vec4 u_radii;
uniform float u_height;
void main() {`+m+`
	vec2 q = vec2(gl_FragCoord.x, u_height - gl_FragCoord.y) - (u_box.xy + u_box.zw) * 0.5;
	float r = q.x < 0.0 ? (q.y < 0.0 ? u_radii.x : u_radii.w) : (q.y < 0.0 ? u_radii.y : u_radii.z);
	vec2 d = abs(q) - (u_box.zw - u_box.xy) * 0.5 + r;
	float alpha = clamp(0.5 - (length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r), 0.0, 1.0);
	gl_FragColor = vec4(color * alpha, alpha);
}`,_=new Set,v=new Map,y=null,b=0,x=0,S=``,C=()=>{let e=document.createElement(`canvas`),t=e.getContext(`webgl`,{antialias:!1,depth:!1,stencil:!1,alpha:!0,premultipliedAlpha:!0,preserveDrawingBuffer:!1});if(!t)return null;let n=t.createShader(t.VERTEX_SHADER);t.shaderSource(n,f),t.compileShader(n);let r=e=>{let r=t.createShader(t.FRAGMENT_SHADER);t.shaderSource(r,e),t.compileShader(r);let i=t.createProgram();return t.attachShader(i,n),t.attachShader(i,r),t.bindAttribLocation(i,0,`a_pos`),t.linkProgram(i),{program:i,rect:t.getUniformLocation(i,`u_rect`),step:t.getUniformLocation(i,`u_step`),flip:t.getUniformLocation(i,`u_flip`),box:t.getUniformLocation(i,`u_box`),radii:t.getUniformLocation(i,`u_radii`),height:t.getUniformLocation(i,`u_height`)}};t.bindBuffer(t.ARRAY_BUFFER,t.createBuffer()),t.bufferData(t.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),t.STATIC_DRAW),t.enableVertexAttribArray(0),t.vertexAttribPointer(0,2,t.FLOAT,!1,0,0);let i=t.createTexture();t.bindTexture(t.TEXTURE_2D,i),t.texImage2D(t.TEXTURE_2D,0,t.RGBA,1,1,0,t.RGBA,t.UNSIGNED_BYTE,new Uint8Array([0,0,0,255])),t.texParameterf(t.TEXTURE_2D,t.TEXTURE_MAG_FILTER,t.LINEAR),t.texParameterf(t.TEXTURE_2D,t.TEXTURE_MIN_FILTER,t.LINEAR),t.texParameterf(t.TEXTURE_2D,t.TEXTURE_WRAP_S,t.CLAMP_TO_EDGE);let a=window.WebGL2RenderingContext?.prototype?.CFX_BIND_GAME_VIEW;return a?(t.texParameterf(t.TEXTURE_2D,t.TEXTURE_WRAP_T,a),t.texParameterf(t.TEXTURE_2D,t.TEXTURE_WRAP_T,t.CLAMP_TO_EDGE)):(t.texParameterf(t.TEXTURE_2D,t.TEXTURE_WRAP_T,t.CLAMP_TO_EDGE),t.texParameterf(t.TEXTURE_2D,t.TEXTURE_WRAP_T,t.MIRRORED_REPEAT),t.texParameterf(t.TEXTURE_2D,t.TEXTURE_WRAP_T,t.REPEAT)),{canvas:e,gl:t,gameTexture:i,gameFlipped:!a,downsample:r(p),blur:r(h),shaped:r(g),levels:[]}},w=(e,t,n)=>{let{gl:r,levels:i}=e;if(i[0]?.width!==Math.max(1,t>>1)||i[0]?.height!==Math.max(1,n>>1)){i.forEach(e=>{r.deleteTexture(e.texture),r.deleteFramebuffer(e.framebuffer)}),i.length=0;for(let e=1;e<=c;e++){let a=Math.max(1,t>>e),o=Math.max(1,n>>e),s=r.createTexture();r.bindTexture(r.TEXTURE_2D,s),r.texImage2D(r.TEXTURE_2D,0,r.RGBA,a,o,0,r.RGBA,r.UNSIGNED_BYTE,null),r.texParameteri(r.TEXTURE_2D,r.TEXTURE_MAG_FILTER,r.LINEAR),r.texParameteri(r.TEXTURE_2D,r.TEXTURE_MIN_FILTER,r.LINEAR),r.texParameteri(r.TEXTURE_2D,r.TEXTURE_WRAP_S,r.CLAMP_TO_EDGE),r.texParameteri(r.TEXTURE_2D,r.TEXTURE_WRAP_T,r.CLAMP_TO_EDGE);let c=r.createFramebuffer();r.bindFramebuffer(r.FRAMEBUFFER,c),r.framebufferTexture2D(r.FRAMEBUFFER,r.COLOR_ATTACHMENT0,r.TEXTURE_2D,s,0),i.push({texture:s,framebuffer:c,width:a,height:o})}}},T=(e=!1)=>{e&&(x=0),b||=requestAnimationFrame(M)},E=e=>{for(let t=e.parentElement;t&&t!==document.body;t=t.parentElement){let e=getComputedStyle(t);if(e.overflowX!==`visible`||e.overflowY!==`visible`)return t}return null},D=(e,t)=>{let n=v.get(e);if(!n){let t=document.createElement(`canvas`);t.style.cssText=`position:absolute;left:0;top:0;pointer-events:none`,getComputedStyle(e).position===`static`&&(e.style.position=`relative`),e.insertBefore(t,e.firstChild);let r={container:e,canvas:t,context:t.getContext(`2d`),members:new Set,measuredAt:0,dirty:!0,observer:new ResizeObserver(()=>{r.dirty=!0,T(!0)})};r.observer.observe(e),v.set(e,r),n=r}n.members.add(t),n.dirty=!0,t.group=n},O=e=>{let t=e.group;t&&(t.members.delete(e),t.dirty=!0,t.members.size||(t.observer.disconnect(),t.canvas.remove(),v.delete(t.container)))},k=e=>{let t=e.getBoundingClientRect();return{x:t.left+e.clientLeft-e.scrollLeft,y:t.top+e.clientTop-e.scrollTop}},A=(e,t)=>{let n=k(e.container);e.members.forEach(e=>{let t=e.element.getBoundingClientRect();e.offset={left:t.left-n.x,top:t.top-n.y,right:t.right-n.x,bottom:t.bottom-n.y}}),e.dirty=!1,e.measuredAt=t},j=({gl:e,gameTexture:t})=>{let n=document.querySelector(`[data-game-backdrop]`)??document.body,r=getComputedStyle(n),i=r.backgroundImage.match(/url\("?(.*?)"?\)/)?.[1],a=window.innerWidth,o=window.innerHeight,s=`${i}|${r.backgroundPosition}|${a}x${o}`;if(!i||s===S)return;S=s;let c=new Image;c.crossOrigin=`anonymous`,c.onload=()=>{if(S!==s)return;let[n,i]=r.backgroundPosition.split(` `).map(e=>parseFloat(e)/100||0),l=Math.max(a/c.width,o/c.height),u=document.createElement(`canvas`);u.width=a,u.height=o,u.getContext(`2d`).drawImage(c,(a-c.width*l)*n,(o-c.height*l)*i,c.width*l,c.height*l),e.bindTexture(e.TEXTURE_2D,t),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_WRAP_T,e.CLAMP_TO_EDGE),e.pixelStorei(e.UNPACK_FLIP_Y_WEBGL,!0),e.texImage2D(e.TEXTURE_2D,0,e.RGBA,e.RGBA,e.UNSIGNED_BYTE,u),e.pixelStorei(e.UNPACK_FLIP_Y_WEBGL,!1),T(!0)},c.src=i},M=e=>{let t=[..._].filter(e=>e.visible);if(b=t.length?requestAnimationFrame(M):0,!y||!t.length||e<x-2)return;x=Math.max(x+l,e),n()&&j(y);let{canvas:r,gl:i,gameTexture:a,gameFlipped:o,downsample:c,blur:f,shaped:p,levels:m}=y,h=window.innerWidth,g=window.innerHeight,v=Math.ceil(h/s),S=Math.ceil(g/s),C=Math.ceil(h*u),T=Math.ceil(g*u);(r.width!==C||r.height!==T)&&(r.width=C,r.height=T),w(y,h,g),i.disable(i.SCISSOR_TEST),i.useProgram(c.program),i.uniform4f(c.rect,0,0,1,1);let E=a,D=h,O=g;m.forEach((e,t)=>{i.bindFramebuffer(i.FRAMEBUFFER,e.framebuffer),i.viewport(0,0,e.width,e.height),i.bindTexture(i.TEXTURE_2D,E),i.uniform1f(c.flip,t===0&&!o?0:1),i.uniform2f(c.step,1/D,1/O),i.drawArrays(i.TRIANGLE_STRIP,0,4),E=e.texture,D=e.width,O=e.height}),i.bindFramebuffer(i.FRAMEBUFFER,null);let N=t.filter(e=>!e.group&&e.context);N.length&&(i.useProgram(f.program),i.uniform1f(f.flip,1),i.uniform4f(f.rect,0,0,1,1),i.viewport(0,0,v,S),new Set(N.map(e=>e.radius)).forEach(e=>{let t=Math.max(0,e/24);i.uniform2f(f.step,t/D,t/O),i.drawArrays(i.TRIANGLE_STRIP,0,4),N.forEach(t=>{if(t.radius!==e||!t.context)return;let n=t.element.getBoundingClientRect(),i=Math.max(1,Math.ceil(n.width/s)),a=Math.max(1,Math.ceil(n.height/s));(t.canvas.width!==i||t.canvas.height!==a)&&(t.canvas.width=i,t.canvas.height=a),t.context.drawImage(r,n.left/s,T-S+n.top/s,n.width/s,n.height/s,0,0,i,a),t.context.fillStyle=t.tint,t.context.fillRect(0,0,i,a)})}));let P=new Set(t.flatMap(e=>e.group?[e.group]:[]));P.size&&(i.useProgram(p.program),i.uniform1f(p.flip,1),i.uniform1f(p.height,T),i.clearColor(0,0,0,0),i.enable(i.SCISSOR_TEST),P.forEach(t=>{let{container:n,context:a}=t;(t.dirty||e-t.measuredAt>d)&&A(t,e);let o=k(n),s=Math.max(1,Math.ceil(n.scrollWidth*u)),c=Math.max(1,Math.ceil(n.scrollHeight*u));(t.canvas.width!==s||t.canvas.height!==c)&&(t.canvas.width=s,t.canvas.height=c,t.canvas.style.width=`${s/u}px`,t.canvas.style.height=`${c/u}px`);let l=[];if(t.members.forEach(e=>{let t=e.offset;if(!e.visible||!t)return;let n=(t.left+o.x)*u,r=(t.top+o.y)*u,a=(t.right+o.x)*u,s=(t.bottom+o.y)*u,c=Math.max(0,Math.floor(n)),d=Math.max(0,Math.floor(r)),f=Math.min(C,Math.ceil(a)),m=Math.min(T,Math.ceil(s));if(f<=c||m<=d)return;l.push({left:c,top:d,right:f,bottom:m}),l.length===1&&(i.scissor(0,0,C,T),i.clear(i.COLOR_BUFFER_BIT));let h=Math.max(0,e.radius/24);i.scissor(c,T-m,f-c,m-d),i.viewport(0,0,C,T),i.uniform4f(p.rect,0,0,1,1),i.uniform2f(p.step,h/D,h/O),i.uniform4f(p.box,n,r,a,s),i.uniform4f(p.radii,e.radii[0]*u,e.radii[1]*u,e.radii[2]*u,e.radii[3]*u),i.drawArrays(i.TRIANGLE_STRIP,0,4)}),!l.length)return;let f=Math.min(...l.map(e=>e.left)),m=Math.min(...l.map(e=>e.top)),h=Math.max(...l.map(e=>e.right)),g=Math.max(...l.map(e=>e.bottom)),_=f-o.x*u,v=m-o.y*u;a?.clearRect(_,v,h-f,g-m),a?.drawImage(r,f,m,h-f,g-m,_,v,h-f,g-m)}))},N=({radius:e,shared:t=!1})=>{let n=(0,a.useRef)(null),{options:i}=r(),s=e??i.gameBlurStrength??12,c=!!i.lowEndMode||i.gameBlur===!1||s===0;return(0,a.useEffect)(()=>{let e=n.current,r=e?.parentElement;if(c||!e||!r||(y??=C(),!y))return;let i=t?E(r):null,a={element:r,canvas:e,context:i?null:e.getContext(`2d`),radius:s,visible:!1,radii:[0,0,0,0],tint:`transparent`};i&&(e.style.display=`none`,D(i,a)),_.add(a);let o=()=>{a.group&&(a.group.dirty=!0),T(!0)},l=new ResizeObserver(([e])=>{let t=getComputedStyle(r);a.tint=t.backgroundColor,a.radii=[t.borderTopLeftRadius,t.borderTopRightRadius,t.borderBottomRightRadius,t.borderBottomLeftRadius].map(e=>parseFloat(e)||0),a.visible=e.contentRect.width>0&&e.contentRect.height>0,o()});return l.observe(r),window.addEventListener(`resize`,o),()=>{l.disconnect(),window.removeEventListener(`resize`,o),_.delete(a),O(a),e.style.display=``}},[s,t,c,i.interfaceDarkness]),c?null:(0,o.jsx)(`canvas`,{ref:n,style:{position:`absolute`,inset:0,width:`100%`,height:`100%`,borderRadius:`inherit`,pointerEvents:`none`,zIndex:-1}})};export{N as t};