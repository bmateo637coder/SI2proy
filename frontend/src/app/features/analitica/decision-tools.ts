import { Component, ChangeDetectorRef, ElementRef, OnDestroy, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, RouterLink, RouterLinkActive } from '@angular/router';
import { HttpClient, HttpContext } from '@angular/common/http';
import { firstValueFrom } from 'rxjs';
import { API, LOCAL_FEEDBACK, authHeaders, errorTexto } from '../../core/services/api';
import { AuthService } from '../../core/services/auth.service';
import { investmentDefaults, prioritiesDefaults, investmentResult, compareProperties, nearbyServices } from '../../core/services/decision-math';
import { ApiFeedback } from '../../core/services/api-feedback.service';

@Component({standalone:true,imports:[CommonModule,FormsModule,RouterLink,RouterLinkActive],templateUrl:'./decision-tools.html',styleUrls:['../parcial2.css','./decision-tools.css']})
export class DecisionToolsPage implements OnDestroy {
 private root=inject(ElementRef<HTMLElement>);private feedback=inject(ApiFeedback);
 operation='Venta';
 get comparable(){return this.filtered.filter((p:any)=>p.operacion===this.operation&&p.estado==='Disponible');}
 get hasLocation(){const p=this.environmentProperty;return !!p&&Number.isFinite(p.latitud)&&Number.isFinite(p.longitud)&&Math.abs(p.latitud)<=85&&Math.abs(p.longitud)<=180;}
 resetComparison(){this.selected=[];this.comparison=null;this.error='';}
 reveal(selector:string){setTimeout(()=>{if(this.alive)this.root.nativeElement.querySelector(selector)?.scrollIntoView({block:'nearest',behavior:'smooth'});},0);}
 private http=inject(HttpClient);private cdr=inject(ChangeDetectorRef);auth=inject(AuthService);mode=inject(ActivatedRoute).snapshot.data['tool']||'comparar';alive=true;
 data:any=null;scenarios:any[]=[];requests:any[]=[];offers:any[]=[];selected:number[]=[];priorities:any=prioritiesDefaults();comparison:any=null;investment:any=investmentDefaults();editing:any=null;scenarioSelection:number[]=[];envId:number|null=null;pref:any={hospitales:3,universidades:3,transporte:3,supermercados:3,radio_m:2000,version:0};busy=false;error='';notice='';query='';
 search:any={titulo:'',descripcion:'',operacion:'Venta',presupuesto:100000,zona:'',habitaciones:0};proposal:any={id_solicitud:null,id_propiedad:null,mensaje:'',comision_total_pct:3,reparto_solicitante_pct:50};
 weights=['precio','superficie','ubicacion','caracteristicas'];categories=['hospitales','universidades','transporte','supermercados'];
 labels:any={precio:'Precio',superficie:'Superficie',ubicacion:'Ubicación',caracteristicas:'Características',hospitales:'Hospitales',universidades:'Universidades',transporte:'Transporte',supermercados:'Supermercados'};
 investmentMax(field:string){return field==='vacancia_meses'?12:field==='administracion_pct'?100:field==='alquiler_mensual'?9999999:['gastos_anuales','mantenimiento_anual'].includes(field)?99999999:999999999;}
 numbers=[['precio','Precio de compra (USD)'],['compra_gastos','Gastos de compra (USD)'],['reforma','Reforma inicial (USD)'],['alquiler_mensual','Alquiler mensual (USD)'],['gastos_anuales','Gastos anuales: impuestos, seguros y otros (USD)'],['mantenimiento_anual','Mantenimiento anual (USD)'],['vacancia_meses','Meses al año sin inquilino'],['administracion_pct','Administración (% del ingreso cobrado)']];
 titles:any={comparar:'Comparador inteligente de inmuebles',rentabilidad:'Rentabilidad de inversión',bolsa:'Bolsa entre inmobiliarias',entorno:'Entorno del inmueble'};
 constructor(){void this.load();}
 ngOnDestroy(){this.alive=false;}
 get writable(){return !this.auth.allTenants()&&Number(this.auth.tenantId())>0;}
 async call(path:string,method='GET',body?:any){return firstValueFrom(this.http.request<any>(method,API+path,{headers:authHeaders(),body,context:new HttpContext().set(LOCAL_FEEDBACK,true)}));}
 async load(){this.busy=true;this.error='';this.feedback.clear();try{const d=await this.call('/api/decisiones/datos');if(!this.alive)return;this.data=d;this.pref=d.preferencias;this.envId??=d.propiedades.find((p:any)=>d.entornos?.[String(p.id)])?.id??d.propiedades.find((p:any)=>Number.isFinite(p.latitud)&&Number.isFinite(p.longitud))?.id??d.propiedades[0]?.id??null;
   if(this.mode==='rentabilidad')this.scenarios=await this.call('/api/decisiones/escenarios');
   if(this.mode==='bolsa')[this.requests,this.offers]=await Promise.all([this.call('/api/bolsa/solicitudes'),this.call('/api/bolsa/propuestas')]);
  }catch(e){this.error=errorTexto(e,'No se pudieron descargar los datos. Conéctate para la primera descarga.');}finally{if(this.alive){this.busy=false;this.cdr.markForCheck();}}}
 get filtered(){return (this.data?.propiedades||[]).filter((p:any)=>(p.titulo+' '+p.inmobiliaria+' '+p.zona).toLowerCase().includes(this.query.toLowerCase()));}
 toggle(id:number){this.error='';if(this.selected.includes(id))this.selected=this.selected.filter(i=>i!==id);else if(this.selected.length<4)this.selected=[...this.selected,id];else this.error='Puedes comparar hasta cuatro inmuebles.';this.comparison=null;}
 compare(){try{this.comparison=compareProperties(this.data.propiedades.filter((p:any)=>this.selected.includes(p.id)),this.priorities);this.error='';this.reveal('#comparison-result');}catch(e:any){this.error=e.message;this.reveal('[role=alert]');}}
 result(b=this.investment){return investmentResult(b);}
 chooseProperty(){const p=this.data.propiedades.find((p:any)=>p.id===this.investment.id_propiedad);if(p&&p.operacion==='Venta'){this.investment.precio=p.precio;this.investment.nombre=('Inversión: '+p.titulo).slice(0,120);}else if(p)this.notice='El precio publicado es de '+p.operacion+'. Ingresa el precio de compra para evaluar la inversión.';}
 async action(fn:()=>Promise<any>){this.busy=true;this.error='';this.notice='';this.feedback.clear();try{const r=await fn();if(!this.alive)return;this.notice=r?.pendiente?'Guardado en este equipo. Pendiente de sincronización y revisión de conflictos.':'Cambio guardado.';await this.load();}catch(e:any){const message=errorTexto(e,'No se pudo completar el cambio. Revisa Sincronización de servicios si hay un conflicto.');if(e.status===409){await this.load();this.editing=null;this.notice='Se actualizaron los datos del servidor. Tu propuesta permanece en Sincronización de servicios para revisarla.';}this.error=message;this.reveal('[role=alert]');}finally{if(this.alive){this.busy=false;this.cdr.markForCheck();}}}
 saveScenario(){if(!this.result()){this.error='Completa los importes válidos; precio mayor que cero, vacancia de 0 a 12 y porcentajes de 0 a 100.';return;}const b={...this.investment};const editing=this.editing;if(editing)b.version=editing.version;void this.action(async()=>{const r=await this.call('/api/decisiones/escenarios'+(editing?'/'+editing.id:''),editing?'PUT':'POST',b);this.editing=null;return r;});}
 edit(s:any){this.editing=s;this.investment=Object.fromEntries(Object.keys(investmentDefaults()).map(k=>[k,s[k]]));this.reveal('#investment-form');}
 remove(s:any){if(confirm('¿Eliminar este escenario?'))void this.action(()=>this.call('/api/decisiones/escenarios/'+s.id,'DELETE',{version:s.version}));}
 copy(s:any){this.editing=null;this.investment={...Object.fromEntries(Object.keys(investmentDefaults()).map(k=>[k,s[k]])),nombre:s.nombre.slice(0,109)+' · variante'};this.reveal('#investment-form');}
 get environment(){return this.data?.entornos?.[String(this.envId)];}
 get environmentProperty(){return this.data?.propiedades.find((p:any)=>p.id===this.envId);}
 get demoLocation(){return this.environmentProperty?.caracteristicas?.some((c:any)=>c.nombre==='Ubicación de demostración');}
 get locationUrl(){const p=this.environmentProperty;return this.hasLocation?`https://www.openstreetmap.org/?mlat=${p.latitud}&mlon=${p.longitud}#map=16/${p.latitud}/${p.longitud}`:'';}
 get nearby(){return nearbyServices(this.environment,this.pref);}
 async refreshEnvironment(){if(!this.envId||!this.hasLocation)return;this.busy=true;this.error='';this.feedback.clear();try{await this.call('/api/decisiones/entorno/'+this.envId+'/actualizar','POST',{});if(this.alive)await this.load();}catch(e){this.error=errorTexto(e,'Conéctate para actualizar los servicios cercanos.');this.reveal('[role=alert]');}finally{if(this.alive){this.busy=false;this.cdr.markForCheck();}}}
 savePreferences(){void this.action(()=>this.call('/api/decisiones/preferencias','PUT',Object.fromEntries([...this.categories,'radio_m','version'].map(k=>[k,this.pref[k]]))));}
 publish(){void this.action(async()=>{const r=await this.call('/api/bolsa/solicitudes','POST',this.search);this.search={titulo:'',descripcion:'',operacion:'Venta',presupuesto:100000,zona:'',habitaciones:0};return r;});}
 openOffer(r:any){this.proposal={id_solicitud:r.id,id_propiedad:null,mensaje:'',comision_total_pct:3,reparto_solicitante_pct:50};this.reveal('#offer-form');}
 get candidates(){const r=this.requests.find(r=>r.id===this.proposal.id_solicitud);return (this.data?.propiedades||[]).filter((p:any)=>r&&p.id_tenant===Number(this.auth.tenantId())&&p.estado==='Disponible'&&p.operacion===r.operacion&&p.precio<=Number(r.presupuesto)&&(!r.habitaciones||p.habitaciones>=r.habitaciones)&&(!r.zona||(p.zona+' '+p.direccion).normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().includes(r.zona.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase())));}
 get offerCandidates(){return this.candidates.filter((p:any)=>!this.offers.some(o=>o.id_solicitud===this.proposal.id_solicitud&&o.id_propiedad===p.id&&['Propuesta','Aceptada','Acordada'].includes(o.estado)));}
 sendOffer(){if(!this.offerCandidates.some((p:any)=>p.id===this.proposal.id_propiedad)){this.error='Selecciona un inmueble disponible que cumpla la solicitud y que todavía no hayas ofrecido.';return;}void this.action(async()=>{const r=await this.call('/api/bolsa/propuestas','POST',this.proposal);this.proposal.id_solicitud=null;return r;});}
 changeOffer(o:any,accion:string){if(confirm('¿Confirmar '+accion+'? El acuerdo requiere aceptación de ambas inmobiliarias y se valida al sincronizar.'))void this.action(()=>this.call('/api/bolsa/propuestas/'+o.id,'PUT',{accion,version:o.version}));}
 close(r:any){if(confirm('¿Cerrar la solicitud y rechazar las propuestas pendientes?'))void this.action(()=>this.call('/api/bolsa/solicitudes/'+r.id,'PUT',{accion:'cerrar',version:r.version}));}
 mine(id:number){return Number(this.auth.tenantId())===id;}
 pending(r:any){return r.pendiente?' · Pendiente de sincronizar':'';}
}
