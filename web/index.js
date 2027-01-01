const B=[...document.querySelectorAll('.bars i')],L=document.querySelector('.line'),S=document.querySelector('.stage'),M=[[170,0],[92,39],[92,0],[92,39],[170,0]];
const rest=()=>B.forEach((b,i)=>{b.style.setProperty('--h',M[i][0]+'px');b.style.setProperty('--b',M[i][1]+'px')});rest();
const still=matchMedia('(prefers-reduced-motion:reduce)').matches,wait=t=>new Promise(r=>setTimeout(r,t));let on=false;
S.onclick=async()=>{if(on)return;on=true;const t=still?0:setInterval(()=>B.forEach(b=>{const h=30+Math.random()*135;b.style.setProperty('--h',h+'px');b.style.setProperty('--b',(170-h)/2+'px')}),130);
for(const[x,w]of[['<b>“Mayday”</b><small>It starts to listen.</small>',1500],['“Ukáž mi dnešné fotky.”<small>“Show me today’s photos.”</small>',2600],['<b>“Koniec”</b><small>The text goes to your agent.</small>',1500]]){L.innerHTML=x;await wait(w)}
clearInterval(t);rest();L.innerHTML='Your agent has the message.<small>Press to play it again.</small>';on=false};
