"""Demostración aditiva, sin ventas, pagos ni cambios en inmuebles reales.

Uso: DEMO_ADMIN_EMAIL/PASSWORD en el entorno; --apply confirma la población.
Los acuerdos de muestra solo operan sobre solicitudes marcadas [DEMO DEC].
"""
import argparse
import os
from populate_sprint4_demo import API

MARK = '[DEMO DEC]'
REQUEST_TITLES = {'Venta': 'Buscamos un inmueble para comprar', 'Alquiler': 'Buscamos un inmueble en alquiler', 'Anticretico': 'Buscamos un inmueble en anticrético'}


def demo_request(row):
    return row['titulo'].startswith(MARK) or MARK in row.get('descripcion', '')


def populate(api, apply=False, environments=True):
    before = api.call('/admin/vista-global/resumen', tid='all')
    requests = api.call('/api/bolsa/solicitudes', tid='all')
    bundles = {i: api.call('/api/decisiones/datos', tid=i) for i in (1, 2, 3)}
    counts = {'escenarios_creados': 0, 'solicitudes_creadas': 0, 'propuestas_creadas': 0, 'entornos_consultados': 0, 'entornos_no_disponibles': 0}
    if not apply:
        return {'aplicar': False, 'inmuebles_por_empresa': {i:len(b['propiedades']) for i,b in bundles.items()}}
    for tid in (1, 2, 3, 'all'):
        saved = api.call('/api/decisiones/escenarios', tid=tid)
        props = bundles[tid]['propiedades'] if tid != 'all' else sum((b['propiedades'] for b in bundles.values()), [])
        prop = next((p for p in props if p['operacion'] == 'Venta' and p['precio']>0), None)
        price = prop['precio'] if prop else 100000
        for name, rent, vacant, maintenance in [('Base', .007, 1, 600), ('Conservador', .005, 3, 1200), ('Mayor ocupación', .008, .5, 800)]:
            title=f'{MARK} Inversión · {name}'
            if any(s['nombre']==title for s in saved): continue
            b=dict(nombre=title,id_propiedad=prop['id'] if prop else None,precio=price,compra_gastos=round(price*.03,2),reforma=2000,alquiler_mensual=round(price*rent,2),gastos_anuales=600,mantenimiento_anual=maintenance,vacancia_meses=vacant,administracion_pct=5)
            api.call('/api/decisiones/escenarios', body=b, tid=tid, method='POST');counts['escenarios_creados']+=1
    for tid in (1,2,3):
        for operation in ('Venta','Alquiler','Anticretico'):
            title=REQUEST_TITLES[operation]
            if any(demo_request(r) and r['id_tenant']==tid and r['operacion']==operation for r in requests): continue
            r=api.call('/api/bolsa/solicitudes', body=dict(titulo=title,descripcion='Recibimos propuestas de inmuebles disponibles que cumplan la operación solicitada. Comparte las características y las condiciones de colaboración. Solicitud de demostración '+MARK+'.',operacion=operation,presupuesto=99999999,zona='',habitaciones=0), tid=tid, method='POST')
            requests.append(r);counts['solicitudes_creadas']+=1
    offers=api.call('/api/bolsa/propuestas',tid='all')
    for index,tid in enumerate((1,2,3)):
        existing=next((o for o in offers if o['id_tenant']==tid and o['mensaje'].startswith(MARK)),None)
        if existing:
            r=next(r for r in requests if r['id']==existing['id_solicitud'])
            if index>=1 and existing['estado']=='Propuesta' and r['estado']=='Abierta':
                existing=api.call('/api/bolsa/propuestas/'+str(existing['id']),body={'accion':'aceptar','version':existing['version']},tid=r['id_tenant'],method='PUT')
            if index==2 and existing['estado']=='Aceptada' and r['estado']=='Abierta':
                api.call('/api/bolsa/propuestas/'+str(existing['id']),body={'accion':'confirmar','version':existing['version']},tid=tid,method='PUT')
            continue
        available=[p for p in bundles[tid]['propiedades'] if p['estado']=='Disponible']
        if not available:continue
        p=available[0]
        r=next((r for r in requests if demo_request(r) and r['id_tenant']==tid%3+1 and r['operacion']==p['operacion'] and r['estado']=='Abierta'),None)
        if not r:continue
        if any(o['id_solicitud']==r['id'] and o['id_propiedad']==p['id'] for o in offers):continue
        o=api.call('/api/bolsa/propuestas', body=dict(id_solicitud=r['id'],id_propiedad=p['id'],mensaje=f'{MARK} Propuesta académica: comisión y reparto de ejemplo, sin operación comercial real.',comision_total_pct=3,reparto_solicitante_pct=50),tid=tid,method='POST');counts['propuestas_creadas']+=1
        if index>=1:
            o=api.call('/api/bolsa/propuestas/'+str(o['id']),body={'accion':'aceptar','version':o['version']},tid=r['id_tenant'],method='PUT')
        if index==2:
            o=api.call('/api/bolsa/propuestas/'+str(o['id']),body={'accion':'confirmar','version':o['version']},tid=tid,method='PUT')
        offers.append(o)
    if environments:
        for tid,b in bundles.items():
            for p in b['propiedades']:
                if p['latitud'] is None or p['longitud'] is None:continue
                try:
                    api.call(f"/api/decisiones/entorno/{p['id']}/actualizar",body={},tid=tid,method='POST')
                    counts['entornos_consultados']+=1
                except Exception:
                    counts['entornos_no_disponibles']+=1
                print({'entornos_consultados':counts['entornos_consultados'],'entornos_no_disponibles':counts['entornos_no_disponibles']},flush=True)
    return {**counts,'resumen_preexistente_verificado':bool(before),'sin_operaciones_financieras':True}


if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--api-url',required=True);parser.add_argument('--apply',action='store_true');parser.add_argument('--sin-entornos',action='store_true');args=parser.parse_args()
    api=API(args.api_url).login(os.environ['DEMO_ADMIN_EMAIL'],os.environ['DEMO_ADMIN_PASSWORD'])
    print(populate(api,args.apply,not args.sin_entornos))
