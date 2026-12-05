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

@Component({standalone:true,imports:[CommonModule,FormsModule,RouterLink,RouterLinkActive],templateUrl:'./decision-tools.html',styleUrls:['../parcial2.css','./decision-tools.css','./marketplace-layout.css','./marketplace-cards.css','./marketplace-offers.css']})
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
 marketTab:'solicitudes'|'propuestas'='solicitudes';marketQuery='';marketOperation='';marketState='Abierta';marketCompany:number|null=null;offerState='';offerRequest:number|null=null;requestFormOpen=false;editingRequest:any=null;
 weights=['precio','superficie','ubicacion','caracteristicas'];categories=['hospitales','universidades','transporte','supermercados'];
 labels:any={precio:'Precio',superficie:'Superficie',ubicacion:'Ubicación',caracteristicas:'Características',hospitales:'Hospitales',universidades:'Universidades',transporte:'Transporte',supermercados:'Supermercados'};
 investmentMax(field:string){return field==='vacancia_meses'?12:field==='administracion_pct'?100:field==='alquiler_mensual'?9999999:['gastos_anuales','mantenimiento_anual'].includes(field)?99999999:999999999;}
 numbers=[['precio','Precio de compra (USD)'],['compra_gastos','Gastos de compra (USD)'],['reforma','Reforma inicial (USD)'],['alquiler_mensual','Alquiler mensual (USD)'],['gastos_anuales','Gastos anuales: impuestos, seguros y otros (USD)'],['mantenimiento_anual','Mantenimiento anual (USD)'],['vacancia_meses','Meses al año sin inquilino'],['administracion_pct','Administración (% del ingreso cobrado)']];
 titles:any={comparar:'Comparador inteligente de inmuebles',rentabilidad:'Rentabilidad de inversión',bolsa:'Bolsa de solicitudes',entorno:'Entorno del inmueble'};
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
 async action(fn:()=>Promise<any>){this.busy=true;this.error='';this.notice='';this.feedback.clear();try{const r=await fn();if(!this.alive)return;this.notice=r?.pendiente?'Guardado en este equipo. Pendiente de sincronización y revisión de conflictos.':'Cambio guardado.';await this.load();}catch(e:any){const message=errorTexto(e,'No se pudo completar el cambio. Revisa Sincronización de servicios si hay un conflicto.');if(e.status===409){await this.load();this.editing=null;if(this.editingRequest)this.cancelRequest();this.notice='Se actualizaron los datos del servidor. Tu propuesta permanece en Sincronización de servicios para revisarla.';}this.error=message;this.reveal('[role=alert]');}finally{if(this.alive){this.busy=false;this.cdr.markForCheck();}}}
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
 publish(){const edit=this.editingRequest;void this.action(async()=>{const r=edit?await this.call('/api/bolsa/solicitudes/'+edit.id,'PUT',{accion:'editar',version:edit.version,titulo:this.search.titulo,descripcion:this.search.descripcion}):await this.call('/api/bolsa/solicitudes','POST',this.search);this.cancelRequest();this.marketTab='solicitudes';this.marketState='Abierta';this.marketQuery='';this.marketOperation='';this.marketCompany=null;this.reveal('#market-requests');return r;});}
 openOffer(r:any){this.requestFormOpen=false;this.proposal={id_solicitud:r.id,id_propiedad:null,mensaje:'',comision_total_pct:3,reparto_solicitante_pct:50};this.reveal('#offer-form');}
 matchingProperties(r:any){return (this.data?.propiedades||[]).filter((p:any)=>r&&p.id_tenant===Number(this.auth.tenantId())&&p.estado==='Disponible'&&p.operacion===r.operacion&&p.precio<=Number(r.presupuesto)&&(!r.habitaciones||p.habitaciones>=r.habitaciones)&&(!r.zona||this.normalize(p.zona+' '+p.direccion).includes(this.normalize(r.zona))));}
 get candidates(){return this.matchingProperties(this.requests.find(r=>r.id===this.proposal.id_solicitud));}
 get offerCandidates(){return this.candidates.filter((p:any)=>!this.offers.some(o=>o.id_solicitud===this.proposal.id_solicitud&&o.id_propiedad===p.id&&['Propuesta','Aceptada','Acordada'].includes(o.estado)));}
 sendOffer(){if(!this.offerCandidates.some((p:any)=>p.id===this.proposal.id_propiedad)){this.error='Selecciona un inmueble disponible que cumpla la solicitud y que todavía no hayas ofrecido.';return;}void this.action(async()=>{const request=this.proposal.id_solicitud;const r=await this.call('/api/bolsa/propuestas','POST',this.proposal);this.proposal.id_solicitud=null;this.marketTab='propuestas';this.offerRequest=request;this.offerState='';this.reveal('#market-offers');return r;});}
 changeOffer(o:any,accion:string){if(confirm('¿Quieres '+this.actionLabel(accion)+'?'))void this.action(()=>this.call('/api/bolsa/propuestas/'+o.id,'PUT',{accion,version:o.version}));}
 close(r:any){if(confirm('¿Cerrar la solicitud y rechazar las propuestas pendientes?'))void this.action(()=>this.call('/api/bolsa/solicitudes/'+r.id,'PUT',{accion:'cerrar',version:r.version}));}
 mine(id:number){return Number(this.auth.tenantId())===id;}
 normalize(value:any){return String(value??'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();}
 requestIntent(r:any){return r?.operacion==='Alquiler'?'Alquiler':r?.operacion==='Anticretico'?'Anticrético':'Compra';}
 suggestedTitle(r:any){const intent=r.operacion==='Alquiler'?'para alquilar':r.operacion==='Anticretico'?'en anticrético':'para comprar';return `Buscamos inmueble${Number(r.habitaciones)>0?' de '+r.habitaciones+' habitaciones':''} ${intent}${r.zona?.trim()?' en '+r.zona.trim():''}`.slice(0,150);}
 requestTitle(r:any){return !r?'Solicitud no disponible':/^\[(DEMO DEC|REVISION)\]/.test(r.titulo)?this.suggestedTitle(r):r.titulo;}
 demoRequest(r:any){return /^\[(DEMO DEC|REVISION)\]/.test(r?.titulo||'')||this.normalize(r?.descripcion).includes('solicitud de demostracion');}
 requestRef(id:number){return id<0?'Pendiente de publicar':'SOL-'+String(id).padStart(4,'0');}
 get marketCompanies(){const values=new Map<number,{id:number;nombre:string}>();for(const r of this.requests)values.set(r.id_tenant,{id:r.id_tenant,nombre:r.inmobiliaria});return [...values.values()].sort((a,b)=>a.nombre.localeCompare(b.nombre,'es'));}
 get visibleRequests(){return this.requests.filter(r=>(!this.marketOperation||r.operacion===this.marketOperation)&&(!this.marketState||r.estado===this.marketState)&&(this.marketCompany===null||r.id_tenant===this.marketCompany)&&this.normalize([this.requestTitle(r),r.titulo,r.descripcion,r.inmobiliaria,r.zona,this.requestRef(r.id)].join(' ')).includes(this.normalize(this.marketQuery)));}
 get openRequests(){return this.requests.filter(r=>r.estado==='Abierta').length;}
 get waitingOffers(){return this.offers.filter(o=>['Propuesta','Aceptada'].includes(o.estado)).length;}
 get agreedOffers(){return this.offers.filter(o=>o.estado==='Acordada').length;}
 get visibleOffers(){return this.offers.filter(o=>(!this.offerState||o.estado===this.offerState)&&(this.offerRequest===null||o.id_solicitud===this.offerRequest));}
 requestFor(o:any){return this.requests.find(r=>r.id===o.id_solicitud);}
 get selectedOfferRequest(){return this.requests.find(r=>r.id===this.proposal.id_solicitud);}
 get offerRequestTitle(){return this.requestTitle(this.requests.find(r=>r.id===this.offerRequest));}
 offersFor(r:any){return this.offers.filter(o=>o.id_solicitud===r.id).length;}
 matchingCount(r:any){return this.matchingProperties(r).filter((p:any)=>!this.offers.some(o=>o.id_solicitud===r.id&&o.id_propiedad===p.id&&['Propuesta','Aceptada','Acordada'].includes(o.estado))).length;}
 resetMarketFilters(){this.marketQuery='';this.marketOperation='';this.marketState='Abierta';this.marketCompany=null;}
 newRequest(){this.cancelRequest();this.proposal.id_solicitud=null;this.requestFormOpen=true;this.marketTab='solicitudes';this.reveal('#request-form');}
 cancelRequest(){this.requestFormOpen=false;this.editingRequest=null;this.search={titulo:'',descripcion:'',operacion:'Venta',presupuesto:100000,zona:'',habitaciones:0};}
 editRequest(r:any){this.editingRequest=r;this.search={...r,titulo:this.requestTitle(r)};this.requestFormOpen=true;this.marketTab='solicitudes';this.proposal.id_solicitud=null;this.reveal('#request-form');}
 showOffers(r?:any){this.marketTab='propuestas';this.offerRequest=r?.id??null;this.offerState='';this.reveal('#market-offers');}
 offerStatus(o:any){return ({Propuesta:'Pendiente de aceptación',Aceptada:'Pendiente de confirmación',Acordada:'Acuerdo confirmado',Rechazada:'Propuesta rechazada',Retirada:'Propuesta retirada'} as any)[o.estado]||o.estado;}
 offerNext(o:any){if(o.pendiente)return 'La propuesta se confirmará al recuperar conexión y revisar las condiciones.';if(o.estado==='Propuesta')return this.mine(o.solicitante_tenant)?'Tu inmobiliaria puede aceptar las condiciones o rechazar la propuesta.':'La inmobiliaria solicitante debe revisar y aceptar las condiciones.';if(o.estado==='Aceptada')return this.mine(o.id_tenant)?'La solicitante aceptó. Confirma el acuerdo para completar la colaboración.':'Falta que la inmobiliaria oferente confirme el acuerdo.';if(o.estado==='Acordada')return 'Ambas inmobiliarias confirmaron las condiciones de colaboración.';return 'Esta propuesta ya no está activa.';}
 refreshOffer(o:any){const request=this.requestFor(o);if(!request||!confirm('Se retirará la propuesta anterior para preparar una nueva con las condiciones actuales. La nueva propuesta requiere otra aceptación.'))return;void this.action(async()=>{const result=await this.call('/api/bolsa/propuestas/'+o.id,'PUT',{accion:'retirar',version:o.version});if(!result.pendiente){this.marketTab='solicitudes';this.openOffer(request);this.proposal={...this.proposal,id_propiedad:o.id_propiedad,mensaje:o.mensaje,comision_total_pct:o.comision_total_pct,reparto_solicitante_pct:o.reparto_solicitante_pct};}return result;});}
 actionLabel(action:string){return ({aceptar:'aceptar estas condiciones',confirmar:'confirmar el acuerdo',rechazar:'rechazar esta propuesta',retirar:'retirar esta propuesta'} as any)[action]||action;}
 pending(r:any){return r.pendiente?' · Pendiente de sincronizar':'';}
}
