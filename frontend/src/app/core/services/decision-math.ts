export const investmentDefaults = () => ({nombre:'Escenario base',id_propiedad:null as number|null,precio:100000,compra_gastos:3000,reforma:2000,alquiler_mensual:700,gastos_anuales:600,mantenimiento_anual:400,vacancia_meses:1,administracion_pct:5});
export const prioritiesDefaults = () => ({precio:5,superficie:3,ubicacion:3,caracteristicas:3,zona:'',habitaciones:0,garaje:false,amueblado:false});
const norm=(s:string)=>s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
const round=(n:number)=>Math.sign(n)*Math.round((Math.abs(n)+Number.EPSILON)*100)/100;
export function investmentResult(b:any):any {
 const keys=['precio','compra_gastos','reforma','alquiler_mensual','gastos_anuales','mantenimiento_anual','vacancia_meses','administracion_pct'];
 if(keys.some(k=>b[k]===null||b[k]===''||!Number.isFinite(Number(b[k]))||Number(b[k])<0)||Number(b.precio)<=0||b.vacancia_meses>12||b.administracion_pct>100)return null;
 const n=Object.fromEntries(keys.map(k=>[k,Number(b[k])])),initial=n['precio']+n['compra_gastos']+n['reforma'],income=n['alquiler_mensual']*(12-n['vacancia_meses']),expenses=n['gastos_anuales']+n['mantenimiento_anual']+income*n['administracion_pct']/100,net=income-expenses;
 return {inversion:round(initial),ingresos_anuales:round(income),gastos_anuales:round(expenses),neto_anual:round(net),neto_mensual:round(net/12),rentabilidad_bruta_pct:round(100*income/initial),rentabilidad_neta_pct:round(100*net/initial),recuperacion_anos:net>0?round(initial/net):null,equilibrio_ocupacion_meses:n['alquiler_mensual']>0&&n['administracion_pct']<100?round((n['gastos_anuales']+n['mantenimiento_anual'])/(n['alquiler_mensual']*(1-n['administracion_pct']/100))):null};
}
export function compareProperties(rows:any[],w:any):any {
 if(rows.length<2||rows.length>4)throw new Error('Selecciona entre dos y cuatro inmuebles.');
 if(new Set(rows.map(p=>p.operacion)).size!==1)throw new Error('Selecciona inmuebles de la misma operación.');
 if(['precio','superficie','ubicacion','caracteristicas'].some(k=>!Number.isFinite(Number(w[k]))||Number(w[k])<0||Number(w[k])>10)||!Number.isInteger(Number(w.habitaciones))||Number(w.habitaciones)<0||Number(w.habitaciones)>30)throw new Error('Revisa las prioridades y las habitaciones mínimas (0 a 30).');
 const total=Number(w.precio)+Number(w.superficie)+Number(w.ubicacion)+Number(w.caracteristicas);
 if(total<=0)throw new Error('Asigna importancia a por lo menos un criterio.');
 const prices=rows.map(p=>p.precio),max=Math.max(...prices),min=Math.min(...prices),area=Math.max(0,...rows.map(p=>p.superficie||0));
 const result=rows.map(p=>{
  const checks:boolean[]=[];if(w.habitaciones>0)checks.push(p.habitaciones!=null&&p.habitaciones>=w.habitaciones);if(w.garaje)checks.push(p.garaje);if(w.amueblado)checks.push(p.amueblado);
  const location=w.zona.trim()?norm(p.zona+' '+p.direccion).includes(norm(w.zona)):false;
  const score=100*((max===min?1:(max-p.precio)/(max-min))*w.precio+(area&&p.superficie>0?p.superficie/area:0)*w.superficie+Number(location)*w.ubicacion+(checks.length?checks.filter(Boolean).length/checks.length:0)*w.caracteristicas)/total;
  return {...p,puntaje:round(score),explicacion:[`Precio publicado: ${p.precio} USD (${p.operacion}).`,p.superficie?`Superficie: ${p.superficie} m².`:'Superficie no registrada: no recibe puntos.',w.zona.trim()?(location?'Coincide con la zona priorizada.':'No coincide con la zona priorizada.'):'Sin zona priorizada: no recibe puntos.',checks.length?`Cumple ${checks.filter(Boolean).length} de ${checks.length} características solicitadas.`:'Sin características priorizadas: no recibe puntos.']};
 }).sort((a,b)=>b.puntaje-a.puntaje||a.precio-b.precio||a.id-b.id);
 return {resultados:result,explicacion:`${result[0].titulo} obtiene el mayor ajuste (${result[0].puntaje}/100) con tus prioridades.${result[0].puntaje===result[1].puntaje?' Hay un empate; se ordena por precio e identificador.':''}`,metodo:'Asistente multicriterio: precio relativo menor, superficie relativa mayor, coincidencia de zona y características. Los datos ausentes no reciben puntos.'};
}
export function nearbyServices(environment:any,p:any){
 const list=(environment?.servicios||[]).filter((s:any)=>s.distancia_m<=p.radio_m).sort((a:any,b:any)=>a.distancia_m-b.distancia_m);
 const categories=['hospitales','universidades','transporte','supermercados'];
 const total=categories.reduce((a,k)=>a+Number(p[k]),0);
 const score=total?round(categories.reduce((a,k)=>{const nearest=list.find((s:any)=>s.categoria===k);return a+(nearest?Math.max(0,1-nearest.distancia_m/p.radio_m):0)*p[k];},0)/total*100):null;
 return {servicios:list,puntaje:score};
}
